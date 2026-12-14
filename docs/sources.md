# Source notes

Consumable and spec features described below are **historical port
provenance**, not current Macro Manager ownership. Best Food, Best Water, Best
Bandage, Food Buffs and Spec Swapping now live in
[Doctor's Titan Extensions](https://github.com/jdylanmc/forever-titan-extensions).
Their catalogues and generators run there. Macro Manager retains the launcher,
recruitment, announcements, editor/library and generic smart-tooltip provider.
See [migration](titan-migration.md); bandage-specific source hashes and native
contracts moved to Doctor's `docs/bandages.md` and `docs/bandages-catalogue.json`.

## Food Buffs

[Food Buffs evidence](food-buffs.md) records the verified item/use/granted-aura
chains (including Sage's Tea and Poached Sunscale Salmon), supported catalogue,
pinned player-aura API/time semantics, separate selection/count/persistence
contract, immediate secure-click guard and native acceptance limits.
The new `ForeverMacroManagerFoodBuffs` entry shares the existing secure-target
adapter; overlap checks now cover every pair among all three consumables.
Its bag/aura events are independent of restoration's settings and macro
maintenance. The Food/Water description below remains specific to restoration.

## Optional Titan Panel / LibDataBroker entries

The installed Titan Panel 9.3.7 bridge was inspected on 2026-12-03:
`Titan/TitanLDB.lua` documents and implements LibDataBroker 1.1 `data source`
objects, creation/attribute-change callbacks, click forwarding and
`OnTooltipShow`. `TitanUI/Tools.lua:297–325` demonstrates those public broker
callbacks and a native context menu. These files are reference-only; no Titan
implementation, libraries or artwork were copied or bundled.

`Broker.lua` retains the stable `ForeverMacroManager` launcher identity.
`TitanConsumables.lua` registers separate `ForeverMacroManagerFood` and
`ForeverMacroManagerWater` data sources. Each uses the optional shared library
and has a distinct nonempty label; Titan 9.3.7 captures this as its menu caption.
Registration retries on addon/login/world events if the library is unavailable,
without polling for libraries. `TitanLDB.lua:706–746` creates existing broker
frames in its login handler and then subscribes to new data objects. One
coalesced `C_Timer.After(0)` check after a load/login/world event covers handler
ordering when Titan creates frames after our handler. This check never reschedules
itself. Existing lifecycle events and snapshot notifications can discover later
entries; there is no permanent absent-entry discovery timer.
Titan owns each entry's independent visibility,
placement and label/icon/text preferences. No obsolete combined-entry settings
are read or migrated. Food/Water read the manager's authoritative snapshot and
notifications. Announcement controls share existing validated settings and the
pending-cast clearing path; the launcher has no consumable or cast-status text.

The native macro-window launcher was verified in
`Gethe/wow-ui-source@d9c22e32cb240afb82bb2ecefbb78ef935333f59`,
`Interface/AddOns/Blizzard_MacroUI/Blizzard_MacroUI_Bootstrap.lua:3–10`:
`ShowMacroFrame()` loads the native addon then shows its editor. The broker
blocks this launcher in combat. Other callbacks only open settings, change
preferences through existing maintenance rules or call the local preview.
Those insecure callbacks never execute a macro, item or spell; native secure
Food/Water targets are described below. Combat status is explicitly pending;
the broker does not bypass the manager's deferred inventory/maintenance rules.
Local tests model optional-library lifecycle, settings/menu synchronization and
combat boundaries; actual Titan rendering, placement, reload and taint behavior
still need installed-client verification.

Each consumable's independent `UIParent`-owned secure button covers its complete
native Titan entry. `TitanLDB.lua:563–575` creates the named native frame and
attaches `.ldb_obj`; the adapter requires exact object identity, visibility,
finite positive bounds and effective scales. Only converted numeric bounds
cross into secure frames; Titan is never their parent or anchor. The independent
secure root has its own `UIParent` anchor, 1x1 bounds, mouse input disabled and
`FULLSCREEN_DIALOG` strata. Buttons inherit that stratum and default child
levels instead of copying Titan's. Only each exact entry rectangle accepts
mouse input.
This layer also puts those rectangles above lower-layer modal UI; overlapping
windows must be closed or the entry hidden when that UI needs the space.
Source-layer changes still invalidate the pre-click snapshot.
Food/Water overlap disarms ambiguous targets; hiding either restores the other.
There is no main-entry visibility requirement or text/font/span measurement.

`TitanConfig.lua:737–789` exposes plugin shift-left/right and bar selection, so
entries remain independently positionable without forwarding Titan's drag
handlers through protected buttons. Their complete bounds reserve mouse input.
`Titan.lua:1611–1640` implements bar hiding by moving it off screen; out-of-combat
geometry following also follows this movement. Titan source is unchanged.

Each data source supplies the selected numeric item-file-ID icon and compact
`xN (Y)` quantities. `N` is the selected item's carried quantity; `Y` sums
eligible usable units of that kind, including the selected item. The existing
`SmartConsumables.lua` bag scan deduplicates item IDs and uses
`C_Item.GetItemCount(id, false, false, false, false)` for each carried candidate,
not slot/stack counts, bank contents or use charges. Totals accumulate inside
the same eligibility branch before the unchanged ranking comparison. Existing
level/usability, supported-catalogue, buff-food and combined-item rules apply.
Combined items contribute independently to each eligible kind.

The authoritative `SmartConsumableSnapshot` carries cached `totalCount` beside
the selected `count`; existing listeners publish both after maintenance.
Inventory/settings/item-data refreshes replace both, scan failures clear both,
and pending combat snapshots retain the cache without displaying actionable
counts in Titan. Late item metadata contributes on the existing data events.
Titan only projects these snapshots; geometry polling does not scan inventory.
Native item tooltips explain selected versus total quantities independently by
entry, including through the public `OnTooltipShow` callback when secure targets
are unavailable.
Disabled/empty selections do not arm an action; other LibDataBroker displays
receive status/settings, never insecure item execution.

Native `SecureTemplates.xml:4–9` in the same pinned UI-source snapshot supplies
the secure `OnClick` handler. It is preserved; a hook handles right-click menus.
`type1 = "item"`, `item1 = "item:<ID>"`, release-click registration and explicit
`useOnKeyDown = false` use native hardware-click item dispatch, not an insecure
execution API (`SecureTemplates.lua:418–439,792–825`). The existing snapshot
supplies the selected item without macro
allocation, ownership-block inspection or another inventory selector.
`SecureHandlerStateTemplate` with a combat visibility driver hides the regions;
insecure creation, attributes and geometry are guarded outside combat. A
pre-click revalidation disarms stale layout/selection targets outside combat.
An `OnUpdate` handler is attached only while at least one matching native entry
frame exists outside combat. Its elapsed accumulator limits periodic layout
checks to one pass per 0.2 seconds, without catch-up loops. Without any matching
entry, sync returns before allocating target/snapshot/geometry tables; hidden
or invalid entries need no selection snapshot. Losing both matching frames detaches the handler
and clears their armed actions outside combat. No Titan source hooks or insecure
templates are attached to protected frames. Immediate pre-click validation still
rejects stale/hidden/moved/replaced targets between tracking ticks. Protected
changes and periodic tracking stop during combat. Local fixtures assert these
boundaries; they cannot prove
live-client secure execution or absence of taint. Unavailable broker clicks and
stale pre-click rejections show a local error; tooltips retain availability
status. Successful secure clicks have no addon status output.

The pinned `Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:1281–1303`
defines protected frame-level/strata operations, and
`SimpleScriptRegionAPIDocumentation.lua:73–82` defines protected `EnableMouse`.
The strata order and default inheritance are described in
[Frame Strata](https://warcraft.wiki.gg/wiki/Frame_Strata), a secondary reference.
The independent-root policy was confirmed to consume items in the native client
on 2026-12-03 (`59fd3c7`); that observation does not establish the exact engine
reason the previous source-following layer failed. Independent hiding, combat
transitions, modal overlap and taint behavior still require native acceptance.

## Smart Consumables catalogue and maintenance

The food/water implementation, catalogue JSON and generator moved to
[Doctor's Titan Extensions](https://github.com/jdylanmc/forever-titan-extensions).
The following is retained provenance for that port; run catalogue update
commands in the new repository, not Macro Manager.

`docs/smart-consumables-catalogue.json` revision 1 records the reviewed
2026-12-02 factual item IDs, names, total health/mana restoration, conjured and
buff-food flags for 136 supported items. Each SHA-256 hashes the exact JSON
response from `https://nether.wowhead.com/forever/tooltip/item/<ID>`.
This is a pinned observation, not an asserted server/client build number.
Only numeric effects and flags ship in the runtime table, with names in comments.
No reference-addon implementation, artwork or tooltip HTML is redistributed.
Localized names, icons, bag counts, usability and required levels come from the
running client. No English runtime parser, item-ID-space scan or network access
is used.

The primary Forever responses confirm, for example:

- `8079`: 5048 mana, conjured.
- `19301`: 4240 health and 4240 mana.
- `13724`: 2065 health and 4240 mana.
- `20031`: 2452 health and 4240 mana.
- `13931`: 1673 health plus a Spell Damage well-fed buff, **not** an assumed
  Classic mana-restoring soup.
- `250067`: 2585 health plus a well-fed Intellect buff.

The complete supported list is the JSON, not an all-food claim. Unsupported
native Food/Drink subclass items are listed in settings and skipped. Special
or percentage effects were not approximated by item level. The optional
catalogue update process is: review the primary Forever response, retain its
hash/provenance, update the factual record/revision, run
`node scripts/build-consumables.mjs`, then
`node scripts/build-consumables.mjs --check` and the affected tests.

Reviewed native snapshot remains
`Gethe/wow-ui-source@d9c22e32cb240afb82bb2ecefbb78ef935333f59`:
`ItemDocumentation.lua` defines `GetItemInfo`, `GetItemInfoInstant`,
`IsUsableItem`, carried-count flags and item-data requests;
`ItemConstantsDocumentation.lua:300–321` has the shared Fooddrink subclass.
Those contracts do not establish numeric restoration or buff/conjured
classification. Hence the explicitly bounded catalogue.

`Blizzard_MacroUI/Blizzard_MacroUI.lua:132–136` reselects the native editor on
`UPDATE_MACROS`; `360–367` saves the current draft with `EditMacro`. Maintenance
therefore defers all macro writes while any displayed native draft differs
from its saved body, while text composition is active, or while the native
name/icon picker is open. Save/close hooks request a later refresh rather than
reentering native SaveMacro. Synchronous macro-update events coalesce, and
verified unchanged bodies produce no further write. Explicit tokenized blocks
plus persisted exact generated fragments identify owned bytes independently of
macro names/indices; edited or copied blocks are not assumed owned.

`CreateMacro` is always passed `false` for character scope, checks Shared
capacity and uses its returned native index. `C_Macro.GetSelectedMacroIcon`
reads custom artwork without replacing that native choice. `PickupMacro` is
used only for the user's options-entry drag/click, never to inspect or execute
action-bar slots.

The helper slash handlers only request immediate out-of-combat maintenance;
ordinary numeric `/use [nocombat] item:ID` remains the execution path. No
protected item-use API, execution callback replacement, secure-button attribute
write, cursor-based action inspection or slash bypass is used. In-combat
cleanup waits for `PLAYER_REGEN_ENABLED`; an edited ownership block requires
manual cleanup rather than deleting user edits. Body updates preserve the
prefix through the helper, but the native macro engine's same-press read timing
is not established by UI source or tests. Both snapshot and live-read contract
models are tested. Actual consumption, combat/taint behavior, renderer,
gamepad/keyboard placement and same-press timing require the user's game test.

## Inventory-aware macro display

Primary native UI/API review uses Forever snapshot
[`d9c22e32cb240afb82bb2ecefbb78ef935333f59`](https://github.com/Gethe/wow-ui-source/tree/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns):

- `Blizzard_ActionBar/Shared/ActionButton.lua` registers native buttons with
  `ActionBarButtonEventsFrame:RegisterFrame`. Its Lua `Update`, `UpdateCount`,
  `OnEvent` and `SetTooltip` methods own `icon`, `Count`, native action display
  counts and the action tooltip. `OnEvent` writes the icon directly for
  `UPDATE_SHAPESHIFT_FORM` (lines 987–993), bypassing `Update`. Secure post-hooks
  reapply only opted-in visuals after these native updates, regardless of event
  dispatcher order, including newly registered buttons. No frame-engine
  method, click handler, action attribute, cooldown, or execution path is
  replaced. Event refresh restores current native texture/count values rather
  than stale snapshots from another page.
- `Blizzard_GamepadActionBars/ActionBarButton.lua` extends the same native
  action-button contract, including count/tooltip overrides. Discovery uses
  the native registry, not a hardcoded list of button names or action slots.
  Restoration calls the button's actual `UpdateCount` and `SetTooltip` visual
  methods, plus `UpdateFlyoutActionIcon` when present, rather than replacing
  specialized results with generic action values. Its flyout count override
  (lines 812–832) displays spell reagent/charge text; its icon and tooltip
  overrides can likewise differ from generic action APIs. A restoration guard
  prevents recursive post-hooks and is cleared if a native callback fails.
  Full native `Update` is not called by restoration: it also changes secure
  action attributes. Actual gamepad visuals remain an in-client check.
- `Blizzard_APIDocumentationGenerated/ActionBarFrameDocumentation.lua` defines
  `C_ActionBar.GetActionText`, `GetActionTexture`, and `GetActionDisplayCount`.
  The reviewed action APIs expose no direct resolved-action-to-macro-index
  lookup. `GetActionInfo` macro subtypes can expose resolved IDs, as described
  in the transfer evidence below. Unique names identify these actions without
  cursor mutation; ambiguous names deliberately retain native visuals so a
  normal macro cannot inherit another macro's opt-in. This is a known native
  identity boundary, not a promise of duplicate-name support.
- `Blizzard_APIDocumentationGenerated/ItemDocumentation.lua` defines
  `C_Item.GetItemCount(itemInfo, includeBank, includeUses, includeReagentBank,
  includeAccountBank)`, `GetItemInfo`, `GetItemIconByID`, and async load APIs.
  All count flags are false: carried/equipped stack counts, not bank inventory
  or use charges. Missing metadata does not make an owned item lose priority.
- `Blizzard_APIDocumentationGenerated/SpellDocumentation.lua` defines
  `C_Spell.GetSpellInfo`, `GetSpellDisplayCount` and load requests.
  Display count is a **string**, potentially secret when cooldowns are
  restricted. Restricted results are not compared, formatted or used to
  choose an alternative. Native display is retained.
- `Blizzard_ChatFrameBase/Shared/MacroExecutionManager.lua` owns the native
  macro-line execution callback; the addon never hooks or replaces it.
  `/fmm-smart-tooltip` is only a registered inert slash command, discovered
  from saved macro text for display.

The native restricted environment also exposes `SecureCmdOptionParse`.
Its public [API contract](https://warcraft.wiki.gg/wiki/API:SecureCmdOptionParse)
returns the **first satisfied clause** and its target. The addon delegates each
entire `/use` or `/cast` expression to it; it does not implement a second
condition evaluator or scan inactive semicolon branches. Supplemental
[`GetActionInfo`](https://warcraft.wiki.gg/wiki/API:GetActionInfo) documentation
describes the action type/ID/subtype returns.

Focused tests extend the existing original `spec.support.wow` fixture with
action-button lifecycle, data, and native-parser-result doubles. Tests verify
expressions passed intact, source-priority selection, empty inventory, data
arrival, display restoration, legacy identity ambiguity and mutation-free
combat updates. They do **not** emulate the engine's parser, secret-value
enforcement, taint system, actual item use or rendered UI. No native source
implementation is redistributed.

## Optional Forever Themes adapter

Reviewed against installed **Forever Themes 1.3.2**, **LibForeverThemes minor 13**.
No implementation, skins or assets from that package are redistributed:

- `Libs/LibForeverThemes/LibForeverThemes.lua`: public `THEMES`, `Back`, `Tint`,
  `Texture`, `Accent`, `Rim`, `WedgeColor`, `LatinClient` and `FontPath` supply
  runtime styling; `Register` (line 639) supplies the cross-addon entry.
- `Hub.lua:283–290` exposes `Theme`, `Color`, `Follows` and `Sync` through
  `LibForeverThemes.Hub()`. Live changes arrive at registry `Switch`/`SetColor`;
  there is no public hub change-listener API.
- `Core.lua:43–62` owns the global Blizzard-text preference. The adapter does
  not set native fonts, preserving that option's ownership.
- `Skins/Skin.lua` documents the client constraint against frame-method hooks.
  This adapter uses only script hooks and reversible alpha/colour changes on
  native decoration, with its own background textures. It does not move, resize,
  show/hide native frames, replace methods or change macro/icon payloads.

The optional dependency establishes normal load order; addon-load events also
support a hub that appears later. Tests use an original public-contract double,
not the installed package or a live game.

### Icon-popup background placement

The visibility regression was checked against the Forever native UI snapshot
[`d9c22e32cb240afb82bb2ecefbb78ef935333f59`](https://github.com/Gethe/wow-ui-source/tree/d9c22e32cb240afb82bb2ecefbb78ef935333f59):

- `Blizzard_SharedXML/Mainline/SharedUIPanelTemplates.xml` defines
  `IconSelectorPopupFrameTemplate`: `BorderBox` has frame level 50, while
  `IconSelector` is its sibling under the popup, not its child.
  The selected-icon preview is a descendant of `BorderBox`.
- [Frame ordering](https://warcraft.wiki.gg/wiki/Frame_Strata) compares strata,
  then frame level, then a frame's texture layers. A BACKGROUND texture on
  `BorderBox` can therefore cover the lower-level grid despite its draw layer.
  Full-window theme art and shade belong to the popup itself; `BorderBox`
  remains chrome to decorate, not the owner of the themed background.
- `Blizzard_SharedXML/Shared/Selector/Blizzard_SelectorUI.xml` and `.lua` give
  selector buttons an `Icon` normal texture. No icon tint or frame-level
  workaround is needed.

The original test fixture models the native sibling hierarchy and fixed frame
levels. It checks that theme surfaces stay below the grid through recolouring,
reopening and Classic restoration, retaining native selection callbacks.
This is a frame-order contract test, not a rendered-client or gameplay test.
No native implementation is redistributed.

## Forever client evidence

### Character-to-shared transfer

Transfer integration was checked against native UI commit
[`d9c22e32cb240afb82bb2ecefbb78ef935333f59`](https://github.com/Gethe/wow-ui-source/tree/d9c22e32cb240afb82bb2ecefbb78ef935333f59):

- `Blizzard_MacroUI/Blizzard_MacroUI.lua` returns a **tab-relative** selection
  from `GetSelectedIndex`; `GetMacroDataIndex` adds the current `macroBase`.
  Character macros begin after `Constants.MacroConsts.MAX_ACCOUNT_MACROS`,
  not after the number of occupied shared slots. Native saves use `EditMacro`;
  transfers instead require the displayed text to equal the saved body and do
  not invoke SaveMacro or infer unsaved edits from `textChanged` alone.
- `Blizzard_MacroUI/Blizzard_MacroIconSelector.lua` uses
  `C_Macro.GetSelectedMacroIcon` to recover the chosen icon, whereas
  `GetMacroInfo` may return the currently resolved spell/item icon.
  Its native create flow uses `CreateMacro(..., isCharacterMacro)` and the
  **returned** index, not an assumed appended position.
- `Blizzard_MacroUI/Blizzard_MacroUI.xml` fixes the text-area background at
  top offset 289 with height 95. Transfer controls occupy offsets 388–410;
  increasing editor height by 28 moves bottom-anchored native footer controls
  below them without moving the editor, selector or text area. The existing
  companion layout/theme attachment sees the new height and child buttons.
- `Blizzard_APIDocumentationGenerated/GamepadUIDocumentation.lua` supplies
  `C_GamepadUI.GetFirstGamepadActionStorageSlotIndex` and
  `IsValidGamepadActionStorageSlotIndex`. The transfer scans the preceding
  keyboard/mouse slots and contiguous valid gamepad storage rather than only
  visible buttons or hardcoding 120 action slots.
  `Blizzard_GamepadActionBars/ActionBindingUtil.lua` explicitly maps storage
  slots to `GetActionInfo`, `PickupAction` and `PlaceAction`, including
  inactive pages; reserved UI positions have no allocated action storage.
- `Blizzard_ActionBar/Shared/ActionButton.lua` handles macro actions whose
  subtype is `"spell"` and whose second `GetActionInfo` return is the
  **resolved spell ID**, not a macro index. For these legacy resolved
  spell/item payloads, inspection picks up and immediately restores the
  macro action, reading its true index from `GetCursorInfo`.
  `Blizzard_GamepadActionBars/ActionBarEditFrame.lua` similarly uses the
  macro cursor's second return as the index for `PickupMacro`.
  Inspections start with an empty cursor and restore before proceeding;
  failed restoration keeps the held macro for manual recovery and forbids
  source deletion. Direct macro-index payloads need no inspection.
- `Blizzard_APIDocumentationGenerated/ClickBindingsConstantsDocumentation.lua`
  defines `ClickBindingInfo.actionID` as a **macro index** for Macro bindings.
  `ClickBindingsDocumentation.lua` exposes `GetProfileInfo`/`SetProfileByInfo`.
  Move changes only references to the source, then reads back all profile
  entries before deletion; it never changes keyboard binding assignments.
- `Blizzard_APIDocumentationGenerated/UIMacrosDocumentation.lua` declares
  `UPDATE_MACROS` synchronous. The fixture therefore reselects during native
  create/delete notifications, rather than assuming UI refresh waits until
  after transfer completion.

Supplementary API contracts:
[`CreateMacro`](https://warcraft.wiki.gg/wiki/API:CreateMacro),
[`DeleteMacro`](https://warcraft.wiki.gg/wiki/API:DeleteMacro),
[`PickupMacro`](https://warcraft.wiki.gg/wiki/API:PickupMacro),
[`PlaceAction`](https://warcraft.wiki.gg/wiki/API:PlaceAction),
[`EditMacro`](https://warcraft.wiki.gg/wiki/API:EditMacro) and
[`GetActionInfo`](https://warcraft.wiki.gg/wiki/API:GetActionInfo).
Macro lists are sorted by name; creation returns the new index and permits
duplicate names. Placement swaps the previous action onto the cursor. The implementation
creates first, verifies each replacement, clears only its own macro cursor
payload and deletes last. On failure it retains the source and any created
copy rather than attempt destructive rollback.

Tests use original API-contract doubles, not a game client. They exercise
shared sorting/reindexing (including deletion clearing original placements),
chosen versus resolved icons, direct/resolved action IDs, synchronous updates,
cursor swaps, unchanged unrelated actions/bindings, click-binding profiles,
blocked edits, combat/storage restrictions and native API failures.
Live protected-API behavior, theme pixels and gameplay still need in-game
confirmation; no native implementation is redistributed.

API evidence only; no Blizzard implementation is copied into this addon.
Source pinned to installed client build **1.60.1.70959**:

- [Blizzard_MacroUI](https://github.com/Gethe/wow-ui-source/tree/3d8abb1da73acd38e412e24fb3f99454a6392346/Interface/AddOns/Blizzard_MacroUI):
  load-on-demand TOC; `MacroFrame` is 338×424, owns native OnShow/OnHide scripts,
  and its editor's `letters="255"` limit includes invisible characters.
  `MacroPopupFrame` is a child anchored to the editor's right side.
- [SharedUIPanelTemplates](https://github.com/Gethe/wow-ui-source/blob/3d8abb1da73acd38e412e24fb3f99454a6392346/Interface/AddOns/Blizzard_SharedXML/Mainline/SharedUIPanelTemplates.xml):
  the icon-selector popup template is 525×495. The macro popup's anchor raises
  its top 5 units above the editor, so it extends below the 424-unit editor.
  Layout fallbacks reserve the combined visible editor/popup bounds.
- [Native macro edit/save behavior](https://github.com/Gethe/wow-ui-source/blob/3d8abb1da73acd38e412e24fb3f99454a6392346/Interface/AddOns/Blizzard_MacroUI/Blizzard_MacroUI.lua):
  `GetSelectedIndex()` identifies the current selection. The XML's
  `MacroFrameText` OnTextChanged handler marks the draft dirty and updates its
  count. Native Save, OnHide, tab changes, and macro-selection callbacks call
  SaveMacro; the addon does not invoke those handlers or persistence APIs.
- [Pinned EditBox API](https://github.com/Gethe/wow-ui-source/blob/3d8abb1da73acd38e412e24fb3f99454a6392346/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleEditBoxAPIDocumentation.lua):
  exposes Insert, GetNumLetters, GetMaxLetters, GetMaxBytes, IsEnabled,
  IsInIMECompositionMode, cursor accessors, and HighlightText. It exposes no
  readable selection-range getter. The companion calls Insert once, leaving
  cursor movement/selection replacement to the native editbox, and checks
  native letter counts plus byte ceilings before touching the buffer.
  Selection size cannot safely be subtracted: a near-limit draft is rejected
  even if replacing selected text would fit. There is no temporary buffer
  mutation, guessed highlight getter, clipboard, forced save, or truncation.
- [Shared slash handlers](https://github.com/Gethe/wow-ui-source/blob/3d8abb1da73acd38e412e24fb3f99454a6392346/Interface/AddOns/Blizzard_ChatFrameBase/Shared/SlashCommands.lua):
  cast/use resolve `SecureCmdOptionParse` and pass its target to casting/item
  APIs; `/cast` prefers spells and `/use` prefers items. Stopcasting,
  cancelform, dismount, focus/clearfocus, and targetexact have native handlers.
  Dismount calls `Dismount`, not `CancelShapeshiftForm`.
- [SecureScrollTemplates](https://github.com/Gethe/wow-ui-source/blob/3d8abb1da73acd38e412e24fb3f99454a6392346/Interface/AddOns/Blizzard_SharedXML/SecureScrollTemplates.xml):
  the inherited `UIPanelScrollFrameTemplate` supplies its scrollbar and native
  scroll-range/vertical-scroll handlers. The companion retains those handlers.
  Its `UIPanelScrollFrameCodeTemplate` also binds `OnMouseWheel` to
  `ScrollFrameTemplate_OnMouseWheel` in the
  [pinned Lua implementation](https://github.com/Gethe/wow-ui-source/blob/3d8abb1da73acd38e412e24fb3f99454a6392346/Interface/AddOns/Blizzard_SharedXML/SecureScrollTemplates.lua).
  That handler changes `self.ScrollBar` by its configured `scrollStep`, or half
  its height, using the wheel direction rather than delta magnitude; the
  scrollbar value-change handler sets the frame's vertical scroll.
  The companion hooks a clamp after the native handler instead of replacing it.
  The test double models that direction/step contract, not Blizzard's slider
  event plumbing or a running client.
- [UIParentPanelManager](https://github.com/Gethe/wow-ui-source/blob/3d8abb1da73acd38e412e24fb3f99454a6392346/Interface/AddOns/Blizzard_UIParentPanelManager/Shared/UIParentPanelManager.lua):
  normal panel placement updates points before showing the panel. The companion
  is anchored to the editor so later editor movement carries it along.

General command/conditional semantics were cross-checked against:

- [Macro conditionals](https://warcraft.wiki.gg/wiki/Macro_conditionals):
  comma AND, slash alternatives, negation, temporary unit targeting, modifiers,
  friendly/alive checks, form indices.
- [Macro commands](https://warcraft.wiki.gg/wiki/Macro_commands):
  command purposes, tooltip directives, repeated-input sequences.
- [Secure command options](https://warcraft.wiki.gg/wiki/Secure_command_options):
  first matching group/option, rather than first castable spell.

The wiki includes other WoW versions. The General reference does not infer a
Classic Era form ordering. The separate
class catalog preserves all 730 Classic WoW Forever source entries, rather than
silently filtering or certifying them. Its Cat Form/Prowl source sample assumes
form index 3, which remains character-specific. See the
[offline catalog and compatibility notes](macros/README.md) for all nine class
counts, exact-body/source coverage, duplicate retention, equipment placeholders,
unverified popup-click samples and the inaccessible Reddit discussion.
[CC BY 4.0 attribution](../MACRO-LIBRARY-CREDITS.md) ships with the addon.
The addon has not been run in game; source compatibility is not gameplay proof.

## Success-only cast announcements

The announcement addition separately reviews Forever source commit
[`d9c22e32cb240afb82bb2ecefbb78ef935333f59`](https://github.com/Gethe/wow-ui-source/tree/d9c22e32cb240afb82bb2ecefbb78ef935333f59).
No Blizzard implementation is copied; this is source-contract evidence,
not in-game validation or proof that restricted chat is delivered.

- [Unit events](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua):
  SENT carries `unitTarget, target, castGUID, spellID`; `target` is
  `ConditionalSecret`. SUCCEEDED carries `unitTarget, castGUID, spellID,
  castBarID`, **not a target**. FAILED/FAILED_QUIET use that same leading
  identity tuple; INTERRUPTED adds `interruptedBy` before `castBarID`.
  The addon uses only the first three failure/success arguments and listens to
  a separate frame independent of the load-on-demand macro editor.
- These spellcast events declare `SecretWhenUnitSpellCastRestricted`. The
  generally public player path does not guarantee every field for every spell:
  individual spell overrides and the SENT target can still be restricted.
  The addon checks `issecretvalue` before inspecting/comparing/converting
  event fields or spell metadata. Secret or missing identity/target data
  cannot establish a successful announcement; no alternative unit lookup
  or protected-value extraction is attempted.
- [Spell metadata](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/SpellDocumentation.lua):
  `C_Spell.GetSpellInfo` accepts a spell identifier and may return nothing.
  It returns a structured record; names resolve overrides. Unavailable
  metadata is not scanned, loaded asynchronously or guessed for announcements.
- [Chat API](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua):
  `C_ChatInfo.SendChatMessage` declares `HasRestrictions` and
  `RestrictedForMacroChatMessages`. The explicit SAY fallback is best-effort:
  event-driven SAY outdoors can require hardware context. The addon attempts
  at most one send inside SUCCEEDED and never queues a retry or moves it to
  another group/channel after an error.
- [Settings API](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_Settings.lua):
  `RegisterCanvasLayoutCategory`, `RegisterAddOnCategory` and `OpenToCategory`
  register/open the account-wide preference panel in native Blizzard Settings.
  The canvas `OnCommit` hook also saves a template when native Settings closes;
  leaving the category saves on hide.
  Controls use native
  [checkbutton](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_SharedXML/Shared/Button/CheckButtonTemplates.xml)
  and [inputbox](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_SharedXML/Shared/InputBox/InputBoxTemplates.xml)
  templates, plus the same dropdown menu contract already used by the picker.

The local 2-second arm and 15-second cast deadlines are addon safety limits,
not Blizzard guarantees about cast duration. Targetless casts are skipped.
Roster/world/settings changes invalidate pending announcements. Tests model
secret values as uninspectable sentinels, but cannot simulate the real client's
taint or hardware-event enforcement.

## Native icon picker extension

All links below use the same reference-only **1.60.1.70959** source pin.
No Blizzard implementation is copied:

- [IconDataProvider](https://github.com/Gethe/wow-ui-source/blob/3d8abb1da73acd38e412e24fb3f99454a6392346/Interface/AddOns/Blizzard_FrameXMLBase/IconDataProvider.lua):
  `SetIconTypes`, `GetNumIcons`, `GetIconByIndex` and `GetIndexOfIcon` describe
  texture sequences, not entities or a name catalogue. Textures may be IDs or
  paths and duplicates are legal. The addon snapshots native All/Spell/Item
  sequences without deduplication, then presents a matching indexed view.
- [Shared picker lifecycle and menus](https://github.com/Gethe/wow-ui-source/blob/3d8abb1da73acd38e412e24fb3f99454a6392346/Interface/AddOns/Blizzard_SharedXML/Mainline/SharedUIPanelTemplates.lua)
  and [selector callbacks](https://github.com/Gethe/wow-ui-source/blob/3d8abb1da73acd38e412e24fb3f99454a6392346/Interface/AddOns/Blizzard_SharedXML/Shared/Selector/Blizzard_SelectorUI.lua):
  the popup already has All/Spell/Item menus. `SetupMenu`/`CreateRadio` extend
  that control; selector callbacks resolve through the popup's indexed provider.
  `ReevaluateSelectedIcon` updates the visible selection without changing the
  separate selected texture. Native `SetIconFromMouse` owns drag/drop.
- [Macro popup lifecycle and saving](https://github.com/Gethe/wow-ui-source/blob/3d8abb1da73acd38e412e24fb3f99454a6392346/Interface/AddOns/Blizzard_MacroUI/Blizzard_MacroIconSelector.lua):
  OnShow obtains the macro frame's provider and installs selector callbacks.
  The addon attaches after native OnShow and restores that original provider
  after hide. Native Okay reads the selected-icon button and name after hiding;
  it does not save a reordered grid index. The addon never calls CreateMacro
  or EditMacro. Cancel remains native.
- [File assets](https://github.com/Gethe/wow-ui-source/blob/3d8abb1da73acd38e412e24fb3f99454a6392346/Interface/AddOns/Blizzard_APIDocumentationGenerated/UIFileAssetAPIDocumentation.lua):
  `C_UIFileAsset.GetFileID(asset)` accepts an ID/path and may return nil.
  Unresolved paths stay explicit, searchable by path, and sort after IDs.
- [Spellbook API](https://github.com/Gethe/wow-ui-source/blob/3d8abb1da73acd38e412e24fb3f99454a6392346/Interface/AddOns/Blizzard_APIDocumentationGenerated/SpellBookDocumentation.lua)
  and [display filters](https://github.com/Gethe/wow-ui-source/blob/3d8abb1da73acd38e412e24fb3f99454a6392346/Interface/AddOns/Blizzard_PlayerSpells/SpellBook/Blizzard_SpellBookFrame.lua):
  raw skill-line offsets/counts and `GetSpellBookItemInfo(slot,
  Enum.SpellBookSpellBank.Player)` include passive and low-rank entries
  independent of display filtering. `Enum.SpellBookItemType.Spell` excludes
  FutureSpell and PetAction; `isOffSpec` excludes inactive-specialization entries.
  `name`, `subName` and `iconID` provide localized name/rank associations.
  SPELLS_CHANGED and SPELL_TEXT_UPDATE invalidate this bounded index.
  A learned entry's base/overriding spell IDs also supply available names/icons.
- [Flyout API](https://github.com/Gethe/wow-ui-source/blob/3d8abb1da73acd38e412e24fb3f99454a6392346/Interface/AddOns/Blizzard_APIDocumentationGenerated/FlyoutDocumentation.lua)
  and [spell metadata](https://github.com/Gethe/wow-ui-source/blob/3d8abb1da73acd38e412e24fb3f99454a6392346/Interface/AddOns/Blizzard_APIDocumentationGenerated/SpellDocumentation.lua):
  use **structured** `C_Flyout.GetFlyoutInfo`/`GetFlyoutSlotInfo`, checking
  flyout/member `isKnown`, then `C_Spell.GetSpellInfo` for base/override icons.
  Do not model these as the legacy multi-return globals in the provider override.
  My Spells appends learned textures absent from the native sequences; it does
  not invent textures for missing metadata. Missing known spell metadata uses
  `C_Spell.RequestLoadSpellData` once per ID per opening and listens for relevant
  SPELL_DATA_LOAD_RESULT events. Item/spell load-result events are documented as
  synchronous; a completion during a refresh is retained for the next frame.
- [Container API](https://github.com/Gethe/wow-ui-source/blob/3d8abb1da73acd38e412e24fb3f99454a6392346/Interface/AddOns/Blizzard_APIDocumentationGenerated/ContainerDocumentation.lua)
  and [item metadata/events](https://github.com/Gethe/wow-ui-source/blob/3d8abb1da73acd38e412e24fb3f99454a6392346/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua):
  enumerate carried bags with `C_Container.GetContainerNumSlots`/
  `GetContainerItemID` and equipped slots with `GetInventoryItemID`. Read
  `C_Item.GetItemInfo`'s name/texture; request missing IDs once per opening via
  `RequestLoadItemDataByID`. Relevant ITEM_DATA_LOAD_RESULT,
  PLAYER_EQUIPMENT_CHANGED and BAG_UPDATE_DELAYED events coalesce refreshes.
  Missing/failed metadata is visible, not fabricated; bank/world catalogues
  are not scanned.
- [Inventory constants](https://github.com/Gethe/wow-ui-source/blob/3d8abb1da73acd38e412e24fb3f99454a6392346/Interface/AddOns/Blizzard_FrameXMLBase/Constants.lua):
  `INVSLOT_FIRST_EQUIPPED` through `INVSLOT_LAST_EQUIPPED` bound equipped gear;
  bags 0 through `NUM_TOTAL_EQUIPPED_BAG_SLOTS` include the backpack and
  equipped carried bags, including reagent bags when that client has them.

The adapter changes the popup's provider reference, dropdown contents and grid
anchors, not its native scripts or save callbacks. The popup stays 525×495;
extra controls use space reclaimed from the scrolling grid, leaving the native
header/footer in place. Character/item enumeration does not run on keystrokes.
Unit fixtures model these source contracts only. Actual client access, taint,
flyout/rank behavior, response time, layout, drag/drop and saving still require
the README's in-game acceptance checks.

## Offline visual keyword corpus

`icon-keywords.json` indexes **27,875 texture IDs**: every **27,715 unique
native ID** exported from build **71037**, plus **160 unchanged non-native
original sample records**. The export has **27,765 provider rows** and **50
duplicates**; offline review deduplicates identity, not runtime provider rows.

- **27,711 native IDs** use fresh unencrypted local FileDataID extraction,
  yielding **27,225 distinct visuals** and **486 exact-pixel alias IDs**. Source
  BLP hashes/content keys, review-image hashes and dimension-prefixed unscaled
  first-mipmap RGBA hashes retain per-ID provenance. Only byte-identical decoded
  pixels of the same dimensions share a reviewed representative. Acquisition
  acceptance independently verified every source/image and alias; visual owners
  reviewed every representative across **13 shards / 572 sheets**.
- **Four native IDs** (2147656, 2741548, 2892271, 8119728) use separately
  supplied normal-interface screenshot crops. The original is **2883×1501**;
  each target crop is **80×80**. Parent capture acceptance independently checked
  exact RGBA crop equality and image/pixel hashes. These are UI-scaled/composited
  screenshot pixels, not extracted BLP/content-key proof. Visible labels and the
  user-executed `Texture:SetTexture` command establish render identity; build
  evidence is separate, not text printed in the screenshot. The actual
  question-mark control 134400 adds no screenshot coverage and retains its
  ordinary extracted review.
- **160 original non-native records** retain their earlier community-source
  limitations and exact original annotations/provenance. All **416** native
  overlaps from that pilot were replaced by fresh native review, not unioned
  with unsupported older guesses.

`IconKeywords.lua` is the canonical data's compact generated
search-only projection: the deduplicated union of `colors`, `objects`,
`visualThemes` and `keywords`. Confidence, explicit `uncertain` candidates and
notes remain in the canonical JSON, not in the searchable projection. Supported
concrete tags remain searchable even when the overall interpretation has
medium/low confidence. Empty `keywords` is valid when another supported field
is nonempty; there is no separate keyword quota. No names or gameplay mechanics
are inferred from art. **296 native IDs have the explicit `fish` tag**; that is
an annotation statistic, not an exact live UI result count for literal `fish`.
The matcher can also match substrings, names and the current provider's rows.

Coverage is specific to the exported provider/build and its extras. Future
builds, every character's additional learned icons, runtime rendering, client
taint/layout and installed behavior are not proved by offline review/tests.
Keywords annotate only existing native/learned rows; no runtime catalogue
download, ID scan or sample-icon injection occurs.

### Original community sample provenance

- The community [wowdev interface listfile](https://raw.githubusercontent.com/wowdev/wow-listfile/fda564ff2795a7fb927e0c1d52fd755a847c6ee2/parts/interface.csv)
  is pinned to `fda564ff2795a7fb927e0c1d52fd755a847c6ee2`, downloaded SHA256
  `3ca3ad1f1b7698fad784ceab80f267793b1159b2d528c048e6f59b93c9ed8a91`.
  Rows retain exact FileDataID, original path and mapping line. Community
  filename mappings are not authoritative client pixel verification; see the
  [pinned source README](https://github.com/wowdev/wow-listfile/blob/fda564ff2795a7fb927e0c1d52fd755a847c6ee2/README.md).
- Each lowercase BLP filename stem was joined to
  `https://wow.zamimg.com/images/wow/icons/large/{stem}.jpg` for local visual
  inspection. Each record retains the acquired image SHA256 and original
  review batch/label. Filename matching does **not** prove byte/pixel equality
  with that FileDataID in an installed client.
- Eight filename-defined strata contributed 72 images each: abilities, spells,
  weapons, armor, food/consumables, miscellaneous inventory, achievements and
  other. Candidates were ordered by SHA256 of the lowercase original path;
  the first 120 per stratum were fetched and the first 72 successful distinct
  image hashes selected. This is a broad World of Warcraft sample, including
  modern expansions, **not an export of the native Forever picker**.
- This historical selection/mapping method is retained under canonical
  `provenance.legacySample` for the 160 preserved non-native records, not used
  as proof for the freshly reviewed native corpus. Source filenames are
  supplemental identity metadata, never a visual-keyword substitute.
- Public artwork access is not redistribution permission. No images, contact
  sheets, external descriptions, catalogue code or bulk DB2 tables are included.
  This delivery includes original text annotations and identity/provenance
  metadata only. The source filenames are evidence, not visual search claims.

### Native coverage and regeneration

`native-icons-71037.json` preserves the sorted unique numeric IDs from that
export, its row/duplicate counts and SHA256
`2f8d47178dcf4aa4d174bd923b46bb9961db5a91758259332341a7c969d4d9e3`.
It contains no account/character identifiers or artwork. The target is specific
to the exported provider and build, not a claim about all future builds or
every character's additional learned icons.

The generator reports native coverage separately from total indexed IDs:
**27,715/27,715**, zero missing, 160 non-native originals. `--require-native`
rejects an actually missing target even if unrelated IDs keep corpus size high.
Ordinary `npm run test:scripts` also enforces that entire independent target set,
appropriate source proof and exact accepted native-sheet hash set, validates
alias representatives, and checks unchanged original non-native records by
their independently captured hash. It does not rely on an optional CLI flag
or count alone. Lua tests load the real full generated lookup and use the
existing picker matcher for ID-specific fish/shield/sword regression queries
and known false-positive exclusions.

Canonical `provenance.nativeReview` records the accepted extraction, corrected
sheet receipt/worker-report pins, screenshot capture/annotation and screenshot
hashes. The native extraction manifest is
`24216ad1a256bcd0d2933218cac9458016b088345e761b3aa2287a6bc460ed77`;
the final corrected annotation receipt is
`111d360640526e84dcf0b223afc347d70b7eca921c29a7053b672733fdaa9be0`.
Review hashes identify the accepted original review bytes; they are not
artwork distribution or proof of every possible semantic interpretation.

The annotation schema retains the original records and their shared community
provenance. A new record may override source identity with `source`:
`kind` (`client-file-data-id`, `public-filename` or
`normal-client-UI-rendered-screenshot`), `reference` (publishable
source/evidence identifier) and `identityLimit` (actual remaining limitations).
Client-ID sources also require `build`. A client source can retain a known
`originalPath` with explicit `mappingLine: null` when no listfile line was
recovered; unknown paths are also explicit `null`. Public filename sources
still require the path and mapping line and do not prove native pixels.
Review batches use lowercase hyphen-separated identifiers; native labels retain
their exact string form, such as `0001-01`, without changing old numeric labels.

`scripts/import-native-icon-keywords.mjs` adapts the actual sealed acquisition
manifests and version 2 per-sheet reviews. Its read-only `--check-acquisition
INDEX EXPECTED_SHA256` command authenticates the supplied index, asset/visual
manifests, every shard, sheet mapping and contact-sheet image by their supplied
hashes. It verifies the complete success/gap partition against the target,
unique assignments, representative/member identities, per-ID source evidence
and exact-pixel hash/dimension agreement. Individual source/image bytes were
independently verified during acquisition acceptance; this adapter consumes
that trusted evidence, not an arbitrary unverified manifest.

The exported `importNativeSheet` reads a parent-accepted review path and its
expected SHA256, rejects missing/skipped/unassigned/mismatched reviews, and
expands only the acquisition-proven aliases. Its returned canonical records
retain each ID's original path, source BLP SHA256, content key, image hash,
normalized-pixel hash and build, plus reviewed representative and manifest,
sheet/mapping and annotation hashes. These proof fields must be complete when
present. Local source/image/archive/sheet paths are not copied into records;
private paths in original annotation text cause rejection, not silent rewriting.

`integrateNativeReviews` combines only explicitly accepted sheets with old
non-native originals, replacing rather than unioning old native guesses.
Completeness is required by default; a deliberately partial in-memory candidate
can be requested for review. Neither the adapter CLI nor these library functions
writes canonical or generated files. The final corpus consumes all 572
hash-bound corrected native reviews and the four hash-bound screenshot reviews.
The four extraction gaps are not excluded or given fallback annotations.

`loadScreenshotCapture` accepts the additive, hash-bound screenshot manifest,
verifies screenshot/crop bytes and sealed-extraction anchors, and requires its
target set to equal the extraction gaps exactly. Render control 134400 never
adds coverage; targets must remain singletons. Crop boxes use zero-based source
pixels with exclusive right/bottom bounds, checked against original screenshot
dimensions. Parent capture acceptance independently established exact RGBA crop
equality and pixel hashes; this metadata adapter does not decode or re-render
the screenshot.

`importScreenshotReview` binds actual reviewed annotation bytes to that capture.
Its distinct source type retains screenshot hash/dimensions, crop rectangle,
screenshot-scoped RGBA/normalized hashes, visible label, user render command,
identity/build evidence and source limitations. Local paths and artwork stay
out. No BLP source hash, content key or archive-verification claim is invented
or accepted for this type. Normal UI scaling/compositing already present in
the screenshot is explicit, and the separately established build is not
misrepresented as text printed in the capture. The optional `screenshotReview`
argument to `integrateNativeReviews` accepts only this same extraction's exact
gap set. Extraction proof for the other 27,711 IDs remains unchanged and strict.

Only the four supported visual fields enter generated Lua. Source metadata,
builds, paths, hashes, confidence, notes and uncertainty are not search terms.
Keep local paths, extraction response data, assets and contact sheets out of
canonical records. Revisions still require source identity and independent
semantic review; the membership gate cannot establish those facts by itself.

### Spell/item name research held back

Research inspected **28 factual name associations across 21 textures** from
Wago-served DB2 rows requested for build **1.60.1.70959**, observed English with
locale unspecified. Only one texture overlapped the original 576-image pilot. Relevant
tables were [SpellMisc](https://wago.tools/db2/SpellMisc/csv?build=1.60.1.70959),
[SpellName](https://wago.tools/db2/SpellName/csv?build=1.60.1.70959),
[ItemSparse](https://wago.tools/db2/ItemSparse/csv?build=1.60.1.70959),
[ItemModifiedAppearance](https://wago.tools/db2/ItemModifiedAppearance/csv?build=1.60.1.70959)
and [ItemAppearance](https://wago.tools/db2/ItemAppearance/csv?build=1.60.1.70959).
Server-requested rows are not independently extracted client bytes or a
validated full-table catalogue. No source redistribution license was established.
These associations are **not shipped**: permission/provenance suitable for
publication was not established by that research. This conservative holdback
does not assert that individual factual associations are copyrightable.
Existing localized learned-player/equipped/bag names remain unchanged; this
feature does not claim additional or complete static spell/item names.

## Release tooling

Adapted from Dylan McCurry's MIT-licensed
[Forever Radial Bars PR #1](https://github.com/jdylanmc/forever-radial-bars/pull/1),
commit [5911fb6904035ee2fa4fc48bd974a394182abe71](https://github.com/jdylanmc/forever-radial-bars/tree/5911fb6904035ee2fa4fc48bd974a394182abe71):
CI/release workflow shape, Changesets configuration, changelog generator and
its parsing/escaping tests. The repository MIT license is preserved. No radial
game code, media, or game tests are included.

The source workflow's Changesets API names do not match actual v2 metadata.
Verified [changesets/action v2 action.yml](https://github.com/changesets/action/blob/v2/action.yml)
uses `version-script`, `commit-message`, `pr-title`, `github-token`, and the
`has-changesets` output. This port uses those names and tests the wiring.
The generator additionally handles control characters and only treats a missing
target as stale; other filesystem failures remain visible. Release tag lookup
distinguishes an absent tag (Git exit 2) from transport/authentication errors.
