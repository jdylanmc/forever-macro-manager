# Spec / Gear

**Moved:** this feature now belongs to
[Doctor's Titan Extensions](https://github.com/jdylanmc/forever-titan-extensions/blob/main/docs/spec-gear.md).
The evidence below describes the original implementation. For current setup,
see [migration](titan-migration.md); Macro Manager no longer registers this entry.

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
- Player SENT/START must identify the requested group's verified native
  activation spell and a readable cast GUID. Those events may arrive after
  the API returns. Spellcast subscriptions are player-only, so other units'
  traffic never reaches this coordinator. A later group event must also match
  requested destination, previous group and actual current group. Without a
  captured cast identity, only a group event delivered inside the invocation
  is accepted.
  Other spells are never adopted as activation casts. Previously observed
  activation GUIDs are remembered in a bounded history to ignore stale events.
- Matching cast failure (including FAILED_QUIET)/interruption cancels the request. Stale events from
  another GUID do not complete it; a different new player cast cancels it.
- A captured cast also requires its matching GUID and spell ID in SUCCEEDED;
  STOP alone is not success. Equipment dispatch is deferred past native
  activation API post-hooks. A superseding call to `SetActiveSpecGroup`, such
  as a manual activation, cancels the addon's pending gear intent even if that
  call delivers its own cast/group events synchronously.
- Confirmed activation and cast success are still insufficient while native
  casting/channeling remains active. After those events, native state is checked
  on the next frame and, if necessary, at most ten times per second until the
  original 15-second deadline. Checks stop on dispatch, cancellation or expiry.
  This bounded teardown wait never treats elapsed time as success, never waits
  for an unobserved activation, and never retries a rejected equipment request.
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
- [Native Constants.lua, TALENT_ACTIVATION_SPELLS](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_FrameXMLBase/Constants.lua#L89-L92):
  lists `63645, 63644` in primary/secondary order. Forever's published spell
  records corroborate [63645, Activate Primary Spec](https://nether.wowhead.com/forever/tooltip/spell/63645)
  and [63644, Activate Secondary Spec](https://nether.wowhead.com/forever/tooltip/spell/63644),
  each describing the corresponding talent-group switch with a five-second
  cast. The runtime compares event spell IDs, not English names or guessed
  numeric adjacency. The table is copied as these two verified IDs: the pinned
  [FrameXMLBase load list](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_FrameXMLBase/Blizzard_FrameXMLBase.toc)
  loads that `Constants.lua` only for mainline, so the addon does not assume
  `TALENT_ACTIVATION_SPELLS` exists as a Camelot global. This identity evidence
  does not change the Camelot `SetActiveSpecGroup` API route.
- [UnitDocumentation](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua):
  synchronous `UNIT_SPELLCAST_SENT(unitTarget, target, castGUID, spellID)` differs
  from START/STOP/SUCCEEDED/FAILED/FAILED_QUIET `(unitTarget, castGUID, spellID, ...)`.
  INTERRUPTED also identifies that GUID. `UnitCastingInfo("player")` and
  `UnitChannelInfo("player")` supply native in-progress state.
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

- Native Primary → Secondary and reverse, via Titan and slash, with two
  independently confirmed mappings. Check the activation spell/GUID events and
  native cast teardown, including first SENT/START arriving after the API returns.
- Confirm protected-action/taint behavior for the initiating hardware click and
  the later event-driven equipment request, including the complete bar entry.
- Test native group/cast teardown order, interrupted/failed activation, combat
  entry during the cast, repeated clicks and gear-swap rejection.
- Delete/rename a mapped set; test missing/banked/locked items and partial
  equipment. Verify display against native equipment-manager state.
- Change groups manually and verify the addon issues no equipment request.
  Also supersede a pending addon request with native manual activation.
  Reload while pending; switch characters and verify isolation.
- Independently hide/reposition the entry; verify launcher, food, water and
  Food Buffs still behave as before.
