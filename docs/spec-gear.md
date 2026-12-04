# Spec / Gear

This independent Titan entry toggles Forever's two native talent groups,
**Primary** and **Secondary**. It does not edit talents, manage retail loadouts,
invent custom pair labels or replace the macro launcher.

1. Unlock both native talent groups and create equipment sets in the native UI.
2. Right-click **Spec / Gear**, or open `/fmm` settings / the **Custom** tab.
3. Choose an existing equipment set for each group. **Spec only** (default)
   leaves gear alone. Choosing Spec only clears that group's mapping.
4. Left-click the entry, or use `/fmm-spec-swap`, once outside combat.

Titan's normal plugin/bar configuration independently shows, hides and positions
the entry. Hiding it does not disable the slash command or other entries.
The complete text shows the current native group and actually equipped native
set name(s). Multiple matching sets are all shown; nonmatching equipment is
**Mixed / no set**. Unavailable data is identified, not replaced by the configured
destination. A native set's ignored slots follow the native equipped-state
definition. The tooltip explains the last result and pending state.

Mappings use native equipment-set IDs, including zero, in
`ForeverMacroManagerCharacterDB.specGear`, declared with
`SavedVariablesPerCharacter`. They do not share another character's mappings or
change existing account-wide food, water, Food Buffs or announcement preferences.
Renaming a set preserves its mapping; deleting it leaves an unavailable mapping
until replaced or cleared. Missing items are checked again after activation.
Avoid native equipment-manager automatic spec associations if you want manual
talent changes to leave gear alone: this addon neither creates nor alters those
independently managed associations.

## One-shot coordination

The request captures source/destination groups and the configured destination
set at the click. Repeated presses never queue or redirect it; mapping edits
are rejected while it is pending.

- Activation uses `C_SpecializationInfo.SetActiveSpecGroup(group)`. This API
  has **no return value**; a nil return is not failure or success.
- A synchronous player cast SENT/START inside that invocation identifies its
  cast GUID. A later group event must match requested destination, previous
  group and actual current group. Without a captured cast identity, only a
  group event delivered inside the invocation is accepted. Uncorrelated,
  delayed first-cast events fail closed rather than adopting an unrelated cast.
- Matching cast failure (including FAILED_QUIET)/interruption cancels the request. Stale events from
  another GUID do not complete it; a different new player cast cancels it.
- A captured cast also requires its matching SUCCEEDED event; STOP alone is
  not success. The confirmed group alone is insufficient while casting/channeling.
  Matching STOP/SUCCEEDED events recheck native casting state. One next-frame recheck
  handles native teardown ordering; elapsed time never proves activation.
- Gear is requested once only after confirmation and native casting exit,
  outside combat, with a still-existing set, no missing items and no locked
  items. Native rejection and unsuccessful/incomplete completion report failure.
  `EQUIPMENT_SWAP_FINISHED` must identify the requested set; success also
  requires its native `isEquipped` flag.
- Combat entry, world transition/reload, unexpected group changes, or a competing
  equipment request cancel outstanding gear intent. No automatic retry follows
  combat or recovery. A 15-second deadline forgets silent/stalled work; it never
  equips anything. The expiry handler exists only during a pending request.

Manual group changes with no matching addon request only refresh the display.
The addon does not subscribe a persistent auto-equip rule, create a macro,
or treat a configured set as equipped.

## Pinned primary-source contracts

Reviewed against
[`Gethe/wow-ui-source@d9c22e32cb240afb82bb2ecefbb78ef935333f59`](https://github.com/Gethe/wow-ui-source/tree/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns):

- [Camelot ClassTalentsFrame](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_PlayerSpells/Camelot/ClassTalents/Blizzard_ClassTalentsFrame.lua):
  `IsDualSpecUnlocked` uses global `GetNumSpecGroups() > 1`; tab names use
  `DUAL_SPEC_PRIMARY` / `DUAL_SPEC_SECONDARY`. `ActivateSpec` calls
  `C_SpecializationInfo.SetActiveSpecGroup`, not retail `SetSpecialization`.
- [SpecializationInfoDocumentation](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/SpecializationInfoDocumentation.lua):
  `GetActiveSpecGroup()` returns a group index; `SetActiveSpecGroup(groupIndex)`
  has no documented return; synchronous `ACTIVE_TALENT_GROUP_CHANGED(curr, prev)`
  identifies old/new groups, **not an addon request ID**.
- [UnitDocumentation](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua):
  synchronous `UNIT_SPELLCAST_SENT(unitTarget, target, castGUID, spellID)` differs
  from START/STOP/SUCCEEDED/FAILED/FAILED_QUIET `(unitTarget, castGUID, spellID, ...)`.
  INTERRUPTED also identifies that GUID. `UnitCastingInfo("player")` and
  `UnitChannelInfo("player")` supply native in-progress state. No guessed
  activation spell ID is used.
- [EquipmentManagerDocumentation](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/EquipmentManagerDocumentation.lua):
  `GetEquipmentSetIDs`, `GetEquipmentSetInfo` (name, icon, ID, equipped,
  item/equipped/inventory/lost/ignored counts), `EquipmentSetContainsLockedItems`,
  and `UseEquipmentSet(id) -> setWasEquipped`.
  Synchronous `EQUIPMENT_SWAP_PENDING` has no payload;
  `EQUIPMENT_SWAP_FINISHED(result: bool, setID: number?)` supplies completion.
- [Mainline EquipmentManager](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_FrameXML/Mainline/EquipmentManager.lua):
  `EquipmentManager_EquipSet` rejects locked items and an active
  `UnitCastingInfo("player")` before `UseEquipmentSet`. The addon also rejects
  channels and combat.

These contracts ground the API route and defensive coordination, not live
secure/taint behavior or a guarantee of native event timing.

## Native-only acceptance still required

Lua acceptance tests cover request/event ordering and safety with controlled
native seams. They cannot prove game-client permissions or server behavior.
Before claiming gameplay validation, check in a supported Forever client:

- Native Primary → Secondary and reverse, via Titan and slash, with two real
  sets; confirm the initiating cast's SENT/START is delivered inside activation.
  If not, report the fail-closed result; do not broaden cast adoption blindly.
- Confirm protected-action/taint behavior for the initiating hardware click and
  the later event-driven equipment request, including the complete bar entry.
- Test native group/cast teardown order, interrupted/failed activation, combat
  entry during the cast, repeated clicks and gear-swap rejection.
- Delete/rename a mapped set; test missing/banked/locked items and partial
  equipment. Verify display against native equipment-manager state.
- Change groups manually and verify the addon issues no equipment request.
  Reload while pending; switch characters and verify isolation.
- Independently hide/reposition the entry; verify launcher, food, water and
  Food Buffs still behave as before.
