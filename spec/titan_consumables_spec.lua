local Wow = require("spec.support.wow")

-- Native dispatch/lockdown contract model, not WoW's secure execution engine.
local function setup(withTitan)
	local world = Wow.new()
	local env, ns = world.env, world.namespace
	env._G = env
	local listeners = {}
	world.objects, world.titanFrames = {}, {}
	world.items = {
		food = { enabled = true, id = 117, name = "Tough Jerky", count = 2 },
		water = { enabled = true, id = 159, name = "Refreshing Spring Water", count = 25 },
	}
	local function name(kind) return "ForeverMacroManager" .. (kind == "food" and "Food" or "Water") end
	ns.SmartConsumableSnapshot = function(kind)
		local copy = {}
		for key, value in pairs(world.items[kind]) do copy[key] = value end
		copy.pending = world.combat == true
		return copy
	end
	ns.WatchSmartConsumables = function(listener) listeners[#listeners + 1] = listener end
	ns.AnnouncementConfig = { enabled = true, output = "AUTO" }
	ns.AnnouncementNotice = function(message) world.messages[#world.messages + 1] = message end
	env.C_Item.GetItemIconByID = function(id) return id + 100000 end
	local broker = {}
	function broker:GetDataObjectByName(key) return world.objects[key] end
	function broker:NewDataObject(key, value)
		assert.is_nil(world.objects[key])
		world.objects[key] = value
		return value
	end
	env.LibStub = function() return broker end
	env.MenuUtil = { CreateContextMenu = function(frame, generator)
		world.menuFrame, world.menuGenerator = frame, generator
	end }
	env.ShowMacroFrame = function() world.macroOpens = (world.macroOpens or 0) + 1 end
	env.GameTooltip.SetItemByID = function(self, id) self.item = id end
	env.GameTooltip.GetOwner = function(self) return self.owner end
	for _, key in ipairs({ "UseItemByName", "UseAction", "RunMacroText", "CastSpellByName",
		"GetNumMacros", "GetMacroInfo", "CreateMacro", "EditMacro", "DeleteMacro" }) do
		env[key] = function() error("Titan actions must not call " .. key) end
	end
	local create = env.CreateFrame
	env.CreateFrame = function(kind, key, parent, template)
		local frame = create(kind, key, parent, template)
		frame.attributes = {}
		function frame:SetFrameStrata(value) self.frameStrata = value end
		function frame:SetFrameLevel(value) self.frameLevel = value end
		function frame:EnableMouse(value) self.mouseEnabled = value end
		function frame:SetAttribute(attribute, value)
			assert.is_false(world.combat == true, "No combat attribute mutation")
			self.attributes[attribute] = value
			world.mutations = (world.mutations or 0) + 1
		end
		function frame:GetAttribute(attribute) return self.attributes[attribute] end
		function frame:RegisterForClicks(...) self.clicks = { ... } end
		if template and template:find("Secure", 1, true) then
			assert.is_false(world.combat == true, "No combat protected creation")
			for _, method in ipairs({ "SetSize", "SetPoint", "ClearAllPoints", "Show", "Hide",
				"SetFrameStrata", "SetFrameLevel", "SetScript", "HookScript", "RegisterForClicks", "EnableMouse" }) do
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
			frame.nativeClick = frame.scripts.OnClick
		end
		local visible = frame.IsVisible
		function frame:IsVisible()
			if self.driver and world.combat then return false end
			return visible(self)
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
		for _, listener in ipairs(listeners) do listener() end
	end
	function world:object(kind) return self.objects[kind and name(kind) or "ForeverMacroManager"] end
	function world:titan(kind)
		local key = "TitanPanel" .. name(kind) .. "Button"
		local frame = env.CreateFrame("Button", key, env.UIParent)
		frame.ldb_obj = self:object(kind)
		frame.left, frame.bottom = kind == "food" and 100 or 300, 800
		frame:SetSize(110, 20)
		env[key], self.titanFrames[kind] = frame, frame
		self:tick()
		return frame
	end
	function world:remove(kind)
		env["TitanPanel" .. name(kind) .. "Button"] = nil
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
	if withTitan ~= false then world:titan("food"); world:titan("water") end
	return world
end

describe("independent Titan secure consumables", function()
	it("reserves each whole entry for its own native item action with independent UIParent anchors", function()
		local world = setup()
		for _, kind in ipairs({ "food", "water" }) do
			local button, frame = world:button(kind), world.titanFrames[kind]
			assert.same({ "LeftButtonUp", "RightButtonUp" }, button.clicks)
			assert.is_false(button.attributes.useOnKeyDown)
			assert.is_true(button.mouseEnabled)
			assert.equals(world.env.UIParent, button.parent.parent)
			assert.equals(world.env.UIParent, button.parent.anchorRelative)
			assert.is_false(button.parent.mouseEnabled)
			assert.equals("FULLSCREEN_DIALOG", button.parent:GetFrameStrata())
			assert.equals(button.parent:GetFrameStrata(), button:GetFrameStrata())
			assert.is_nil(button.frameStrata)
			assert.is_nil(button.frameLevel)
			assert.equals(world.env.UIParent, button.anchorRelative)
			assert.equals(frame:GetLeft(), button:GetLeft())
			assert.equals(110, button:GetWidth())
			assert.equals(20, button:GetHeight())
			world:click(kind)
			assert.equals("item:" .. world.items[kind].id, world.used)
		end
	end)

	it("shows each selected-item icon/count and native item tooltip; right-click never consumes or opens macros", function()
		local world = setup()
		for _, kind in ipairs({ "food", "water" }) do
			local item, button, object = world.items[kind], world:button(kind), world:object(kind)
			assert.equals(item.id + 100000, object.icon)
			assert.equals("x" .. item.count, object.text)
			button:Fire("OnEnter")
			assert.equals(item.id, world.env.GameTooltip.item)
			assert.equals(button, world.env.GameTooltip.owner)
			assert.is_true(world.env.GameTooltip.shown)
			assert.matches("hover=secure overlay", world.env.GameTooltip.line, 1, true)
			object.OnTooltipShow(world.env.GameTooltip)
			assert.equals(item.id, world.env.GameTooltip.item)
			assert.matches("hover=broker display", world.env.GameTooltip.line, 1, true)
			button:Fire("OnLeave")
			assert.is_false(world.env.GameTooltip.shown)
			local receipts = #world.errors
			world:click(kind, "RightButton")
			assert.equals(button, world.menuFrame)
			local generator = world.menuGenerator
			object.OnClick(world.titanFrames[kind], "RightButton")
			assert.equals(world.titanFrames[kind], world.menuFrame)
			assert.equals(generator, world.menuGenerator)
			assert.equals(receipts, #world.errors)
			object.OnClick(world.titanFrames[kind], "LeftButton")
		end
		assert.is_nil(world.used)
		assert.is_nil(world.macroOpens)
		world:object().OnClick(world.env.UIParent, "LeftButton")
		assert.equals(1, world.macroOpens)
	end)

	it("replays the recorded matching-strata broker receipt without inferring native pointer delivery", function()
		local world = setup()
		world.items.water.id = 8766
		world:changed()
		-- Replay the observed layers, not a model of the client's hit testing.
		local button = world:button("water")
		button.parent:SetFrameStrata("MEDIUM")
		button:SetFrameStrata("MEDIUM")
		button:SetFrameLevel(2)
		local mutations = world.mutations
		world:object("water").OnClick(world.titanFrames.water, "LeftButton")
		assert.equals(2, #world.errors)
		assert.matches("FMM Water DIAG BROKER: visible=true type1=item item1=item:8766", world.errors[1], 1, true)
		assert.matches("overlay did not receive this click", world.errors[1], 1, true)
		assert.matches("source=MEDIUM/1 overlay=MEDIUM/2 root=MEDIUM/1", world.errors[2], 1, true)
		assert.equals(world.errors[2], world.messages[#world.messages])
		assert.equals(mutations, world.mutations)
		assert.is_nil(world.used)
		assert.is_nil(world.macroOpens)
		assert.same({}, world.chat)
	end)

	it("emits separate PreClick and post-native OnClick receipts without replacing native dispatch or confirming consumption", function()
		local world = setup()
		local food = world:button("food")
		assert.equals(food.nativeClick, food.scripts.OnClick)
		local phases = {}
		world.env.UIErrorsFrame.AddMessage = function(_, message)
			phases[#phases + 1] = { message = message, used = world.used }
		end
		food:Fire("PreClick", "LeftButton")
		food:Fire("OnClick", "LeftButton", false)
		assert.equals(2, #phases)
		assert.matches("DIAG PRE: visible=true type1=item item1=item:117", phases[1].message, 1, true)
		assert.is_nil(phases[1].used)
		assert.matches("DIAG OVERLAY:", phases[2].message, 1, true)
		assert.matches("down=false keyDown=false; receipt only; item use unconfirmed", phases[2].message, 1, true)
		assert.equals("item:117", phases[2].used)
	end)

	it("reports a PreClick layer rejection and cleared attributes rather than a silent ignored click", function()
		local world = setup()
		world.titanFrames.food:SetFrameLevel(30)
		world:click("food")
		assert.matches("DIAG PRE: visible=false type1=nil item1=nil; PreClick disarmed: Titan layer changed",
			world.errors[1], 1, true)
		assert.matches("source=MEDIUM/30 overlay=FULLSCREEN_DIALOG/2 root=FULLSCREEN_DIALOG/1", world.errors[2], 1, true)
		assert.matches("DIAG OVERLAY:", world.errors[3], 1, true)
		assert.is_nil(world.used)
	end)

	it("explains absent/hidden or disabled consume targets when the display receives the click", function()
		local world = setup(false)
		world:object("food").OnClick(world.env.UIParent, "LeftButton")
		assert.matches("BROKER(other display): visible=absent type1=nil item1=nil", world.errors[1], 1, true)
		assert.matches("Titan entry absent or hidden", world.errors[1], 1, true)
		assert.is_nil(world:button("food"))
		world:titan("food")
		world.items.food.enabled = false
		world:changed()
		world:object("food").OnClick(world.titanFrames.food, "LeftButton")
		assert.matches("visible=false type1=nil item1=nil", world.errors[3], 1, true)
		assert.matches("no enabled selection", world.errors[3], 1, true)
		assert.is_nil(world.used)
	end)

	it("keeps combat diagnostics read-only while explaining the hidden armed overlay", function()
		local world = setup()
		local mutations = world.mutations
		world.combat = true
		world:event("PLAYER_REGEN_DISABLED")
		world:object("water").OnClick(world.titanFrames.water, "LeftButton")
		assert.matches("FMM Water DIAG BROKER: visible=false type1=item item1=item:159; combat", world.errors[1], 1, true)
		assert.equals(mutations, world.mutations)
		assert.is_nil(world.used)
	end)

	it("redacts secret native attributes rather than copying them into visible receipts", function()
		local world = setup()
		local secret = "item:private-value"
		world.secrets[secret] = true
		world:button("food").attributes.item1 = secret
		world:object("food").OnClick(world.titanFrames.food, "LeftButton")
		assert.matches("item1=secret", world.errors[1], 1, true)
		assert.is_nil(world.errors[1]:find(secret, 1, true))
		assert.is_nil(world.used)
	end)

	it("does not need a main Titan frame or either other consumable frame", function()
		for _, kind in ipairs({ "food", "water" }) do
			local world = setup(false)
			assert.is_nil(world:button(kind))
			world:titan(kind)
			assert.is_true(world:button(kind):IsVisible())
			world:click(kind)
			assert.equals("item:" .. world.items[kind].id, world.used)
		end
	end)

	it("refreshes a hovered native tooltip with selection changes and hides only its own unavailable tooltip", function()
		local world = setup()
		local tip = world.env.GameTooltip
		world:button("food"):Fire("OnEnter")
		world.items.food.id, world.items.food.count = 1113, 5
		world:changed()
		assert.equals(1113, tip.item)
		assert.is_true(tip.shown)
		world:click("food")
		assert.equals("item:1113", world.used)
		world:button("water"):Fire("OnEnter")
		world:button("food"):Fire("OnLeave")
		assert.is_true(tip.shown)
		assert.equals(159, tip.item)
		world.items.water.enabled = false
		world:changed()
		assert.is_false(tip.shown)
		world:button("food"):Fire("OnEnter")
		world.combat = true
		world:changed()
		assert.is_false(tip.shown)
	end)

	it("keeps the other item usable when main and either consumable are hidden or absent", function()
		for _, kind in ipairs({ "food", "water" }) do
			for _, absent in ipairs({ false, true }) do
				local world = setup()
				local main = world.env.CreateFrame("Button", nil, world.env.UIParent)
				main.ldb_obj = world:object()
				world.env.TitanPanelForeverMacroManagerButton = main
				main:Hide()
				if absent then world:remove(kind) else world.titanFrames[kind]:Hide() end
				world:tick()
				local other = kind == "food" and "water" or "food"
				assert.is_false(world:button(kind):IsVisible())
				assert.is_nil(world:button(kind).attributes.item1)
				assert.is_true(world:button(other):IsVisible())
				world:click(other)
				assert.equals("item:" .. world.items[other].id, world.used)
				if absent then world:titan(kind) else world.titanFrames[kind]:Show() end
				world:tick()
				assert.is_true(world:button(kind):IsVisible())
			end
		end
	end)

	it("tracks scaled full bounds but keeps the independent overlay layer when Titan changes its layer", function()
		local world = setup()
		world.env.UIParent:SetScale(0.8)
		local frame = world.titanFrames.food
		frame:SetScale(0.75)
		frame.left, frame.bottom = 420, 600
		frame:SetSize(175, 28)
		frame:SetFrameStrata("HIGH")
		frame:SetFrameLevel(20)
		frame.GetText = function() error("No text parsing or measurement") end
		world.env.TitanPanelForeverMacroManagerFoodButtonText = nil
		world.env.Titan_G = nil
		world:object("food").label = "|cffff0000Custom |T999:16|t label|r"
		world:tick()
		local food = world:button("food")
		assert.near(315, food:GetLeft(), 0.00001)
		assert.near(450, food:GetBottom(), 0.00001)
		assert.near(131.25, food:GetWidth(), 0.00001)
		assert.near(21, food:GetHeight(), 0.00001)
		assert.equals("HIGH", frame:GetFrameStrata())
		assert.equals(20, frame:GetFrameLevel())
		assert.equals("FULLSCREEN_DIALOG", food:GetFrameStrata())
		assert.equals(2, food:GetFrameLevel())
		assert.equals("FULLSCREEN_DIALOG", world:button("water"):GetFrameStrata())
		local mutations = world.mutations
		world:tick()
		assert.equals(mutations, world.mutations)
		world:click("food")
		assert.equals("item:117", world.used)
	end)

	it("disarms only the entry with mismatched identity or invalid/unpositioned geometry", function()
		for _, change in ipairs({
			function(w) w.titanFrames.food.ldb_obj = {} end,
			function(w) w.titanFrames.food.unpositioned = true end,
			function(w) w.titanFrames.food:SetWidth(0) end,
			function(w) w.titanFrames.food:SetHeight(-1) end,
			function(w) w.titanFrames.food:SetScale(0) end,
			function(w) w.titanFrames.food:SetScale(math.huge) end,
			function(w) w.titanFrames.food.left = 0 / 0 end,
			function(w) w.titanFrames.food.bottom = math.huge end,
			function(w) w.secrets[w.titanFrames.food.left] = true end,
		}) do
			local world = setup()
			change(world)
			world:tick()
			assert.is_false(world:button("food"):IsVisible())
			assert.is_nil(world:button("food").attributes.type1)
			assert.is_true(world:button("water"):IsVisible())
			world:click("food")
			assert.is_nil(world.used)
		end
	end)

	it("rejects overflowing converted bounds rather than mutating protected geometry", function()
		local world = setup()
		world.env.UIParent:SetScale(1e-310)
		world.titanFrames.food.GetEffectiveScale = function() return 1 end
		world:tick()
		assert.is_false(world:button("food"):IsVisible())
		assert.is_nil(world:button("food").attributes.item1)
		assert.is_true(world:button("water"):IsVisible())
	end)

	it("disarms overlapping whole-entry targets, recovering independently when one is hidden", function()
		local world = setup()
		world.titanFrames.water.left = 150
		world:click("food")
		assert.is_nil(world.used)
		world:tick()
		assert.is_false(world:button("food"):IsVisible())
		assert.is_false(world:button("water"):IsVisible())
		world.titanFrames.food:Hide()
		world:tick()
		world:click("water")
		assert.equals("item:159", world.used)
	end)

	it("disarms disabled/empty entries without disabling the other and restores the current item/icon/count", function()
		local world = setup()
		world.items.food.enabled = false
		world:changed()
		assert.equals("off", world:object("food").text)
		assert.is_false(world:button("food"):IsVisible())
		assert.is_true(world:button("water"):IsVisible())
		world.items.water.id, world.items.water.count = nil, 0
		world:changed()
		assert.equals("none", world:object("water").text)
		assert.equals(134400, world:object("water").icon)
		assert.is_false(world:button("water"):IsVisible())
		world.items.food.enabled, world.items.food.id, world.items.food.count = true, 1113, 5
		world:changed()
		assert.equals(101113, world:object("food").icon)
		assert.equals("x5", world:object("food").text)
		world:click("food")
		assert.equals("item:1113", world.used)
	end)

	it("rejects stale movement, resizing, hiding, identity and selection at pre-click without consuming", function()
		for _, change in ipairs({
			function(w) w.titanFrames.food.left = 450 end,
			function(w) w.titanFrames.food:SetWidth(125) end,
			function(w) w.titanFrames.food:Hide() end,
			function(w) w.titanFrames.food.ldb_obj = {} end,
			function(w) w.items.food.id = 1113 end,
			function(w) w.items.food.count = 0 end,
		}) do
			local world = setup()
			change(world)
			world:click("food")
			assert.is_nil(world.used)
			assert.is_nil(world:button("food").attributes.item1)
			world:click("water")
			assert.equals("item:159", world.used)
		end
	end)

	it("never leaves an old visible target when Titan replaces or removes its frame", function()
		local world = setup()
		local old = world.titanFrames.food
		world:remove("food")
		world:click("food")
		assert.is_nil(world.used)
		local replacement = world:titan("food")
		assert.is_not.equals(old, replacement)
		world:click("food")
		assert.equals("item:117", world.used)
	end)

	it("makes no protected mutations in combat and refreshes current selection/geometry after combat", function()
		local world = setup()
		local mutations = world.mutations
		world.combat = true
		world:event("PLAYER_REGEN_DISABLED")
		world.items.food.id, world.items.food.count = 1113, 5
		world.titanFrames.food.left = 500
		world.titanFrames.water:Hide()
		world:changed()
		world:tick()
		world:click("food")
		assert.equals("pending (combat)", world:object("food").text)
		assert.equals(mutations, world.mutations)
		assert.is_nil(world.used)
		assert.is_false(world:button("food"):IsVisible())
		world.combat = false
		world:event("PLAYER_REGEN_ENABLED")
		world:changed()
		world:tick()
		assert.equals(500, world:button("food"):GetLeft())
		assert.is_false(world:button("water"):IsVisible())
		world:click("food")
		assert.equals("item:1113", world.used)
	end)

	it("defers first secure creation when a lone Water entry arrives during combat", function()
		local world = setup(false)
		world.combat = true
		world:titan("water")
		assert.is_nil(world:button("water"))
		world.combat = false
		world:event("PLAYER_REGEN_ENABLED")
		assert.is_true(world:button("water"):IsVisible())
		assert.is_false(world:button("food"):IsVisible())
		world:click("water")
		assert.equals("item:159", world.used)
	end)
end)
