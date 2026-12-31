-- Generated from CHANGELOG.md by scripts/build-changelog.mjs. Do not edit.
local _, ns = ...

ns.CHANGELOG = {
	{
		version = "0.3.0",
		sections = {
			{
				title = "Minor Changes",
				entries = {
					"Move Best Bandage and all consumable Titan functionality to Doctor's Titan Extensions. Update both addons and enable them together once to import bandage preferences and ownership safely. Existing helper macros, action slots, bindings and legacy saved data are retained; Macro Manager no longer maintains their actions. Editor/library, announcements, recruitment and generic smart tooltips remain. Correct Titan tooltip and settings guidance to point Guild Recruitment editing to /fmmrecruit settings after removal of its Titan entry.",
				},
			},
		},
	},
	{
		version = "0.2.0",
		sections = {
			{
				title = "Minor Changes",
				entries = {
					"Move Best Food, Best Water, Food Buffs and Spec Swapping to Doctor's Titan Extensions. Install it and enable both addons once to import preferences; character gear mappings import per character. Retain all legacy saved data and macro text. Best Bandage, recruitment, announcements and macro tooling stay here.",
				},
			},
		},
	},
	{
		version = "0.1.0",
		sections = {
			{
				title = "Minor Changes",
				entries = {
					"Add Best Bandage: a separate Titan entry and Shared macro helper that select the strongest usable, unlocked bandage carried in bags. Choose always-self or living-friendly-target-otherwise-self targeting. Use is outside combat only, with native item tooltips and selected/total counts.",
					"Choose additional restorative foods for Best Food, including individually selected buff foods, while automatic ranking remains active. Empty Best Food keeps its last selected food icon and shows x0 across reloads without leaving a consume action armed.",
					"Add a Custom tab for addon examples, command help and shared announcement settings. Enlarge the responsive flyout and optionally follow Forever Themes across the macro editor, icon picker and flyout.",
					"Add a cheat sheet beside Blizzard's macro editor, with general macro reference and druid/healer examples. Highlight each example in blue with a + control to insert its exact text at the current macro cursor. Insertion uses the native editor without forcing a save or executing a macro. It refuses unavailable/combat-restricted targets and insufficient space without truncating the draft; near-limit selections require shortening the draft first. Keep the sheet clear of the icon picker when screen space permits. Enhance Blizzard's native name/icon popup with literal name/texture-ID search, All/Spell/Item/My Character's Spells filters, and stable name/ID sorting. Keep native selection, drag/drop, Okay/Cancel and saving. Names cover learned player spells/passives and equipped/bag items, not the whole game; unavailable names and unresolved paths remain explicit. Search English colors, objects and visual effects across all 27,715 unique texture IDs exported from the native build 71037 picker, with all whitespace-separated terms required to match. Original visual reviews cover 27,711 extracted IDs and four separately captured native-interface icons; 160 non-native original sample records remain available. Keywords annotate existing picker textures only, never add icons or act as spell/item names. Uncertain interpretations stay outside search; future builds and additional character-only textures are not guaranteed.",
					"Add editable account-wide recruitment messages. Click the Recruitment Titan entry or use /fmmrecruit to submit one shuffled message to channel 1, using every message once per cycle.",
					"Add three independent optional Titan Panel entries: the FMM macro/settings launcher, FMM Food and FMM Water. Food and Water show selected-item icons with selected and total usable bag quantities as xN (Y), item tooltips and out-of-combat consumption without macro slots. Each entry can be shown, hidden and positioned separately. Skip idle tracking without Titan entries and limit periodic layout updates to one per 0.2 seconds while retaining immediate click-safety checks. Announcement controls and local preview remain in settings, not bar status.",
					"Add 162 original macro examples across all nine classes, shared utilities, communication, fishing, tracking and camping, each with a brief explanation and setup notes.",
					"Edit recruitment messages in separate cards with Add/Delete controls and live byte counts. Valid edits save automatically; invalid drafts keep the last saved message without blocking other cards.",
					"Remember the last consumable's icon when food, water, Food Buffs or bandages run out, including after reloads, without keeping empty items usable.",
					"Copy or move selected character macros to Shared, preserving action-bar placements and native click bindings when moving.",
					"Add configurable shared Best Food and Best Water macros with draggable Blizzard action-bar entries and smart tooltips. Selection uses a verified 136-item Forever catalogue; unknown food and drink is reported and skipped. Managed item-use lines update outside combat. Recover unchanged Shared macro blocks when local ownership data is missing; edited or duplicate blocks remain untouched.",
					"Add /fmm-smart-tooltip for inventory-aware native action-bar icons, tooltips and counts, honoring form/modifier conditions and spell display. Resolved legacy macro actions require unique names.",
					"Add a separate Spec / Gear Titan entry and /fmm-spec-swap to toggle Primary and Secondary talent groups with optional per-character equipment-set mappings. Show the current group and actually equipped sets. Equip mapped gear only after a matching addon-initiated switch completes; manual talent changes leave gear untouched by the addon.",
					"Add opt-in, success-only /fmmannounce <spell> macro announcements with captured cast targets, account-wide Blizzard Settings, group routing, local preview, and an explicit best-effort SAY fallback.",
					"Add General, Class Specific, and Professions tabs with a player-class selector, all 730 attributed class macros, profession groups, and whole-macro or individual-line insertion into the native editor.",
					"Add a separate Food Buffs Titan entry with saved food priorities and xN (Y) [m:ss] or [No buff] status. Pick supported foods from inventory; counts include only selected foods, and timers track their granted Well Fed effects. Prevent consumption while a matching buff is active by default, with an option to allow intentional refreshes. Keep the countdown running in combat and show [Unavailable] when aura status cannot be read. Coalesce inventory and aura event bursts, ignoring unrelated item-data updates, while keeping clicks and configuration immediate. Existing Food and Water entries stay unchanged.",
				},
			},
			{
				title = "Patch Changes",
				entries = {
					"Rename the Titan entry to FMM Best Bandage to match FMM Food and FMM Water.",
					"Keep macro-picker icons visible when Forever Themes is active.",
					"Add a curated Eureka! + Heroic Strike sample under Custom > Warrior, with autoattack and a global spoken-error quiet window that ends one second after the last press.",
				},
			},
		},
	},
}
