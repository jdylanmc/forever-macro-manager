local Wow = require("spec.support.wow")

local waters = { 8079, 8078, 8077, 3772, 2136, 2288, 5350, 19301, 13724, 18300, 8766, 1645, 1708, 1205, 1179 }
local waterMacro = "/fmm-smart-tooltip"
for _, id in ipairs(waters) do waterMacro = waterMacro .. "\n/use item:" .. id end

local function setup(body, fullPackage, delayedRegistry)
	local world = Wow.new()
	local env = world.env
	world.account = { { name = "Drink", body = body or waterMacro } }
	world.character = {}
	world.actions = { [1] = { kind = "macro", id = 1, texture = 9001, count = "native" } }
	world.inventory, world.items, world.aliases = {}, {}, {}
	world.parsed, world.requests = {}, {}
	for _, id in ipairs(waters) do
		world.items[id] = { name = "Water " .. id, icon = id + 100000 }
		world.aliases["Water " .. id] = id
	end
	world.spells = { Renew = { spellID = 139, iconID = 135953 }, [139] = { spellID = 139, iconID = 135953 } }
	function world:macro(index)
		if index > 120 then return self.character[index - 120] end
		return self.account[index]
	end
	env.GetNumMacros = function() return #world.account, #world.character end
	env.GetMacroInfo = function(index)
		local macro = world:macro(index)
		if macro then return macro.name, 134400, macro.body end
	end
	env.GetActionInfo = function(slot)
		local action = world.actions[slot]
		if action then return action.kind, action.id, action.subtype end
	end
	env.C_ActionBar = {
		GetActionText = function(slot)
			local action = world.actions[slot]
			local macro = world:macro(action.macroIndex or action.id)
			return macro and macro.name
		end,
		GetActionTexture = function(slot) return world.actions[slot] and world.actions[slot].texture end,
		GetActionDisplayCount = function(slot) return world.actions[slot] and world.actions[slot].count or "" end,
	}
	local function itemID(identifier)
		return tonumber(identifier) or tonumber(tostring(identifier):match("^item:(%d+)$")) or world.aliases[identifier]
	end
	env.C_Item.GetItemCount = function(identifier, bank, uses, reagentBank, accountBank)
		assert.is_false(bank)
		assert.is_false(uses)
		assert.is_false(reagentBank)
		assert.is_false(accountBank)
		return world.inventory[itemID(identifier)] or 0
	end
	env.C_Item.GetItemInfo = function(identifier)
		local id = itemID(identifier)
		local item = world.items[id]
		if item then return item.name, "item:" .. id end
	end
	env.C_Item.GetItemIconByID = function(identifier)
		local item = world.items[itemID(identifier)]
		return item and item.icon
	end
	env.C_Item.RequestLoadItemDataByID = function(id)
		world.requests[#world.requests + 1] = { kind = "item", id = id }
	end
	env.C_Spell.GetSpellDisplayCount = function() return world.spellCount or "" end
	env.C_Spell.RequestLoadSpellData = function(id)
		world.requests[#world.requests + 1] = { kind = "spell", id = id }
	end
	env.SecureCmdOptionParse = function(expression)
		world.parsed[#world.parsed + 1] = expression
		if world.parse then return world.parse(expression) end
		return expression
	end
	local tip = env.GameTooltip
	function tip:GetOwner() return self.owner end
	function tip:SetAction(action) self.content = { kind = "action", id = action }; return true end
	function tip:SetHyperlink(link) self.content = { kind = "item", link = link } end
	function tip:SetSpellByID(id) self.content = { kind = "spell", id = id } end
	function tip:SetText(value) self.content = { kind = "text", text = value } end
	local registry = env.CreateFrame("Frame")
	world.registry = registry
	env.ActionBarButtonEventsFrame = registry
	registry.frames = {}
	function registry:RegisterFrame(button) self.frames[#self.frames + 1] = button end
	registry:RegisterEvent("UPDATE_SHAPESHIFT_FORM")
	registry:SetScript("OnEvent", function(self, event)
		for _, button in ipairs(self.frames) do button:OnEvent(event) end
	end)
	function world:button(slot, gamepadFlyout)
		local button = env.CreateFrame("CheckButton")
		button.action = slot
		button.icon = button:CreateTexture()
		button.Count = button:CreateFontString()
		button.maxDisplayCount = 9999
		function button:UpdateCount()
			if self.failCount then error("Native count update failed") end
			if self.countBudget then
				self.countBudget = self.countBudget - 1
				assert(self.countBudget >= 0, "Count restoration must not recurse")
			end
			if gamepadFlyout and self.isFlyoutAction then
				self.Count:SetText(env.C_Spell.GetSpellDisplayCount(139))
			else
				self.Count:SetText(env.C_ActionBar.GetActionDisplayCount(self.action))
			end
		end
		function button:SetTooltip()
			tip:SetOwner(self)
			if gamepadFlyout and self.isFlyoutAction then tip:SetSpellByID(139)
			else tip:SetAction(self.action) end
		end
		if gamepadFlyout then
			function button:UpdateFlyoutActionIcon()
				if self.isFlyoutAction then self.icon:SetTexture(77) end
			end
		end
		function button:OnEvent(event)
			if event == "UPDATE_SHAPESHIFT_FORM" then
				self.icon:SetTexture(env.C_ActionBar.GetActionTexture(self.action))
			end
		end
		function button:Update()
			if gamepadFlyout then self.isFlyoutAction = world.actions[self.action].kind == "flyout" end
			self.icon:SetTexture(env.C_ActionBar.GetActionTexture(self.action))
			self:UpdateCount()
			if gamepadFlyout then self:UpdateFlyoutActionIcon() end
			if tip:GetOwner() == self then self:SetTooltip() end
		end
		function button:SetAttribute() error("Must not mutate secure button attributes") end
		button:Update()
		registry:RegisterFrame(button)
		return button
	end
	world.button1 = world:button(1)
	for _, api in ipairs({
		"UseAction", "CastSpellByName", "UseItemByName", "RunMacroText", "EditMacro", "CreateMacro",
		"DeleteMacro", "PickupAction", "PlaceAction", "PickupMacro", "SetMacroSpell", "SetMacroItem",
		"SetBinding", "SetBindingClick",
	}) do
		env[api] = function() error("Forbidden gameplay/macro/action mutation: " .. api) end
	end
	if delayedRegistry then env.ActionBarButtonEventsFrame = nil end
	if fullPackage then
		for line in io.lines("ForeverMacroManager.toc") do
			if line:match("%.lua$") then world:load(line) end
		end
		world:event("ADDON_LOADED", "ForeverMacroManager")
	else
		world:load("SmartTooltip.lua")
	end
	world:event("PLAYER_ENTERING_WORLD")
	return world, world.button1
end

local function shows(button, icon, count)
	assert.equals(icon, button.icon:GetTexture())
	assert.equals(count, button.Count:GetText())
end

describe("opt-in inventory-aware macro display", function()
	it("releases the restoration guard after a native count callback fails", function()
		local world, button = setup()
		world.actions[2] = { kind = "spell", id = 139, texture = 77, count = "" }
		button.action, button.failCount = 2, true

		assert.has_error(function() world:event("ACTIONBAR_PAGE_CHANGED") end, "Native count update failed")
		button.failCount = false
		world:event("ACTIONBAR_PAGE_CHANGED")

		shows(button, 77, "")
		world.inventory[8079], button.action = 4, 1
		world:event("ACTIONBAR_PAGE_CHANGED")
		shows(button, 108079, "4")
	end)

	for _, lateRegistry in ipairs({ false, true }) do
		for _, nativeLast in ipairs({ false, true }) do
			it("keeps form-change visuals consistent with native dispatcher "
				.. (nativeLast and "last" or "first") .. (lateRegistry and " and late registry" or ""), function()
				local world, button = setup(nil, false, lateRegistry)
				if lateRegistry then
					world.env.ActionBarButtonEventsFrame = world.registry
					world:event("ADDON_LOADED", "Blizzard_ActionBar")
				end
				world.inventory[8079] = 4
				world:event("BAG_UPDATE_DELAYED")
				button:SetTooltip()
				for index, frame in ipairs(world.frames) do
					if frame == world.registry then table.remove(world.frames, index); break end
				end
				table.insert(world.frames, nativeLast and #world.frames + 1 or 1, world.registry)

				world:event("UPDATE_SHAPESHIFT_FORM")

				shows(button, 108079, "4")
				assert.same({ kind = "item", link = "item:8079" }, world.env.GameTooltip.content)
			end)
		end
	end

	for _, nativeFirst in ipairs({ false, true }) do
		it("preserves specialized native flyout presentation on "
			.. (nativeFirst and "the first native update" or "a paging refresh before native update"), function()
			local world = setup()
			world.inventory[8079], world.spellCount = 4, "2"
			local button = world:button(1, true)
			world:event("BAG_UPDATE_DELAYED")
			button:SetTooltip()
			shows(button, 108079, "4")
			world.actions[2] = { kind = "flyout", id = 1, texture = 9002, count = "" }
			button.action = 2
			button.isFlyoutAction = true
			button.countBudget = 4

			if nativeFirst then button:Update()
			else world:event("ACTIONBAR_PAGE_CHANGED") end

			shows(button, 77, "2")
			assert.same({ kind = "spell", id = 139 }, world.env.GameTooltip.content)
			button:Update()
			shows(button, 77, "2")
			assert.same({ kind = "spell", id = 139 }, world.env.GameTooltip.content)
		end)
	end

	for _, id in ipairs({ 8079, 13724, 1179 }) do
		it("selects the earliest carried water " .. id .. " in the supplied source order", function()
			local world, button = setup(nil, true)
			world.inventory[id], world.inventory[1179] = 7, 99
			if id == 1179 then world.inventory[id] = 7 end
			world:event("BAG_UPDATE_DELAYED")
			shows(button, id + 100000, "7")
			button:SetTooltip()
			assert.same({ kind = "item", link = "item:" .. id }, world.env.GameTooltip.content)
		end)
	end

	it("shows the first applicable item with an explicit zero when none is carried", function()
		local world, button = setup()
		shows(button, 108079, "0")
		button:SetTooltip()
		assert.same({ kind = "item", link = "item:8079" }, world.env.GameTooltip.content)
	end)

	it("uses item names and bare IDs, refreshes the hovered tooltip, and falls back as bags empty", function()
		local world, button = setup("/fmm-smart-tooltip\n/use Water 8079\n/use 1179")
		world.inventory[1179] = 3
		button:SetTooltip()
		world:event("BAG_UPDATE_DELAYED")
		shows(button, 101179, "3")
		assert.same({ kind = "item", link = "item:1179" }, world.env.GameTooltip.content)
		world.inventory[8079] = 1
		world:event("BAG_UPDATE_DELAYED")
		shows(button, 108079, "1")
		world.inventory[8079], world.inventory[1179] = nil, nil
		world:event("BAG_UPDATE_DELAYED")
		shows(button, 108079, "0")
		assert.same({ kind = "item", link = "item:8079" }, world.env.GameTooltip.content)
	end)

	it("delegates the complete native conditional expression, selecting only its winning branch", function()
		local expression = "[mod:shift,@player] item:8079; [form:3][mod:ctrl] item:8078; item:1179"
		local world, button = setup("/fmm-smart-tooltip\n/use " .. expression .. "\n/use item:8077")
		world.inventory[8079], world.inventory[8078], world.inventory[1179], world.inventory[8077] = 8, 6, 4, 2
		local nativeResult = "item:8078"
		world.parse = function(input)
			if input == expression then return nativeResult, "player" end
			assert.equals("item:8077", input)
			return input
		end
		world.parsed = {}
		world:event("UPDATE_SHAPESHIFT_FORM")
		shows(button, 108078, "6")
		assert.is_true(#world.parsed > 0)
		for _, input in ipairs(world.parsed) do assert.equals(expression, input) end
		nativeResult = "item:8079"
		world:event("MODIFIER_STATE_CHANGED", "LSHIFT", 1)
		shows(button, 108079, "8")
		nativeResult = nil
		world:event("UPDATE_SHAPESHIFT_FORM")
		shows(button, 108077, "2")
	end)

	it("falls through across action lines, not to an inapplicable branch on the same line", function()
		local world, button = setup("/fmm-smart-tooltip\n/use [mod] item:8079; item:8078\n/use item:1179")
		world.inventory[8079], world.inventory[1179] = 99, 2
		world.parse = function(input)
			if input:find("%[") then return "item:8078" end
			return input
		end
		world:event("MODIFIER_STATE_CHANGED")
		shows(button, 101179, "2")
	end)

	it("restores the native icon/count/tooltip when no native condition applies", function()
		local world, button = setup("/fmm-smart-tooltip\n/use [form:3] item:8079")
		world.parse = function() return "item:8079" end
		world:event("UPDATE_SHAPESHIFT_FORM")
		button:SetTooltip()
		shows(button, 108079, "0")
		world.parse = function() return nil end
		world:event("UPDATE_SHAPESHIFT_FORM")
		shows(button, 9001, "native")
		assert.same({ kind = "action", id = 1 }, world.env.GameTooltip.content)
	end)

	it("displays a conditional spell with native reagent/charge text instead of the previous item count", function()
		local world, button = setup("/fmm-smart-tooltip\n/use [nomod] item:8079\n/cast [mod] !Renew")
		world.inventory[8079] = 5
		world.parse = function(input)
			if input:find("nomod", 1, true) then
				if not world.mod then return "item:8079" end
			elseif world.mod then return "!Renew" end
		end
		world:event("MODIFIER_STATE_CHANGED")
		shows(button, 108079, "5")
		button:SetTooltip()
		world.mod, world.spellCount = true, "2"
		world:event("MODIFIER_STATE_CHANGED")
		shows(button, 135953, "2")
		assert.same({ kind = "spell", id = 139 }, world.env.GameTooltip.content)
	end)

	it("supports a spell ID and /use spell names without rewriting or casting", function()
		for _, line in ipairs({ "/cast 139", "/use Renew", "/use spell:139" }) do
			local world, button = setup("/fmm-smart-tooltip\n" .. line)
			shows(button, 135953, "")
			button:SetTooltip()
			assert.same({ kind = "spell", id = 139 }, world.env.GameTooltip.content)
			assert.equals("/fmm-smart-tooltip\n" .. line, world.account[1].body)
			world.env.SlashCmdList.FOREVERMACROMANAGERSMARTTOOLTIP()
		end
	end)

	it("keeps source priority between an owned item and a spell", function()
		local world, button = setup("/fmm-smart-tooltip\n/use item:8079\n/cast Renew\n/use item:1179")
		shows(button, 135953, "")
		world.inventory[8079] = 1
		world:event("BAG_UPDATE_DELAYED")
		shows(button, 108079, "1")
	end)

	it("loads uncached item data once without skipping an owned high-priority item", function()
		local world, button = setup("/fmm-smart-tooltip\n/use item:99999\n/use item:1179")
		world.inventory[99999], world.inventory[1179] = 1, 50
		world:event("BAG_UPDATE_DELAYED")
		shows(button, 134400, "1")
		button:SetTooltip()
		assert.same({ kind = "item", link = "item:99999" }, world.env.GameTooltip.content)
		world:event("ITEM_DATA_LOAD_RESULT", 99999, false)
		assert.same({ { kind = "item", id = 99999 } }, world.requests)
		world.items[99999] = { name = "Late drink", icon = 88 }
		world:event("GET_ITEM_INFO_RECEIVED", 99999, true)
		shows(button, 88, "1")
	end)

	it("refreshes uncached spells when data arrives without request loops on failure", function()
		local world, button = setup("/fmm-smart-tooltip\n/cast 99999")
		shows(button, 134400, "")
		world:event("SPELL_DATA_LOAD_RESULT", 99999, false)
		assert.same({ { kind = "spell", id = 99999 } }, world.requests)
		world.spells[99999] = { spellID = 99999, iconID = 77 }
		world:event("SPELL_DATA_LOAD_RESULT", 99999, true)
		shows(button, 77, "")
	end)

	it("tracks equipped /use slots and falls through an empty one", function()
		local world, button = setup("/fmm-smart-tooltip\n/use 13\n/use item:1179")
		shows(button, 101179, "0")
		world.equipment, world.inventory[8079] = { [13] = 8079 }, 1
		world:event("PLAYER_EQUIPMENT_CHANGED", 13)
		shows(button, 108079, "1")
	end)

	it("does not mistake marker text in comments or other commands for opt-in", function()
		for _, body in ipairs({ "# /fmm-smart-tooltip\n/use item:8079", "/say /fmm-smart-tooltip\n/use item:8079",
			"/fmm-smart-tooltip-other\n/use item:8079" }) do
			local world, button = setup(body)
			world.inventory[8079] = 5
			world:event("BAG_UPDATE_DELAYED")
			shows(button, 9001, "native")
			assert.same({}, world.parsed)
		end
	end)

	it("preserves normal selected custom icons and leaves normal tooltips alone on refresh", function()
		local world, button = setup("#showtooltip\n/use item:8079")
		button:SetTooltip()
		world.env.GameTooltip.content = { kind = "other-addon-decoration" }
		world:event("BAG_UPDATE_DELAYED")
		shows(button, 9001, "native")
		assert.same({ kind = "other-addon-decoration" }, world.env.GameTooltip.content)
	end)

	it("rebuilds character-offset macros on edits and restores native display when opt-in is removed", function()
		local world, button = setup()
		world.character[1] = { name = "Character", body = "/fmm-smart-tooltip\n/use item:1179" }
		world.actions[1].id = 121
		world:event("UPDATE_MACROS")
		shows(button, 101179, "0")
		world.character[1].body = "/cast Renew"
		world:event("UPDATE_MACROS")
		shows(button, 9001, "native")
	end)

	it("handles legacy resolved macro identities without treating a spell ID as a macro index", function()
		local world, button = setup()
		world.actions[1].id, world.actions[1].subtype, world.actions[1].macroIndex = 139, "spell", 1
		world:event("ACTIONBAR_SLOT_CHANGED", 1)
		shows(button, 108079, "0")
	end)

	it("retains native display for ambiguous legacy names, including three duplicate names", function()
		local world, button = setup()
		world.account[2] = { name = "Drink", body = "/cast Renew" }
		world.account[3] = { name = "Drink", body = "/fmm-smart-tooltip\n/use item:1179" }
		world.actions[1].id, world.actions[1].subtype, world.actions[1].macroIndex = 139, "spell", 1
		world:event("UPDATE_MACROS")
		shows(button, 9001, "native")
		-- Direct index actions remain unambiguous despite duplicate names.
		world.actions[1].id, world.actions[1].subtype = 3, nil
		world:event("ACTIONBAR_SLOT_CHANGED", 1)
		shows(button, 101179, "0")
	end)

	it("survives native redraws, action replacement, and paging without touching bindings", function()
		local world, button = setup()
		world.inventory[8079] = 4
		world:event("BAG_UPDATE_DELAYED")
		button:Update()
		button:UpdateCount()
		shows(button, 108079, "4")
		world.actions[2] = { kind = "spell", id = 139, texture = 77, count = "" }
		button.action = 2
		world:event("ACTIONBAR_PAGE_CHANGED")
		shows(button, 77, "")
		assert.same({ kind = "macro", id = 1, texture = 9001, count = "native" }, world.actions[1])
		assert.equals(waterMacro, world.account[1].body)
	end)

	it("discovers late registered buttons and tolerates unrelated addon loads", function()
		local world = setup()
		world.inventory[8079] = 3
		local late = world:button(1)
		late:Update()
		shows(late, 108079, "3")
		local registry = world.env.ActionBarButtonEventsFrame
		world.env.ActionBarButtonEventsFrame = nil
		world:event("ADDON_LOADED", "OtherAddon")
		world.env.ActionBarButtonEventsFrame = registry
		world:event("ADDON_LOADED", "Blizzard_ActionBar")
		shows(late, 108079, "3")
	end)

	it("attaches existing native buttons when their registry loads after the addon", function()
		local world, button = setup(nil, false, true)
		shows(button, 9001, "native")
		world.env.ActionBarButtonEventsFrame = world.registry
		world:event("ADDON_LOADED", "Blizzard_ActionBar")
		shows(button, 108079, "0")
	end)

	it("updates item counts and form/modifier selection in combat without any protected mutation", function()
		local world, button = setup()
		world.combat = true
		world.inventory[8078] = 2
		for _, event in ipairs({ "PLAYER_REGEN_DISABLED", "BAG_UPDATE_DELAYED", "MODIFIER_STATE_CHANGED",
			"UPDATE_SHAPESHIFT_FORM", "SPELLS_CHANGED" }) do
			world:event(event)
			shows(button, 108078, "2")
		end
		world.env.SlashCmdList.FOREVERMACROMANAGERSMARTTOOLTIP()
		assert.equals(waterMacro, world.account[1].body)
		world.combat = false
		world:event("PLAYER_REGEN_ENABLED")
		shows(button, 108078, "2")
	end)

	it("falls back safely when native condition results or inventory counts are restricted", function()
		local world, button = setup()
		local secret = {}
		world.secrets[secret] = true
		world.parse = function() return secret end
		world:event("MODIFIER_STATE_CHANGED")
		shows(button, 9001, "native")
		world.parse = nil
		world.env.C_Item.GetItemCount = function() return secret end
		world:event("BAG_UPDATE_DELAYED")
		shows(button, 9001, "native")
	end)

	it("does not raise a native parse failure or fall through it to a different display", function()
		local world, button = setup()
		world.parse = function() error("Native parser unavailable") end
		world:event("MODIFIER_STATE_CHANGED")
		shows(button, 9001, "native")
	end)

	it("retains native display when the client refuses an item query", function()
		local world, button = setup()
		world.env.C_Item.GetItemCount = function() error("Invalid native item identifier") end
		world:event("BAG_UPDATE_DELAYED")
		shows(button, 9001, "native")
	end)

	it("does not inspect restricted spell counts or data", function()
		local world, button = setup("/fmm-smart-tooltip\n/cast Renew")
		local secret = setmetatable({}, { __index = function() error("Secret indexed") end })
		world.secrets[secret] = true
		world.spellCount = secret
		world:event("SPELL_UPDATE_CHARGES")
		shows(button, 9001, "native")
		world.spellCount, world.spells.Renew = nil, secret
		world:event("SPELL_UPDATE_ICON")
		shows(button, 9001, "native")
	end)

	it("uses native count overflow notation without hiding zero or one", function()
		local world, button = setup()
		world.inventory[8079] = 10000
		world:event("BAG_UPDATE_DELAYED")
		shows(button, 108079, "*")
	end)
end)
