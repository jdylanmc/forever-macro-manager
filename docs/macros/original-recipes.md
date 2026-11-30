# Original recipe coverage

These are independently authored MIT examples, not an import or translation of
the unlicensed [behavior inventory](https://github.com/Eightylol/Forever-Macros).
Inventory revision: [`7f9893e4bc954dc1b9fcaa5a498785678f7717f1`](https://github.com/Eightylol/Forever-Macros/tree/7f9893e4bc954dc1b9fcaa5a498785678f7717f1).
Only functional use cases were inventoried; no upstream macro text or creative
descriptions are retained here. Spell/item names and native commands identify
game mechanics, not a license grant from that repository.

**162 original cards cover 161 inventory locations:**
159 macro examples, the camping-basics guidance and the camp-items paragraph.
GENERAL: 14, DRUID: 19, HUNTER: 16, MAGE: 9, PALADIN: 14, PRIEST: 20, ROGUE: 15, SHAMAN: 9, WARLOCK: 12, WARRIOR: 27, Fishing: 2, Herbalism: 1, Camping: 4.

Authoritative editable data: `scripts/original-recipes.mjs`.
Run `npm run recipes:build` after edits; `npm run recipes:check` checks both
generated files. Source links below pin example locations, not copied text.
Each card's title identifies the behavior; its in-game description explains why,
target priority, setup and limitations. No class examples are combined.
The three camp-item cards intentionally share one inventory paragraph.
Camping basics are covered by the fire/rest card and camp-item limitations.

## Mechanics and limits

All originals fit **255 UTF-8 bytes before placeholder/localization edits**.
Recheck length after editing. Localize spell, item, rank and equipment-type
names; condition keywords stay English. Learn each selected spell/talent and
check your form bar: druid bear 1/cat 3 and warrior Battle 1/Defensive 2/Berserker 3
are assumptions, not discovered state. Conflicting modified keybinds can
intercept Shift/Ctrl/Alt. The first matching option wins even if its spell fails.
An empty/omitted target uses normal native targeting, not guaranteed self-cast.

Separate cast lines do not wait or bypass the global cooldown. Setup, equipment
changes and follow-up spells may need another press. No loops, delays, automated
loot/catches, aura/proc/cooldown inspection, protected popup clicks, secure-action
workarounds or new addon helpers are supplied. Click reticles, bobbers and dialogs
yourself. Pet Passive persists until you change it. Chat is intent, not cast
confirmation; `%t` expands only in native slash chat, not Lua strings. Explicit
whisper recipients and raid-warning permissions remain your responsibility;
no addon messaging or Lua automation example is claimed.

Primary implementation evidence:
[native slash handlers](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_ChatFrameBase/Shared/SlashCommands.lua)
delegate spell/item commands and unit selection to native secure parsing.
The [ordinary FOLLOW handler](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_ChatFrameBase/Shared/SlashCommands.lua#L908-L910)
instead receives a literal unit argument: the follow card uses `focus`, with
secure `/stopmacro` conditions guarding missing, nonfriendly or dead focus.
It does not pass bracket conditions to `/follow` or change the selected target.
The related native pet/equipment handlers establish user-initiated operations,
not automatic decisions. [Blizzard's camping guide](https://news.blizzard.com/en-us/article/24301516/gather-around-the-campfire-in-world-of-warcraft-forever)
documents campfire, features, capacity, resting and cooldowns.
[Official development notes](https://us.forums.blizzard.com/en/wow/t/2360696)
and Blizzard's [Druid/Hunter](https://news.blizzard.com/en-us/article/24301515/world-of-warcraft-forever-class-deep-dives-hunter-and-druid),
[Mage/Shaman](https://news.blizzard.com/en-us/article/24302097/world-of-warcraft-forever-class-deep-dives-mage-and-shaman),
[Paladin](https://news.blizzard.com/en-us/article/24302099/world-of-warcraft-forever-class-deep-dives-paladin)
and [Rogue/Warlock](https://news.blizzard.com/en-gb/article/24310968/world-of-warcraft-forever-class-deep-dives-rogue-and-warlock)
articles establish the cited Forever-specific spell names/mechanics.
The [Method feral guide](https://www.method.gg/wow-forever/class-guides/feral-tank-druid/interface-addons-and-macros)
also describes current-form re-shifting for roots/slows; confirm its behavior
and resource cost on your client before relying on that card.
The re-shift card uses `!` for a non-cancelling form cast, not a plain form
toggle or an explicit cancel-then-cast sequence. A [player report on Blizzard's
forums](https://us.forums.blizzard.com/en/wow/t/forever-powershifting-macro-action-bar-issue/2414314)
describes incorrect action-bar updates after `!Cat Form` re-shifts; that report
is a client-validation warning, not proof of compatibility or a resolved bug.
General syntax was also cross-checked against the
[community macro guide on Blizzard forums](https://us.forums.blizzard.com/en/wow/t/macros-essential-information/21139),
which spans versions and is not Forever certification.

Source review and mocked insertion tests are **not live-client compatibility
proof**. In particular cursor placement, Eagle Eye repeat-view behavior, pet
autocast ranks, re-shifting, equipment-set restoration and lure timing need manual checking.
No game was installed or driven. Existing imported cards retain their separate
attribution and compatibility limits; these originals do not certify them.
The inventory's Tanning Rack requirement is guidance, not an additional macro;
none of these cards activates that item or claims to bypass its requirements.

## Complete behavior-to-card mapping

| Inventory example | Tab / group | Original card (behavior) |
| --- | --- | --- |
| [L102](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L102) | General | `general-party-control-notice` — Party control notice |
| [L129](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L129) | Class Specific / DRUID | `druid-bear-stun-preparation` — Bear stun preparation |
| [L141](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L141) | Class Specific / DRUID | `druid-keep-cat-active` — Keep Cat active |
| [L152](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L152) | Class Specific / DRUID | `druid-deliberate-feral-re-shift` — Deliberate feral re-shift |
| [L163](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L163) | Class Specific / DRUID | `druid-feral-gap-closer` — Feral gap closer |
| [L174](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L174) | Class Specific / DRUID | `druid-bear-mouseover-taunt` — Bear mouseover taunt |
| [L185](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L185) | Class Specific / DRUID | `druid-directed-entangling-roots` — Directed Entangling Roots |
| [L196](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L196) | Class Specific / DRUID | `druid-directed-hibernate` — Directed Hibernate |
| [L207](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L207) | Class Specific / DRUID | `druid-support-innervate` — Support: Innervate |
| [L218](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L218) | Class Specific / DRUID | `druid-support-healing-touch` — Support: Healing Touch |
| [L229](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L229) | Class Specific / DRUID | `druid-support-rejuvenation` — Support: Rejuvenation |
| [L240](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L240) | Class Specific / DRUID | `druid-support-regrowth` — Support: Regrowth |
| [L251](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L251) | Class Specific / DRUID | `druid-choose-a-nature-buff` — Choose a nature buff |
| [L262](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L262) | Class Specific / DRUID | `druid-cat-stun-or-bleed` — Cat stun or bleed |
| [L273](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L273) | Class Specific / DRUID | `druid-cat-ambush-or-rear-attack` — Cat ambush or rear attack |
| [L284](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L284) | Class Specific / DRUID | `druid-cat-attack-or-talent` — Cat attack or talent |
| [L296](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L296) | Class Specific / DRUID | `druid-prepare-cat-stealth` — Prepare cat stealth |
| [L308](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L308) | Class Specific / DRUID | `druid-prepare-cat-sprint` — Prepare cat sprint |
| [L320](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L320) | Class Specific / DRUID | `druid-resurrection-by-combat-state` — Resurrection by combat state |
| [L331](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L331) | Class Specific / DRUID | `druid-environment-travel-choice` — Environment travel choice |
| [L357](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L357) | Class Specific / HUNTER | `hunter-ranged-pressure-aimed-shot` — Ranged pressure: Aimed Shot |
| [L369](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L369) | Class Specific / HUNTER | `hunter-ranged-pressure-arcane-shot` — Ranged pressure: Arcane Shot |
| [L381](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L381) | Class Specific / HUNTER | `hunter-ranged-pressure-serpent-sting` — Ranged pressure: Serpent Sting |
| [L393](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L393) | Class Specific / HUNTER | `hunter-keep-ranged-fire-active` — Keep ranged fire active |
| [L404](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L404) | Class Specific / HUNTER | `hunter-mark-and-commit-pet` — Mark and commit pet |
| [L416](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L416) | Class Specific / HUNTER | `hunter-disengage-attacks-feign-death` — Disengage attacks: Feign Death |
| [L431](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L431) | Class Specific / HUNTER | `hunter-disengage-attacks-scatter-shot` — Disengage attacks: Scatter Shot |
| [L446](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L446) | Class Specific / HUNTER | `hunter-disengage-attacks-freezing-trap` — Disengage attacks: Freezing Trap |
| [L461](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L461) | Class Specific / HUNTER | `hunter-choose-a-hunter-aspect` — Choose a hunter aspect |
| [L472](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L472) | Class Specific / HUNTER | `hunter-drop-travel-aspects` — Drop travel aspects |
| [L483](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L483) | Class Specific / HUNTER | `hunter-pet-recovery-choice` — Pet recovery choice |
| [L494](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L494) | Class Specific / HUNTER | `hunter-send-pet-or-bring-it-back` — Send pet or bring it back |
| [L507](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L507) | Class Specific / HUNTER | `hunter-explicit-pet-taunt-autocast` — Explicit pet taunt autocast |
| [L519](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L519) | Class Specific / HUNTER | `hunter-continue-remote-scouting` — Continue remote scouting |
| [L530](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L530) | Class Specific / HUNTER | `hunter-feed-a-living-pet` — Feed a living pet |
| [L542](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L542) | Class Specific / HUNTER | `hunter-choose-a-melee-response` — Choose a melee response |
| [L568](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L568) | Class Specific / MAGE | `mage-channel-safe-arcane-blast` — Channel-safe Arcane Blast |
| [L579](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L579) | Class Specific / MAGE | `mage-choose-conjured-supplies` — Choose conjured supplies |
| [L590](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L590) | Class Specific / MAGE | `mage-break-casting-for-blink` — Break casting for Blink |
| [L602](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L602) | Class Specific / MAGE | `mage-directed-counterspell` — Directed Counterspell |
| [L614](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L614) | Class Specific / MAGE | `mage-channel-safe-evocation` — Channel-safe Evocation |
| [L625](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L625) | Class Specific / MAGE | `mage-controlled-ice-block-release` — Controlled Ice Block release |
| [L639](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L639) | Class Specific / MAGE | `mage-directed-polymorph` — Directed Polymorph |
| [L650](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L650) | Class Specific / MAGE | `mage-choose-frostbolt-rank` — Choose Frostbolt rank |
| [L661](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L661) | Class Specific / MAGE | `mage-support-remove-lesser-curse` — Support: Remove Lesser Curse |
| [L686](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L686) | Class Specific / PALADIN | `paladin-controlled-divine-shield-release` — Controlled Divine Shield release |
| [L700](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L700) | Class Specific / PALADIN | `paladin-support-cleanse` — Support: Cleanse |
| [L711](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L711) | Class Specific / PALADIN | `paladin-support-blessing-of-freedom` — Support: Blessing of Freedom |
| [L722](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L722) | Class Specific / PALADIN | `paladin-support-blessing-of-protection` — Support: Blessing of Protection |
| [L733](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L733) | Class Specific / PALADIN | `paladin-support-holy-light` — Support: Holy Light |
| [L744](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L744) | Class Specific / PALADIN | `paladin-support-flash-of-light` — Support: Flash of Light |
| [L755](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L755) | Class Specific / PALADIN | `paladin-support-lay-on-hands` — Support: Lay on Hands |
| [L766](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L766) | Class Specific / PALADIN | `paladin-directed-hammer-of-justice` — Directed Hammer of Justice |
| [L777](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L777) | Class Specific / PALADIN | `paladin-attack-with-holy-strike` — Attack with Holy Strike |
| [L789](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L789) | Class Specific / PALADIN | `paladin-vigil-on-a-friendly-focus` — Vigil on a friendly focus |
| [L800](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L800) | Class Specific / PALADIN | `paladin-flexible-holy-shock` — Flexible Holy Shock |
| [L811](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L811) | Class Specific / PALADIN | `paladin-weapon-based-seal-selection` — Weapon-based seal selection |
| [L822](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L822) | Class Specific / PALADIN | `paladin-prepare-a-fury-judgement` — Prepare a Fury judgement |
| [L833](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L833) | Class Specific / PALADIN | `paladin-favor-then-directed-heal` — Favor then directed heal |
| [L860](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L860) | Class Specific / PRIEST | `priest-support-binding-heal` — Support: Binding Heal |
| [L871](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L871) | Class Specific / PRIEST | `priest-support-flash-heal` — Support: Flash Heal |
| [L882](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L882) | Class Specific / PRIEST | `priest-target-chooses-damage-or-heal` — Target chooses damage or heal |
| [L893](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L893) | Class Specific / PRIEST | `priest-deliberate-priest-spell-choices` — Deliberate priest spell choices |
| [L904](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L904) | Class Specific / PRIEST | `priest-support-greater-heal` — Support: Greater Heal |
| [L915](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L915) | Class Specific / PRIEST | `priest-support-power-word-shield` — Support: Power Word: Shield |
| [L926](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L926) | Class Specific / PRIEST | `priest-support-prayer-of-mending` — Support: Prayer of Mending |
| [L937](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L937) | Class Specific / PRIEST | `priest-support-renew` — Support: Renew |
| [L948](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L948) | Class Specific / PRIEST | `priest-support-abolish-disease` — Support: Abolish Disease |
| [L959](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L959) | Class Specific / PRIEST | `priest-defensive-dispel-with-focus` — Defensive dispel with focus |
| [L970](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L970) | Class Specific / PRIEST | `priest-support-power-infusion` — Support: Power Infusion |
| [L981](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L981) | Class Specific / PRIEST | `priest-support-prayer-of-healing` — Support: Prayer of Healing |
| [L992](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L992) | Class Specific / PRIEST | `priest-channel-safe-mind-flay` — Channel-safe Mind Flay |
| [L1003](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1003) | Class Specific / PRIEST | `priest-keep-shadow-form-active` — Keep shadow form active |
| [L1014](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1014) | Class Specific / PRIEST | `priest-directed-shadow-word-death` — Directed Shadow Word: Death |
| [L1025](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1025) | Class Specific / PRIEST | `priest-directed-shadow-word-pain` — Directed Shadow Word: Pain |
| [L1036](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1036) | Class Specific / PRIEST | `priest-directed-silence` — Directed Silence |
| [L1047](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1047) | Class Specific / PRIEST | `priest-keep-wand-firing` — Keep wand firing |
| [L1058](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1058) | Class Specific / PRIEST | `priest-support-fear-ward` — Support: Fear Ward |
| [L1069](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1069) | Class Specific / PRIEST | `priest-channel-safe-dual-purpose-penance` — Channel-safe dual-purpose Penance |
| [L1094](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1094) | Class Specific / ROGUE | `rogue-attack-with-backstab` — Attack with Backstab |
| [L1106](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1106) | Class Specific / ROGUE | `rogue-attack-with-sinister-strike` — Attack with Sinister Strike |
| [L1118](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1118) | Class Specific / ROGUE | `rogue-choose-shank-outside-stealth` — Choose Shank outside stealth |
| [L1130](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1130) | Class Specific / ROGUE | `rogue-directed-blind` — Directed Blind |
| [L1141](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1141) | Class Specific / ROGUE | `rogue-prepare-a-stealth-stun` — Prepare a stealth stun |
| [L1154](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1154) | Class Specific / ROGUE | `rogue-vanish-without-melee` — Vanish without melee |
| [L1166](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1166) | Class Specific / ROGUE | `rogue-directed-kick` — Directed Kick |
| [L1177](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1177) | Class Specific / ROGUE | `rogue-choose-distract-placement` — Choose Distract placement |
| [L1188](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1188) | Class Specific / ROGUE | `rogue-pick-a-pocket-deliberately` — Pick a pocket deliberately |
| [L1199](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1199) | Class Specific / ROGUE | `rogue-pocket-before-opener` — Pocket before opener |
| [L1213](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1213) | Class Specific / ROGUE | `rogue-choose-a-poison-hand` — Choose a poison hand |
| [L1225](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1225) | Class Specific / ROGUE | `rogue-choose-riposte-deliberately` — Choose Riposte deliberately |
| [L1237](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1237) | Class Specific / ROGUE | `rogue-directed-sap` — Directed Sap |
| [L1248](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1248) | Class Specific / ROGUE | `rogue-explicit-stealth-exit` — Explicit stealth exit |
| [L1261](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1261) | Class Specific / ROGUE | `rogue-pointer-gouge` — Pointer Gouge |
| [L1286](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1286) | Class Specific / SHAMAN | `shaman-select-a-configured-totem-set` — Select a configured totem set |
| [L1297](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1297) | Class Specific / SHAMAN | `shaman-support-chain-heal` — Support: Chain Heal |
| [L1308](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1308) | Class Specific / SHAMAN | `shaman-support-healing-wave` — Support: Healing Wave |
| [L1319](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1319) | Class Specific / SHAMAN | `shaman-support-lesser-healing-wave` — Support: Lesser Healing Wave |
| [L1330](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1330) | Class Specific / SHAMAN | `shaman-directed-earth-shock` — Directed Earth Shock |
| [L1342](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1342) | Class Specific / SHAMAN | `shaman-swiftness-then-heal` — Swiftness then heal |
| [L1355](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1355) | Class Specific / SHAMAN | `shaman-select-poison-or-disease-cure` — Select poison or disease cure |
| [L1366](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1366) | Class Specific / SHAMAN | `shaman-offensive-pointer-dispel` — Offensive pointer dispel |
| [L1377](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1377) | Class Specific / SHAMAN | `shaman-support-riptide` — Support: Riptide |
| [L1403](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1403) | Class Specific / WARLOCK | `warlock-directed-banish` — Directed Banish |
| [L1414](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1414) | Class Specific / WARLOCK | `warlock-directed-corruption` — Directed Corruption |
| [L1425](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1425) | Class Specific / WARLOCK | `warlock-directed-fear` — Directed Fear |
| [L1436](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1436) | Class Specific / WARLOCK | `warlock-channel-safe-drain-life` — Channel-safe Drain Life |
| [L1447](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1447) | Class Specific / WARLOCK | `warlock-prepare-a-quick-demon-summon` — Prepare a quick demon summon |
| [L1459](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1459) | Class Specific / WARLOCK | `warlock-manual-felhunter-dispel` — Manual Felhunter dispel |
| [L1470](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1470) | Class Specific / WARLOCK | `warlock-directed-spell-lock` — Directed Spell Lock |
| [L1481](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1481) | Class Specific / WARLOCK | `warlock-pointer-shadow-bolt` — Pointer Shadow Bolt |
| [L1492](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1492) | Class Specific / WARLOCK | `warlock-use-a-prepared-soulstone` — Use a prepared soulstone |
| [L1503](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1503) | Class Specific / WARLOCK | `warlock-recall-demon-for-seduction` — Recall demon for Seduction |
| [L1516](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1516) | Class Specific / WARLOCK | `warlock-pointer-bane-of-agony` — Pointer Bane of Agony |
| [L1527](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1527) | Class Specific / WARLOCK | `warlock-pointer-curse-of-the-elements` — Pointer Curse of the Elements |
| [L1552](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1552) | Class Specific / WARRIOR | `warrior-attack-with-victory-rush` — Attack with Victory Rush |
| [L1564](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1564) | Class Specific / WARRIOR | `warrior-attack-with-bloodthirst` — Attack with Bloodthirst |
| [L1576](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1576) | Class Specific / WARRIOR | `warrior-attack-with-cleave` — Attack with Cleave |
| [L1588](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1588) | Class Specific / WARRIOR | `warrior-attack-with-heroic-strike` — Attack with Heroic Strike |
| [L1600](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1600) | Class Specific / WARRIOR | `warrior-attack-with-mortal-strike` — Attack with Mortal Strike |
| [L1612](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1612) | Class Specific / WARRIOR | `warrior-attack-with-sunder-armor` — Attack with Sunder Armor |
| [L1624](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1624) | Class Specific / WARRIOR | `warrior-switch-battle-and-defensive` — Switch Battle and Defensive |
| [L1635](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1635) | Class Specific / WARRIOR | `warrior-prepare-charge` — Prepare Charge |
| [L1647](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1647) | Class Specific / WARRIOR | `warrior-prepare-overpower` — Prepare Overpower |
| [L1659](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1659) | Class Specific / WARRIOR | `warrior-prepare-directed-disarm` — Prepare directed Disarm |
| [L1671](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1671) | Class Specific / WARRIOR | `warrior-prepare-intercept` — Prepare Intercept |
| [L1683](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1683) | Class Specific / WARRIOR | `warrior-prepare-berserker-rage` — Prepare Berserker Rage |
| [L1695](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1695) | Class Specific / WARRIOR | `warrior-prepare-mocking-blow` — Prepare Mocking Blow |
| [L1707](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1707) | Class Specific / WARRIOR | `warrior-prepare-revenge` — Prepare Revenge |
| [L1719](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1719) | Class Specific / WARRIOR | `warrior-prepare-whirlwind` — Prepare Whirlwind |
| [L1731](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1731) | Class Specific / WARRIOR | `warrior-prepare-sweeping-strikes` — Prepare Sweeping Strikes |
| [L1743](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1743) | Class Specific / WARRIOR | `warrior-prepare-retaliation` — Prepare Retaliation |
| [L1755](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1755) | Class Specific / WARRIOR | `warrior-leave-restricted-stance-hamstring` — Leave restricted stance: Hamstring |
| [L1767](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1767) | Class Specific / WARRIOR | `warrior-leave-restricted-stance-execute` — Leave restricted stance: Execute |
| [L1779](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1779) | Class Specific / WARRIOR | `warrior-leave-restricted-stance-rend` — Leave restricted stance: Rend |
| [L1791](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1791) | Class Specific / WARRIOR | `warrior-prepare-a-focus-interrupt` — Prepare a focus interrupt |
| [L1803](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1803) | Class Specific / WARRIOR | `warrior-equip-a-defensive-pair` — Equip a defensive pair |
| [L1815](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1815) | Class Specific / WARRIOR | `warrior-equip-a-two-hander` — Equip a two-hander |
| [L1825](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1825) | Class Specific / WARRIOR | `warrior-choose-shield-defense` — Choose shield defense |
| [L1836](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1836) | Class Specific / WARRIOR | `warrior-directed-shield-interrupt` — Directed shield interrupt |
| [L1847](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1847) | Class Specific / WARRIOR | `warrior-stop-melee-for-fear` — Stop melee for fear |
| [L1859](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1859) | Class Specific / WARRIOR | `warrior-defensive-pointer-taunt` — Defensive pointer taunt |
| [L1882](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1882) | General | `general-use-the-equipped-ranged-weapon` — Use the equipped ranged weapon |
| [L1895](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1895) | General | `general-remember-or-clear-a-unit` — Remember or clear a unit |
| [L1907](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1907) | General | `general-take-the-focus-target` — Take the focus target |
| [L1919](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1919) | General | `general-place-or-retrieve-a-pet` — Place or retrieve a pet |
| [L1935](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1935) | General | `general-bring-pet-home-now` — Bring pet home now |
| [L1946](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1946) | General | `general-choose-an-equipped-trinket` — Choose an equipped trinket |
| [L1957](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1957) | General | `general-prepare-a-trinket-pair` — Prepare a trinket pair |
| [L1969](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1969) | General | `general-stop-player-actions` — Stop player actions |
| [L1980](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1980) | General | `general-select-recovery-supplies` — Select recovery supplies |
| [L1992](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L1992) | General | `general-directed-bandaging` — Directed bandaging |
| [L2003](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L2003) | General | `general-ask-the-group-to-prepare` — Ask the group to prepare |
| [L2013](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L2013) | General | `general-follow-a-chosen-ally` — Follow a chosen ally |
| [L2023](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L2023) | General | `general-remove-your-attack-protection` — Remove your attack protection |
| [L2047](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L2047) | Professions / Fishing | `fishing-fishing-gear-and-return-set` — Fishing gear and return set |
| [L2065](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L2065) | Professions / Herbalism | `herbalism-choose-gathering-tracking` — Choose gathering tracking |
| [L2076](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L2076) | Professions / Fishing | `fishing-prepare-a-pole-lure` — Prepare a pole lure |
| [L2099](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L2099), [L2093](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L2093) | Professions / Camping | `camping-build-a-fire-or-sit` — Build a fire or sit |
| [L2113](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L2113) | Professions / Camping | `camping-place-reagent-bot` — Place Reagent Bot |
| [L2113](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L2113) | Professions / Camping | `camping-place-camp-tent` — Place Camp Tent |
| [L2113](https://github.com/Eightylol/Forever-Macros/blob/7f9893e4bc954dc1b9fcaa5a498785678f7717f1/README.md#L2113) | Professions / Camping | `camping-place-mana-well` — Place Mana Well |
