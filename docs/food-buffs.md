# Food Buffs: selection and source evidence

**Moved:** this feature now belongs to
[Doctor's Titan Extensions](https://github.com/jdylanmc/forever-titan-extensions/blob/main/docs/food-buffs.md).
The evidence below describes the original implementation. For current setup,
see [migration](titan-migration.md); Macro Manager no longer registers this entry.

Food Buffs is an independent Titan entry, not another Best Food/Water policy.
Right-click it to select multiple supported foods from bags. Selection appends
to the priority list; each selected row has **Move up**, **Move down** and
**Remove** controls. Reopen the menu to see the revised order. Depleted choices
stay selected until removed. Choices and **Prevent use while buffed** persist
account-wide; prevention defaults on. Disable it for intentional refreshes.

The icon and `N` in **`xN (Y) [m:ss]`** belong to the first selected, carried,
usable, level-appropriate item. `Y` sums bag units of all selected foods,
including selected items currently unusable or above level, not other foods,
stacks, banks or charges. With no available item, `N` is zero and there is no
consume action. A successful query with no matching active aura shows
**`[No buff]`**. Missing/restricted/erroring or malformed aura data shows
**`[Unavailable]`**, never an assertion that the buff is absent. Matching aura
status remains visible after depletion, with the last selected item's icon.
That display identity and known matching artwork persist account-wide across
reloads, including when native artwork is temporarily unreadable. With no valid
memory, the first configured food supplies display identity; a question mark
is used only when its artwork is unknown or no choice remains. Removing a food
invalidates its remembered display. Restocking follows configured priority,
not display memory. Counts always come from bags and memory never arms an action.
Failed inventory queries show `unavailable` plus matching-buff status, rather
than a successful zero-stock display.

Only granted auras for the persisted selection count, even when a selected
food has depleted. With multiple matching auras the longest remaining time is
shown and any active match prevents use. Different foods can grant the same
aura; the client aura ID identifies an effect, not which food originally gave
it. Eating/drinking, the nutritious-food use spell, unrelated Well Fed effects
and the shared experience bonus do not count.

## Verified grant chains

Observed 2026-12-03. Public Forever tooltip responses establish item identity
and on-use spell; the published client spell-effect data establishes the
periodic grant. This is data evidence, not a native consumption observation.
Do not substitute Classic Era IDs, localized-name matching or cast events.

| Item | On-use spell | Granted effect |
| --- | --- | --- |
| [Sage's Tea, 249870](https://nether.wowhead.com/forever/tooltip/item/249870) | [Nutritious Drink, 1249925](https://db.icy-veins.com/wow-forever/spells/1249925) | Effect #2 periodically triggers **[Well Fed, 1249927](https://nether.wowhead.com/forever/tooltip/spell/1249927)** after 10 seconds, with 44 healing power |
| [Poached Sunscale Salmon, 13932](https://nether.wowhead.com/forever/tooltip/item/13932) | [Nutritious Food, 1249515](https://db.icy-veins.com/wow-forever/spells/1249515) | Effect #2 periodically triggers **[Well Fed, 1249519](https://nether.wowhead.com/forever/tooltip/spell/1249519)** after 10 seconds, with 40 attack power |

Both grant records describe a 15-minute aura. Runtime time comes from the
actual player's aura expiration, never a locally assumed 15-minute timer.
The bare granted spells describe base points of 1; the use spell's periodic
trigger supplies the stat value. The use spell is **not** the granted aura.
Both Wowhead buff tooltips also link `1243969`, the experience bonus; matching
that shared bonus alone would incorrectly treat other foods as selected.

The [reverse trigger list for 1249519](https://db.icy-veins.com/wow-forever/spells/1249519)
independently links `1249515`; the
[reverse list for 1249927](https://db.icy-veins.com/wow-forever/spells/1249927)
links `1249925`. Wowhead's full spell pages returned HTTP 403 (web fetch) /
empty HTTP 202 (direct request), so their full effect tables were not claimed
as read. Their public JSON tooltip endpoints worked. Icy Veins' published
Forever spell-effect records were read directly, including forward/reverse
links; no spell-number adjacency was used to infer a grant. Their displayed
restoration amounts differ from Wowhead's current tooltips; this feature
does not use those amounts.

### Supported catalogue

`FoodBuffCatalog.lua` covers the 78 buff-marked items in the existing
`docs/smart-consumables-catalogue.json`, plus Sage's Tea (79 items). This is
bounded support, not a claim to cover every Forever food. Only these IDs can
be added from inventory; unsupported foods never get guessed aura mappings.
Restoration's catalogue, settings, counts and ranking remain unchanged.

For each item below, the on-use ID was read from
`https://nether.wowhead.com/forever/tooltip/item/<itemID>`.
Each linked granted-aura page lists the stated use spells under **Triggered
By** and describes the actual lasting aura:

| Granted aura / source | Verified use spells |
| --- | --- |
| [1248406: Stamina](https://db.icy-veins.com/wow-forever/spells/1248406) | 1248377, 1248381, 1248386, 1248390, 1248394, 1248398 |
| [1248420: Agility](https://db.icy-veins.com/wow-forever/spells/1248420) | 1248378, 1248382, 1248387, 1248391, 1248395, 1248399 |
| [1248421: Intellect](https://db.icy-veins.com/wow-forever/spells/1248421) | 1248379, 1248383, 1248388, 1248392, 1248396, 1248400 |
| [1248422: Strength](https://db.icy-veins.com/wow-forever/spells/1248422) | 1248380, 1248384, 1248389, 1248393, 1248397, 1248401 |
| [1249519: Attack power](https://db.icy-veins.com/wow-forever/spells/1249519) | 1249500, 1249503, 1249506, 1249509, 1249512, 1249515 |
| [1249520: Spell damage](https://db.icy-veins.com/wow-forever/spells/1249520) | 1249501, 1249504, 1249507, 1249510, 1249513, 1249516 |
| [1249521: Fishing](https://db.icy-veins.com/wow-forever/spells/1249521) | 1249502, 1249505, 1249508, 1249511, 1249514, 1249517 |
| [1249523: Critical strike](https://db.icy-veins.com/wow-forever/spells/1249523) | [1249522](https://db.icy-veins.com/wow-forever/spells/1249522) |
| [1249927: Healing](https://db.icy-veins.com/wow-forever/spells/1249927) | [1249925](https://db.icy-veins.com/wow-forever/spells/1249925) |
| [1319310: Armor](https://db.icy-veins.com/wow-forever/spells/1319310) | [1319311](https://db.icy-veins.com/wow-forever/spells/1319311) |
| [25661: Increased Stamina](https://db.icy-veins.com/wow-forever/spells/25661) | [25660](https://db.icy-veins.com/wow-forever/spells/25660) |

The last row is the lasting well-fed effect described by Dirge's Kickin'
Chimaerok Chops, although its actual aura name is **Increased Stamina**, not
Well Fed. It is included by verified food grant, not by English aura name.

| Use spell | Item IDs |
| --- | --- |
| 1248377 | 5472, 5474, 6888 |
| 1248378 | 2680 |
| 1248379 | 2682, 5477, 12224, 250079 |
| 1248380 | 2681, 2888, 6890 |
| 1248381 | 3663, 5479, 12213, 250080 |
| 1248382 | 2684, 3662 |
| 1248383 | 1082, 2683, 250077 |
| 1248384 | 3220, 3726 |
| 1248386 | 3665, 3666, 3729, 12214 |
| 1248387 | 3664, 3727, 12209 |
| 1248388 | 12210 |
| 1248389 | 5480 |
| 1248390 | 12215, 250078 |
| 1248391 | 3728, 13851, 20074 |
| 1248392 | 4457, 12216, 250073 |
| 1248393 | 250074, 274976 |
| 1248394 | 12218, 17222 |
| 1248395 | 12212, 18045 |
| 1248396 | 18254, 250076 |
| 1248398 | 250068 |
| 1248399 | 250069, 250072 |
| 1248400 | 250067, 250075 |
| 1248401 | 20452, 250070, 250071 |
| 1249500 | 6290 |
| 1249501 | 5095 |
| 1249503 | 787 |
| 1249504 | 21072 |
| 1249505 | 5476 |
| 1249506 | 4592 |
| 1249507 | 21217 |
| 1249508 | 4593 |
| 1249509 | 8364 |
| 1249510 | 274971 |
| 1249511 | 4594 |
| 1249512 | 13927 |
| 1249513 | 13931 |
| 1249514 | 8957, 13930 |
| 1249515 | 13932, 13934 |
| 1249516 | 13933, 13935 |
| 1249522 | 13928, 13929 |
| 1249925 | 249870 |
| 1319311 | 286152 |
| 25660 | 21023 |

## Native API and secure-click contract

Reviewed native source remains
[`Gethe/wow-ui-source@d9c22e32cb240afb82bb2ecefbb78ef935333f59`](https://github.com/Gethe/wow-ui-source/tree/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns):

- [`Blizzard_APIDocumentationGenerated/UnitAuraDocumentation.lua`](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitAuraDocumentation.lua)
  defines `C_UnitAuras.GetPlayerAuraBySpellID(spellID) -> AuraData?`,
  including the nonsecret-aura precondition, and `UNIT_AURA(unitTarget,
  updateInfo)`. This feature queries only deduplicated selected grant IDs.
- [`Blizzard_FrameXMLUtil/AuraUtil.lua:40–54`](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_FrameXMLUtil/AuraUtil.lua#L40-L54)
  reads `AuraData.expirationTime` and `AuraData.spellId`.
- [`Blizzard_BuffFrame/BuffFrame.lua:552–555`](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_BuffFrame/BuffFrame.lua#L552-L555)
  computes remaining seconds as `expirationTime - GetTime()`.
- [`Blizzard_AuraContainer/Blizzard_AuraButton.lua:165–169`](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_AuraContainer/Blizzard_AuraButton.lua#L165-L169)
  recognizes missing/nonpositive expiration. This feature fails closed if a
  selected food aura lacks a readable finite positive expiration. It does not
  invent a timer.

Inventory/item-data/lifecycle bursts share one next-frame refresh and listener
notification. Item-data events for unsupported or unreadable IDs are ignored.
Bag and item-data changes refresh inventory without querying unchanged selected
auras. Lifecycle events also refresh selected aura status. Player `UNIT_AURA`
bursts query only selected aura IDs once per frame, not inventory or macros.
Combat retains dirty inventory until combat exit without polling; player aura
bursts still coalesce. Hardware clicks, menu opening and changed settings
resolve pending data synchronously rather than waiting for the queued batch.
No cast-event timer is used. Cached expirations drive the visible countdown
at the existing five-per-second cadence; those ticks query neither bags nor auras. Cached
countdown projection continues through combat while its native Food Buffs
entry exists, including normal expiry. Protected-target layout sync still
stops in combat. Combat-only visual tracking stops when that entry disappears.
Without matching native entries there is no periodic work. Lifecycle events
and one coalesced next-frame check discover late entries, not a repeating
discovery timer.

Immediately before native left-click dispatch, `PreClick` rechecks inventory,
selected aura IDs, expiration, policy and geometry, even if an event has not
arrived. A blocked button keeps its right-click configuration route and has
no left-click item attributes. Stale changes disarm before native dispatch;
the next settled tick rearms. Every pair of overlapping entry rectangles is
disarmed, including empty/blocked entries; unrelated targets stay independent.
The existing secure root, inherited layer and native `OnClick` remain intact.
Combat's state driver hides the targets. No protected frame/attribute changes
or inventory scans occur during combat; settings may change and apply on exit.

Missing/restricted/erroring aura APIs and malformed responses fail closed
with prevention enabled. The bar shows `[Unavailable]`; the tooltip/menu
explains the error. A recovered successful empty query restores `[No buff]`
and permits use. The display has no invented remaining time. Disabling
prevention explicitly permits use without aura
protection. Unsupported/failed inventory data never arms an item.

## Verification limits / native acceptance

Lua tests exercise selection, totals, priority, database reload, food-grant
identity, unrelated/expired/restricted auras, guard toggles, depletion, native
dispatch modeling, immediate stale clicks, all-target overlap, combat and
absent-entry timing, filtered event bursts, deferred combat inventory and
synchronous actions ahead of queued updates. They do **not** execute WoW's
secure engine.

Native-only proof remains **unverified**. No addon was installed and no actual
SavedVariables file was read or edited. In the client, verify:

1. Enable Food Buffs alone in Titan; select Tea then Salmon and reorder them.
2. Reload; check choices, order and prevention persist independently of Food/Water.
3. Consume; eating/drinking alone must say No buff, then show the actual
   granted Well Fed timer. Check both named foods and a nonselected food.
4. With prevention on, left-click must not consume; right-click must still
   configure. With prevention off, intentionally refresh. Verify no taint.
5. Deplete the last selected food while its buff remains; timer must persist.
6. Exercise combat, hidden/late entries and every pair/all-three overlaps.
   The cached countdown must continue and expire during combat without
   enabling consumption. Unavailable aura data must not display No buff.
