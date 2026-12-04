local _, ns = ...

ns.REFERENCE = {
	{
		title = "Commands",
		text = [[/cast Spell Name
Cast a spell.
/use Item Name
Use an item; 13 and 14 select equipped trinkets.
#showtooltip Spell Name
Set the tooltip and icon hint.
/stopcasting
Interrupt your current cast.
/cancelform
Leave your current form.
/dismount
Dismount.
/castsequence reset=target Spell A, Spell B
Advance one step per press; reset when the target changes.
/startattack
Start auto-attacking.
/stopattack
Stop auto-attacking.
/petattack
Send your pet to attack.
/petfollow
Recall your pet.
/equip Item Name
Equip an item.]],
	},
	{
		title = "Conditions",
		text = [[/cast [condition] Spell A; Spell B
Use the first matching option.
[help,nodead]
Friendly and alive.
[harm,nodead]
Hostile and alive.
[mod:shift]
Shift held.
[mod:ctrl/alt]
Ctrl or Alt held.
[nomod]
No modifier held.
[combat]
In combat.
[nocombat]
Out of combat.
[form:n]
In form n.
[noform:n]
Not in form n.
[stealth]
Stealthed.
[nostealth]
Not stealthed.
[group:party]
In a party.
[group:raid]
In a raid.
[]
Unconditional fallback.

Commas mean AND; adjacent bracket groups mean OR. A "no" prefix negates a condition.]],
	},
	{
		title = "Targeting",
		text = [[[@mouseover,help,nodead]
Living friendly unit under the pointer.
[@focus,help,nodead]
Living friendly focus.
[@player]
Your character.
[@target]
Your selected target.
/focus
Set your current target as focus.
/clearfocus
Clear focus.
/targetexact Name
Select a target by exact name.

An @unit option targets only its command.]],
	},
}

ns.CUSTOM_REFERENCE = {
	{
		title = "Addon commands",
		text = [[/fmmannounce Spell Name
Arm a success-only cast announcement; put it immediately before /cast.
/fmm-smart-tooltip
Display the first owned /use item or /cast spell in macro order; empty bags show the first applicable item with 0.
Native conditions choose one branch per line. Display only; macro execution is unchanged.
/fmm-best-food
/fmm-best-water
/fmm-best-bandage
In a Shared macro, maintain a supported carried food/water/bandage /use line outside combat.
Best Bandage defaults to self; settings can choose living friendly target, otherwise self. Requires First Aid.
Cooldown, Recently Bandaged and range remain native checks. No combat use or automatic retries.
Put /fmm-smart-tooltip first for item counts/tooltips. Refreshes on press; item changes may need a second press.
Drag Food/Water from Smart Consumables above to create/reuse their Shared macros.
Disable/settings changes wait for combat and unsaved editor/picker work. Edited generated blocks are preserved with a warning.
Supported catalogue only; unknown carried food/drink IDs are listed in settings.
/fmm settings
Open the same announcement and Smart Consumables preferences in Blizzard Settings.]],
	},
}

ns.CLASS_SAMPLES = {
	WARRIOR = {
		{
			title = "Eureka! + Heroic Strike",
			description = "Start autoattack and attempt Eureka! and Heroic Strike. Silence spoken errors globally until one second after the last press, then enable them.",
			body = [[#showtooltip Heroic Strike
/run SetCVar("Sound_EnableErrorSpeech",0)if FMMET then FMMET:Cancel()end FMMET=C_Timer.NewTimer(1,function()SetCVar("Sound_EnableErrorSpeech",1)end)
/startattack
/cast Eureka!
/cast Heroic Strike]],
		},
	},
}

ns.PROFESSIONS = {
	{ title = "Alchemy", macros = {
		{ title = "Open Alchemy", body = "#showtooltip Alchemy\n/cast Alchemy" },
	} },
	{ title = "Blacksmithing", macros = {
		{ title = "Open Blacksmithing", body = "#showtooltip Blacksmithing\n/cast Blacksmithing" },
	} },
	{ title = "Enchanting", macros = {
		{ title = "Open Enchanting", body = "#showtooltip Enchanting\n/cast Enchanting" },
		{ title = "Disenchant", body = "#showtooltip Disenchant\n/cast Disenchant" },
	} },
	{ title = "Engineering", macros = {
		{ title = "Open Engineering", body = "#showtooltip Engineering\n/cast Engineering" },
	} },
	{ title = "Herbalism", macros = {
		{ title = "Find Herbs", body = "#showtooltip Find Herbs\n/cast Find Herbs" },
	} },
	{ title = "Leatherworking", macros = {
		{ title = "Open Leatherworking", body = "#showtooltip Leatherworking\n/cast Leatherworking" },
	} },
	{ title = "Mining", macros = {
		{ title = "Find Minerals", body = "#showtooltip Find Minerals\n/cast Find Minerals" },
		{ title = "Open Smelting", body = "#showtooltip Smelting\n/cast Smelting" },
	} },
	{ title = "Skinning", macros = {
		{ title = "Skinning", body = "#showtooltip Skinning\n/cast Skinning" },
		{ title = "Open Tanning", body = "#showtooltip Tanning\n/cast Tanning" },
	} },
	{ title = "Tailoring", macros = {
		{ title = "Open Tailoring", body = "#showtooltip Tailoring\n/cast Tailoring" },
	} },
	{ title = "Cooking", macros = {
		{ title = "Open Cooking", body = "#showtooltip Cooking\n/cast Cooking" },
		{ title = "Basic Campfire", body = "#showtooltip Basic Campfire\n/cast Basic Campfire" },
	} },
	{ title = "First Aid", macros = {
		{ title = "Open First Aid", body = "#showtooltip First Aid\n/cast First Aid" },
		{ title = "Self bandage", body = "#showtooltip Heavy Runecloth Bandage\n/use [@player] Heavy Runecloth Bandage" },
	} },
	{ title = "Fishing", macros = {
		{ title = "Cast Fishing", body = "#showtooltip Fishing\n/cast Fishing" },
		{ title = "Find Fish", body = "#showtooltip Find Fish\n/cast Find Fish" },
		{ title = "Open Bait and Tackle", body = "#showtooltip Bait and Tackle\n/cast Bait and Tackle" },
	} },
	{ title = "Camping", macros = {
		{ title = "Build Basic Campfire", body = "#showtooltip Basic Campfire\n/cast Basic Campfire" },
	} },
}
