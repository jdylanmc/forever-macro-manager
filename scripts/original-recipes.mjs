// Original examples built from native command mechanics, not upstream macro text.
export const source = {
  repository: 'https://github.com/Eightylol/Forever-Macros',
  commit: '7f9893e4bc954dc1b9fcaa5a498785678f7717f1',
};

const recipes = [];
const friendly = '[@mouseover,nodead,help][nodead,help][@player]';
const hostile = '[@mouseover,nodead,harm][@focus,nodead,harm][nodead,harm]';
const enemy = '[@mouseover,nodead,harm][nodead,harm]';
const cast = (spell, options = '') => `/cast ${options}${options ? ' ' : ''}${spell}`;
const macro = (...lines) => (lines[0].startsWith('#showtooltip') ? lines : ['#showtooltip', ...lines]).join('\n');
const idFor = (group, title) => `${group}-${title}`.toLowerCase()
  .replace(/[^a-z0-9]+/g, '-').replace(/-$/, '');

function add(group, line, title, description, ...lines) {
  recipes.push({ id: idFor(group, title), group, line, title, description, body: macro(...lines) });
}
function choice(group, line, title, description, options) {
  add(group, line, title, description, `#showtooltip ${options}`, `/cast ${options}`);
}
function heal(group, line, spell, note = '') {
  add(group, line, `Support: ${spell}`,
    `Use ${spell} on a living friendly mouseover, then friendly target, otherwise yourself; keep your enemy selected. ${note}`.trim(),
    cast(spell, friendly));
}
function control(group, line, spell, note = '', stop = false) {
  add(group, line, `Directed ${spell}`,
    `Send ${spell} to a living enemy under the pointer, then enemy focus, then target without retargeting. ${note}`.trim(),
    ...(stop ? ['/stopcasting'] : []), cast(spell, hostile));
}
function channel(group, line, spell) {
  add(group, line, `Channel-safe ${spell}`,
    `Attempt ${spell} only when not channeling, so repeated presses leave a channel alone. This protects every channel, not only this spell.`,
    cast(spell, '[nochanneling]'));
}
function melee(group, line, spell, stealth = false, note = '') {
  add(group, line, `Attack with ${spell}`,
    `Start melee against a living enemy${stealth ? ' only outside stealth' : ''}, then attempt ${spell}. Autoattack can start even when the ability is unavailable; normal resource, weapon and activation requirements apply. ${note}`.trim(),
    `/startattack [${stealth ? 'nostealth,' : ''}nodead,harm]`, cast(spell, '[nodead,harm]'));
}
function stance(line, spell, index, name, note = '') {
  add('WARRIOR', line, `Prepare ${spell}`,
    `Select ${name}, then attempt ${spell}. Stance changes can cost Rage and require another press after the global cooldown. ${note}`.trim(),
    cast(name, `[noform:${index}]`), cast(spell, `[form:${index}]`));
}

add('GENERAL', 102, 'Party control notice',
  'Tell party chat which selected target you intend to control, so allies can avoid it. This is intent, not cast success; mouseover and focus are not substituted.',
  '/party Holding %t for control; choose another target.');

add('DRUID', 129, 'Bear stun preparation',
  'Enter bear to make Bash available; press again after shifting if needed. Verify bear index 1 and replace Dire Bear Form with your learned Bear Form name.',
  cast('Dire Bear Form', '[noform:1]'), cast('Bash', '[form:1]'));
add('DRUID', 141, 'Keep Cat active',
  'Enter Cat Form without toggling it off on repeated presses; useful for a dedicated form key. Shifting costs and restrictions still apply.',
  cast('!Cat Form'));
choice('DRUID', 152, 'Deliberate feral re-shift',
  'Request a non-cancelling re-cast of your current bear or cat form to clear removable movement impairments. Verify bear 1/cat 3, your learned bear name, re-shift behavior and action bars in your client. Each press can spend shifting resources; no action outside those forms.',
  '[form:3] !Cat Form; [form:1] !Dire Bear Form');
add('DRUID', 163, 'Feral gap closer',
  'Charge a living mouseover enemy or target without leaving bear/cat. Requires the talent, bear 1/cat 3 and the correct learned Feral Charge name; the cat variant is not a bear interrupt.',
  cast('Feral Charge', '[form:1/3,@mouseover,nodead,harm][form:1/3,nodead,harm]'));
add('DRUID', 174, 'Bear mouseover taunt',
  'Use Growl on a living mouseover enemy or target while in bear index 1, avoiding a target switch. It does not shift for you.',
  cast('Growl', '[form:1,@mouseover,nodead,harm][form:1,nodead,harm]'));
control('DRUID', 185, 'Entangling Roots', 'No melee-start command, to avoid breaking control.');
control('DRUID', 196, 'Hibernate', 'Creature-type restrictions still apply.');
heal('DRUID', 207, 'Innervate', 'Requires its learned spell and normal cooldown.');
heal('DRUID', 218, 'Healing Touch');
heal('DRUID', 229, 'Rejuvenation');
heal('DRUID', 240, 'Regrowth');
choice('DRUID', 251, 'Choose a nature buff',
  'Normal selects Mark of the Wild; Shift selects Gift of the Wild; Ctrl selects Thorns (wins over Shift). Uses normal target/self-cast settings, not a buff cycle; learn each spell and carry reagents.',
  '[mod:ctrl] Thorns; [mod:shift] Gift of the Wild; Mark of the Wild');
choice('DRUID', 262, 'Cat stun or bleed',
  'Prowl selects Pounce; otherwise use Rake. Stay in Cat Form and satisfy position requirements. No startattack before the opener; Shadowmeld alone is not Prowl.',
  '[stealth] Pounce; Rake');
choice('DRUID', 273, 'Cat ambush or rear attack',
  'Prowl selects Ravage; otherwise use Shred, without an autoattack command before the opener. Requires Cat Form, weapons/resources and position; Shadowmeld alone does not grant the opener.',
  '[stealth] Ravage; Shred');
add('DRUID', 284, 'Cat attack or talent',
  'Normal starts melee and uses Shred; Shift attempts learned Shifting Power instead. Use in Cat Form. Shift does not start melee or stop melee already running; Shred still needs position and resources.',
  '/startattack [nomod:shift,nodead,harm]', cast('Shifting Power; [nodead,harm] Shred', '[mod:shift]'));
add('DRUID', 296, 'Prepare cat stealth',
  'Enter Cat Form, then press again after the global cooldown for Prowl out of combat. Verify cat index 3. Repeated presses preserve form and stealth.',
  cast('Cat Form', '[noform:3]'), cast('!Prowl', '[form:3,nocombat]'));
add('DRUID', 308, 'Prepare cat sprint',
  'Enter Cat Form, then attempt Dash; another press may be needed after shifting. Verify cat index 3. Does not bypass Dash cooldown or shifting costs.',
  cast('Cat Form', '[noform:3]'), cast('Dash', '[form:3]'));
add('DRUID', 320, 'Resurrection by combat state',
  'Resurrect a dead friendly mouseover or target: Rebirth in combat, Revive outside combat. Rebirth still needs a reagent and cooldown; no living/enemy fallback.',
  cast('Rebirth; [@mouseover,dead,help][dead,help] Revive', '[combat,@mouseover,dead,help][combat,dead,help]'));
choice('DRUID', 331, 'Environment travel choice',
  'Choose Aquatic Form when swimming, Travel Form outdoors, otherwise Cat Form. Repeated presses do not toggle off. Learn all chosen forms; no fallback if the matching form is unavailable.',
  '[swimming] !Aquatic Form; [outdoors] !Travel Form; !Cat Form');

for (const [line, spell] of [[357, 'Aimed Shot'], [369, 'Arcane Shot'], [381, 'Serpent Sting']]) {
  add('HUNTER', line, `Ranged pressure: ${spell}`,
    `Begin Auto Shot and attempt ${spell} against a living enemy. Repeated presses do not toggle Auto Shot off; range, movement and learned talent requirements still apply.`,
    cast('!Auto Shot', '[nodead,harm]'), cast(spell, '[nodead,harm]'));
}
add('HUNTER', 393, 'Keep ranged fire active',
  'Begin Auto Shot on a living enemy without toggling it off on repeat presses. Range, weapon and ammunition requirements still apply.',
  cast('!Auto Shot', '[nodead,harm]'));
add('HUNTER', 404, 'Mark and commit pet',
  'Mark your living enemy and send the pet immediately. This starts a pull even if marking fails; use a plain mark button when preparing a target.',
  '/petattack [nodead,harm]', cast("Hunter's Mark", '[nodead,harm]'));
for (const [line, spell, note] of [
  [416, 'Feign Death', 'This attempts a defensive reset, not a guaranteed escape.'],
  [431, 'Scatter Shot', 'Use the learned talent on your enemy; existing damage-over-time effects can still break control.'],
  [446, 'Freezing Trap', 'Places at your feet, not the mouse; existing damage-over-time effects can break the freeze.'],
]) {
  add('HUNTER', line, `Disengage attacks: ${spell}`,
    `Stop casting and attacking, set the pet Passive and recall it before ${spell}. Restore pet behavior yourself afterward. ${note}`,
    '/stopattack', '/stopcasting', '/petfollow', '/petpassive',
    cast(spell, spell === 'Scatter Shot' ? '[nodead,harm]' : ''));
}
choice('HUNTER', 461, 'Choose a hunter aspect',
  'Normal selects Hawk, Shift Cheetah, Ctrl Monkey (Ctrl wins). Keeps an already active chosen aspect. Learn the selected aspect; modifiers do not bypass restrictions.',
  '[mod:ctrl] !Aspect of the Monkey; [mod:shift] !Aspect of the Cheetah; !Aspect of the Hawk');
add('HUNTER', 472, 'Drop travel aspects',
  'Remove your own Pack and Cheetah before danger without replacing the aspect. Does not remove a daze already applied or another hunter\'s aura.',
  '/cancelaura Aspect of the Pack', '/cancelaura Aspect of the Cheetah');
add('HUNTER', 483, 'Pet recovery choice',
  'Revive a visible dead pet, call an absent pet, or mend a living one. Shift forces Revive for a dead/despawned pet the client does not expose; revival is not automatic.',
  cast('Revive Pet; [nopet] Call Pet; [@pet,nodead,exists] Mend Pet', '[mod:shift][@pet,dead]'));
add('HUNTER', 494, 'Send pet or bring it back',
  'Normal attacks a living hostile mouseover, otherwise target. Shift puts the pet on Passive and recalls it even with an enemy selected; restore its behavior yourself.',
  '/petpassive [mod:shift]', '/petfollow [mod:shift]',
  '/petattack [nomod:shift,@mouseover,nodead,harm][nomod:shift,nodead,harm]');
add('HUNTER', 507, 'Explicit pet taunt autocast',
  'Normal enables Growl autocast; Shift disables it to leave threat to another tank. Requires a pet with Growl; check its pet-bar indicator and use a rank name if required. Does not choose an attack target.',
  '/petautocastoff [mod:shift] Growl', '/petautocaston [nomod:shift] Growl');
add('HUNTER', 519, 'Continue remote scouting',
  'Attempt Eagle Eye without toggling the scouting view off. Select every ground destination yourself; zone/loading limits remain. Verify repeat-view behavior in your client.',
  cast('!Eagle Eye'));
add('HUNTER', 530, 'Feed a living pet',
  'Out of combat, select Feed Pet and use PET FOOD from your bags. Replace PET FOOD with diet-compatible food and learn Feed Pet. No automatic food search or happiness check.',
  cast('Feed Pet', '[@pet,nodead,exists,nocombat]'), '/use [@pet,nodead,exists,nocombat] PET FOOD');
add('HUNTER', 542, 'Choose a melee response',
  'Normal chooses Raptor Strike; Shift chooses Mongoose Bite, then starts melee on your living enemy. You choose the ability; it does not detect procs or substitute a usable attack.',
  cast('Mongoose Bite; Raptor Strike', '[mod:shift]'), '/startattack [nodead,harm]');

channel('MAGE', 568, 'Arcane Blast');
choice('MAGE', 579, 'Choose conjured supplies',
  'Normal makes water; Shift makes food. Use the learned names/ranks. Each press chooses one spell, not an automatic stack of supplies.',
  '[mod:shift] Conjure Food; Conjure Water');
add('MAGE', 590, 'Break casting for Blink',
  'Stop your current cast or channel before attempting Blink for urgent movement. Cooldown and movement restrictions remain; it does not remove Ice Block.',
  '/stopcasting', cast('Blink'));
control('MAGE', 602, 'Counterspell', 'Stops your cast/channel first for an urgent interrupt.', true);
channel('MAGE', 614, 'Evocation');
add('MAGE', 625, 'Controlled Ice Block release',
  'Normal stops casting and attempts Ice Block without toggling it off; Shift only cancels it. Releasing protection is deliberate and never recasts on that Shift press.',
  '/cancelaura [mod:shift] Ice Block', '/stopmacro [mod:shift]', '/stopcasting', cast('!Ice Block'));
control('MAGE', 639, 'Polymorph', 'No automatic attack before crowd control; creature restrictions apply.');
choice('MAGE', 650, 'Choose Frostbolt rank',
  'Normal selects the highest learned Frostbolt; Alt selects Rank 1 for a shorter utility cast. Localize both spell and rank text; the macro does not choose based on enemy health.',
  '[mod:alt] Frostbolt(Rank 1); Frostbolt');
heal('MAGE', 661, 'Remove Lesser Curse');

add('PALADIN', 686, 'Controlled Divine Shield release',
  'Normal stops casting and attempts Divine Shield. Shift only removes it, allowing a deliberate end to protection without immediate recast. Cooldown restrictions remain.',
  '/cancelaura [mod:shift] Divine Shield', '/stopmacro [mod:shift]', '/stopcasting', cast('Divine Shield'));
for (const [line, spell, note] of [
  [700, 'Cleanse', 'Choose dispels yourself; no debuff inspection.'],
  [711, 'Blessing of Freedom', 'Does not bypass immunities or cooldowns.'],
  [722, 'Blessing of Protection', 'Protection can transfer enemy attention to someone else; choose carefully.'],
  [733, 'Holy Light', 'Normal cast time and mana costs apply.'],
  [744, 'Flash of Light', 'Normal cast time and mana costs apply.'],
  [755, 'Lay on Hands', 'Keep its cooldown available for emergencies.'],
]) heal('PALADIN', line, spell, note);
control('PALADIN', 766, 'Hammer of Justice', 'Range and stun immunity still apply.');
melee('PALADIN', 777, 'Holy Strike');
add('PALADIN', 789, 'Vigil on a friendly focus',
  'Support a living friendly focus, otherwise friendly target, with learned Light\'s Vigil. Useful for a fixed ally; no enemy or automatic self fallback.',
  cast("Light's Vigil", '[@focus,nodead,help][nodead,help]'));
add('PALADIN', 800, 'Flexible Holy Shock',
  'Heal a living friendly mouseover or target; otherwise shock your living enemy target. Requires the talent; the chosen recipient is not changed by range/cooldown failure.',
  cast('Holy Shock', '[@mouseover,nodead,help][nodead,help][nodead,harm]'));
add('PALADIN', 811, 'Weapon-based seal selection',
  'Apply Seal of Fury for a one-handed weapon or Righteousness for a two-hander. Learn both and localize equipment types. Press after swapping gear; Judgement is separate and does not consume seals.',
  cast('Seal of Fury; [equipped:Two-Hand] Seal of Righteousness', '[equipped:One-Hand]'));
add('PALADIN', 822, 'Prepare a Fury judgement',
  'Shift applies Seal of Fury. Release Shift and press after the global cooldown to judge a living mouseover enemy or target. Judgement taunts only with Fury active; no aura detection.',
  cast('Seal of Fury; [@mouseover,nodead,harm][nodead,harm] Judgement', '[mod:shift]'));
add('PALADIN', 833, 'Favor then directed heal',
  'Attempt learned Divine Favor and Holy Light on a friendly mouseover, friendly target or yourself. Press again if the global cooldown blocks healing; it never schedules a heal.',
  cast('Divine Favor'), cast('Holy Light', friendly));

heal('PRIEST', 860, 'Binding Heal', 'Requires its talent.');
heal('PRIEST', 871, 'Flash Heal');
choice('PRIEST', 882, 'Target chooses damage or heal',
  'An enemy target selects Smite; otherwise attempt Flash Heal using normal target/self-cast settings. Useful for a shared key, not mouseover healing; it does not test spell usability.',
  '[harm] Smite; Flash Heal');
add('PRIEST', 893, 'Deliberate priest spell choices',
  'Ctrl selects Holy Fire on a living enemy; Shift without Ctrl selects Smite. No modifiers selects Flash Heal with normal targeting. Ctrl wins over Shift; Alt alone does nothing. Free conflicting key bindings first.',
  cast('Holy Fire; [mod:shift,nomod:ctrl,nodead,harm] Smite; [nomod] Flash Heal', '[mod:ctrl,nodead,harm]'));
for (const [line, spell, note] of [
  [904, 'Greater Heal', 'Normal cast and mana requirements apply.'],
  [915, 'Power Word: Shield', 'Aura restrictions still apply.'],
  [926, 'Prayer of Mending', 'Requires its talent.'],
  [937, 'Renew', 'Does not inspect existing auras.'],
  [948, 'Abolish Disease', 'Before learning it, replace the name with Cure Disease.'],
]) heal('PRIEST', line, spell, note);
add('PRIEST', 959, 'Defensive dispel with focus',
  'Dispel a living friendly mouseover, then friendly focus, target or yourself. Reserves this key for defensive dispels without changing your enemy target.',
  cast('Dispel Magic', '[@mouseover,nodead,help][@focus,nodead,help][nodead,help][@player]'));
heal('PRIEST', 970, 'Power Infusion', 'Requires its talent; select the recipient intentionally.');
heal('PRIEST', 981, 'Prayer of Healing', 'Affects the recipient\'s party, not automatically the entire raid.');
channel('PRIEST', 992, 'Mind Flay');
add('PRIEST', 1003, 'Keep shadow form active',
  'Enter Shadowform and preserve it on repeat presses. Useful for a dedicated form key; requires the learned talent and does not bypass form restrictions.',
  cast('!Shadowform'));
control('PRIEST', 1014, 'Shadow Word: Death', 'Backlash can kill you; this is not guaranteed crowd-control escape.');
control('PRIEST', 1025, 'Shadow Word: Pain', 'Check the recipient to avoid breaking crowd control.');
control('PRIEST', 1036, 'Silence', 'Requires the learned talent.');
add('PRIEST', 1047, 'Keep wand firing',
  'Start Shoot without toggling wand fire off on repeated presses. Equip a wand and meet range/target requirements.',
  cast('!Shoot', '[nodead,harm]'));
heal('PRIEST', 1058, 'Fear Ward', 'Requires the learned spell; no automatic fear detection.');
add('PRIEST', 1069, 'Channel-safe dual-purpose Penance',
  'Heal a living friendly mouseover or target, otherwise damage a living enemy target. Requires Penance; blocks new casts during any channel to avoid clipping it.',
  cast('Penance', '[nochanneling,@mouseover,nodead,help][nochanneling,nodead,help][nochanneling,nodead,harm]'));

melee('ROGUE', 1094, 'Backstab', true);
melee('ROGUE', 1106, 'Sinister Strike', true);
add('ROGUE', 1118, 'Choose Shank outside stealth',
  'Outside stealth, normal uses Sinister Strike and Shift uses learned Shank against a living enemy. Starts melee but never chooses by Energy or cooldown. Requires appropriate weapons; disabled while stealthed to preserve your opener.',
  '/stopmacro [stealth]', '/startattack [nodead,harm]', cast('Shank; [nodead,harm] Sinister Strike', '[mod:shift,nodead,harm]'));
control('ROGUE', 1130, 'Blind', 'No autoattack is started, to avoid breaking control.');
add('ROGUE', 1141, 'Prepare a stealth stun',
  'Dismount and enter Stealth out of combat, then press again when available for Cheap Shot on a living enemy. Does not grant combat stealth or bypass the global cooldown.',
  '/dismount', cast('!Stealth', '[nostealth,nocombat]'), cast('Cheap Shot', '[stealth,nodead,harm]'));
add('ROGUE', 1154, 'Vanish without melee',
  'Stop melee before attempting Vanish to reduce accidental stealth breaks. Use an opener separately; damage, resources and cooldowns can still prevent an escape.',
  '/stopattack', cast('Vanish'));
control('ROGUE', 1166, 'Kick', 'Friendly pointer/focus units cannot intercept this selection.');
add('ROGUE', 1177, 'Choose Distract placement',
  'Normal attempts Distract at cursor ground; Shift opens its aiming reticle. Place the pointer deliberately. Cursor support is client-dependent and unverified here; use Shift/manual placement if unavailable.',
  cast('Distract; [@cursor] Distract', '[mod:shift]'));
add('ROGUE', 1188, 'Pick a pocket deliberately',
  'Attempt Pick Pocket only while stealthed against your selected living enemy. Select a pickpocketable creature and loot manually; no retargeting or loot automation.',
  cast('Pick Pocket', '[stealth,nodead,harm]'));
add('ROGUE', 1199, 'Pocket before opener',
  'While stealthed, attempt Pick Pocket then Cheap Shot on your enemy. Enable Auto Loot and verify timing; there is no wait for loot. Use separate buttons if loot is missed. Replace Cheap Shot with Garrote/Ambush if desired; normal requirements remain.',
  cast('Pick Pocket', '[stealth,nodead,harm]'), cast('Cheap Shot', '[stealth,nodead,harm]'));
add('ROGUE', 1213, 'Choose a poison hand',
  'Replace POISON ITEM with the exact bag item/rank. Normal applies to main hand 16; Shift to off hand 17. Confirm replacement prompts yourself; no protected popup clicks.',
  '/use POISON ITEM', '/use [mod:shift] 17; 16');
add('ROGUE', 1225, 'Choose Riposte deliberately',
  'Normal uses Sinister Strike; Shift selects learned Riposte without cooldown fallback. Starts melee only outside stealth. Resources, proc and weapon requirements still apply.',
  '/startattack [nostealth,nodead,harm]', cast('Riposte; Sinister Strike', '[mod:shift]'));
control('ROGUE', 1237, 'Sap', 'Stealth and creature restrictions still apply; no autoattack starts.');
add('ROGUE', 1248, 'Explicit stealth exit',
  'Normal enters or preserves Stealth out of combat. Shift only cancels it, so leaving stealth cannot immediately re-enter it. Does not provide in-combat stealth.',
  '/cancelaura [mod:shift] Stealth', '/stopmacro [mod:shift]', cast('!Stealth', '[nocombat]'));
add('ROGUE', 1261, 'Pointer Gouge',
  'Gouge a living mouseover enemy or current enemy without retargeting. Facing and range still matter; no melee-start command before control.',
  cast('Gouge', enemy));

choice('SHAMAN', 1286, 'Select a configured totem set',
  'Normal summons Elements, Shift Spirits, Ctrl Ancestors (Ctrl wins). Configure unlocked sets in the totem interface first, then let casting finish. Unlearned sets do not fall back; recall totems separately.',
  '[mod:ctrl] Call of the Ancestors; [mod:shift] Call of the Spirits; Call of the Elements');
heal('SHAMAN', 1297, 'Chain Heal');
heal('SHAMAN', 1308, 'Healing Wave');
heal('SHAMAN', 1319, 'Lesser Healing Wave');
control('SHAMAN', 1330, 'Earth Shock', 'Stop your cast/channel first. Check learned rank interrupt effects and the shared shock cooldown.', true);
add('SHAMAN', 1342, 'Swiftness then heal',
  'Stop casting, attempt learned Nature\'s Swiftness, then heal a friendly mouseover, friendly target or yourself with Healing Wave. Press again if the global cooldown blocks the heal; no delayed action.',
  '/stopcasting', cast("Nature's Swiftness"), cast('Healing Wave', friendly));
add('SHAMAN', 1355, 'Select poison or disease cure',
  'Normal selects Cure Poison; Shift Cure Disease. Each uses a living friendly mouseover, then friendly target, then yourself. Choose the ailment type yourself; no debuff scanning or automatic substitution.',
  cast(`Cure Disease; ${friendly} Cure Poison`, '[mod:shift,@mouseover,nodead,help][mod:shift,nodead,help][mod:shift,@player]'));
add('SHAMAN', 1366, 'Offensive pointer dispel',
  'Purge a living mouseover enemy, otherwise current enemy, keeping your target selected. Does not inspect enemy buffs or decide whether a dispel is useful.',
  cast('Purge', enemy));
heal('SHAMAN', 1377, 'Riptide', 'Requires its learned Restoration talent; check your current spell tooltip for its healing effects.');

control('WARLOCK', 1403, 'Banish', 'Check creature eligibility and existing control.');
control('WARLOCK', 1414, 'Corruption', 'Choose carefully around crowd-controlled enemies.');
control('WARLOCK', 1425, 'Fear', 'No autoattack is started; fleeing enemies can attract adds.');
channel('WARLOCK', 1436, 'Drain Life');
add('WARLOCK', 1447, 'Prepare a quick demon summon',
  'Attempt learned Fel Domination then Summon Voidwalker. Carry summoning resources; another press may be needed after the global cooldown. Replace the summon with a learned demon if desired.',
  cast('Fel Domination'), cast('Summon Voidwalker'));
add('WARLOCK', 1459, 'Manual Felhunter dispel',
  'Shift forces Devour Magic on yourself; otherwise use a living friendly mouseover, friendly target or yourself. Requires a living Felhunter with the ability; disable its autocast to reserve cooldown and add a learned rank if required.',
  cast('Devour Magic', `[mod:shift,@player]${friendly}`));
control('WARLOCK', 1470, 'Spell Lock', 'Requires a living Felhunter with the ability. Disable pet-bar autocast to reserve the cooldown for manual interrupts.');
add('WARLOCK', 1481, 'Pointer Shadow Bolt',
  'Cast Shadow Bolt at a living mouseover enemy or current enemy without changing selection. Cast time, range and mana still apply.',
  cast('Shadow Bolt', enemy));
add('WARLOCK', 1492, 'Use a prepared soulstone',
  'Use SOULSTONE ITEM on a living friendly mouseover, friendly target or yourself. Create the stone first and replace the placeholder with its exact usable bag name; this does not create one.',
  `/use ${friendly} SOULSTONE ITEM`);
add('WARLOCK', 1503, 'Recall demon for Seduction',
  'Recall your pet on Passive before directing Seduction to a living enemy mouseover, focus or target. Requires a living Succubus with Seduction; do not send it to attack that controlled unit afterward.',
  '/petfollow', '/petpassive', cast('Seduction', hostile));
for (const [line, spell] of [[1516, 'Bane of Agony'], [1527, 'Curse of the Elements']]) {
  add('WARLOCK', line, `Pointer ${spell}`,
    `Apply ${spell} to a living mouseover enemy, otherwise current enemy without changing selection. Banes and utility curses are separate choices; this does not alternate them automatically.`,
    cast(spell, enemy));
}

for (const [line, spell] of [[1552, 'Victory Rush'], [1564, 'Bloodthirst'], [1576, 'Cleave'],
  [1588, 'Heroic Strike'], [1600, 'Mortal Strike'], [1612, 'Sunder Armor']]) {
  melee('WARRIOR', line, spell, false,
    spell === 'Victory Rush' ? 'Needs a qualifying kill; keep this key separate to choose when to spend its heal.' : '');
}
add('WARRIOR', 1624, 'Switch Battle and Defensive',
  'Battle index 1 selects Defensive; any other stance selects Battle. Useful for a stance-only key: it casts no follow-up attack, and the change can affect Rage.',
  cast('Defensive Stance; Battle Stance', '[form:1]'));
stance(1635, 'Charge', 1, 'Battle Stance', 'Charge still needs its normal combat and range conditions.');
stance(1647, 'Overpower', 1, 'Battle Stance', 'Its activation requirement still applies.');
add('WARRIOR', 1659, 'Prepare directed Disarm',
  'Enter Defensive Stance index 2, then Disarm a living enemy mouseover or target. Press again after the global cooldown if needed; stance changes can affect Rage, and range/immunity still apply.',
  cast('Defensive Stance', '[noform:2]'), cast('Disarm', '[form:2,@mouseover,nodead,harm][form:2,nodead,harm]'));
stance(1671, 'Intercept', 3, 'Berserker Stance');
stance(1683, 'Berserker Rage', 3, 'Berserker Stance');
stance(1695, 'Mocking Blow', 1, 'Battle Stance');
stance(1707, 'Revenge', 2, 'Defensive Stance', 'Its activation requirement still applies.');
stance(1719, 'Whirlwind', 3, 'Berserker Stance');
stance(1731, 'Sweeping Strikes', 1, 'Battle Stance', 'Requires the learned talent.');
stance(1743, 'Retaliation', 1, 'Battle Stance');
for (const [line, spell, index, name] of [
  [1755, 'Hamstring', 2, 'Berserker Stance'],
  [1767, 'Execute', 2, 'Berserker Stance'],
  [1779, 'Rend', 3, 'Battle Stance'],
]) {
  add('WARRIOR', line, `Leave restricted stance: ${spell}`,
    `From stance ${index}, switch to ${name}; then attempt ${spell} on your living enemy. May need a second press after the global cooldown; stance changes affect Rage and normal activation conditions remain.`,
    cast(name, `[form:${index}]`), cast(spell, '[nodead,harm]'));
}
add('WARRIOR', 1791, 'Prepare a focus interrupt',
  'Enter Berserker Stance index 3, then Pummel a living hostile focus or target. Prepare in advance: shifting can delay an interrupt and affect Rage; press again after the global cooldown if necessary.',
  cast('Berserker Stance', '[noform:3]'), cast('Pummel', '[form:3,@focus,nodead,harm][form:3,nodead,harm]'));
add('WARRIOR', 1803, 'Equip a defensive pair',
  'Replace ONE HAND WEAPON and SHIELD ITEM with owned gear. Equip main hand before off hand, then attempt Defensive Stance. Allow swaps/global cooldown to finish and use shield attacks separately; Rage may change.',
  '/equipslot 16 ONE HAND WEAPON', '/equipslot 17 SHIELD ITEM', cast('Defensive Stance'));
add('WARRIOR', 1815, 'Equip a two-hander',
  'Replace TWO HAND WEAPON with an owned two-handed weapon to prepare a damage setup. It does not attack; equipment restrictions and swap cooldowns remain.',
  '/equipslot 16 TWO HAND WEAPON');
add('WARRIOR', 1825, 'Choose shield defense',
  'In Defensive Stance index 2, normal attempts Shield Block, Shift Shield Wall. Equip a shield first. Keep an emergency ability separate if a modified key is awkward; cooldown and resource rules remain.',
  cast('Shield Wall; [form:2] Shield Block', '[form:2,mod:shift]'));
add('WARRIOR', 1836, 'Directed shield interrupt',
  'Shield Bash a living mouseover enemy or target in Battle/Defensive Stance (1/2). Equip a shield before the interrupt is needed; no automatic swap or stance change.',
  cast('Shield Bash', '[form:1/2,@mouseover,nodead,harm][form:1/2,nodead,harm]'));
add('WARRIOR', 1847, 'Stop melee for fear',
  'Stop autoattack before Intimidating Shout on your selected living enemy to reduce immediate control breaks. Select the recipient yourself; existing damage can still break control.',
  '/stopattack', cast('Intimidating Shout', '[nodead,harm]'));
add('WARRIOR', 1859, 'Defensive pointer taunt',
  'Taunt a living mouseover enemy or current enemy in Defensive Stance index 2. Useful while holding another target; this neither shifts nor ignores taunt immunity.',
  cast('Taunt', '[form:2,@mouseover,nodead,harm][form:2,nodead,harm]'));

add('GENERAL', 1882, 'Use the equipped ranged weapon',
  'Select bow, crossbow, gun or thrown attack by equipped type without editing the button on each swap. Requires learned skill, weapon and ammunition where applicable; localize equipment-type and spell names.',
  cast('Shoot Bow; [equipped:Crossbows] Shoot Crossbow; [equipped:Guns] Shoot Gun; [equipped:Thrown] Throw', '[equipped:Bows]'));
add('GENERAL', 1895, 'Remember or clear a unit',
  'Normal stores an existing mouseover, otherwise selected target as focus. Shift only clears focus. Useful for later support/control keys; it never guesses your tank.',
  '/clearfocus [mod:shift]', '/stopmacro [mod:shift]', '/focus [@mouseover,exists][@target,exists]');
add('GENERAL', 1907, 'Take the focus target',
  'Assist an existing focus to select its target. Set your caller/tank as focus first; unlike directed casts this intentionally changes your selection.',
  '/assist [@focus,exists]');
add('GENERAL', 1919, 'Place or retrieve a pet',
  'With a living controllable pet, normal sets Passive and opens a ground destination reticle; click the location yourself. Shift recalls instead. Restore behavior or attack explicitly afterward; guardians without pet commands cannot use this.',
  '/stopmacro [nopet][@pet,dead]', '/petpassive', '/petfollow [mod:shift]', '/stopmacro [mod:shift]', '/petmoveto');
add('GENERAL', 1935, 'Bring pet home now',
  'Set a controllable pet Passive and recall it without ground placement. Useful to stop further pet attacks; existing damage-over-time effects remain, and behavior must be restored manually.',
  '/petfollow', '/petpassive');
add('GENERAL', 1946, 'Choose an equipped trinket',
  'Normal activates first trinket slot 13; Shift activates second slot 14. You choose the cooldown to spend; shared cooldowns and item restrictions still apply.',
  '/use [nomod:shift] 13; 14');
add('GENERAL', 1957, 'Prepare a trinket pair',
  'Out of combat equip FIRST TRINKET and SECOND TRINKET into slots 13/14. Replace both with owned item names. This equips rather than activates; wait for equip cooldowns.',
  '/stopmacro [combat]', '/equipslot 13 FIRST TRINKET', '/equipslot 14 SECOND TRINKET');
add('GENERAL', 1969, 'Stop player actions',
  'Stop your attack and cast/channel deliberately, for control or movement. This does not recall a pet or remove existing damage-over-time effects.',
  '/stopattack', '/stopcasting');
add('GENERAL', 1980, 'Select recovery supplies',
  'Out of combat normal uses FOOD ITEM, Shift DRINK ITEM. Replace both with usable bag supplies. Chooses one per press; use each separately for both, with no automated rest.',
  '/stopmacro [combat]', '/use [nomod:shift] FOOD ITEM; DRINK ITEM');
add('GENERAL', 1992, 'Directed bandaging',
  'Shift bandages yourself; otherwise choose a living friendly mouseover, friendly target or yourself. Replace BANDAGE ITEM with a usable bag item. Damage interrupts bandaging and debuff restrictions still apply.',
  `/use [mod:shift,@player]${friendly} BANDAGE ITEM`);
add('GENERAL', 2003, 'Ask the group to prepare',
  'Start a ready check before a pull. Requires leader/assistant permissions; it asks for readiness and does not start combat or answer for anyone.',
  '/readycheck');
add('GENERAL', 2013, 'Follow a chosen ally',
  'Follow a living friendly player focus without changing your selected target. Set that focus first; missing, nonfriendly or dead focus stops this macro. Supervise movement: following cannot navigate obstacles or avoid hazards.',
  '/stopmacro [@focus,noexists][@focus,nohelp][@focus,dead]', '/follow focus');
add('GENERAL', 2023, 'Remove your attack protection',
  'Cancel your own Blessing of Protection to resume restricted attacks. This immediately sacrifices protection; it cannot remove another player\'s aura or harmful effects.',
  '/cancelaura Blessing of Protection');

add('Fishing', 2047, 'Fishing gear and return set',
  'Out of combat normal equips POLE ITEM in slot 16 and attempts Fishing; repeat after equip delay if necessary. Create equipment set Combat including off hand first: Shift stops casting and restores it. Replace the pole name; catch the bobber manually. Repeated normal presses preserve a channel.',
  '/stopmacro [combat]', '/stopcasting [mod:shift]', '/equipset [mod:shift] Combat',
  '/stopmacro [channeling][mod:shift]', '/equipslot 16 POLE ITEM', cast('Fishing'));
add('Herbalism', 2065, 'Choose gathering tracking',
  'Normal selects Find Herbs; Shift Find Minerals. Learn both for a shared tracking key, or use your single profession button. Does not gather or cycle tracking automatically.',
  cast('Find Herbs; Find Minerals', '[nomod:shift]'));
add('Fishing', 2076, 'Prepare a pole lure',
  'Between catches and out of combat, equip POLE ITEM then apply LURE ITEM to slot 16. Replace both bag names and localize Fishing Pole equipment type. Press again after equip delay; let application finish and confirm replacement manually. No active-lure detection.',
  '/stopmacro [channeling][combat]', '/equipslot 16 POLE ITEM', '/stopmacro [noequipped:Fishing Pole]', '/use LURE ITEM', '/use 16');
add('Camping', 2099, 'Build a fire or sit',
  'Out of combat normal builds learned Basic Campfire; Shift sits after you finish placement. Replace the fire with a learned upgrade if desired. Stay nearby at least one minute for features; the macro never waits or collects benefits automatically. A fire holds three features, one per player; coordinate shared one-hour cooldowns and buff overlap.',
  '/stopmacro [combat]', '/cast [nomod:shift] Basic Campfire', '/stopmacro [nomod:shift]', '/sit');
recipes[recipes.length - 1].alsoLines = [2093];
// The same source paragraph mentions three distinct usable camp items.
for (const [item, why] of [
  ['Reagent Bot', 'offer reagent purchases'],
  ['Camp Tent', 'provide rested experience, subject to the rested-experience cap'],
  ['Mana Well', 'provide mana regeneration; check overlapping class buffs'],
]) {
  add('Camping', 2113, `Place ${item}`,
    `Use your ${item} beside an existing campfire to ${why}. Meet the item/profession requirement and finish placement yourself. Features share a one-hour cooldown, with three per fire and one per player; sit or craft nearby for at least one minute. Use the exact usable item name/rank from your bags.`,
    '/stopmacro [combat]', `/use ${item}`);
}

export default recipes;
