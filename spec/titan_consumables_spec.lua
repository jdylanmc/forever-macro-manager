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
	world:load("FoodBuffCatalog.lua")
	world:load("FoodBuffs.lua")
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
	if withTitan ~= false then world:titan("food"); world:titan("water") end
	return world
end

local function managedFood(world)
	world.env.GetNumMacros = function() return 0, 0 end
	world.env.C_Item.GetItemInfoInstant = function(id)
		return id, nil, nil, nil, nil, 0, world.namespace.BANDAGES and world.namespace.BANDAGES[id] and 7 or 5
	end
	world.env.C_SkillInfo = { GetSkillLineInfoByID = function() return { rank = 300 } end }
	world.env.C_Container.GetContainerItemInfo = function(bag, slot)
		local id = world.bags[bag][slot]
		return { itemID = id, stackCount = world.counts[id] or 0, isLocked = false }
	end
	world:load("ConsumableCatalog.lua")
	world:load("BandageCatalog.lua")
	world:load("Bandages.lua")
	world:load("SmartConsumables.lua")
	world.namespace.InitializeSmartConsumables()
	world.namespace.WatchSmartConsumables(function() world:changed() end)
	world.namespace.RefreshSmartConsumables()
end

describe("independent Titan secure consumables", function()
	for _, example in ipairs({
		{ kind = "water", id = 159, restock = 18300 },
		{ kind = "bandage", id = 1251, restock = 14530 },
	}) do
		it("keeps depleted " .. example.kind .. " display across reload without secure item or macro actions", function()
			local kind, id = example.kind, example.id
			local world = setup(false)
			managedFood(world)
			world.bags[0], world.counts[id], world.items[id] = { id }, 3, { name = "Carried item" }
			world.namespace.RefreshSmartConsumables()
			world:titan(kind)
			assert.equals(id + 100000, world:object(kind).icon)
			assert.equals("x3 (3)", world:object(kind).text)
			world:click(kind)
			if kind == "water" then assert.equals("item:" .. id, world.used)
			else assert.equals("/use [@player,nocombat] item:" .. id, world.usedMacro) end
			world.used, world.usedMacro, world.counts[id] = nil, nil, 0
			world:click(kind)
			assert.is_nil(world.used)
			assert.is_nil(world.usedMacro)
			local button = world:button(kind)
			assert.is_nil(button.attributes.type1)
			assert.is_nil(button.attributes.item1)
			assert.is_nil(button.attributes.macrotext1)
			world.namespace.RefreshSmartConsumables()
			assert.equals("x0", world:object(kind).text)
			assert.equals(id + 100000, world:object(kind).icon)
			local reload = setup(false, true, world.env.ForeverMacroManagerDB)
			reload.env.C_Item.GetItemIconByID = function() error("cold artwork") end
			managedFood(reload)
			reload:titan(kind)
			assert.equals("x0", reload:object(kind).text)
			assert.equals(id + 100000, reload:object(kind).icon)
			assert.is_nil(reload:button(kind))
			reload:object(kind).OnTooltipShow(reload.env.GameTooltip)
			assert.equals(id, reload.env.GameTooltip.item)
			reload.env.C_Item.GetItemIconByID = function(item) return item + 100000 end
			reload.bags[0], reload.counts[example.restock], reload.items[example.restock] =
				{ example.restock }, 2, { name = "Better restock" }
			reload.namespace.RefreshSmartConsumables()
			assert.equals("x2 (2)", reload:object(kind).text)
			assert.equals(example.restock + 100000, reload:object(kind).icon)
			reload.namespace.SetSmartConsumableSetting(kind .. "Enabled", false)
			assert.equals("off", reload:object(kind).text)
			reload.namespace.SetSmartConsumableSetting(kind .. "Enabled", true)
			reload.env.C_Container.GetContainerNumSlots = function() error("bags unavailable") end
			reload.namespace.RefreshSmartConsumables()
			assert.equals("unavailable", reload:object(kind).text)
			assert.equals(example.restock + 100000, reload:object(kind).icon)
			assert.is_nil(reload:button(kind).attributes.type1)
		end)
	end

	it("keeps Food Buffs memory display-only across empty reload and removes deselected identities", function()
		local world = setup(false)
		world:buffFoods({ [13932] = 4 }, { 13932, 249870 })
		world:titan("foodBuffs")
		world.counts[13932] = 0
		world:click("foodBuffs")
		assert.is_nil(world.used)
		assert.is_nil(world:button("foodBuffs").attributes.type1)
		world:buffFoods({})
		assert.equals("x0 (0) [No buff]", world:object("foodBuffs").text)
		assert.equals(113932, world:object("foodBuffs").icon)
		local reload = setup(false, true, world.env.ForeverMacroManagerDB)
		reload.env.C_Item.GetItemIconByID = function() return nil end
		reload:titan("foodBuffs")
		assert.equals(113932, reload:object("foodBuffs").icon)
		assert.equals("x0 (0) [No buff]", reload:object("foodBuffs").text)
		assert.is_nil(reload:button("foodBuffs"))
		reload.namespace.SetFoodBuffSelected(13932, false)
		assert.equals(134400, reload:object("foodBuffs").icon)
		assert.is_nil(reload.namespace.FoodBuffSnapshot().displayId)
		reload:buffFoods({ [249870] = 2 }, { 249870 })
		assert.equals("x2 (2) [No buff]", reload:object("foodBuffs").text)
		reload:click("foodBuffs")
		assert.equals("item:249870", reload.used)
	end)

	it("keeps last-food x0 across reload entirely separate from native consume targets", function()
		local world = setup(false)
		managedFood(world)
		world:titan("food")
		assert.equals("x0", world:object("food").text)
		assert.equals(100117, world:object("food").icon)
		assert.is_nil(world:button("food"))
		world.bags[0], world.counts, world.items[13932] = { 13932 }, { [13932] = 2 }, { name = "Salmon" }
		world.namespace.SetExtraFoodSelected(13932, true)
		assert.equals("x2 (2)", world:object("food").text)
		world:click("food", "RightButton")
		assert.equals(world:button("food"), world.menuFrame)
		assert.is_nil(world.used)
		world:click("food")
		assert.equals("item:13932", world.used)
		world.used, world.counts[13932] = nil, 0
		world:click("food")
		assert.is_nil(world.used)
		assert.is_nil(world:button("food").attributes.item1)
		world.namespace.RefreshSmartConsumables()
		assert.equals("x0", world:object("food").text)
		assert.equals(113932, world:object("food").icon)
		local reload = setup(false, true, world.env.ForeverMacroManagerDB)
		managedFood(reload)
		reload:titan("food")
		assert.equals("x0", reload:object("food").text)
		assert.equals(113932, reload:object("food").icon)
		assert.is_nil(reload:button("food"))
		reload:object("food").OnClick(reload.titanFrames.food, "LeftButton")
		assert.is_nil(reload.used)
	end)

	it("distinguishes food stockout, off, combat and inventory failure while retaining display identity", function()
		local world = setup(false)
		managedFood(world)
		world.bags[0], world.counts, world.items[117] = { 117 }, { [117] = 3 }, { name = "Jerky" }
		world.namespace.RefreshSmartConsumables()
		world:titan("food")
		world.env.C_Container.GetContainerNumSlots = function() error("bags unavailable") end
		world:click("food")
		assert.is_nil(world.used)
		assert.is_nil(world:button("food").attributes.item1)
		world.namespace.RefreshSmartConsumables()
		assert.equals("unavailable", world:object("food").text)
		assert.equals(100117, world:object("food").icon)
		world.namespace.SetSmartConsumableSetting("foodEnabled", false)
		assert.equals("off", world:object("food").text)
		world.namespace.SetSmartConsumableSetting("foodEnabled", true)
		world.combat = true
		world.namespace.RefreshSmartConsumables()
		assert.equals("pending (combat)", world:object("food").text)
		assert.is_nil(world.used)
	end)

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

	it("rejects bandage depletion, hidden frames and overlap immediately before dispatch", function()
		for _, change in ipairs({
			function(world) world.items.bandage.count = 0 end,
			function(world) world.titanFrames.bandage:Hide() end,
			function(world) world.titanFrames.bandage.left = 100 end,
		}) do
			local world = setup()
			world:titan("bandage")
			change(world)
			world:click("bandage")
			assert.is_nil(world.usedMacro)
			assert.is_nil(world:button("bandage").attributes.macrotext1)
		end
	end)

	it("does no idle frame or snapshot work without Titan, with or without the optional library", function()
		for _, library in ipairs({ false, true }) do
			local world = setup(false, library)
			world:tick(0)
			assert.is_nil(world.titanEvents.scripts.OnUpdate)
			local snapshots = world.snapshots or 0
			for _ = 1, 144 do world:tick(1 / 144) end
			assert.equals(snapshots, world.snapshots or 0)
			assert.is_nil(world.geometryReads)
			assert.is_nil(world.timers)
			assert.is_nil(world:button("food"))
			if not library then
				world:changed()
				assert.equals(snapshots, world.snapshots or 0)
			end
		end
	end)

	describe("Food Buffs native entry", function()
		it("projects cached countdown and expiry during combat at bounded cadence without protected or query work", function()
			local world = setup(false)
			world:buffFoods({ [13932] = 4 }, { 13932 })
			world.auras[1249519] = { spellId = 1249519, expirationTime = 120 }
			world:event("UNIT_AURA", "player")
			world:titan("foodBuffs")
			assert.equals("x4 (4) [2:00]", world:object("foodBuffs").text)
			world.combat = true
			world:event("PLAYER_REGEN_DISABLED")
			world:tick(0)
			local mutations, reads, bags = world.mutations, world.auraReads, world.bagScans
			local geometry, snapshots = world.geometryReads, world.snapshots
			world.now = 60
			for _ = 1, 3 do world:tick(0.05) end
			assert.equals("x4 (4) [2:00]", world:object("foodBuffs").text)
			world:tick(0.05)
			assert.equals("x4 (4) [1:00]", world:object("foodBuffs").text)
			world.now = 120
			world:tick()
			assert.equals("x4 (4) [No buff]", world:object("foodBuffs").text)
			assert.equals(mutations, world.mutations)
			assert.equals(reads, world.auraReads)
			assert.equals(bags, world.bagScans)
			assert.equals(geometry, world.geometryReads)
			assert.equals(snapshots, world.snapshots)
			assert.is_false(world:button("foodBuffs"):IsVisible())
		end)

		it("coalesces combat aura bursts without bag scans or protected writes, then projects only cached time", function()
			local world = setup(false)
			world:buffFoods({ [13932] = 4 }, { 13932 })
			world:titan("foodBuffs")
			world.combat = true
			world:event("PLAYER_REGEN_DISABLED")
			world:tick(0)
			local mutations, reads, bags = world.mutations, world.auraReads, world.bagScans
			world.auras[1249519] = { spellId = 1249519, expirationTime = 120 }
			for _ = 1, 100 do world:event("UNIT_AURA", "player") end
			assert.equals(reads, world.auraReads)
			world:tick(0)
			assert.equals(reads + 1, world.auraReads)
			assert.equals("x4 (4) [2:00]", world:object("foodBuffs").text)
			world.now = 60
			world:tick()
			assert.equals("x4 (4) [1:00]", world:object("foodBuffs").text)
			world.now = 120
			world:tick()
			assert.equals("x4 (4) [No buff]", world:object("foodBuffs").text)
			assert.equals(reads + 1, world.auraReads)
			assert.equals(bags, world.bagScans)
			assert.equals(mutations, world.mutations)
		end)

		it("checks a queued matching aura synchronously at native PreClick and cancels the queued duplicate", function()
			local world = setup(false)
			world:buffFoods({ [13932] = 4 }, { 13932 })
			world:titan("foodBuffs")
			local reads, bags = world.auraReads, world.bagScans
			world.auras[1249519] = { spellId = 1249519, expirationTime = 120 }
			for _ = 1, 100 do world:event("UNIT_AURA", "player") end
			assert.equals(reads, world.auraReads)
			world:click("foodBuffs")
			assert.is_nil(world.used)
			assert.is_nil(world:button("foodBuffs").attributes.type1)
			assert.equals(reads + 1, world.auraReads)
			local currentBags = world.bagScans
			assert.is_true(currentBags > bags)
			world:tick()
			assert.equals("x4 (4) [2:00]", world:object("foodBuffs").text)
			assert.equals(reads + 1, world.auraReads)
			assert.equals(currentBags, world.bagScans)
		end)

		it("stops combat-only visual tracking when the Food Buffs entry disappears", function()
			local world = setup()
			world:buffFoods({ [13932] = 4 }, { 13932 })
			world:titan("foodBuffs")
			world.combat = true
			world:event("PLAYER_REGEN_DISABLED")
			world:remove("foodBuffs")
			world:tick()
			assert.is_nil(world.titanEvents.scripts.OnUpdate)
			local mutations, reads, bags, snapshots = world.mutations, world.auraReads, world.bagScans, world.snapshots
			for _ = 1, 200 do world:tick(0.05) end
			assert.equals(mutations, world.mutations)
			assert.equals(reads, world.auraReads)
			assert.equals(bags, world.bagScans)
			assert.equals(snapshots, world.snapshots)
		end)

		local unavailableCases = {
			{ "missing API", function(w) w.env.C_UnitAuras = nil end },
			{ "throwing API", function(w)
				w.env.C_UnitAuras.GetPlayerAuraBySpellID = function() error("unavailable") end
			end },
			{ "restricted aura", function(w) w.secrets[w.auras[1249519]] = true end },
			{ "restricted expiration", function(w) w.secrets[120] = true end },
			{ "false response", function(w)
				w.env.C_UnitAuras.GetPlayerAuraBySpellID = function() return false end
			end },
			{ "wrong identity", function(w) w.auras[1249519].spellId = 19705 end },
			{ "missing expiration", function(w) w.auras[1249519].expirationTime = nil end },
			{ "nonexpiring response", function(w) w.auras[1249519].expirationTime = 0 end },
			{ "nonfinite expiration", function(w) w.auras[1249519].expirationTime = math.huge end },
		}
		for _, scenario in ipairs(unavailableCases) do
			it("distinguishes " .. scenario[1] .. " from absence, fails closed, and recovers after an empty query", function()
				local world = setup(false)
				world:buffFoods({ [13932] = 4 }, { 13932 })
				world.auras[1249519] = { spellId = 1249519, expirationTime = 120 }
				world:event("UNIT_AURA", "player")
				world:titan("foodBuffs")
				assert.equals("x4 (4) [2:00]", world:object("foodBuffs").text)
				scenario[2](world)
				world:event("UNIT_AURA", "player")
				world:tick(0)
				assert.equals("x4 (4) [Unavailable]", world:object("foodBuffs").text)
				assert.is_false(world.namespace.FoodBuffSnapshot().auraAvailable)
				world:click("foodBuffs")
				assert.is_nil(world.used)
				assert.is_nil(world:button("foodBuffs").attributes.item1)
				world.namespace.SetFoodBuffPrevention(false)
				world:click("foodBuffs")
				assert.equals("item:13932", world.used)
				assert.equals("x4 (4) [Unavailable]", world:object("foodBuffs").text)
				world.used = nil
				world.env.C_UnitAuras = { GetPlayerAuraBySpellID = function() return nil end }
				world:event("UNIT_AURA", "player")
				world.namespace.SetFoodBuffPrevention(true)
				assert.is_true(world.namespace.FoodBuffSnapshot().auraAvailable)
				assert.is_nil(world.namespace.FoodBuffSnapshot().problem)
				assert.equals("x4 (4) [No buff]", world:object("foodBuffs").text)
				world:click("foodBuffs")
				assert.equals("item:13932", world.used)
			end)
		end

		it("projects an unavailable immediate PreClick query without claiming the prior buff expired", function()
			local world = setup(false)
			world:buffFoods({ [13932] = 4 }, { 13932 })
			world:titan("foodBuffs")
			world.env.C_UnitAuras.GetPlayerAuraBySpellID = function() error("query failed") end
			world:click("foodBuffs")
			assert.is_nil(world.used)
			world:tick()
			assert.equals("x4 (4) [Unavailable]", world:object("foodBuffs").text)
			assert.is_false(world.namespace.FoodBuffSnapshot().auraAvailable)
		end)

		it("chooses in saved priority order and totals only selected bag units, deduplicating stacks", function()
			local world = setup(false)
			world:buffFoods({ [249870] = 7, [13932] = 11, [13935] = 25 }, { 249870, 13932 })
			world.bags[0][#world.bags[0] + 1] = 249870
			world:event("BAG_UPDATE_DELAYED")
			world:titan("foodBuffs")
			assert.equals("x7 (18) [No buff]", world:object("foodBuffs").text)
			world:click("foodBuffs")
			assert.equals("item:249870", world.used)
			assert.is_true(world.namespace.MoveFoodBuff(13932, -1))
			assert.equals("x11 (18) [No buff]", world:object("foodBuffs").text)
			world:click("foodBuffs")
			assert.equals("item:13932", world.used)
			assert.is_true(world.namespace.SetFoodBuffSelected(13932, false))
			assert.equals("x7 (7) [No buff]", world:object("foodBuffs").text)
		end)

		it("retains ordered depleted choices and protection policy across a real namespace reload", function()
			local world = setup(false)
			world:buffFoods({ [249870] = 7, [13932] = 11 }, { 13932, 249870 })
			world.namespace.SetFoodBuffPrevention(false)
			local saved = world.env.ForeverMacroManagerDB
			assert.same({ foodBuffs = { selected = { 13932, 249870 }, preventWhileBuffed = false,
				lastFood = 13932, lastFoodIcon = 113932 } }, saved)
			local reloaded = setup(false, true, saved)
			reloaded:buffFoods({ [249870] = 4 })
			reloaded:titan("foodBuffs")
			assert.equals("x4 (4) [No buff]", reloaded:object("foodBuffs").text)
			reloaded:click("foodBuffs")
			assert.equals("item:249870", reloaded.used)
			assert.same({ 13932, 249870 }, saved.foodBuffs.selected)
			assert.is_false(saved.foodBuffs.preventWhileBuffed)
			reloaded:buffFoods({ [249870] = 4, [13932] = 2 })
			reloaded:click("foodBuffs")
			assert.equals("item:13932", reloaded.used)
		end)

		it("rejects invalid saved IDs and duplicate assignments without changing restoration settings", function()
			local saved = { smartConsumables = { buffFood = false },
				foodBuffs = { selected = { 249870, 249870, "13932", 117, 13932 }, preventWhileBuffed = "yes" } }
			local world = setup(false, true, saved)
			assert.same({ 249870, 13932 }, saved.foodBuffs.selected)
			assert.is_true(saved.foodBuffs.preventWhileBuffed)
			assert.is_false(world.namespace.SetFoodBuffSelected(117, true))
			assert.is_false(world.namespace.SetFoodBuffSelected(13935, true))
			assert.is_false(world.namespace.MoveFoodBuff(249870, -1))
			assert.is_false(world.namespace.MoveFoodBuff(249870, 3))
			assert.same({ buffFood = false }, saved.smartConsumables)
			world:titan("food")
			world:titan("water")
			assert.equals("x2 (12)", world:object("food").text)
			assert.equals("x25 (40)", world:object("water").text)
			world:click("food")
			assert.equals("item:117", world.used)
			world:click("water")
			assert.equals("item:159", world.used)
		end)

		it("skips unusable or above-level selections for action, but counts their selected bag units", function()
			local world = setup(false)
			world:buffFoods({ [249870] = 3, [13932] = 4, [13935] = 8 }, { 249870, 13932 })
			world.items[249870].level = 80
			world:event("BAG_UPDATE_DELAYED")
			world:titan("foodBuffs")
			assert.equals("x4 (7) [No buff]", world:object("foodBuffs").text)
			world:click("foodBuffs")
			assert.equals("item:13932", world.used)
			world.items[13932].unusable = true
			world:event("BAG_UPDATE_DELAYED")
			world:tick(0)
			assert.equals("x0 (7) [No buff]", world:object("foodBuffs").text)
			assert.is_nil(world:button("foodBuffs").attributes.item1)
		end)

		it("tracks only selected granted auras, never eating, cast IDs, shared experience or unrelated Well Fed", function()
			local world = setup(false)
			world:buffFoods({ [249870] = 3, [13932] = 4 }, { 249870 })
			for _, spell in ipairs({ 1137, 1249925, 1249519, 1243969, 19705 }) do
				world.auras[spell] = { spellId = spell, expirationTime = 900 }
			end
			world:event("UNIT_AURA", "player")
			world:titan("foodBuffs")
			assert.equals("x3 (3) [No buff]", world:object("foodBuffs").text)
			world:click("foodBuffs")
			assert.equals("item:249870", world.used)
			world.used = nil
			world.auras[1249927] = { spellId = 1249927, expirationTime = 900 }
			world:event("UNIT_AURA", "player")
			world:tick(0)
			assert.equals("x3 (3) [15:00]", world:object("foodBuffs").text)
			assert.is_true(world:button("foodBuffs"):IsVisible())
			assert.is_nil(world:button("foodBuffs").attributes.type1)
			world:click("foodBuffs")
			assert.is_nil(world.used)
		end)

		it("rechecks a newly arrived matching aura at PreClick before the delayed aura event", function()
			local world = setup()
			world:buffFoods({ [13932] = 4 }, { 13932 })
			world:titan("foodBuffs")
			assert.equals("item:13932", world:button("foodBuffs").attributes.item1)
			world.auras[1249519] = { spellId = 1249519, expirationTime = 900 }
			world:tick(0.01)
			world:click("foodBuffs")
			assert.is_nil(world.used)
			assert.is_nil(world:button("foodBuffs").attributes.item1)
			world:tick()
			assert.equals("x4 (4) [15:00]", world:object("foodBuffs").text)
			world:click("food")
			assert.equals("item:117", world.used)
		end)

		it("allows intentional native refresh when protection is disabled and leaves right-click available", function()
			local world = setup(false)
			world:buffFoods({ [13932] = 4 }, { 13932 })
			world.auras[1249519] = { spellId = 1249519, expirationTime = 900 }
			world:event("UNIT_AURA", "player")
			world:titan("foodBuffs")
			local button = world:button("foodBuffs")
			assert.equals(button.nativeClick, button.scripts.OnClick)
			world:click("foodBuffs", "RightButton")
			assert.equals(button, world.menuFrame)
			assert.is_nil(world.used)
			world.namespace.SetFoodBuffPrevention(false)
			world:click("foodBuffs")
			assert.equals("item:13932", world.used)
			world.used = nil
			world.namespace.SetFoodBuffPrevention(true)
			world:click("foodBuffs")
			assert.is_nil(world.used)
			assert.equals("x4 (4) [15:00]", world:object("foodBuffs").text)
		end)

		it("keeps a selected matching aura visible after all food depletes, then expires without an aura event", function()
			local world = setup(false)
			world:buffFoods({ [13932] = 1 }, { 13932 })
			world.auras[1249519] = { spellId = 1249519, expirationTime = 61 }
			world:event("UNIT_AURA", "player")
			world:titan("foodBuffs")
			world:buffFoods({})
			assert.equals("x0 (0) [1:01]", world:object("foodBuffs").text)
			assert.is_false(world:button("foodBuffs"):IsVisible())
			local reads, bags = world.auraReads, world.bagScans
			world.now = 60.5
			world:tick()
			assert.equals("x0 (0) [0:01]", world:object("foodBuffs").text)
			world.now = 61
			world:tick()
			assert.equals("x0 (0) [No buff]", world:object("foodBuffs").text)
			assert.equals(reads, world.auraReads)
			assert.equals(bags, world.bagScans)
		end)

		it("ignores expired grants and rearms a carried food without a removal event", function()
			local world = setup(false)
			world:buffFoods({ [249870] = 3 }, { 249870 })
			world.auras[1249927] = { spellId = 1249927, expirationTime = 2 }
			world:event("UNIT_AURA", "player")
			world:titan("foodBuffs")
			assert.is_nil(world:button("foodBuffs").attributes.item1)
			world.now = 2
			world:tick()
			assert.equals("x3 (3) [No buff]", world:object("foodBuffs").text)
			world:click("foodBuffs")
			assert.equals("item:249870", world.used)
		end)

		it("requests unloaded metadata once, then includes it on the existing data event", function()
			local world = setup(false)
			world.items[249870] = { name = "Sage's Tea", loading = true }
			world:buffFoods({ [249870] = 3 }, { 249870 })
			world:titan("foodBuffs")
			world:object("foodBuffs").OnTooltipShow(world.env.GameTooltip)
			assert.equals("x0 (3) [No buff]", world:object("foodBuffs").text)
			assert.same({ 249870 }, world.itemRequests)
			world.items[249870].loading = false
			world:event("ITEM_DATA_LOAD_RESULT", 249870, true)
			world:tick(0)
			assert.equals("x3 (3) [No buff]", world:object("foodBuffs").text)
			world:click("foodBuffs")
			assert.equals("item:249870", world.used)
		end)

		it("clears unsafe inventory actions on a scan failure but retains a readable selected buff", function()
			local world = setup(false)
			world:buffFoods({ [13932] = 4 }, { 13932 })
			world.auras[1249519] = { spellId = 1249519, expirationTime = 600 }
			world.env.C_Container.GetContainerNumSlots = function() error("unavailable") end
			world:event("BAG_UPDATE_DELAYED")
			world:event("UNIT_AURA", "player")
			world:titan("foodBuffs")
			assert.equals("unavailable [10:00]", world:object("foodBuffs").text)
			assert.is_false(world:button("foodBuffs"):IsVisible())
			assert.is_nil(world:button("foodBuffs").attributes.item1)
			assert.matches("inventory unavailable", world.namespace.FoodBuffSnapshot().problem)
			assert.is_nil(world.used)
		end)

		it("accepts a matching buff from a depleted selected alternative and forgets it on deselection", function()
			local world = setup(false)
			world:buffFoods({ [249870] = 2, [13932] = 1 }, { 249870, 13932 })
			world:buffFoods({ [249870] = 2 })
			world.auras[1249519] = { spellId = 1249519, expirationTime = 600 }
			world:event("UNIT_AURA", "player")
			world:titan("foodBuffs")
			assert.equals("x2 (2) [10:00]", world:object("foodBuffs").text)
			world.namespace.SetFoodBuffSelected(13932, false)
			assert.equals("x2 (2) [No buff]", world:object("foodBuffs").text)
			world:click("foodBuffs")
			assert.equals("item:249870", world.used)
		end)

		it("fails closed for missing, restricted, unreadable or nonexpiring aura data, with an explicit opt-out", function()
			for _, change in ipairs({
				function(w) w.env.C_UnitAuras = nil end,
				function(w) w.env.C_UnitAuras.GetPlayerAuraBySpellID = function() error("unavailable") end end,
				function(w) w.auras[1249519] = { spellId = 1249519 }; end,
				function(w) w.auras[1249519] = { spellId = 1249519, expirationTime = 0 } end,
				function(w) w.auras[1249519] = { spellId = 1249519, expirationTime = 900 }; w.secrets[900] = true end,
			}) do
				local world = setup(false)
				world:buffFoods({ [13932] = 4 }, { 13932 })
				change(world)
				world:titan("foodBuffs")
				world:click("foodBuffs")
				assert.is_nil(world.used)
				assert.is_nil(world:button("foodBuffs").attributes.item1)
				world.namespace.SetFoodBuffPrevention(false)
				world:click("foodBuffs")
				assert.equals("item:13932", world.used)
			end
		end)

		it("rejects depleted and newly reprioritized stale item targets at native PreClick", function()
			local world = setup(false)
			world:buffFoods({ [249870] = 2, [13932] = 4 }, { 249870, 13932 })
			world:titan("foodBuffs")
			world.counts[249870] = 0
			world:click("foodBuffs")
			assert.is_nil(world.used)
			assert.is_nil(world:button("foodBuffs").attributes.item1)
			world:tick()
			world:click("foodBuffs")
			assert.equals("item:13932", world.used)
			assert.equals("x4 (4) [No buff]", world:object("foodBuffs").text)
		end)

		it("disarms every overlapping pair across all three targets, including an empty entry rectangle", function()
			for _, other in ipairs({ "food", "water" }) do
				local world = setup()
				world:buffFoods({ [13932] = 4 }, { 13932 })
				world:titan("foodBuffs")
				world.titanFrames[other].left = 520
				if other == "water" then world.items.water.count = 0 end
				world:click("foodBuffs")
				assert.is_nil(world.used)
				world:tick()
				assert.is_nil(world:button("foodBuffs").attributes.item1)
				assert.is_nil(world:button(other).attributes.item1)
				local independent = other == "food" and "water" or "food"
				world:click(independent)
				assert.equals("item:" .. world.items[independent].id, world.used)
				world.titanFrames[other]:Hide()
				world:tick()
				world:click("foodBuffs")
				assert.equals("item:13932", world.used)
			end
		end)

		it("disarms all three overlapping targets before native dispatch", function()
			local world = setup()
			world:buffFoods({ [13932] = 4 }, { 13932 })
			world:titan("foodBuffs")
			world.titanFrames.food.left, world.titanFrames.water.left = 500, 500
			for _, kind in ipairs({ "food", "water", "foodBuffs" }) do
				world:click(kind)
				assert.is_nil(world.used)
				assert.is_nil(world:button(kind).attributes.item1)
			end
		end)

		it("defers secure changes during combat and resumes the current policy and inventory afterward", function()
			local world = setup(false)
			world:buffFoods({ [13932] = 4 }, { 13932 })
			world:titan("foodBuffs")
			local mutations = world.mutations
			world.combat = true
			world:event("PLAYER_REGEN_DISABLED")
			world:buffFoods({})
			world.auras[1249519] = { spellId = 1249519, expirationTime = 900 }
			world:event("UNIT_AURA", "player")
			world.namespace.SetFoodBuffPrevention(false)
			world:click("foodBuffs")
			assert.is_nil(world.used)
			assert.equals(mutations, world.mutations)
			assert.is_not_nil(world.titanEvents.scripts.OnUpdate)
			world.combat = false
			world:event("PLAYER_REGEN_ENABLED")
			world:tick(0)
			assert.equals("x0 (0) [15:00]", world:object("foodBuffs").text)
			assert.is_nil(world:button("foodBuffs").attributes.item1)
		end)

		it("has no idle bag, aura or snapshot loop without any native entries", function()
			local world = setup(false)
			world:buffFoods({ [249870] = 4 }, { 249870 })
			world:tick()
			local reads, bags, snapshots = world.auraReads, world.bagScans, world.snapshots
			for _ = 1, 200 do world:tick(0.05) end
			assert.equals(reads, world.auraReads)
			assert.equals(bags, world.bagScans)
			assert.equals(snapshots, world.snapshots)
			assert.is_nil(world.timers)
			assert.is_nil(world.titanEvents.scripts.OnUpdate)
			world:titan("foodBuffs")
			world:event("PLAYER_ENTERING_WORLD")
			world:tick(0)
			local activeReads, activeBags = world.auraReads, world.bagScans
			for _ = 1, 20 do world:tick(0.05) end
			assert.equals(activeReads, world.auraReads)
			assert.equals(activeBags, world.bagScans)
			world:remove("foodBuffs")
			world:tick()
			assert.is_nil(world.titanEvents.scripts.OnUpdate)
			assert.is_nil(world:button("foodBuffs").attributes.item1)
		end)

		it("provides inventory selection, priority and the protection toggle on both right-click surfaces", function()
			local world = setup(false)
			world:buffFoods({ [249870] = 3, [13932] = 4, [117] = 20 })
			world:titan("foodBuffs")
			world:object("foodBuffs").OnClick(world.titanFrames.foodBuffs, "RightButton")
			local function root()
				local result = { rows = {} }
				function result:CreateTitle(label) self.rows[#self.rows + 1] = { label = label } end
				function result:CreateButton(label, action)
					local row = root()
					row.label, row.action = label, action
					self.rows[#self.rows + 1] = row
					return row
				end
				function result:CreateCheckbox(label, checked, action)
					self.rows[#self.rows + 1] = { label = label, checked = checked, action = action }
				end
				return result
			end
			local menu = root()
			world.menuGenerator(nil, menu)
			assert.equals("Prevent use while buffed", menu.rows[2].label)
			assert.is_true(menu.rows[2].checked())
			assert.equals("Food 13932 x4", menu.rows[5].label)
			assert.equals("Food 249870 x3", menu.rows[6].label)
			assert.equals(6, #menu.rows)
			menu.rows[6].action()
			assert.is_true(menu.rows[6].checked())
			menu.rows[5].action()
			local updated = root()
			world.menuGenerator(nil, updated)
			assert.equals("1. Food 249870 x3", updated.rows[4].label)
			assert.equals("2. Food 13932 x4", updated.rows[5].label)
			updated.rows[5].rows[1].action()
			assert.same({ 13932, 249870 }, world.env.ForeverMacroManagerDB.foodBuffs.selected)
			world:click("foodBuffs", "RightButton")
			assert.equals(world:button("foodBuffs"), world.menuFrame)
			menu.rows[2].action()
			assert.is_false(menu.rows[2].checked())
			assert.is_nil(world.used)
		end)
	end)

	it("limits active geometry/snapshot tracking to five passes per second", function()
		local world = setup()
		local snapshots, geometry = world.snapshots, world.geometryReads
		for _ = 1, 3 do world:tick(0.05) end
		assert.equals(snapshots, world.snapshots)
		assert.equals(geometry, world.geometryReads)
		world:tick(0.05)
		assert.equals(snapshots + 2, world.snapshots)
		assert.equals(geometry + 2, world.geometryReads)
		for _ = 1, 16 do world:tick(0.05) end
		assert.equals(snapshots + 10, world.snapshots)
		assert.equals(geometry + 10, world.geometryReads)
	end)

	it("discovers late library/entry creation after lifecycle handlers with one coalesced deferred check", function()
		local world = setup(false, false)
		world:tick()
		world:library(true)
		world:event("ADDON_LOADED", "LibDataBroker")
		world:event("PLAYER_LOGIN")
		assert.equals(1, #world.timers)
		assert.is_nil(world.titanEvents.scripts.OnUpdate)
		-- Titan's login handler creates this frame after our handler has already run.
		world:titan("water")
		assert.is_nil(world.timers)
		assert.is_not_nil(world.titanEvents.scripts.OnUpdate)
		assert.is_true(world:button("water"):IsVisible())
		assert.is_false(world:button("food"):IsVisible())
		world:click("water")
		assert.equals("item:159", world.used)
	end)

	it("stops without snapshots when both frames disappear and resumes on lifecycle discovery", function()
		local world = setup()
		world:remove("food")
		world:remove("water")
		local snapshots = world.snapshots
		world:tick()
		assert.equals(snapshots, world.snapshots)
		assert.is_nil(world.titanEvents.scripts.OnUpdate)
		assert.is_false(world:button("food"):IsVisible())
		assert.is_false(world:button("water"):IsVisible())
		assert.is_nil(world:button("food").attributes.item1)
		assert.is_nil(world:button("water").attributes.item1)
		for _ = 1, 144 do world:tick(1 / 144) end
		assert.equals(snapshots, world.snapshots)
		assert.is_nil(world.timers)
		world:titan("water")
		world:event("PLAYER_ENTERING_WORLD")
		assert.is_not_nil(world.titanEvents.scripts.OnUpdate)
		assert.is_true(world:button("water"):IsVisible())
		assert.is_false(world:button("food"):IsVisible())
		world:click("water")
		assert.equals("item:159", world.used)
	end)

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
			assert.equals("x" .. item.count .. " (" .. item.totalCount .. ")", object.text)
			button:Fire("OnEnter")
			assert.equals(item.id, world.env.GameTooltip.item)
			assert.equals(button, world.env.GameTooltip.owner)
			assert.is_true(world.env.GameTooltip.shown)
			object.OnTooltipShow(world.env.GameTooltip)
			assert.equals(item.id, world.env.GameTooltip.item)
			button:Fire("OnLeave")
			assert.is_false(world.env.GameTooltip.shown)
			local errors = #world.errors
			world:click(kind, "RightButton")
			assert.equals(button, world.menuFrame)
			local generator = world.menuGenerator
			object.OnClick(world.titanFrames[kind], "RightButton")
			assert.equals(world.titanFrames[kind], world.menuFrame)
			assert.equals(generator, world.menuGenerator)
			assert.equals(errors, #world.errors)
		end
		assert.is_nil(world.used)
		assert.is_nil(world.macroOpens)
		world:object().OnClick(world.env.UIParent, "LeftButton")
		assert.equals(1, world.macroOpens)
	end)

	it("explains an unavailable secure click target without consuming or changing protected state", function()
		local world = setup()
		local mutations = world.mutations
		world:object("water").OnClick(world.titanFrames.water, "LeftButton")
		assert.equals(1, #world.errors)
		assert.matches("FMM Water: Consume target unavailable: secure click target did not receive this click.",
			world.errors[1], 1, true)
		assert.equals(world.errors[1], world.messages[#world.messages])
		assert.equals(mutations, world.mutations)
		assert.is_nil(world.used)
		assert.is_nil(world.macroOpens)
		assert.same({}, world.chat)
	end)

	it("preserves native OnClick item dispatch without addon success messages", function()
		local world = setup()
		for _, kind in ipairs({ "food", "water" }) do
			local button = world:button(kind)
			assert.equals(button.nativeClick, button.scripts.OnClick)
			world:click(kind)
			assert.equals("item:" .. world.items[kind].id, world.used)
		end
		assert.same({}, world.errors)
		assert.same({}, world.messages)
		assert.same({}, world.chat)
	end)

	it("reports a PreClick layer rejection and cleared attributes rather than a silent ignored click", function()
		local world = setup()
		world.titanFrames.food:SetFrameLevel(30)
		world:click("food")
		assert.equals(1, #world.errors)
		assert.matches("FMM Food: Consume target changed; try again once it settles.", world.errors[1], 1, true)
		assert.is_false(world:button("food"):IsVisible())
		assert.is_nil(world:button("food").attributes.type1)
		assert.is_nil(world:button("food").attributes.item1)
		assert.is_nil(world.used)
		world:object("food").OnTooltipShow(world.env.GameTooltip)
		assert.matches("Consume target changed; try again once it settles.", world.env.GameTooltip.line, 1, true)
	end)

	it("explains absent/hidden or disabled consume targets when the display receives the click", function()
		local world = setup(false)
		world:object("food").OnClick(world.env.UIParent, "LeftButton")
		assert.matches("FMM Food: Consume target unavailable: Titan entry absent or hidden.", world.errors[1], 1, true)
		assert.is_nil(world:button("food"))
		world:titan("food")
		world.items.food.enabled = false
		world:changed()
		world:object("food").OnClick(world.titanFrames.food, "LeftButton")
		assert.equals(2, #world.errors)
		assert.matches("no enabled selection", world.errors[2], 1, true)
		world:object("food").OnTooltipShow(world.env.GameTooltip)
		assert.matches("no enabled selection", world.env.GameTooltip.line, 1, true)
		assert.is_nil(world.used)
	end)

	it("explains combat unavailability without mutating protected state", function()
		local world = setup()
		local mutations = world.mutations
		world.combat = true
		world:event("PLAYER_REGEN_DISABLED")
		world:object("water").OnClick(world.titanFrames.water, "LeftButton")
		assert.equals(1, #world.errors)
		assert.matches("FMM Water: Consume target unavailable during combat.", world.errors[1], 1, true)
		assert.equals(mutations, world.mutations)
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
		assert.equals("x0", world:object("water").text)
		assert.equals(134400, world:object("water").icon)
		assert.is_false(world:button("water"):IsVisible())
		world.items.food.enabled, world.items.food.id, world.items.food.count = true, 1113, 5
		world:changed()
		assert.equals(101113, world:object("food").icon)
		assert.equals("x5 (12)", world:object("food").text)
		world:click("food")
		assert.equals("item:1113", world.used)
	end)

	it("rejects stale movement, resizing, hiding, identity and selection immediately between tracking ticks", function()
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
			local snapshots = world.snapshots
			world:tick(0.01)
			assert.equals(snapshots, world.snapshots)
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
		assert.is_nil(world.titanEvents.scripts.OnUpdate)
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
		assert.is_not_nil(world.titanEvents.scripts.OnUpdate)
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
