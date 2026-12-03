local Wow = require("spec.support.wow")

-- This models native dispatch/lockdown contracts, not WoW's secure execution engine.
local function setup(withTitan)
	local world = Wow.new()
	local env, ns = world.env, world.namespace
	env._G = env
	local smartListeners, announcementListeners = {}, {}
	world.items = {
		food = { enabled = true, id = 117, name = "Tough Jerky", count = 2 },
		water = { enabled = true, id = 159, name = "Refreshing Spring Water", count = 25 },
	}
	ns.SmartConsumableSnapshot = function(kind)
		local item, copy = world.items[kind], {}
		for key, value in pairs(item) do copy[key] = value end
		copy.pending = world.combat == true
		return copy
	end
	ns.WatchSmartConsumables = function(listener) smartListeners[#smartListeners + 1] = listener end
	ns.WatchAnnouncementSettings = function(listener) announcementListeners[#announcementListeners + 1] = listener end
	ns.AnnouncementConfig = { enabled = true, output = "AUTO" }
	ns.SmartConsumableState = function() return "Ready" end
	ns.AnnouncementNotice = function(message) world.messages[#world.messages + 1] = message end
	env.ForeverMacroManagerDB = {}
	env.C_Item.GetItemIconByID = function(id) return id end
	local broker = {}
	function broker:GetDataObjectByName() return world.object end
	function broker:NewDataObject(_, value)
		assert.is_nil(world.object)
		world.object = value
		return value
	end
	env.LibStub = function() return broker end
	env.MenuUtil = { CreateContextMenu = function(frame, generator)
		world.menuFrame, world.menuGenerator = frame, generator
		world.menuCount = (world.menuCount or 0) + 1
	end }
	env.ShowMacroFrame = function() world.macroOpens = (world.macroOpens or 0) + 1 end
	env.GameTooltip.SetItemByID = function(self, id) self.item = id end
	for _, name in ipairs({ "UseItemByName", "UseAction", "RunMacroText", "CastSpellByName",
		"GetNumMacros", "GetMacroInfo", "CreateMacro", "EditMacro", "DeleteMacro" }) do
		env[name] = function() error("Titan actions must not call " .. name) end
	end
	local create = env.CreateFrame
	env.CreateFrame = function(kind, name, parent, template)
		local frame = create(kind, name, parent, template)
		frame.template, frame.attributes = template, {}
		function frame:SetFrameStrata(value) self.frameStrata = value end
		function frame:SetFrameLevel(value) self.frameLevel = value end
		function frame:SetAttribute(key, value)
			assert.is_false(world.combat == true, "No combat attribute mutation")
			self.attributes[key] = value
			world.mutations = (world.mutations or 0) + 1
		end
		function frame:RegisterForClicks(...) self.clicks = { ... } end
		if template and template:find("Secure", 1, true) then
			assert.is_false(world.combat == true, "No combat protected creation")
			for _, method in ipairs({ "SetSize", "SetPoint", "ClearAllPoints", "Show", "Hide",
				"SetFrameStrata", "SetFrameLevel", "SetScript", "HookScript", "RegisterForClicks" }) do
				local original = frame[method]
				frame[method] = function(self, ...)
					assert.is_false(world.combat == true, "No combat protected mutation: " .. method)
					world.mutations = (world.mutations or 0) + 1
					return original(self, ...)
				end
			end
		end
		if template == "SecureActionButtonTemplate" then
			frame.scripts.OnClick = function(self, mouse)
				if mouse == "LeftButton" and self.attributes.type1 == "item" then
					world.used = self.attributes.item1
				end
			end
		end
		local visible = frame.IsVisible
		function frame:IsVisible()
			if self.driver and world.combat then return false end
			return visible(self)
		end
		local createFont = frame.CreateFontString
		function frame:CreateFontString()
			local text = createFont(self)
			function text:GetParent() return self.parent end
			function text:SetWordWrap(value) self.wrap = value end
			function text:SetSpacing(value) self.spacing = value end
			function text:GetSpacing() return self.spacing or 0 end
			function text:GetJustifyH() return self.justify or "LEFT" end
			function text:IsTruncated() return self.truncated or false end
			function text:GetUnboundedStringWidthForText(value)
				local icons = 0
				value = value:gsub("|T%d+:14:14:0:0|t", function()
					icons = icons + 14
					return ""
				end):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
				local _, size = self:GetFont()
				return icons + #value * size / 2 * (self.nativeGlyphScale or 1)
			end
			function text:GetStringWidth() return self:GetUnboundedStringWidthForText(self.text) end
			return text
		end
		return frame
	end
	env.RegisterStateDriver = function(frame, state, driver)
		assert.is_false(world.combat == true)
		assert.equals("visibility", state)
		assert.equals("[combat] hide; show", driver)
		frame.driver = driver
	end
	world:load("Broker.lua")
	world:load("TitanConsumables.lua")
	world:event("PLAYER_LOGIN")
	function world:changed()
		for _, listener in ipairs(smartListeners) do listener() end
	end
	function world:render()
		local prefix = self.titanSettings.ShowLabelText and (self.titanSettings.CustomLabelTextShow
			and self.titanSettings.CustomLabelText or self.object.label .. ": ") or ""
		local value = self.titanSettings.ShowRegularText and self.object.text or ""
		self.text:SetText(prefix .. "|cffffffff" .. value .. "|r")
		self.text:SetSize(self.text:GetStringWidth(), 14)
	end
	function world:titan()
		self.titanSettings = { ShowRegularText = true, ShowLabelText = true }
		env.Titan_G = { plugins = { GetVar = function(_, key) return self.titanSettings[key] end } }
		self.titanFrame = env.CreateFrame("Button", "TitanPanelForeverMacroManagerButton", env.UIParent)
		self.titanFrame.ldb_obj = self.object
		self.text = self.titanFrame:CreateFontString()
		self.text:SetFont("Titan.ttf", 14, "")
		self.text.left, self.text.bottom = 100, 800
		env.TitanPanelForeverMacroManagerButton = self.titanFrame
		env.TitanPanelForeverMacroManagerButtonText = self.text
		self:render()
		self:tick()
	end
	function world:button(kind)
		return self.named["ForeverMacroManagerTitan" .. (kind == "food" and "Food" or "Water")]
	end
	function world:click(kind, mouse)
		local button = self:button(kind)
		if not button or not button:IsVisible() then return end
		mouse = mouse or "LeftButton"
		button:Fire("PreClick", mouse)
		button:Fire("OnClick", mouse)
	end
	if withTitan ~= false then world:titan() end
	return world
end

describe("single-entry Titan secure consumables", function()
	it("independently consumes authoritative food and water using native item actions and no macros", function()
		local world = setup()
		assert.equals("|T117:14:14:0:0|t Food x2 | |T159:14:14:0:0|t Water x25", world.object.text)
		local food, water = world:button("food"), world:button("water")
		assert.same({ "LeftButtonUp", "RightButtonUp" }, food.clicks)
		assert.is_false(food.attributes.useOnKeyDown)
		assert.equals(world.env.UIParent, food.parent.parent)
		assert.equals(world.env.UIParent, food.anchorRelative)
		assert.equals(135, food:GetLeft()) -- 100 + "FMM: " (5 * 7).
		assert.equals(70, food:GetWidth()) -- Icon (14), space (7) and Food x2 (49).
		assert.equals(226, water:GetLeft())
		world:click("food")
		assert.equals("item:117", world.used)
		world:click("water")
		assert.equals("item:159", world.used)
	end)

	it("keeps item names in native tooltips and shares right-click settings without consuming or opening macros", function()
		local world = setup()
		local food = world:button("food")
		food:Fire("OnEnter")
		assert.equals(117, world.env.GameTooltip.item)
		assert.equals(food, world.env.GameTooltip.owner)
		assert.is_true(world.env.GameTooltip.shown)
		world:button("water"):Fire("OnEnter")
		assert.equals(159, world.env.GameTooltip.item)
		food:Fire("OnLeave")
		assert.is_false(world.env.GameTooltip.shown)
		world:click("food", "RightButton")
		assert.equals(food, world.menuFrame)
		local generator = world.menuGenerator
		world:click("water", "RightButton")
		assert.equals(world:button("water"), world.menuFrame)
		assert.equals(generator, world.menuGenerator)
		assert.is_nil(world.used)
		assert.is_nil(world.macroOpens)
		world.object.OnClick(world.titanFrame, "RightButton")
		assert.equals(generator, world.menuGenerator)
		world.object.OnClick(world.titanFrame, "LeftButton")
		assert.equals(1, world.macroOpens)
		local tip = { lines = {} }
		function tip:AddLine(line) self.lines[#self.lines + 1] = line end
		function tip:AddDoubleLine(left, right) self:AddLine(left .. ": " .. right) end
		world.object.OnTooltipShow(tip)
		assert.matches("Tough Jerky x2", table.concat(tip.lines, "\n"), 1, true)
	end)

	it("does not create protected resources without Titan, and handles late or missing text safely", function()
		local world = setup(false)
		world:tick()
		assert.is_nil(world:button("food"))
		world:titan()
		assert.is_true(world:button("food"):IsVisible())
		world.env.TitanPanelForeverMacroManagerButtonText = nil
		world:tick()
		assert.is_false(world:button("food"):IsVisible())
		assert.is_nil(world:button("food").attributes.item1)
		assert.matches("absent/hidden", world.namespace.TitanConsumableStatus, 1, true)
	end)

	it("disarms hidden entry/text, text-off, clipped, mismatched and unavailable geometry", function()
		for _, change in ipairs({
			function(w) w.titanFrame:Hide() end,
			function(w) w.env.TitanPanelForeverMacroManagerButton = nil end,
			function(w) w.text:Hide() end,
			function(w) w.titanSettings.ShowRegularText = false; w:render() end,
			function(w) w.text:SetText("Other addon: Food x2 | Water x25") end,
			function(w) w.text:SetWidth(1) end,
			function(w) w.text.unpositioned = true end,
			function(w) w.text.GetStringWidth = function() return nil end end,
			function(w) w.secrets[w.text.left] = true end,
			function(w) w.text.truncated = true end,
			function(w) w.text.justify = "RIGHT" end,
			function(w) w.text.parent = w.env.UIParent end,
			function(w) w.titanSettings.CustomLabelTextShow = true
				w.titanSettings.CustomLabelText = "|T134400:16|t"; w:render() end,
			function(w) w.titanFrame.ldb_obj = {} end,
		}) do
			local world = setup()
			change(world)
			world:tick()
			world:click("food")
			assert.is_false(world:button("food"):IsVisible())
			assert.is_false(world:button("water"):IsVisible())
			assert.is_nil(world.used)
		end
	end)

	it("tracks custom/hidden labels, formatting, native font, position and effective scales without matching the label", function()
		local world = setup()
		world.titanSettings.CustomLabelTextShow = true
		world.titanSettings.CustomLabelText = "|cffff0000Food x2|r "
		world.text:SetFont("Other.ttf", 20, "OUTLINE")
		world.text.left, world.text.bottom = 300, 600
		world.titanFrame:SetScale(0.75)
		world.env.UIParent:SetScale(0.8)
		world:render()
		world:tick()
		local food = world:button("food")
		assert.near((300 + 80) * 0.75, food:GetLeft(), 0.00001)
		assert.near(94 * 0.75, food:GetWidth(), 0.00001)
		assert.near(600 * 0.75, food:GetBottom(), 0.00001)
		world.titanSettings.ShowLabelText = false
		world:render()
		world:tick()
		assert.near(300 * 0.75, food:GetLeft(), 0.00001)
		world:click("food")
		assert.equals("item:117", world.used)
	end)

	it("follows icon-induced text offsets and Titan layers but does not churn protected attributes when unchanged", function()
		local world = setup()
		world.text.left = 118
		world.titanFrame:SetFrameStrata("HIGH")
		world.titanFrame:SetFrameLevel(20)
		world:tick()
		local food = world:button("food")
		assert.equals(153, food:GetLeft())
		assert.equals("HIGH", food:GetFrameStrata())
		assert.equals(21, food:GetFrameLevel())
		local mutations = world.mutations
		world:tick()
		assert.equals(mutations, world.mutations)
		world.text:SetText("|cffaabbccFMM: |r|cff00ff00" .. world.object.text .. "|r")
		world:tick()
		assert.equals(mutations, world.mutations)
		assert.is_true(food:IsVisible())
	end)

	it("measures in the rendered native font context rather than a copied font at a different scale", function()
		local world = setup()
		world.text.nativeGlyphScale = 1.125
		world:render()
		world:tick()
		local food = world:button("food")
		assert.is_true(food:IsVisible())
		assert.near(139.375, food:GetLeft(), 0.00001)
		assert.near(77, food:GetWidth(), 0.00001)
		world:click("food")
		assert.equals("item:117", world.used)
		world.text:SetWidth(1)
		world:tick()
		assert.is_false(food:IsVisible())
		assert.matches("available=1.000", world.namespace.TitanConsumableStatus, 1, true)
		assert.matches("native=", world.namespace.TitanConsumableStatus, 1, true)
	end)

	it("updates trusted item icons with selection and rejects foreign embedded textures and missing native measurement", function()
		local world = setup()
		world.namespace.SetBrokerSetting("icon", "NONE")
		assert.equals("", world.object.icon)
		world.items.food.id = 1113
		world:changed()
		world:render()
		world:tick()
		assert.matches("|T1113:14:14:0:0|t Food x2", world.object.text, 1, true)
		world:click("food")
		assert.equals("item:1113", world.used)
		world.text:SetText(world.text:GetText():gsub("|T1113:", "|T999:"))
		world:tick()
		assert.is_false(world:button("food"):IsVisible())
		world:render()
		world.text.GetUnboundedStringWidthForText = false
		world:tick()
		assert.matches("native text measurement missing", world.namespace.TitanConsumableStatus, 1, true)
		assert.is_false(world:button("water"):IsVisible())
	end)

	it("does not inject untrusted icon paths into the broker", function()
		local world = setup()
		world.env.C_Item.GetItemIconByID = function() return "|T999:14|t" end
		world:changed()
		world:render()
		world:tick()
		assert.matches("|T134400:14:14:0:0|t Food x2", world.object.text, 1, true)
		assert.is_nil(world.object.text:find("|T999:", 1, true))
		world:click("food")
		assert.equals("item:117", world.used)
	end)

	it("omits disabled/empty/hidden components independently and restores available selections", function()
		local world = setup()
		world.namespace.SetBrokerSetting("showWater", false)
		world:render()
		world:tick()
		assert.is_false(world:button("water"):IsVisible())
		assert.is_true(world:button("food"):IsVisible())
		world.namespace.SetBrokerSetting("showWater", true)
		world.items.food.enabled = false
		world:changed()
		world:render()
		world:tick()
		assert.is_false(world:button("food"):IsVisible())
		assert.is_true(world:button("water"):IsVisible())
		world.items.water.id, world.items.water.count = nil, 0
		world:changed()
		world:render()
		world:tick()
		assert.is_false(world:button("water"):IsVisible())
		world.items.food.enabled = true
		world:changed()
		world.namespace.SetBrokerSetting("showWater", false)
		world:render()
		world:tick()
		assert.is_true(world:button("food"):IsVisible())
		world.namespace.SetBrokerSetting("showFood", false)
		world:render()
		world:tick()
		assert.is_false(world:button("food"):IsVisible())
		assert.is_nil(world:button("food").attributes.type1)
	end)

	it("rejects clicks between layout/selection changes and refresh instead of using stale targets", function()
		local world = setup()
		world.text.left = 400
		world:click("food")
		assert.is_nil(world.used)
		assert.is_nil(world:button("food").attributes.type1)
		world:tick()
		world.items.food.id = 1113
		world:click("food")
		assert.is_nil(world.used)
		world:changed()
		world:render()
		world:tick()
		world:click("food")
		assert.equals("item:1113", world.used)
	end)

	it("makes no protected mutations in combat and refreshes current item and geometry on exit", function()
		local world = setup()
		local mutations = world.mutations
		world.combat = true
		world:event("PLAYER_REGEN_DISABLED")
		world.items.food.id, world.items.food.count = 1113, 5
		world.text.left = 500
		world:changed()
		world.namespace.SetBrokerSetting("showWater", false)
		world:render()
		world:tick()
		world:click("food")
		assert.equals(mutations, world.mutations)
		assert.is_nil(world.used)
		assert.is_false(world:button("food"):IsVisible())
		world.combat = false
		world:event("PLAYER_REGEN_ENABLED")
		world:changed()
		world:render()
		world:tick()
		assert.equals(535, world:button("food"):GetLeft())
		assert.is_false(world:button("water"):IsVisible())
		world:click("food")
		assert.equals("item:1113", world.used)
	end)

	it("defers first secure creation until out of combat even when Titan arrives in combat", function()
		local world = setup(false)
		world.combat = true
		world:titan()
		assert.is_nil(world:button("food"))
		world.combat = false
		world:event("PLAYER_REGEN_ENABLED")
		world:tick()
		assert.is_true(world:button("food"):IsVisible())
	end)
end)
