local Wow = require("spec.support.wow")

local function setup(config)
	local world = Wow.new()
	local renew = { name = "Renew", spellID = 139 }
	world.spells = {
		Renew = renew, [139] = renew,
		["Healing Touch"] = { name = "Healing Touch", spellID = 5185 },
		[5185] = { name = "Healing Touch", spellID = 5185 },
		[6074] = { name = "Renew", spellID = 6074 },
	}
	world.env.ForeverMacroManagerDB = config
	for line in io.lines("ForeverMacroManager.toc") do
		if line:match("%.lua$") then world:load(line) end
	end
	world:event("ADDON_LOADED", "ForeverMacroManager")
	world.party = true
	return world, world.env.ForeverMacroManagerDB
end

local function arm(world, spell)
	world.env.SlashCmdList.FOREVERMACROMANAGERANNOUNCE(spell or "Renew")
end

local function sent(world, guid, target, spell)
	world:event("UNIT_SPELLCAST_SENT", "player", target or "Actual-Friend", guid or "Cast-1", spell or 139)
end

local function success(world, guid, spell)
	world:event("UNIT_SPELLCAST_SUCCEEDED", "player", guid or "Cast-1", spell or 139, 99)
end

local function cast(world, guid, target, spell)
	arm(world)
	sent(world, guid, target, spell)
	success(world, guid, spell)
end

local function secret(world)
	local value = setmetatable({}, {
		__tostring = function() error("Secret converted") end,
		__index = function() error("Secret indexed") end,
		__eq = function() error("Secret compared") end,
	})
	world.secrets[value] = true
	return value
end

describe("success-only macro announcements", function()
	it("announces the captured SENT recipient only after matching success, without the editor", function()
		local world = setup()
		assert.is_nil(world:panel())
		arm(world)
		sent(world, "Cast-1", "Mouseover-Friend")
		assert.same({}, world.chat)
		-- Current targets and later unrelated SENT events cannot change this cast.
		world.env.UnitName = function() error("Never guess the current target") end
		sent(world, "Other-Cast", "Wrong-Friend", 5185)
		success(world, "Other-Cast", 5185)
		assert.same({}, world.chat)
		success(world)
		assert.same({ { message = "Renew on Mouseover-Friend!", channel = "PARTY" } }, world.chat)
		success(world)
		assert.equals(1, #world.chat)
	end)

	it("ignores other units, unrelated spells, and success without SENT", function()
		local world = setup()
		arm(world)
		world:event("UNIT_SPELLCAST_SENT", "pet", "Pet-Friend", "Pet-Cast", 139)
		world:event("UNIT_SPELLCAST_SUCCEEDED", "pet", "Pet-Cast", 139)
		sent(world, "Other-Cast", "Other-Friend", 5185)
		success(world, "Other-Cast", 5185)
		assert.same({}, world.chat)
		sent(world)
		success(world, "Cast-1", 5185)
		assert.same({}, world.chat)
		success(world)
		assert.equals(1, #world.chat)
	end)

	for _, event in ipairs({ "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_FAILED_QUIET", "UNIT_SPELLCAST_INTERRUPTED" }) do
		it("consumes a failed cast on " .. event .. " without announcing a later success", function()
			local world = setup()
			arm(world)
			sent(world)
			world:event(event, "player", "Cast-1", 139)
			success(world)
			sent(world, "Cast-2")
			success(world, "Cast-2")
			assert.same({}, world.chat)
		end)
	end

	it("does not turn a cooldown failure before SENT into a later announcement", function()
		local world = setup()
		arm(world)
		world:event("UNIT_SPELLCAST_FAILED_QUIET", "player", "Failed-Cast", 139)
		sent(world)
		success(world)
		assert.same({}, world.chat)
	end)

	it("expires unmatched arms and in-flight casts without deferred chat", function()
		local world = setup()
		arm(world)
		world.now = 2
		sent(world)
		success(world)
		arm(world)
		sent(world, "Cast-2")
		world.now = 17
		world:tick()
		success(world, "Cast-2")
		assert.same({}, world.chat)
	end)

	it("does not extend an in-flight cast on repeated macro presses", function()
		local world = setup()
		arm(world)
		sent(world)
		world.now = 1
		arm(world)
		success(world)
		assert.equals(1, #world.chat)
		arm(world)
		sent(world)
		success(world)
		assert.equals(1, #world.chat)
		sent(world, "Cast-2")
		success(world, "Cast-2")
		assert.equals(2, #world.chat)
	end)

	it("supports other localized spell names and rank IDs without hardcoded spells", function()
		local world = setup()
		arm(world, " Healing Touch ")
		sent(world, "Cast-Heal", "Heal-Friend", 5185)
		success(world, "Cast-Heal", 5185)
		assert.equals("Healing Touch on Heal-Friend!", world.chat[1].message)
		arm(world)
		sent(world, "Cast-Rank", "Rank-Friend", 6074)
		success(world, "Cast-Rank", 6074)
		assert.equals("Renew on Rank-Friend!", world.chat[2].message)
		arm(world, "139")
		sent(world, "Wrong-Rank", "Rank-Friend", 6074)
		success(world, "Wrong-Rank", 6074)
		assert.equals(2, #world.chat)
	end)

	it("replaces an older arm and never reuses its target or GUID", function()
		local world = setup()
		arm(world)
		sent(world)
		arm(world, "Healing Touch")
		success(world)
		success(world, "Unsent-Heal", 5185)
		assert.same({}, world.chat)
		arm(world, "Healing Touch")
		sent(world, "Cast-Heal", "New-Friend", 5185)
		success(world, "Cast-Heal", 5185)
		assert.equals("Healing Touch on New-Friend!", world.chat[1].message)
	end)

	for _, index in ipairs({ 1, 2, 3, 4 }) do
		it("does not inspect or announce a secret SENT field " .. index, function()
			local world = setup()
			arm(world)
			local args = { "player", "Friend", "Cast-1", 139 }
			args[index] = secret(world)
			world:event("UNIT_SPELLCAST_SENT", unpack(args))
			success(world)
			assert.same({}, world.chat)
		end)
	end

	for _, index in ipairs({ 1, 2, 3 }) do
		it("does not infer success from a secret SUCCEEDED field " .. index, function()
			local world = setup()
			arm(world)
			sent(world)
			local args = { "player", "Cast-1", 139 }
			args[index] = secret(world)
			world:event("UNIT_SPELLCAST_SUCCEEDED", unpack(args))
			assert.same({}, world.chat)
		end)
	end

	it("skips missing targets and fails closed if the secret predicate is absent", function()
		local world = setup()
		arm(world)
		world:event("UNIT_SPELLCAST_SENT", "player", "", "Cast-1", 139)
		success(world)
		world.env.issecretvalue = false
		cast(world, "Cast-2")
		assert.same({}, world.chat)
	end)

	it("does not inspect secret spell metadata or fill in missing metadata", function()
		local world = setup()
		world.spells.Renew = secret(world)
		arm(world)
		sent(world)
		success(world)
		world.spells.Renew = { name = secret(world), spellID = 139 }
		arm(world)
		sent(world, "Cast-2")
		success(world, "Cast-2")
		assert.same({}, world.chat)
	end)

	it("consumes a matching success with no readable SENT instead of reusing its arm", function()
		local world = setup()
		arm(world)
		success(world)
		sent(world, "Cast-2")
		success(world, "Cast-2")
		assert.same({}, world.chat)
	end)

	it("does not adopt old casts after a new arm, even after the cast timeout", function()
		local world = setup()
		sent(world, "Before-Arm")
		world.now = 30
		arm(world)
		sent(world, "Before-Arm")
		success(world, "Before-Arm")
		assert.same({}, world.chat)
		sent(world, "Fresh-Cast")
		success(world, "Fresh-Cast")
		assert.equals(1, #world.chat)
		world.now = 60
		arm(world)
		sent(world, "Fresh-Cast")
		success(world, "Fresh-Cast")
		assert.equals(1, #world.chat)
	end)

	it("ignores delayed duplicate failure events after rearming the same spell", function()
		local world = setup()
		cast(world)
		arm(world)
		world:event("UNIT_SPELLCAST_FAILED", "player", "Cast-1", 139)
		sent(world, "Fresh-Cast")
		success(world, "Fresh-Cast")
		assert.equals(2, #world.chat)
	end)

	it("invalidates stale context on roster/world changes and never switches output mid-cast", function()
		local world = setup()
		for _, event in ipairs({ "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD" }) do
			arm(world)
			sent(world, event)
			world:event(event)
			success(world, event)
		end
		arm(world)
		sent(world)
		world.raid = true
		success(world)
		assert.same({}, world.chat)
	end)

	it("routes Auto to raid before party and sends no chat while solo by default", function()
		local world = setup()
		world.raid = true
		cast(world)
		assert.equals("RAID", world.chat[1].channel)
		world.raid, world.party = false, false
		cast(world, "Solo")
		assert.equals(1, #world.chat)
	end)

	it("keeps Raid only and Party only exclusive, with explicit SAY fallback", function()
		local world, config = setup({ output = "RAID" })
		cast(world)
		assert.same({}, world.chat)
		config.output, world.raid = "PARTY", true
		cast(world, "Raid")
		assert.same({}, world.chat)
		config.sayFallback = true
		cast(world, "Fallback")
		assert.equals("SAY", world.chat[1].channel)
	end)

	it("does not retry or delay hardware-restricted SAY", function()
		local world = setup({ sayFallback = true })
		world.party, world.chatRestricted = false, true
		cast(world)
		assert.same({}, world.chat)
		assert.matches("no retry", world.messages[1])
		world.chatRestricted, world.now = false, 1
		world:tick()
		success(world)
		assert.same({}, world.chat)
	end)

	it("supports local preview and literal template substitutions without chat", function()
		local world = setup({ output = "PREVIEW", sayFallback = true, template = "{target}: {spell} 100% {spell}" })
		cast(world, nil, "Friend%1")
		assert.same({}, world.chat)
		assert.matches("Friend%%1: Renew 100%% Renew", world.messages[1])
	end)

	it("rejects oversized rendered chat instead of truncating or splitting it", function()
		local world = setup({ template = string.rep("x", 195) .. "{target}" })
		-- Invalid persisted templates recover a safe default.
		assert.equals("{spell} on {target}!", world.env.ForeverMacroManagerDB.template)
		world.env.ForeverMacroManagerDB.template = "{target} " .. string.rep("x", 190)
		cast(world, nil, string.rep("F", 70))
		assert.same({}, world.chat)
		assert.matches("too long", world.messages[1])
	end)

	it("does not arm invalid spells or announce while disabled", function()
		local world, config = setup()
		arm(world, "Not a spell")
		sent(world)
		success(world)
		config.enabled = false
		cast(world, "Disabled")
		assert.same({}, world.chat)
		assert.matches("disabled", world.messages[2])
	end)

	it("does not leak an arm when invalid spell lookup raises an API error", function()
		local world = setup()
		arm(world)
		world.env.C_Spell.GetSpellInfo = function() error("Invalid spell identifier") end
		arm(world, "1e309")
		sent(world)
		success(world)
		assert.same({}, world.chat)
	end)
end)

describe("account-wide announcement Settings", function()
	it("registers without loading the editor and opens through /fmm settings", function()
		local world = setup()
		assert.is_true(world.settings.registered)
		assert.equals("Forever Macro Manager", world.settings.name)
		assert.is_nil(world:panel())
		world.env.SlashCmdList.FOREVERMACROMANAGER("settings")
		assert.equals(42, world.openedCategory)
		assert.is_true(world.settings.panel:IsVisible())
		assert.is_nil(world.env.SLASH_ANNOUNCE1)
	end)

	it("persists every control across a fresh addon session and saves templates on focus loss", function()
		local world, config = setup()
		world.env.SlashCmdList.FOREVERMACROMANAGER("settings")
		world.named.ForeverMacroManagerAnnounceEnabled:Click()
		world.named.ForeverMacroManagerAnnounceSay:Click()
		world.named.ForeverMacroManagerAnnounceOutput.menu[3].action()
		local template = world.named.ForeverMacroManagerAnnounceTemplate
		template:SetFocus()
		template:SetText("{target} received {spell}")
		template:ClearFocus()
		local reloaded, restored = setup(config)
		reloaded.env.SlashCmdList.FOREVERMACROMANAGER("settings")
		assert.same({
			enabled = false, sayFallback = true, output = "PARTY", template = "{target} received {spell}",
		}, { enabled = restored.enabled, sayFallback = restored.sayFallback,
			output = restored.output, template = restored.template })
		assert.is_false(reloaded.named.ForeverMacroManagerAnnounceEnabled:GetChecked())
		assert.is_true(reloaded.named.ForeverMacroManagerAnnounceSay:GetChecked())
		assert.equals(restored.template, reloaded.named.ForeverMacroManagerAnnounceTemplate:GetText())
	end)

	it("invalidates a pending cast immediately on a Settings edit", function()
		local world = setup()
		world.env.SlashCmdList.FOREVERMACROMANAGER("settings")
		arm(world)
		sent(world)
		world.named.ForeverMacroManagerAnnounceOutput.menu[1].action()
		success(world)
		assert.same({}, world.chat)
	end)

	it("saves a template when the native Settings panel commits or changes category", function()
		local world, config = setup()
		-- Native Settings commits canvases even if this category was never opened.
		world.settings.panel:OnCommit()
		assert.same({}, world.messages)
		world.env.SlashCmdList.FOREVERMACROMANAGER("settings")
		world.named.ForeverMacroManagerAnnounceTemplate:SetText("{spell} succeeded for {target}")
		world.settings.panel:OnCommit()
		assert.equals("{spell} succeeded for {target}", config.template)
		world.named.ForeverMacroManagerAnnounceTemplate:SetText("{target}: {spell}")
		world.settings.panel:Hide()
		assert.equals("{target}: {spell}", config.template)
	end)

	it("rejects unsafe templates and previews locally with no armed cast", function()
		local world, config = setup()
		world.env.SlashCmdList.FOREVERMACROMANAGER("settings")
		local template = world.named.ForeverMacroManagerAnnounceTemplate
		template:SetText("bad\nmessage|Hlink")
		template:Fire("OnEnterPressed")
		assert.equals("{spell} on {target}!", config.template)
		world.named.ForeverMacroManagerAnnouncePreview:Click()
		assert.same({}, world.chat)
		assert.matches("Spell on Target!", world.messages[2])
	end)

	local function openCustom(world)
		world:editor(true)
		world:event("ADDON_LOADED", "Blizzard_MacroUI")
		for _, child in ipairs(world:panel().children) do
			if child.kind == "Button" and child:GetText() == "Custom" then child:Click(); return end
		end
		error("Missing Custom tab")
	end

	it("synchronizes every announcement preference between Custom and Blizzard Settings", function()
		local world, config = setup()
		openCustom(world)
		world.env.SlashCmdList.FOREVERMACROMANAGER("settings")
		local custom, native = "ForeverMacroManagerCustomAnnounce", "ForeverMacroManagerAnnounce"
		world.named[custom .. "Enabled"]:Click()
		world.named[custom .. "Say"]:Click()
		world.named[custom .. "Output"].menu[3].action()
		local template = world.named[custom .. "Template"]
		template:SetText("{target} received {spell}")
		template:Fire("OnEnterPressed")
		assert.is_false(world.named[native .. "Enabled"]:GetChecked())
		assert.is_true(world.named[native .. "Say"]:GetChecked())
		assert.equals("Party only (not raid)", world.named[native .. "Output"]:GetText())
		assert.equals(config.template, world.named[native .. "Template"]:GetText())
		world.named[native .. "Enabled"]:Click()
		world.named[native .. "Say"]:Click()
		world.named[native .. "Output"].menu[4].action()
		world.named[native .. "Template"]:SetText("{spell}: {target}")
		world.settings.panel:OnCommit()
		assert.is_true(world.named[custom .. "Enabled"]:GetChecked())
		assert.is_false(world.named[custom .. "Say"]:GetChecked())
		assert.equals("Local preview (no chat)", world.named[custom .. "Output"]:GetText())
		assert.equals("{spell}: {target}", template:GetText())
		world.env.MacroFrame:Hide()
		world.env.MacroFrame:Show()
		assert.equals(config.template, template:GetText())
		local reloaded, restored = setup(config)
		openCustom(reloaded)
		assert.equals(restored.template, reloaded.named[custom .. "Template"]:GetText())
		assert.same({}, world.chat)
	end)

	it("validates and saves the Custom template on tab/editor closure, with local-only preview", function()
		local world, config = setup()
		openCustom(world)
		local prefix = "ForeverMacroManagerCustomAnnounce"
		local template = world.named[prefix .. "Template"]
		template:SetText("bad|Hmarkup")
		template:Fire("OnEnterPressed")
		assert.equals("{spell} on {target}!", template:GetText())
		template:SetText("{target}: {spell}")
		for _, child in ipairs(world:panel().children) do
			if child.kind == "Button" and child:GetText() == "General" then child:Click() end
		end
		assert.equals("{target}: {spell}", config.template)
		for _, child in ipairs(world:panel().children) do
			if child.kind == "Button" and child:GetText() == "Custom" then child:Click() end
		end
		template:SetText("{spell} done")
		world.env.MacroFrame:Hide()
		assert.equals("{spell} done", config.template)
		world.env.MacroFrame:Show()
		world.named[prefix .. "Preview"]:Click()
		assert.matches("Spell done", world.messages[#world.messages])
		assert.same({}, world.chat)
		assert.equals("", world.env.MacroFrameText:GetText())
	end)

	it("invalidates pending announcements for Custom edits without discarding unrelated draft text", function()
		local world = setup()
		openCustom(world)
		local prefix = "ForeverMacroManagerCustomAnnounce"
		local template = world.named[prefix .. "Template"]
		template:SetText("{spell} draft")
		arm(world)
		sent(world)
		world.named[prefix .. "Say"]:Click()
		success(world)
		assert.equals("{spell} draft", template:GetText())
		assert.same({}, world.chat)
	end)
end)
