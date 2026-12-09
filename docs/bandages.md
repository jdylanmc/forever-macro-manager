# Best Bandage

Show **FMM Best Bandage** independently in Titan's plugin configuration. Left-click
the whole entry outside combat. Right-click for its enable switch, target mode
and Shared macro pickup. `/fmm` settings and Custom expose the same choices.
The Food / Water enable switch does not disable bandages.

**Always self** is the default. **Living friendly target, otherwise self** uses
`[@target,help,nodead,nocombat][@player,nocombat]`; unit selection happens in the
native macro command at the hardware action. An absent, hostile or dead target
falls back to self. A friendly target out of range, unable to receive healing
or Recently Bandaged does **not** fall back after failure. The game checks
cooldown, channel restrictions, range and Recently Bandaged; no retry or success
claim is made by this addon.

## Selection and quantities

Select the largest **total healing**, not healing per second, among supported,
loaded, usable, level-appropriate carried bandages at the player's First Aid
rank. Ties use lower item ID. `xN (Y)` counts individual **unlocked** bag units:
N for the chosen item, Y for all eligible supported bandages including N.
Banks never participate. Metadata loading requests are coalesced until the
next bag update; item-data, skill, lock, zone and inventory events refresh the
selection. Unavailable skill/bag APIs fail closed. No item or zero eligible
units means no secure action.

With no eligible item, Titan shows `x0` and the last real selected bandage's
icon; the automatic macro entry shows the same icon and count `0`. Identity
and known matching artwork persist account-wide across reloads, independently
of current quantities. Until a bandage has been selected, the icon is a question
mark. Custom macro icon mode remains unchanged. Restocking, skill, level, lock
and zone changes still choose the strongest currently usable item; remembered
identity never arms an item or macro action. Failed inventory/First Aid queries
show `unavailable`, not a successful empty scan.

The canonical [catalogue](bandages-catalogue.json) pins exact Forever tooltip
JSON hashes observed 2026-12-04. Run `node scripts/build-bandages.mjs --check`
to check the generated runtime table; omit `--check` after an authorized
canonical-data edit. This does not fetch or silently replace source facts.

Supported general-use items:

| Item ID | Bandage | Healing | First Aid required |
|---|---|---:|---:|
| 1251 | Linen | 84 | 1 |
| 2581 | Heavy Linen | 144 | 20 |
| 3530 | Wool | 203 | 50 |
| 3531 | Heavy Wool | 378 | 75 |
| 6450 | Silk | 504 | 100 |
| 6451 | Heavy Silk | 800 | 125 |
| 8544 | Mageweave | 1000 | 150 |
| 8545 | Heavy Mageweave | 1384 | 175 |
| 14529 | Runecloth | 1704 | 200 |
| 14530 | Heavy Runecloth | 2504 | 225 |
| 23684 | Crystal Infused | 3130 | 225 |

These are current Forever values, not Classic tooltip assumptions. For example,
[item 14530](https://nether.wowhead.com/forever/tooltip/item/14530) and its
[effect 18610](https://nether.wowhead.com/forever/tooltip/spell/18610) currently
agree on 2504 over eight seconds. Skill line **2942** comes from the item
tooltip's First Aid link; the native skill API supplies the current rank.
Item level is not required character level.

The catalogue also supports ten battleground-restricted variants:
Warsong Gulch 19066/19067/19068, Alterac 19307, Defiler's
20232/20234/20235 and Highlander's 20237/20243/20244. Each tooltip's healing
and First Aid requirement is pinned in the same JSON. In addition to level,
skill and native usability, selection requires instance type `pvp` and the
current localized instance name to match the required native localized area
name. The [Warsong 3277](https://nether.wowhead.com/forever/tooltip/zone/3277),
[Arathi 3358](https://nether.wowhead.com/forever/tooltip/zone/3358) and
[Alterac 2597](https://nether.wowhead.com/forever/tooltip/zone/2597) identities
are pinned there too. Missing/unreadable area data skips restricted items;
ordinary bandages still work. No English runtime name or guessed instance ID
is used. Native usability and eventual native use remain authoritative for
other item restrictions; database presence alone is not usability proof.

This is a supported catalogue, not a claim that every database item is
obtainable. Unknown carried bandage IDs are listed in settings and skipped.
Dense Runecloth's
[recipe](https://www.wowhead.com/forever/spell=470349/dense-runecloth-bandage)
is marked not in game; no item ID was inferred.

## Why outside combat only

The user allowed this fallback when reliable native secure action was not
available. A prearmed secure item can be used in combat, but cannot preserve
the requested **live best usable carried** selection after inventory depletion,
new items, locks or skill changes. Freezing an item and calling it live best
would weaken the requirement. A movable insecure Titan frame also cannot be
safely followed by ordinary protected geometry changes in combat.

The current native Forever branch was resolved on 2026-12-04 to
[`d9c22e32cb240afb82bb2ecefbb78ef935333f59`](https://github.com/Gethe/wow-ui-source/tree/d9c22e32cb240afb82bb2ecefbb78ef935333f59).
Relevant primary contracts:

- [RestrictedEnvironment.lua](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_RestrictedAddOnEnvironment/RestrictedEnvironment.lua):
  the exported restricted environment has macro-condition state and helpful/
  harmful-item queries, **not** bag enumeration, counts, item usability or First
  Aid rank. Secure snippets therefore cannot run this selection algorithm.
- [RestrictedExecution.lua](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_RestrictedAddOnEnvironment/RestrictedExecution.lua):
  the restricted closure environment cannot import arbitrary addon functions.
  Returning to insecure Lua is not permission to change combat attributes.
- [SecureTemplates.lua](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_FrameXML/SecureTemplates.lua):
  `SECURE_ACTIONS.item` dispatches native item use; `SECURE_ACTIONS.macro`
  dispatches `macrotext` through native `C_Macro.RunMacroText`. The bandage
  overlay preserves the template's OnClick and uses this **native macro action**
  so target conditions resolve at click time. No addon slash/event handler
  calls either protected item use or macro execution.
- [SkillInfoDocumentation.lua](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/SkillInfoDocumentation.lua):
  `C_SkillInfo.GetSkillLineInfoByID` returns `SkillLineAttributes.rank`;
  `SKILL_LINES_CHANGED` invalidates the selection.
- [ContainerDocumentation.lua](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/ContainerDocumentation.lua):
  `GetContainerItemInfo` supplies stack identity, count and lock state.
- [MapDocumentation.lua](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/MapDocumentation.lua)
  documents `C_Map.GetAreaInfo(areaID)` returning the native name;
  [InstanceDocumentation.lua](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/InstanceDocumentation.lua)
  documents the name and instance type returned by `GetInstanceInfo`.

Alternatives rejected: frozen combat item, blind multi-`/use` attempts,
insecure item-use calls, combat attribute writes, moving combat overlays and a
new fixed action-bar UI with weaker selection semantics. This is a conservative
contract for this integration, not proof that all imaginable combat UIs are
impossible. Food, Water and Food Buffs keep their existing secure combat hide.

## Shared macro

Drag **Best Bandage** from settings, or save this in a Shared macro:

```text
/fmm-smart-tooltip
/fmm-best-bandage
```

The existing ownership manager adds only its own `#fmm-sc` / `#fmm-end` block.
The slash command refreshes metadata and saved macro text; it never uses an
item. Native `/use` executes on the action-bar press. A changed item can need a
second press because the client's executing-macro snapshot timing is not proven.
Smart Tooltip reflects the saved owned action rather than a separate guessed
best item. Directly typing the slash command only refreshes.

Disabling removes unchanged owned actions when safe. Combat, unsaved macro
drafts and the native name/icon picker defer macro maintenance. Edited/copied
blocks are preserved with a warning. Titan action selection is independent of
macro slots and immediately fail-closed when disabled or unavailable.

## Verification boundary

Lua tests exercise selection, counts, ownership, failure recovery and the
secure-action contract model. They **do not** prove the native secure engine,
taint safety, macro execution permission or hardware-event ordering.

Before native acceptance:

1. Enable script errors and taint logging. Reload with and without Titan.
2. Carry several tiers, duplicate stacks, a locked stack and bank-only extras.
   Confirm best item, native tooltip and xN (Y); vary First Aid rank and cache.
   Check restricted variants in matching/nonmatching battlegrounds, including
   localized instance/area names and missing area data.
3. Use each target mode against self, living friendly, absent, hostile and dead
   targets; change target immediately before clicking. Confirm no target switch.
4. Test native cooldown, Recently Bandaged, range and interrupted channels.
   Confirm no retry and no addon success claim.
5. Deplete the chosen item immediately before a click; move/hide/overlap Titan
   entries. Confirm stale targets disarm rather than consume from the wrong area.
6. Enter combat, change bags/settings/Titan layout, and press both routes.
   Confirm secure hiding / `[nocombat]`, no protected-mutation/taint errors,
   then current selection and geometry recover after combat.
7. Test direct slash refresh, Shared macro pickup, saved ownership across reload,
   edited/copied blocks, full macro storage and unsaved editor/picker deferral.
8. Recheck Food, Water, Food Buffs and Spec / Gear unchanged.

Native testing was not available during authoring. Keep those results separate
from mock test counts; source inspection alone cannot mark them passed.
