# Forever Macro Manager

A macro-editor companion for World of Warcraft: Forever.

Open Blizzard's standard macro editor (`/macro`). The companion has four tabs:

- **General:** native slash commands, conditions, targeting and modifiers.
- **Class Specific:** choose any of the nine classes; your character's class is
  selected initially. Browse **730 named, complete macros**, preserving every
  entry from [Classic WoW Forever](https://classicwowforever.com/macros/),
  including source entries that share the same body.
- **Professions:** complete samples grouped under all professions:
  Alchemy, Blacksmithing, Enchanting, Engineering, Herbalism, Leatherworking,
  Mining, Skinning, Tailoring, Cooking, First Aid and Fishing, plus Forever's
  Camping system. Fishing also includes Find Fish/Bait and Tackle; Skinning
  includes Tanning.
- **Custom:** announcement and Smart Consumables settings and addon-command help, then **162 original
  cards**: 14 general, 141 class-specific and seven profession/camping cards.
  The class selector is shared with Class Specific; only the chosen class's
  originals appear. General and profession groups remain available for every
  class. Warrior also has the curated **Eureka! + Heroic Strike** sample:
  start autoattack and attempt both spells, silencing spoken errors globally
  until one second after the last press, then enabling them—even if previously
  disabled. The sample has not been verified in gameplay.

All complete cards have **Add macro** for the complete body and **+**
beside each individual line. Select an existing macro, place its editor cursor
(or select text), then click either control. Whole bodies retain their internal
line breaks; neither control adds leading/trailing line breaks. **Add macro**
inserts into the current draft; it does not create a new macro.

The **162 original cards** independently cover every functional macro example
in the unlicensed Eightylol/Forever-Macros inventory, plus its camping guidance;
they are not an import of its macro text or descriptions. Each card explains
what it does, why to use it and material limitations. See the pinned
[per-example coverage and mechanics limits](docs/macros/original-recipes.md).
Replace item placeholders, localize names and check form indices before use.
Setup may require another press after the global cooldown. No original exceeds
255 UTF-8 bytes before edits; recheck after replacing names. No automation,
cooldown detection or live-client compatibility is promised.

Changing tab or class resets the sheet's scroll position. Closing and reopening
the editor retains the current view and scroll position. Rows are reused across
views rather than creating more controls on every switch.

Insertion changes only the current native draft. Blizzard's **Save** button saves
the draft, and its normal editor also saves when closing or switching macros/tabs.
Review your changes before those actions; insertion does not add a separate
save/confirmation step. The macro editor stays native. Announcement and Smart
Consumables preferences/ownership records are saved account-wide.

Insertion reports an error without changing the draft/cursor/selection if no
editable macro is selected, the name/icon picker is open, text composition is
active, combat prevents editing, or the whole example cannot fit. Native letter
and byte limits apply, including multibyte text. Because the client exposes no
selection-range getter, the space check conservatively requires room without
subtracting selected text: shorten a near-limit draft first, even if replacing
its selection would fit. Otherwise native selection replacement is preserved.

## Optional Titan Panel entries

With Titan Panel installed, **Forever Macro Manager (FMM)** provides seven
independent LibDataBroker entries:

- **FMM:** left-click to open Blizzard's macro window outside combat.
- **Recruitment:** left-click to attempt one random guild recruitment message
  to literal **channel 1**; right-click to edit the account-wide message pool.
  `/fmmrecruit` in a hardware-invoked macro shares its shuffle state.
  No timer, retry, named-channel search/fallback or delivery confirmation.
  See [configuration, restrictions and in-game acceptance](docs/recruitment.md).
- **FMM Food:** selected food icon and quantities (`x2 (20)`); left-click
  anywhere on this entry to consume that food outside combat.
- **FMM Water:** selected water icon and quantities (`x25 (40)`); left-click
  anywhere on this entry to consume that water outside combat.
- **FMM Best Bandage:** strongest supported usable carried bandage, native item
  tooltip and `xN (Y)` counts. Left-click uses it **outside combat only**.
  Right-click chooses **Always self** (default) or **Living friendly target,
  otherwise self**; native conditions choose the unit on the hardware click.
  Its enable switch is independent of Food / Water. Settings and Custom also
  offer a draggable Shared macro using `/fmm-best-bandage`.
  Counts exclude locked stacks, unsupported items and insufficient First Aid.
  Native cooldown, Recently Bandaged and range failures do not retry or select
  another patient. See [catalogue, security tradeoff and client checks](docs/bandages.md).
- **Food Buffs:** selected buff-food icon, quantities and matching Well Fed
  timer (`x5 (20) [14:59]` or `x5 (20) [No buff]`).
  Right-click to select multiple supported foods from bags, reorder their
  priority, remove choices or toggle **Prevent use while buffed** (default on).
  Left-click consumes the first available selected food outside combat.
  Selection/order/policy persist across reloads. Disable prevention to refresh
  intentionally; right-click configuration is available while buffed.
  `N` counts the chosen food; `Y` counts only selected-food bag units.
  Only Well Fed effects grantable by selected foods count, not unrelated buffs
  or eating/drinking. Matching timers remain visible after food depletes.
  Cached timers keep counting down in combat. Unreadable/failed aura data shows
  `[Unavailable]`, not `[No buff]`; prevention stays fail-closed until recovery
  unless explicitly disabled.
  See [supported foods, grant evidence and client checks](docs/food-buffs.md).
- **Spec / Gear:** current native **Primary / Secondary** talent group and
  actually equipped equipment-set name(s), or **Mixed / no set**.
  Left-click toggles groups; right-click maps an existing native equipment set
  to each group for this character. Both default to **Spec only**.
  The same mappings are in `/fmm` settings and the **Custom** tab.
  `/fmm-spec-swap` performs the same one-shot toggle without Titan.
  Gear is requested only after this toggle's group activation is confirmed and
  casting has ended. Manual talent changes never trigger addon gear changes.
  Combat, interruptions, missing/locked sets and timeouts skip gear without
  retries. Repeated presses while pending do not queue another switch.
  See [native contracts, safety limits and client checks](docs/spec-gear.md).

Show, hide and position **each entry independently** in Titan's plugin/bar
configuration. Each consumable works even if FMM or the other consumable entries are
hidden or absent. Their full-entry secure targets reserve mouse input: use
Titan's configuration (bar selection and shift left/right), not drag gestures,
to move them. Titan also controls labels, icons and text visibility.

- **Hover Food / Water:** see that selected item's native tooltip.
- **Right-click FMM / Food / Water:** open the macro window or all addon settings; toggle Smart
  Consumables, Best Food/Water, buff-food inclusion, cast announcements and SAY
  fallback; select existing announcement output; preview the template locally.
  Preview never sends chat, regardless of output or SAY fallback.
- **/fmm** settings and the macro window's **Custom** tab retain all Smart
  Consumables and announcement controls. Announcement status is not shown on
  the bar; the launcher does not duplicate Food/Water status.

Food and Water show **`xN (Y)`**: **N** is the selected item's quantity across
bag stacks; **Y** is the total usable quantity of that kind in bags, including
the selected item. These are individual items, not stack counts. Totals exclude
banks, unusable/above-level items and unsupported items, and respect the existing
buff-food/combined-item settings. A combined item contributes to each kind it
is eligible for. Hover explains the selected and total quantities.

Food/Water counts and item actions use the existing manager's supported-item scan and
selection, not a second selection policy. Totals update with inventory,
settings and item-data events, not per-frame bag scans. Unloaded metadata
contributes after it becomes available. No macro slots or helper macros are
needed.
Disabled (`off`), empty or hidden entries have no consume action.
Empty Best Food, Water and Bandage show **`x0`** with their last actually selected
item's icon, remembered account-wide across reloads. Food Buffs retains its last
selected identity still in the configured list, or the first configured choice
if no valid memory exists, with zero available quantity and matching-buff status.
Removing a Food Buffs choice removes its display memory too.
Real icons are cached only for their matching item, so missing or unreadable
artwork after reload does not replace a known icon. Before any selection, Food
uses Tough Jerky's icon (reviewed food artwork if unavailable); Water and Bandage
use a question mark until a real selection is known.
Display memory never supplies stock or a consume action. Restocking resumes
normal best-available selection and configured priority, not the remembered item.
Disabled/combat/inventory-query failures remain `off`/pending/`unavailable`,
not ordinary stockouts. Food Buffs keeps its cached countdown during combat;
inventory-query failures show `unavailable` plus buff status. Right-click never
consumes.

Targets follow each matching native Titan frame's full bounds, visibility,
scale and position outside combat. Custom labels, colors, fonts and hidden text
need no text parsing or measurement. Periodic layout tracking runs at most five
times per second, only while matching Titan entry frames exist. Lifecycle and
selection changes refresh immediately; every click rechecks the actual target
without waiting for a tracking tick. Missing Titan entries have no idle tracking
loop. Secure buttons inherit an independent
`FULLSCREEN_DIALOG` layer, rather than Titan's layer; their small root does not
capture mouse input. Only the exact consumable rectangles reserve input. This
puts those rectangles above lower-layer windows too: close an overlapping
window or hide the entry in Titan when its controls need that space.
Missing/invalid entry geometry or overlapping consumable entries disable the
affected consume targets; tooltips explain unavailability. An unavailable
consume click shows a local error, not an insecure fallback. A click during a
layout/selection transition can be rejected; click again once the entry has
settled. Successful secure clicks do not add status messages.

Combat hides secure targets. Food/Water show pending status instead of stale
inventory; their updates resume after combat. Food Buffs retains cached
quantities and advances its cached countdown without querying bags or auras.
No libraries are bundled or required. Without
Titan, the addon works normally; other LibDataBroker displays provide these
entries' status/settings but not secure consumption. Existing action-bar helpers
remain independent. Live secure-engine/taint and layout behavior still require
installed-client verification after an addon update.

## Copy or move a character macro to Shared

Select a macro in Blizzard's character-specific tab. Two buttons appear below
its text area; the editor has one extra row to keep native controls clear:

- **Copy to Shared** creates an account-wide macro with the same name, chosen
  icon (including the automatic question mark) and saved text. The original,
  its action-bar placements and bindings stay unchanged.
- **Move to Shared** creates and verifies that copy first, redirects the
  original's action-bar placements (including inactive stance/gamepad bars) and
  native click bindings, then deletes the character original. Action-bar key
  bindings and unrelated actions are unchanged.

Save or cancel pending text edits first, close the name/icon picker and finish
click-binding mode. Transfers require an empty cursor, a free shared slot and
being out of combat. Errors appear on screen; existing shared macros are never
overwritten. Duplicate names are allowed by the client, but name-based macro
lookups can be ambiguous: rename either macro with the native name/icon picker
if needed.

If creation, placement or binding updates fail, the original is not deleted.
Any created shared copy is retained; already-updated placements may reference
that identical copy. Check both lists before retrying to avoid extra copies.
Legacy action entries that report a resolved spell/item ID are briefly picked
up and restored to identify their macro. If native restoration fails, keep the
held macro and put it back in its action slot before retrying; the source is
not deleted.
The addon uses native macro APIs, not saved-variable files, and never executes
transferred macro text.

## Native icon picker

Use Blizzard's **New** or **Change Name/Icon** popup. Search and sorting live
inside that popup; the macro name, selected icon, drag/drop, **Okay**, and
**Cancel** remain native. Searching or filtering never changes the selected
texture, even when it disappears from the grid. Clicking a result selects its
actual texture; only the normal native confirmation performs the name/icon save.

- Search is case-insensitive, literal partial matching against icon IDs,
  associated names, and available English visual keywords. Whitespace separates
  terms; **all terms** must match the same icon, possibly across different
  names/tags. Try `green shield`, `drink`, or `blue sword`. Punctuation is
  literal, not a regular expression. IDs are **texture file IDs**, not spell or
  item IDs.
- **Visual keywords cover the exported native build 71037 catalogue:** all
  27,715 unique texture IDs, from 27,765 provider rows with 50 duplicates.
  Original reviews cover 27,225 extracted visuals (27,711 IDs, including 486
  exact-pixel aliases) and four separately captured native-interface visuals.
  The index also preserves 160 non-native original sample records: 27,875 IDs
  total, not extra picker rows. Colors, objects and visible effects describe
  appearance, not spell/item identities or mechanics; uncertain interpretations
  are not searchable. Coverage is specific to this export, not future builds or
  every character's additional learned icons. Other textures retain normal
  ID/name/path search. See [source limits](docs/sources.md#offline-visual-keyword-corpus).
- **Names are partial:** only learned player spells and currently equipped/bag
  items supply names. All available names sharing a texture can match it.
  This is not whole-game spell/item name search.
- Paths resolve to numeric IDs when the client supports resolution. Unresolved
  paths have no claimed numeric ID/name; search their path text instead. The
  status reports unresolved paths in the current category (even when search
  hides them), plus unavailable item/spell names.
- Filters: **All Icons**, **Spell Icons**, **Item Icons**, and
  **My Character's Spells**. The first three keep Blizzard's own source
  sequences, including duplicates. My Spells includes learned player spells,
  passives, low ranks, and known flyout members/overrides, not pet or future
  spells. It ignores spellbook display settings. It retains native matches in
  native order and appends any missing learned textures in spellbook order.
- **Blizzard Order** is the default. **Name A-Z** uses the first known name in
  case-insensitive alphabetical order, with unnamed icons last. Visual keywords
  never act as names or change that sort order. **Icon ID**
  sorts numerically, unresolved paths last. Ties retain their source order.

Dynamic names are session-only; visual keywords ship as offline text.
Opening the popup indexes bounded player spellbook,
equipment, and carried bag slots; relevant events refresh that metadata while
open. Missing item/spell data loads asynchronously without blocking or retry loops.
Typing searches the existing index, not item/spell ID spaces. Closing and
reopening resets search, filter and sort. The picker saves no settings or metadata
and downloads no external catalogue; the client owns its normal data cache.

## Smart Consumables

Open **Custom → Smart Consumables** in `/macro`, or `/fmm settings`.
Click or drag **Best Food** and **Best Water** onto Blizzard action-bar slots.
Each entry creates or reuses its **Shared/account-wide native macro**; it never
uses character-specific slots. Repeated drags reuse the same embedded identity,
even after a rename or macro-index shift. The initial names are unique across
both native scopes. Action-bar placement remains character-specific.

Alternatively, save either of these in a **Shared** macro:

```text
/fmm-smart-tooltip
/fmm-best-food
```

```text
/fmm-smart-tooltip
/fmm-best-water
```

Use one helper per macro. The addon inserts a numeric ordinary action such as
`/use [nocombat] item:8079` immediately after the helper, inside a
`#fmm-sc:<identity>` / `#fmm-end:<identity>` ownership block. Do not edit that
block. Unrelated text/actions, blank lines, line endings and custom native icon
choices are preserved. Macro names are not ownership keys. Multiple manually
opted-in Shared macros can be maintained; if the draggable entry cannot identify
one unambiguously, drag the intended macro from the native editor instead.
Character-scope helper text is not maintained.

The options include:

- Master and independent food/water enable controls.
- Independent **conjured first** or **highest total restoration first** ranking.
  Within the selected policy, compare total health for food and total mana for
  water, not restoration per second. Ties prefer conjured items, then lower ID.
- Buff foods excluded by default; opt in to spend them for restoration.
- **Best Food — choose additional foods**, available in settings, the main
  right-click menu and directly on the Food entry's right-click, adds multiple
  supported restorative foods from bags. Individually chosen buff foods bypass
  global buff exclusion for Best Food only. Other automatic foods still compete
  under the same ranking, level/usability/data and combined-item gates. Counts
  never double-count a food already eligible automatically. Choices persist
  across reloads; uncheck a saved choice to remove it even when absent from bags.
  Removing a choice does not exclude it from the normal automatic pool.
  Water, Food Buffs priority/protection and bandages are unchanged.
- Combined health/mana items eligible for both helpers by default, or food only,
  water only, or neither. Exclusions apply before ranking.
- Automatic selected-item icons, or the macro's native picker choice. For a
  custom icon, select the Shared macro in `/macro`, choose **Edit**, then pick
  an icon. Switch that helper's icon option to **Custom**. Counts and hover
  tooltips still describe the selected item, not the chosen artwork.

Selection scans **current carried bags**, native usability and required level.
It refreshes on login/world entry, bag/item-data/level changes, settings edits,
macro saves and each helper press. Unavailable metadata loads asynchronously.
Empty bags or no eligible supported item remove the owned action, leaving the
helper/identity ready for later inventory. With automatic icons, the options
entry shows count **0** and the remembered matching item icon when no usable
selection remains. **Custom** icon mode keeps the native picker choice.
A native macro without a generated action retains its native empty display.
The `/fmm-smart-tooltip` option below
supplies matching native action-bar item counts/tooltips when an action exists.
Its existing **unique-name requirement for legacy resolved actions** still
applies; Smart Consumables ownership itself does not depend on names.

**No custom slash handler consumes an item.** The helper only edits the saved
macro outside combat. Native `/use` executes on the user's hardware-triggered
macro press. The prefix through the helper is not moved when refreshing.
Whether Forever reads the rewritten later line on that same press is
**unverified**: a client that snapshots the body will use the previously selected
line and need another press after a change. Tests cover both read-timing models,
not the native engine. Login/bag refresh keeps the idle selection current.

**Disable cleanup is deferred in combat or while a native draft/picker is open.**
The options show the reason. Generated actions include `[nocombat]`, so stale
generated lines cannot execute in combat. After combat, saving/cancelling the
draft or closing the picker allows cleanup. Removing the helper also removes
its unchanged owned block. A modified block, copied identity or unrecognized
ownership record is preserved with a visible warning instead of risking user
text/actions; remove that block and its action manually to resume management.
Malformed or orphan ownership comments also block regeneration, even after
reload or disable. Their observed identities remain reserved so newly managed
macros cannot reuse them.
If local ownership data is lost (for example, on another PC), an exact generated
block directly after a single helper can rebuild its record when its identity
is unique. Existing local records still protect edited blocks; recovery never
replaces a present record or adopts a malformed, moved or ambiguous block.
Disable does not remove unrelated or user-edited `/use` lines. If a generated
block cannot fit the **255-byte** native limit, the entire saved macro remains
unchanged and settings report the problem; nothing is truncated.

### Supported catalogue, not every food

Catalogue **revision 1**, reviewed **2026-12-02**, contains **136** fixed-restoration
items from primary [Forever item tooltips](https://nether.wowhead.com/forever/tooltip/item/8079).
The [complete ID/name/effect list and response hashes](docs/smart-consumables-catalogue.json)
pin this revision; this is not a claimed client-build identifier.

Coverage includes all six standard meat/bread/cheese/fruit/mushroom tiers, all
seven conjured food and water tiers, all seven standard water tiers, common
cooked fish/meat buffs, 17 Forever-specific cooking additions, and **Enriched
Manna Biscuit (13724)**, **Alterac Manna Biscuit (19301)** and **Essence Mango
(20031)** as combined items. Forever's cooked-fish effects differ from older
Classic databases; this catalogue uses the Forever tooltips, not assumptions
from those databases.

This is **not an exhaustive holiday, quest, percentage-based, special-effect or
future-item catalogue**. For example, Scorpid Surprise, Dragonbreath Chili and
Graccu's fruitcake are not supported. No English tooltip parsing runs in game.
Every carried item that native metadata identifies as Food/Drink but is absent
from the catalogue appears by localized name and ID under **Skipped unknown
carried food/drink** in both settings views. Such items are never guessed or
automatically consumed. If native classification metadata itself is unavailable,
the addon cannot identify an unknown as food/drink until that data arrives.
Report missing IDs for a reviewed catalogue update.

## Inventory-aware macro tooltips

Add `/fmm-smart-tooltip` on its own line to opt a macro into inventory-aware
**native action-bar** icons, hover tooltips and counts. It works with the macro
editor closed. For example, this 246-byte drink macro lists conjured waters
first, highest to lowest, then other drinks:

```text
/fmm-smart-tooltip
/use item:8079
/use item:8078
/use item:8077
/use item:3772
/use item:2136
/use item:2288
/use item:5350
/use item:19301
/use item:13724
/use item:18300
/use item:8766
/use item:1645
/use item:1708
/use item:1205
/use item:1179
```

The display reads `/use` and `/cast` lines in **source order**. The first carried
item wins; bank items do not count. If no item is carried, the first applicable
item remains visible with **0**. Counts include **1**, and native overflow
notation (`*`) replaces counts over the button's display limit. Item names
must be localized; bare item IDs and `item:ID` work too. `/use 13` and `/use 14`
refer to equipped trinkets, as in native macros.

Native conditions choose **one branch per line**, before inventory fall-through
continues to later lines. For example:

```text
/fmm-smart-tooltip
/use [nomod] item:8079
/use [nomod] item:1179
/cast [mod:shift,form:3] !Prowl; [mod:shift,noform:3] Cat Form
```

Spells use their resolved icon, tooltip and native reagent/charge display
instead of an item count. A spell is eligible without an inventory check and
stops the display search at its place in the source; it need not be usable,
off cooldown, or learned. `/cast` accepts localized spell names or spell IDs;
`/use` also recognizes resolved spell names and `spell:ID`. Form indices are
character-specific. The native parser handles conditions, targets, OR groups
and semicolons; the addon never treats an inactive branch as an available item.
Only `/use` and `/cast` are inspected, not sequences, random commands, `/click`
or Lua. The marker takes no arguments.

**Display only:** the marker does nothing when executed. It does not choose
which item your macro actually uses, reorder `/use` or `/cast`, change macro
text, save icons, or alter bindings. Native execution rules still apply. Macros
without the marker, including their selected custom icons, remain native.
Remove the marker and save to restore native action-bar display.

Bags, item/spell data, macro edits, modifiers and forms refresh the display,
including in combat. Uncached data uses a question mark until the client loads
it, without retry loops. If the client restricts a value, native display is
retained rather than querying protected actions or guessing.

**Native identity limit:** some macro actions expose a resolved spell/item ID
instead of a macro index. Those actions are matched by their **unique macro
name**. Duplicate names cannot be distinguished safely through the reviewed
read-only APIs; their display stays native. Give such macros distinct names
using the native editor. Direct macro-index actions are not affected by this
limit. Third-party action-bar replacements are not claimed supported.
Source-contract tests pass; live-client appearance, combat taint and gameplay
still require human verification.

## Success-only cast announcements

Put `/fmmannounce <spell>` immediately before `/cast` in a macro:

```text
#showtooltip Innervate
/fmmannounce Innervate
/cast [@mouseover,help,nodead][help,nodead][@player] Innervate
```

Use your client's localized spell name (names match learned ranks), or a spell
ID for an exact rank. This is generic, not an Innervate-only feature. The addon
does not cast, pick a target, or alter the macro. Native `/announce` is untouched.
The announcement uses the actual recipient reported by the player's
`UNIT_SPELLCAST_SENT`, **not** whichever unit is selected when the cast finishes.
It sends only after `UNIT_SPELLCAST_SUCCEEDED` matches that cast's GUID and spell
ID. It works with the macro editor closed.

Use **Custom** in the companion, **Esc → Options → AddOns → Forever Macro
Manager**, or `/fmm settings`. Both settings surfaces share the same controls,
validation and account-wide preferences; changes stay synchronized.
Leaving Custom or closing the editor also saves a valid template.

- **Enable cast announcements:** on by default; only macros with `/fmmannounce`
  arm an announcement. Turning it off cancels any pending announcement.
- **Output:** **Auto** chooses raid, otherwise party; solo is silent.
  **Raid only** never sends party chat. **Party only** never sends raid chat
  (including a raid subgroup). **Local preview** writes only to your chat frame,
  even with SAY fallback enabled.
- **Message template:** editable, account-wide, with `{spell}` and `{target}`.
  Default: `{spell} on {target}!`. Press Enter or leave the field to save.
  The local preview button uses sample values; preview output mode uses actual
  successful casts. Other text is literal. Templates must contain 1–200 bytes,
  no control characters or `|` markup. Rendered messages over 255 bytes are
  skipped, not truncated or split.
- **Best-effort SAY fallback:** **off by default**. When enabled, SAY is attempted
  if there is no group eligible for the selected output, including a party in
  Raid-only mode or a raid in Party-only mode. **Event-driven SAY can fail
  outdoors because Blizzard requires a hardware action.** Enabling this does
  not bypass that restriction or guarantee delivery. Group chat is also subject
  to Blizzard's restrictions. Failed sends are never retried or queued.

An arm lasts **2 seconds** waiting for the next matching player SENT event; that
cast then has at most **15 seconds** to succeed. A new arm replaces the old one,
except repeated presses for the same in-flight spell do not reset its timer.
Failures, interruptions, cooldown attempts, duplicate events, other units and
unrelated spells do not announce. A matching success without SENT cannot supply
a target. Empty, missing or secret targets/identities/metadata are skipped;
there is no target/focus/mouseover guessing or secret-value workaround.
Targetless spells therefore cannot produce an announcement. No automatic chat
runs later from a timer: output is attempted only inside the matching success
event. Group-roster changes, leaving/entering the world, settings edits and expiration
discard pending work rather than carrying it into another context.

Only preferences persist in `ForeverMacroManagerDB`, shared by characters on the
account. Arms, GUIDs and captured targets are session-only. This is best-effort
notification of cast success, not proof of an aura landing or a heal's effect.

## Compatibility and placement

### Optional Forever Themes

With **Forever Themes 1.3.2 / LibForeverThemes minor 13 or newer** installed,
the native macro window, icon popup, companion and its settings controls follow
the hub's theme and colour. Change them or disable following in Forever Themes;
there is no separate theme preference here. An unfollowed addon keeps its current
appearance for the session and starts Classic on reload.
Classic restores the original visuals; without the hub nothing is restyled.
Assets and theme definitions are requested at runtime, never bundled.

The adapter changes decoration only. Native text fonts remain the hub's
Blizzard-text option's responsibility; macro code keeps its readable font and
cyan library styling. Companion headings use the theme font where available,
with wrapping recalculated on live changes. Gameplay appearance remains unverified.

### Client and flyout

Targets World of Warcraft: Forever, Interface **16001**; API source reviewed at
client build **1.60.1.70959**. English examples require localized spell names and
appropriate learned ranks. Form numbers are character-specific, not universal.
Examples are source-reviewed, not claimed to be tested in game.

The Druid **Dismount, Cat Form and Prowl** sample enters Cat Form on the first
press and uses Prowl on the next press after the global cooldown. Its
`[noform:3]` guard prevents casting Cat Form again while already in form 3;
`[form:3,nostealth,nocombat]` restricts Prowl to that form, out of combat and not
already stealthed. Repeated presses while stealthed do not toggle either off.
This source sample assumes **Cat Form is index 3**. Check your character's
form ordering and replace both indices if different. This is source semantics,
not an in-game test or a way around cooldowns, combat or spell requirements.

Source samples retain editable equipment-name placeholders. Three Rogue
poison/stone samples also retain `/click StaticPopup1Button1`; that popup-click
behavior is **unverified** on the target client. No entry was silently dropped
or advertised as verified gameplay. See [catalog compatibility notes](docs/macros/README.md).

The companion prefers **480×560** screen units, shrinking to available space
without resizing the native windows. Narrow flyouts put tabs in two rows.
It prefers the editor's right side, moves past its icon popup when
space permits, then tries the left, below, or above. It stays screen-clamped.
Extremely small viewports may not fit both windows without overlap; move the
editor or increase available screen space. No Blizzard handlers are replaced.
Actual in-game readability, UI scaling, popup interaction, and other-addon
compatibility still need manual verification. Nothing here installs into a client.

## Development

Node 22 or newer and npm are required for release tooling. Lua 5.1/LuaJIT,
LuaRocks, luacheck, and busted are required for Lua validation.

```text
npm ci
npm run test:scripts
npm run changelog:check
node scripts/build-icon-keywords.mjs --check --require-native
npm run library:check
npm run recipes:check
node scripts/build-consumables.mjs --check
node scripts/build-bandages.mjs --check
luacheck .
busted
```

For stacked-branch validation, set `FMM_CHANGESET_BASE` to the actual lower-layer
commit before `npm run test:scripts`; the release-ref test uses that base rather
than `origin/main`. Use the same commit with `changeset status --since=<commit>`.

CI runs the Lua checks and Node/release-tooling checks as separate jobs.
Mocked lifecycle tests load files in TOC order, test delayed and existing editor
loads, inherited visibility, preserved native scripts, single attachment,
popup placement, scroll bounds, and screen/scale changes.
They also cover per-line controls, plain insert-at-cursor payloads, native
selection replacement, dynamic macro selection, limit failures, multibyte
drafts, unavailable/combat targets, and wrapped examples' button gutter.
Library tests cover tab visibility, player-class defaults/all-class filtering,
all profession groups, exact whole-body and individual-line insertion, whole-body
selection/limit refusals, scroll reset/clamping, native scroll handlers, escaped
display markup and bounded row reuse across repeated class/tab switches.
Custom settings tests cover bidirectional synchronization, validation, closure
saves and local-only previews. Theme tests cover optional/late loading, registry
theme/colour changes, unfollowing, Classic restoration, later pooled rows and
font reflow without changing native macro interaction.
`docs/macros/catalog.json` is the complete offline class-source snapshot.
After an intentional corpus update, run `npm run library:build` to regenerate
`MacroLibrary.lua`, the per-entry coverage ledger and packaged credits.
Generation validates all nine class counts and source identities without
executing any macro text. Node tests reject missing/duplicate identities,
lost attribution, changed bodies during generation and stale generated files.
Original cards have a separate editable source, `scripts/original-recipes.mjs`;
`npm run recipes:build` regenerates `OriginalRecipes.lua` and its behavior-only
coverage document. Offline tests check every inventoried example and tab mapping,
body preservation, byte limits and unsupported commands. The native insertion
tests exercise full/line controls and all editor guards in every original group.
Picker tests exercise native lifecycle/provider lookup, duplicate order,
associated names/IDs/paths, all filters, stable sorting, missing/asynchronous
metadata, hidden selections, native confirmation/Cancel, and fixed popup bounds.
Keyword tests cover color/object and multiword literal search, uncertainty
exclusion, unchanged provider membership, live names and name-sort separation.
Announcement tests cover GUID/target correlation, failure and timeout handling,
duplicate suppression, secret-value rejection, routing, restricted sends, and
account-wide Settings persistence without loading the editor.
`docs/icon-keywords.json` preserves the original annotations, image hashes,
mapping/review provenance, confidence and uncertainty. To revise the original
text data, edit that file, run `node scripts/build-icon-keywords.mjs`, then run
the checks above. Node tests reject stale generated data. Do not add artwork.
These are source-contract simulations, **not in-game proof**.

`docs/native-icons-71037.json` pins every target ID and the source-export hash,
separately from the annotations. Ordinary `npm run test:scripts` requires that
entire target set, valid extracted/screenshot review proof, all 572 accepted
native-sheet hashes, and the 160 unchanged non-native originals. Lua tests load
the full generated lookup and exercise corrected fish/shield/sword queries,
false-positive exclusions, native interactions and existing name/ID behavior.
Membership alone does not establish semantic accuracy; original image review
and source identity remain part of data acceptance. Artwork is never bundled.

### In-game acceptance still required

On the supported client, with no account macro-file edits:

1. Open New and Change Name/Icon; check name focus, grid scrolling and every
   filter/sort. Check layout on the current screen and at different UI scales.
   The native name, selected icon, Okay/Cancel and companion must remain usable.
2. Find an icon by a learned spell/passive/rank/flyout name, an equipped/bag
   item's name and a known texture ID. Try mixed case and literal `%`/`[`.
   Check partial-name and empty-result guidance. Try `green shield`, `drink`,
   `blue sword`, and `fish`; a missing
   keyword result does not mean the native picker lacks that kind of icon.
3. Check My Spells with passives/low ranks hidden in the spellbook, and with a
   pet present. Learned player icons should remain; unlearned/pet-only icons
   should not enter that filter.
4. Select an icon, filter it out, and confirm: its texture/name must survive.
   Choose a sorted result and confirm its actual texture saves. Cancel another
   change and verify nothing was saved.
5. Drag a native supported spell/item onto the popup during a filtered search;
   verify its selected texture survives filtering and saves normally.
6. Equip/remove or acquire an item; learn/change a spell while open. Verify
   names refresh, including delayed item metadata, without typing stalls.
7. Reopen the popup, verify default order/reset, then recheck cyan **+**
   insertion with the picker closed and its non-destructive refusal while open.
8. When safe to test, open `/fmm settings`, select Local preview, and use an
   announcement macro with mouseover, selected-target and self-cast fallbacks.
   Confirm only actual successful casts print, using their actual recipients;
   failed/cooldown/interrupted attempts and repeated presses do not spam.
   Verify each output and account-wide persistence after a later manual reload.
   Test group chat only with consent; SAY remains best-effort, especially outdoors.
   The operator confirmed the custom Innervate macro works in game. Settings,
   account-wide persistence and other routing scenarios still need manual verification.

## Releases

The first intended actual release is **0.1.0**. `package.json`'s **0.0.0** is only
a tooling seed: its pending minor changeset produces 0.1.0. Do not pre-bump it.

Versioning uses Changesets: features increment minor, fixes increment revision
(`patch`), and major increments require Dylan's explicit direction.

Changesets is the release-note source; see [.changeset/README.md](.changeset/README.md).
Do not run `npm run version` while preparing the initial feature: it consumes the
pending changeset. Version Packages uses that command to update `CHANGELOG.md`
and generate `Changelog.lua`. The Lua file is packaged data, not another feature.

Release automation follows Forever Radial Bars' new PR #1 setup, not its old
tag-only main: CI -> Version Packages pull request -> human merge -> annotated
version tag -> BigWigs packager -> GitHub release and CurseForge upload.
Tag pushes and manual workflow dispatch can also package. Existing GitHub releases
are skipped; a tagged version without a release can be retried. The 0.0.0 seed is
never released.

The port corrects the source workflow's obsolete Changesets inputs for
`changesets/action@v2`: `version-script`, `commit-message`, `pr-title`,
`github-token`, and `has-changesets` output. The custom version script must run
the changelog generator. Repository Actions settings must allow GitHub Actions
to create pull requests (the setting is named “Allow GitHub Actions to create
and approve pull requests”). No workflow approves or merges them.

**CurseForge upload wiring targets project `1819592`.** The TOC identifies this
Forever Macro Manager project, separate from Forever Radial Bars. The packager
step receives the repository's `CF_API_TOKEN` secret alongside its GitHub token.

Before authorizing a release, generate a CurseForge API token at
<https://authors.curseforge.com/#/settings/api-tokens> and add it as the repository
Actions secret `CF_API_TOKEN`. Never copy Radial Bars' credentials or store token
values in source. Wiring alone does not verify authentication or upload success;
the secret must be configured before publishing. A packaging preflight fails
before the workflow creates a tag or GitHub release if the token is missing;
pending Version Packages pull requests are unaffected. Development performs no
upload.

## Source notes

See [docs/sources.md](docs/sources.md) for pinned API evidence, macro references,
and inherited MIT release tooling.

## License

Addon code, General reference and profession samples: MIT; see [LICENSE](LICENSE).
Imported class macro catalog: CC BY 4.0, credited to Classic WoW Forever;
see [packaged credits](MACRO-LIBRARY-CREDITS.md). No artwork is included.
