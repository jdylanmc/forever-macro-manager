local Wow = require("spec.support.wow")

local function setup(deferredDatabase)
	local world = Wow.new()
	local env, ns = world.env, world.namespace
	world.bags, world.counts, world.auras = { [0] = {} }, {}, {}
	world.inventoryPasses, world.auraReads, world.notifications = 0, 0, 0
	env.ForeverMacroManagerDB = not deferredDatabase and { foodBuffs = { selected = { 13932, 249870 } } } or nil
	env.UnitLevel = function()
		world.inventoryPasses = world.inventoryPasses + 1
		return 60
	end
	env.C_Item.GetItemInfo = function(id) return "Food " .. id, nil, nil, nil, 0 end
	env.C_Item.GetItemCount = function(id) return world.counts[id] or 0 end
	env.C_Item.IsUsableItem = function() return true end
	env.C_UnitAuras = { GetPlayerAuraBySpellID = function(id)
		world.auraReads = world.auraReads + 1
		return world.auras[id]
	end }
	env.MenuUtil = { CreateContextMenu = function(_, generator)
		local root = {}
		world.menuLabels = {}
		function root:CreateTitle() end
		function root:CreateButton(label)
			world.menuLabels[#world.menuLabels + 1] = label
			return self
		end
		function root:CreateCheckbox(label) world.menuLabels[#world.menuLabels + 1] = label end
		generator(nil, root)
	end }
	function world:carry(counts)
		self.counts, self.bags[0] = counts, {}
		for id in pairs(counts) do self.bags[0][#self.bags[0] + 1] = id end
	end
	world:carry({ [13932] = 4, [249870] = 3 })
	world:load("FoodBuffCatalog.lua")
	world:load("FoodBuffs.lua")
	world.events = world.frames[#world.frames]
	if not deferredDatabase then ns.RefreshFoodBuffs(true) end
	ns.WatchFoodBuffs(function() world.notifications = world.notifications + 1 end)
	return world, ns
end

describe("Food Buffs event batching", function()
	it("remembers a depleted choice and real icon across reload without reviving removed selections", function()
		local world, ns = setup()
		world.env.C_Item.GetItemIconByID = function(id) return id + 100000 end
		assert.equals(13932, ns.FoodBuffSnapshot().displayId)
		assert.equals(113932, ns.FoodBuffSnapshot().displayIcon)
		world:carry({})
		local state = ns.FoodBuffSnapshot(true)
		assert.equals(13932, state.displayId)
		assert.is_nil(state.id)
		assert.same({ 0, 0 }, { state.count, state.totalCount })
		local config = world.env.ForeverMacroManagerDB.foodBuffs
		local reload, loaded = setup(true)
		reload.env.ForeverMacroManagerDB = { foodBuffs = {
			selected = { 13932, 249870 }, lastFood = config.lastFood, lastFoodIcon = config.lastFoodIcon,
		} }
		reload:carry({})
		reload.env.C_Item.GetItemIconByID = function() error("cold artwork") end
		state = loaded.FoodBuffSnapshot(true)
		assert.equals(13932, state.displayId)
		assert.equals(113932, state.displayIcon)
		assert.is_nil(state.id)
		assert.is_true(loaded.SetFoodBuffSelected(13932, false))
		state = loaded.FoodBuffSnapshot()
		assert.equals(249870, state.displayId)
		assert.is_nil(state.displayIcon)
		assert.is_true(loaded.SetFoodBuffSelected(249870, false))
		assert.is_nil(loaded.FoodBuffSnapshot().displayId)
		assert.is_nil(reload.env.ForeverMacroManagerDB.foodBuffs.lastFood)
	end)

	it("uses configured cold identity, then real priority and matching cached icons on restock", function()
		local world, ns = setup()
		world:carry({})
		local state = ns.FoodBuffSnapshot(true)
		assert.equals(13932, state.displayId)
		assert.is_nil(state.id)
		world.env.C_Item.GetItemIconByID = function(id) return id + 100000 end
		world:carry({ [249870] = 6 })
		state = ns.FoodBuffSnapshot(true)
		assert.equals(249870, state.id)
		assert.equals(349870, state.displayIcon)
		world:carry({ [249870] = 6, [13932] = 2 })
		world.env.C_Item.GetItemIconByID = function() return nil end
		state = ns.FoodBuffSnapshot(true)
		assert.equals(13932, state.id)
		assert.is_nil(state.displayIcon)
		assert.is_true(ns.MoveFoodBuff(249870, -1))
		assert.equals(249870, ns.FoodBuffSnapshot().id)
	end)

	it("caches configured zero-stock artwork without turning it into usable stock or hiding inventory errors", function()
		local world, ns = setup()
		world:carry({})
		world.env.C_Item.GetItemIconByID = function(id) return id + 100000 end
		assert.equals(113932, ns.FoodBuffSnapshot(true).displayIcon)
		world.secrets[987654] = true
		for _, response in ipairs({
			function() return nil end, function() return "unreadable" end,
			function() return 987654 end, function() error("icon lookup failed") end,
		}) do
			world.env.C_Item.GetItemIconByID = response
			local state = ns.FoodBuffSnapshot(true)
			assert.equals(113932, state.displayIcon)
			assert.is_nil(state.id)
			assert.same({ 0, 0 }, { state.count, state.totalCount })
		end
		world.env.C_Container.GetContainerNumSlots = function() error("unreadable bags") end
		local state = ns.FoodBuffSnapshot(true)
		assert.is_truthy(state.inventoryProblem)
		assert.equals(113932, state.displayIcon)
		assert.is_nil(state.id)
		assert.same({ 0, 0 }, { state.count, state.totalCount })
	end)

	it("ignores unrelated or unreadable item-data IDs and other units without scheduling work", function()
		local world = setup()
		local bags, auras = world.inventoryPasses, world.auraReads
		for _ = 1, 25 do
			for _, event in ipairs({ "GET_ITEM_INFO_RECEIVED", "ITEM_DATA_LOAD_RESULT" }) do
				world:event(event, 117, true)
				world:event(event, "13932", true)
				world:event(event)
				world:event(event, {}, true)
			end
			world:event("UNIT_AURA", "target")
		end
		world.secrets[13932], world.secrets.player = true, true
		world:event("GET_ITEM_INFO_RECEIVED", 13932, true)
		world:event("ITEM_DATA_LOAD_RESULT", 13932, true)
		world:event("UNIT_AURA", "player")
		world.secrets[13932], world.secrets.player = nil, nil
		world:tick()
		assert.equals(bags, world.inventoryPasses)
		assert.equals(auras, world.auraReads)
		assert.equals(0, world.notifications)
		assert.is_nil(world.events.scripts.OnUpdate)
	end)

	it("coalesces mixed supported item, bag and lifecycle bursts into one next-frame refresh and notification", function()
		local world, ns = setup()
		local bags, auras = world.inventoryPasses, world.auraReads
		world.auras[1249519] = { spellId = 1249519, expirationTime = 120 }
		for _ = 1, 25 do
			world:event("GET_ITEM_INFO_RECEIVED", 13932, true)
			world:event("ITEM_DATA_LOAD_RESULT", 249870, true)
			world:event("BAG_UPDATE_DELAYED")
			world:event("PLAYER_LEVEL_UP")
			world:event("PLAYER_LOGIN")
			world:event("PLAYER_ENTERING_WORLD")
		end
		assert.equals(bags, world.inventoryPasses)
		assert.equals(auras, world.auraReads)
		assert.equals(0, world.notifications)
		world:tick()
		assert.equals(bags + 1, world.inventoryPasses)
		assert.equals(auras + 2, world.auraReads)
		assert.equals(1, world.notifications)
		assert.equals(120, ns.FoodBuffSnapshot().remaining)
		for _ = 1, 20 do world:tick() end
		assert.equals(bags + 1, world.inventoryPasses)
		assert.equals(auras + 2, world.auraReads)
		assert.equals(1, world.notifications)
		assert.is_nil(world.events.scripts.OnUpdate)
	end)

	it("refreshes supported inventory-data bursts once without querying unchanged selected auras", function()
		local world, ns = setup()
		local bags, auras = world.inventoryPasses, world.auraReads
		world:carry({ [249870] = 9 })
		for _ = 1, 100 do
			world:event("BAG_UPDATE_DELAYED")
			world:event("GET_ITEM_INFO_RECEIVED", 13932, true)
			world:event("ITEM_DATA_LOAD_RESULT", 249870, true)
		end
		world:tick()
		assert.equals(bags + 1, world.inventoryPasses)
		assert.equals(auras, world.auraReads)
		assert.equals(1, world.notifications)
		assert.equals(249870, ns.FoodBuffSnapshot().id)
		assert.equals(9, ns.FoodBuffSnapshot().totalCount)
	end)

	it("coalesces player aura bursts without scanning inventory", function()
		local world, ns = setup()
		local bags, auras = world.inventoryPasses, world.auraReads
		world.auras[1249519] = { spellId = 1249519, expirationTime = 120 }
		for _ = 1, 100 do world:event("UNIT_AURA", "player") end
		assert.equals(auras, world.auraReads)
		assert.equals(0, world.notifications)
		world:tick()
		assert.equals(bags, world.inventoryPasses)
		assert.equals(auras + 2, world.auraReads)
		assert.equals(1, world.notifications)
		assert.is_true(ns.FoodBuffSnapshot().blocked)
		assert.is_nil(world.events.scripts.OnUpdate)
	end)

	it("defers combat inventory dirtiness without polling and merges the exit burst into one refresh", function()
		local world, ns = setup()
		world.combat = true
		local bags, auras = world.inventoryPasses, world.auraReads
		world:carry({ [249870] = 3 })
		world.auras[1249519] = { spellId = 1249519, expirationTime = 120 }
		for _ = 1, 25 do
			world:event("PLAYER_REGEN_DISABLED")
			world:event("BAG_UPDATE_DELAYED")
			world:event("GET_ITEM_INFO_RECEIVED", 13932, true)
			world:event("UNIT_AURA", "player")
		end
		assert.equals(auras, world.auraReads)
		world:tick()
		assert.equals(bags, world.inventoryPasses)
		assert.equals(auras + 2, world.auraReads)
		assert.equals(1, world.notifications)
		assert.equals(13932, ns.FoodBuffSnapshot().id)
		assert.is_true(ns.FoodBuffSnapshot().pending)
		for _ = 1, 20 do world:tick() end
		assert.equals(bags, world.inventoryPasses)
		assert.equals(auras + 2, world.auraReads)
		assert.is_nil(world.events.scripts.OnUpdate)
		world.combat = false
		for _ = 1, 25 do world:event("PLAYER_REGEN_ENABLED") end
		assert.equals(bags, world.inventoryPasses)
		world:tick()
		assert.equals(bags + 1, world.inventoryPasses)
		assert.equals(auras + 4, world.auraReads)
		assert.equals(2, world.notifications)
		assert.equals(249870, ns.FoodBuffSnapshot().id)
		assert.equals(3, ns.FoodBuffSnapshot().totalCount)
	end)

	it("lets an immediate hardware-click snapshot consume pending work without a duplicate deferred pass", function()
		local world, ns = setup()
		local bags, auras = world.inventoryPasses, world.auraReads
		world:carry({ [249870] = 3 })
		world.auras[1249519] = { spellId = 1249519, expirationTime = 120 }
		world:event("BAG_UPDATE_DELAYED")
		world:event("UNIT_AURA", "player")
		local current = ns.FoodBuffSnapshot(true)
		assert.equals(249870, current.id)
		assert.is_true(current.blocked)
		assert.equals(bags + 1, world.inventoryPasses)
		assert.equals(auras + 2, world.auraReads)
		world:tick()
		assert.equals(bags + 1, world.inventoryPasses)
		assert.equals(auras + 2, world.auraReads)
		assert.equals(0, world.notifications)
		assert.is_nil(world.events.scripts.OnUpdate)
	end)

	it("opens the inventory picker synchronously with current data and consumes the pending batch", function()
		local world, ns = setup()
		local bags = world.inventoryPasses
		world:carry({ [13935] = 6 })
		world:event("ITEM_DATA_LOAD_RESULT", 13935, true)
		ns.ShowFoodBuffMenu(world.env.UIParent)
		assert.is_truthy(table.concat(world.menuLabels, "\n"):find("Food 13935 x6", 1, true))
		assert.equals(bags + 1, world.inventoryPasses)
		world:tick()
		assert.equals(bags + 1, world.inventoryPasses)
		assert.equals(0, world.notifications)
	end)

	it("accepts a newly carried selection synchronously before the queued bag refresh", function()
		local world, ns = setup()
		world:carry({ [13935] = 6 })
		world:event("BAG_UPDATE_DELAYED")
		assert.is_true(ns.SetFoodBuffSelected(13935, true))
		assert.equals(13935, ns.FoodBuffSnapshot().id)
		assert.equals(6, ns.FoodBuffSnapshot().totalCount)
		local bags, auras, notifications = world.inventoryPasses, world.auraReads, world.notifications
		world:tick()
		assert.equals(bags, world.inventoryPasses)
		assert.equals(auras, world.auraReads)
		assert.equals(notifications, world.notifications)
	end)

	it("does not lose pending notifications when a synchronous selection request makes no change", function()
		local world, ns = setup()
		world:carry({ [13932] = 9 })
		world:event("BAG_UPDATE_DELAYED")
		assert.is_true(ns.SetFoodBuffSelected(13932, true))
		assert.equals(9, ns.FoodBuffSnapshot().totalCount)
		assert.equals(1, world.notifications)
		world:tick()
		assert.equals(1, world.notifications)
	end)

	it("applies configuration to pending aura data synchronously with no deferred duplicate notification", function()
		local world, ns = setup()
		world.auras[1249519] = { spellId = 1249519, expirationTime = 120 }
		world:event("UNIT_AURA", "player")
		ns.SetFoodBuffPrevention(false)
		assert.equals(120, ns.FoodBuffSnapshot().remaining)
		assert.is_false(ns.FoodBuffSnapshot().blocked)
		ns.SetFoodBuffPrevention(true)
		assert.is_true(ns.FoodBuffSnapshot().blocked)
		local auras, notifications = world.auraReads, world.notifications
		world:tick()
		assert.equals(auras, world.auraReads)
		assert.equals(notifications, world.notifications)
	end)

	it("initializes once after the database arrives, and never polls while it is unavailable", function()
		local world, ns = setup(true)
		world:event("PLAYER_LOGIN")
		world:tick()
		assert.is_nil(world.events.scripts.OnUpdate)
		assert.equals(0, world.inventoryPasses)
		world.env.ForeverMacroManagerDB = { foodBuffs = { selected = { 13932 } } }
		for _ = 1, 10 do
			world:event("PLAYER_LOGIN")
			world:event("PLAYER_ENTERING_WORLD")
		end
		assert.equals(0, world.inventoryPasses)
		world:tick()
		assert.equals(1, world.inventoryPasses)
		assert.equals(1, world.auraReads)
		assert.equals(1, world.notifications)
		assert.equals(13932, ns.FoodBuffSnapshot().id)
	end)
end)
