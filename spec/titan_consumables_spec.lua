local Wow = require("spec.support.wow")

-- Native dispatch/lockdown contract model, not WoW's secure execution engine.
local function setup(withTitan, withLibrary, saved)
	local world = Wow.new()
	local env, ns = world.env, world.namespace
	env._G = env
	local listeners = {}
	env.ForeverMacroManagerDB = saved or {}
	world.bags, world.counts, world.auras = { [0] = {} }, {}, {}
	world.objects, world.titanFrames = {}, {}
	world.items = {
		food = { enabled = true, id = 117, name = "Tough Jerky", count = 2, totalCount = 12 },
		water = { enabled = true, id = 159, name = "Refreshing Spring Water", count = 25, totalCount = 40 },
		bandage = { enabled = true, id = 14530, name = "Heavy Runecloth Bandage", count = 4, totalCount = 9,
			action = "/use [@player,nocombat] item:14530" },
	}
	local suffixes = { food = "Food", water = "Water", foodBuffs = "FoodBuffs", bandage = "Bandage" }
	local function name(kind) return "ForeverMacroManager" .. suffixes[kind] end
	env.C_Item.GetItemInfo = function(id)
		local item = world.items[id]
		if item and not item.loading then return item.name, nil, nil, nil, item.level or 0 end
	end
	env.C_Item.GetItemCount = function(id, bank, uses, reagentBank, accountBank)
		assert.is_false(bank); assert.is_false(uses); assert.is_false(reagentBank); assert.is_false(accountBank)
		return world.counts[id] or 0
	end
	env.C_Item.IsUsableItem = function(id) return not world.items[id].unusable end
	env.C_UnitAuras = { GetPlayerAuraBySpellID = function(id)
		world.auraReads = (world.auraReads or 0) + 1
		return world.auras[id]
	end }
	ns.SmartConsumableSnapshot = function(kind)
		world.snapshots = (world.snapshots or 0) + 1
		local copy = {}
		for key, value in pairs(world.items[kind]) do copy[key] = value end
		copy.pending = world.combat == true
		return copy
	end
	ns.WatchSmartConsumables = function(listener) listeners[#listeners + 1] = listener end
	ns.ShowBandageMenu = function(frame) world.menuFrame, world.bandageMenu = frame, true end
	ns.ShowFoodChoiceMenu = function(frame) world.menuFrame, world.foodChoiceMenu = frame, true end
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
	function world:library(available)
		env.LibStub = available and function() return broker end or nil
	end
	world:library(withLibrary ~= false)
	local tick = world.tick
	function world:tick(elapsed) tick(self, elapsed or 0.2) end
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
				elseif mouse == "LeftButton" and self.attributes.type1 == "macro" and not world.combat then
					-- Contract model only; does not prove secure execution, taint or native parsing.
					world.usedMacro = self.attributes.macrotext1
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
	world.titanEvents = world.frames[#world.frames]
	world:event("PLAYER_LOGIN")
	function world:changed()
		for _, listener in ipairs(listeners) do listener() end
	end
	function world:object(kind) return self.objects[kind and name(kind) or "ForeverMacroManager"] end
	function world:titan(kind)
		local key = "TitanPanel" .. name(kind) .. "Button"
		local frame = env.CreateFrame("Button", key, env.UIParent)
		frame.ldb_obj = self:object(kind)
		frame.left, frame.bottom = ({ food = 100, water = 300, foodBuffs = 500, bandage = 700 })[kind], 800
		frame:SetSize(110, 20)
		local getLeft = frame.GetLeft
		function frame:GetLeft()
			world.geometryReads = (world.geometryReads or 0) + 1
			return getLeft(self)
		end
		env[key], self.titanFrames[kind] = frame, frame
		self:event("PLAYER_ENTERING_WORLD")
		self:tick()
		return frame
	end
	function world:remove(kind)
		env["TitanPanel" .. name(kind) .. "Button"] = nil
	end
	function world:button(kind)
		return self.named["ForeverMacroManagerTitan" .. suffixes[kind]]
	end
	function world:click(kind, mouse)
		local button = self:button(kind)
		if not button or not button:IsVisible() then return end
		mouse = mouse or "LeftButton"
		button:Fire("PreClick", mouse)
		button:Fire("OnClick", mouse)
	end
	function world:buffFoods(counts, order)
		self.bags[0], self.counts = {}, counts
		for id in pairs(counts) do
			self.bags[0][#self.bags[0] + 1] = id
			self.items[id] = self.items[id] or { name = "Food " .. id }
		end
		self:event("BAG_UPDATE_DELAYED")
		self:tick(0)
		if order then
			for _, id in ipairs(order) do ns.SetFoodBuffSelected(id, true) end
		end
	end
	if withTitan ~= false then world:titan("bandage") end
	return world
end

describe("remaining Titan Best Bandage", function()
	it("arms an independent native bandage macro target, projects counts, and keeps right-click actionless", function()
		local world = setup(false)
		world:titan("bandage")
		assert.equals("FMM Best Bandage", world:object("bandage").label)
		local button = world:button("bandage")
		assert.equals(button.nativeClick, button.scripts.OnClick)
		assert.equals("macro", button.attributes.type1)
		assert.equals("/use [@player,nocombat] item:14530", button.attributes.macrotext1)
		assert.equals("x4 (9)", world:object("bandage").text)
		world:click("bandage", "RightButton")
		assert.is_true(world.bandageMenu)
		assert.is_nil(world.usedMacro)
		world:click("bandage")
		assert.equals("/use [@player,nocombat] item:14530", world.usedMacro)
	end)

	it("disarms a stale bandage target mode at PreClick without overwriting native dispatch", function()
		local world = setup(false)
		world:titan("bandage")
		world.items.bandage.action = "/use [@target,help,nodead,nocombat][@player,nocombat] item:14530"
		world:click("bandage")
		assert.is_nil(world.usedMacro)
		assert.is_nil(world:button("bandage").attributes.macrotext1)
		world:tick()
		world:click("bandage")
		assert.equals(world.items.bandage.action, world.usedMacro)
	end)

	it("hides bandages in combat without protected changes, then rearms the current item after combat", function()
		local world = setup(false)
		world:titan("bandage")
		local mutations = world.mutations
		world.combat = true
		world:event("PLAYER_REGEN_DISABLED")
		world.items.bandage.id = 1251
		world.items.bandage.action = "/use [@player,nocombat] item:1251"
		world:tick()
		world:click("bandage")
		assert.is_nil(world.usedMacro)
		assert.equals(mutations, world.mutations)
		assert.equals("pending (combat)", world:object("bandage").text)
		world.combat = false
		world:event("PLAYER_REGEN_ENABLED")
		world:click("bandage")
		assert.equals("/use [@player,nocombat] item:1251", world.usedMacro)
	end)

	it("rejects bandage depletion and hidden frames immediately before dispatch", function()
		for _, change in ipairs({
			function(world) world.items.bandage.count = 0 end,
			function(world) world.titanFrames.bandage:Hide() end,
		}) do
			local world = setup()
			world:titan("bandage")
			change(world)
			world:click("bandage")
			assert.is_nil(world.usedMacro)
			assert.is_nil(world:button("bandage").attributes.macrotext1)
		end
	end)

end)
