local Wow = require("spec.support.wow")

local function setup(bodies, fullPackage, savedConfig)
	local world = Wow.new()
	local env = world.env
	world.account, world.character, world.edits, world.pickups = {}, {}, {}, {}
	world.bags, world.counts, world.items, world.usable = { [0] = {} }, {}, {}, {}
	env.ForeverMacroManagerDB = savedConfig or {}
	for index, body in ipairs(bodies or { "/fmm-smart-tooltip\n/fmm-best-food", "/fmm-smart-tooltip\n/fmm-best-water" }) do
		world.account[index] = { name = "Macro " .. index, body = body, icon = 134400 }
	end
	function world:macro(index)
		return index > 120 and self.character[index - 120] or self.account[index]
	end
	env.GetNumMacros = function() return #world.account, #world.character end
	env.GetMacroInfo = function(index)
		local macro = world:macro(index)
		if macro then return macro.name, 999, macro.body end
	end
	env.C_Macro = { GetSelectedMacroIcon = function(index) return world:macro(index).icon end }
	env.GetCursorInfo = function() return world.cursor end
	env.PickupMacro = function(index)
		assert.is_false(world.combat == true)
		assert.is_true(index <= #world.account)
		world.pickups[#world.pickups + 1] = world:macro(index)
		world.cursor = "macro"
	end
	env.EditMacro = function(index, name, icon, body)
		assert.is_false(world.combat == true)
		assert.is_nil(name)
		assert.is_nil(icon)
		if world.editFailure then error("native rejected edit") end
		assert.is_true(#body <= 255)
		world.edits[#world.edits + 1] = { index = index, body = body }
		assert.is_true(#world.edits < 30, "Refresh must settle, not loop")
		world:macro(index).body = body
		world:event("UPDATE_MACROS")
		if world.afterEdit then world.afterEdit() end
		return index
	end
	env.CreateMacro = function(name, icon, body, character)
		assert.is_false(world.combat == true)
		assert.is_false(character)
		world.creates = (world.creates or 0) + 1
		local macro = { name = name, icon = icon, body = body }
		world.account[#world.account + 1] = macro
		table.sort(world.account, function(a, b) return a.name < b.name end)
		world:event("UPDATE_MACROS")
		for index, value in ipairs(world.account) do if value == macro then return index end end
	end
	local function itemID(id)
		return tonumber(id) or tonumber(id:match("^item:(%d+)$"))
	end
	env.C_Item.GetItemInfo = function(identifier)
		local id = itemID(identifier)
		local item = world.items[id]
		if item and not item.loading then
			return item.name or ("Local " .. id), "item:" .. id, 1, 1, item.level or 0,
				nil, nil, nil, nil, id + 100000, nil, 0, item.subclass or 5
		end
	end
	env.C_Item.GetItemInfoInstant = function(id)
		local item = world.items[id] or {}
		return id, nil, nil, nil, id + 100000, 0, item.subclass or 5
	end
	env.C_Item.IsUsableItem = function(id) return world.usable[id] ~= false end
	env.C_Item.GetItemCount = function(id, bank, uses, reagentBank, accountBank)
		assert.is_false(bank); assert.is_false(uses); assert.is_false(reagentBank); assert.is_false(accountBank)
		return world.counts[tonumber(id) or tonumber(id:match("^item:(%d+)$"))] or 0
	end
	env.C_Item.GetItemIconByID = function(id) return itemID(id) + 100000 end
	env.C_Item.UseItemByName = function() error("Protected item-use API must not be called") end
	world.stacks = {}
	env.C_SkillInfo = { GetSkillLineInfoByID = function(id)
		assert.equals(2942, id)
		if world.skillMissing then return end
		return { rank = world.rank or 300 }
	end }
	env.C_Container.GetContainerItemInfo = function(bag, slot)
		local id = world.bags[bag][slot]
		return world.stacks[bag .. ":" .. slot] or { itemID = id, stackCount = world.counts[id] or 0, isLocked = false }
	end
	for _, api in ipairs({ "UseItemByName", "UseAction", "RunMacroText", "CastSpellByName", "DeleteMacro",
		"PickupAction", "PlaceAction", "SetMacroItem", "SetMacroSpell" }) do
		env[api] = function() error("Forbidden execution/mutation: " .. api) end
	end
	if fullPackage then
		for line in io.lines("ForeverMacroManager.toc") do
			if line:match("%.lua$") then world:load(line) end
		end
		world:event("ADDON_LOADED", "ForeverMacroManager")
	else
		world:load("ConsumableCatalog.lua")
		world:load("BandageCatalog.lua")
		world:load("Bandages.lua")
		world:load("SmartConsumables.lua")
		world.namespace.InitializeSmartConsumables()
	end
	world.config = env.ForeverMacroManagerDB.smartConsumables
	function world:carry(ids)
		self.bags[0], self.counts = ids, {}
		for _, id in ipairs(ids) do
			self.items[id] = self.items[id] or {}
			self.counts[id] = (self.counts[id] or 0) + 1
		end
	end
	function world:refresh() self.namespace.RefreshSmartConsumables() end
	function world:setting(key, value) self.config[key] = value; self:refresh() end
	function world:state() return self.namespace.SmartConsumableState() end
	function world:action(index)
		return self:macro(index).body:match("/use %[nocombat%] item:(%d+)")
	end
	function world:editorFor(index)
		local editor = self:editor(true)
		editor.selectedIndex, editor.macroBase = index, 0
		function editor:GetSelectedIndex() return self.selectedIndex end
		function editor:GetMacroDataIndex(selected) return self.macroBase + selected end
		function editor:SelectMacro(selected)
			self.selectedIndex = selected
			env.MacroFrameText:SetText(world:macro(self:GetMacroDataIndex(selected)).body)
		end
		function editor:SaveMacro()
			local selected = self:GetMacroDataIndex(self.selectedIndex)
			env.EditMacro(selected, nil, nil, env.MacroFrameText:GetText())
			self.textChanged = nil
		end
		editor:RegisterEvent("UPDATE_MACROS")
		editor:SetScript("OnEvent", function(frame) frame:SelectMacro(frame.selectedIndex) end)
		editor:SelectMacro(index)
		world:event("ADDON_LOADED", "Blizzard_MacroUI")
		return editor
	end
	return world
end

describe("managed Smart Consumables", function()
	for _, example in ipairs({
		{ kind = "water", id = 159, better = 18300, key = "lastWater" },
		{ kind = "bandage", id = 1251, better = 14530, key = "lastBandage" },
	}) do
		it("retains display-only " .. example.kind .. " identity through depletion and cold reload", function()
			local kind, id = example.kind, example.id
			local world = setup({ "/fmm-best-" .. kind })
			world:carry({ id })
			world:refresh()
			world:carry({})
			world:refresh()
			local state = world.namespace.SmartConsumableSnapshot(kind)
			assert.equals(id, state.displayId)
			assert.equals(id + 100000, state.displayIcon)
			assert.is_nil(state.id)
			assert.is_nil(state.action)
			assert.same({ 0, 0 }, { state.count, state.totalCount })
			assert.is_nil(world:macro(1).body:find("/use", 1, true))
			local saved = { smartConsumables = {
				[example.key] = world.config[example.key],
				[example.key .. "Icon"] = world.config[example.key .. "Icon"],
			} }
			local reload = setup({ world:macro(1).body }, false, saved)
			reload.env.C_Item.GetItemIconByID = function() error("cold artwork") end
			reload:refresh()
			state = reload.namespace.SmartConsumableSnapshot(kind, true)
			assert.equals(id, state.displayId)
			assert.equals(id + 100000, reload.namespace.SmartConsumableEntryVisual(kind))
			assert.is_nil(state.id)
			assert.is_nil(state.action)
			assert.is_nil(reload:macro(1).body:find("/use", 1, true))
			reload:carry({ id, example.better })
			reload:refresh()
			assert.equals(example.better, reload.namespace.SmartConsumableSnapshot(kind).id)
			assert.equals(134400, reload.namespace.SmartConsumableSnapshot(kind).displayIcon)
			reload.env.C_Item.GetItemIconByID = function(item) return item + 100000 end
			assert.equals(example.better + 100000, reload.namespace.SmartConsumableSnapshot(kind).displayIcon)
			reload:carry({})
			reload:refresh()
			reload:setting(kind .. "Icon", "MACRO")
			reload:macro(1).icon = 777
			local icon, count = reload.namespace.SmartConsumableEntryVisual(kind)
			assert.equals(777, icon)
			assert.equals("0", count)
			reload:setting(kind .. "Icon", "AUTO")
			assert.equals(example.better + 100000, reload.namespace.SmartConsumableEntryVisual(kind))
		end)
	end

	it("rechecks water depletion immediately and preserves display without stale counts on errors", function()
		local world = setup()
		world:carry({ 159 })
		world:refresh()
		world.counts[159] = 0
		local state = world.namespace.SmartConsumableSnapshot("water", true)
		assert.equals(159, state.displayId)
		assert.is_nil(state.id)
		assert.equals(0, state.totalCount)
		world.env.C_Container.GetContainerNumSlots = function() error("unreadable bags") end
		state = world.namespace.SmartConsumableSnapshot("water", true)
		assert.is_truthy(state.problem)
		assert.equals(159, state.displayId)
		assert.same({ 0, 0 }, { state.count, state.totalCount })
	end)

	for _, example in ipairs({
		{ kind = "food", id = 117 }, { kind = "water", id = 159 }, { kind = "bandage", id = 1251 },
	}) do
		it("retains matching real " .. example.kind .. " artwork through unreadable native icon responses", function()
			local world = setup({})
			world:carry({ example.id })
			world:refresh()
			world.secrets[987654] = true
			for _, response in ipairs({
				function() return nil end, function() return "unreadable" end,
				function() return 987654 end, function() return 0 / 0 end,
				function() error("icon lookup failed") end,
			}) do
				world.env.C_Item.GetItemIconByID = response
				world:refresh()
				assert.equals(example.id + 100000, world.namespace.SmartConsumableSnapshot(example.kind).displayIcon)
				assert.equals(example.id + 100000, world.namespace.SmartConsumableEntryVisual(example.kind))
			end
		end)
	end

	it("discards invalid saved water and bandage identity instead of projecting unrelated artwork", function()
		local world = setup({}, false, { smartConsumables = {
			lastWater = 117, lastWaterIcon = 100117, lastBandage = 159, lastBandageIcon = 100159,
		} })
		for _, kind in ipairs({ "water", "bandage" }) do
			local state = world.namespace.SmartConsumableSnapshot(kind)
			assert.is_nil(state.displayId)
			assert.equals(134400, state.displayIcon)
			assert.is_nil(state.id)
		end
	end)

	for _, carried in ipairs({ false, true }) do
		for _, combat in ipairs({ false, true }) do
			it("ignores unrelated events across frames with bandages=" .. tostring(carried) .. " combat=" .. tostring(combat), function()
				local world = setup(carried and { "/fmm-best-bandage" } or {})
				world:carry(carried and { 1251 } or {})
				world:refresh()
				world:tick()
				world:tick()
				world.combat = combat
				if combat then world:event("PLAYER_REGEN_DISABLED") end
				world:tick()
				local items, macros, notifications, tooltips = 0, 0, 0, 0
				local itemInfo, macroCount = world.env.C_Item.GetItemInfo, world.env.GetNumMacros
				world.env.C_Item.GetItemInfo = function(...)
					items = items + 1
					return itemInfo(...)
				end
				world.env.GetNumMacros = function(...)
					macros = macros + 1
					return macroCount(...)
				end
				world.namespace.WatchSmartConsumables(function() notifications = notifications + 1 end)
				world.namespace.RefreshSmartTooltip = function() tooltips = tooltips + 1 end
				local scans = world.bagScans
				for _ = 1, 3 do
					for _, event in ipairs({ "SPELL_UPDATE_USABLE", "BAG_UPDATE_COOLDOWN", "UPDATE_FACTION" }) do
						world:event(event)
						world:tick()
						assert.equals(scans, world.bagScans)
						assert.same({ 0, 0, 0, 0 }, { items, macros, notifications, tooltips })
					end
				end
			end)
		end
	end

	for _, event in ipairs({ "BAG_UPDATE_DELAYED", "SKILL_LINES_CHANGED", "ITEM_LOCK_CHANGED",
		"ZONE_CHANGED_NEW_AREA", "ITEM_DATA_LOAD_RESULT" }) do
		it("refreshes the bandage selection after " .. event, function()
			local world = setup({ "/fmm-best-bandage" })
			local best = event == "ZONE_CHANGED_NEW_AREA" and 19066 or 14530
			world:carry({ 1251, best })
			local unlock
			if event == "BAG_UPDATE_DELAYED" then
				world:carry({ 1251 })
				unlock = function() world:carry({ 1251, best }) end
			elseif event == "SKILL_LINES_CHANGED" then
				world.rank = 200
				unlock = function() world.rank = 225 end
			elseif event == "ITEM_LOCK_CHANGED" then
				world.stacks["0:2"] = { itemID = best, stackCount = 1, isLocked = true }
				unlock = function() world.stacks["0:2"].isLocked = false end
			elseif event == "ZONE_CHANGED_NEW_AREA" then
				local zone = "elsewhere"
				world.env.C_Map = { GetAreaInfo = function() return "Goulet" end }
				world.env.GetInstanceInfo = function() return zone, "pvp" end
				unlock = function() zone = "Goulet" end
			else
				world.items[best].loading = true
				unlock = function() world.items[best].loading = nil end
			end
			world:refresh()
			world:tick()
			world:tick()
			assert.equals(1251, world.namespace.SmartConsumableSnapshot("bandage").id)
			local scans, notifications = world.bagScans, 0
			world.namespace.WatchSmartConsumables(function() notifications = notifications + 1 end)
			unlock()
			world:event(event, best, true)
			world:tick()
			assert.equals(best, world.namespace.SmartConsumableSnapshot("bandage").id)
			assert.is_true(world.bagScans > scans)
			assert.is_true(notifications > 0)
		end)
	end

	it("remembers only real food selection across empty bags and reload without restoring an action", function()
		local world = setup()
		assert.equals(100117, world.namespace.SmartConsumableEntryVisual("food"))
		assert.is_nil(world.config.lastFood)
		world:carry({ 8952 })
		world:refresh()
		assert.equals(8952, world.config.lastFood)
		world:carry({})
		world:refresh()
		local body, saved = world:macro(1).body, world.env.ForeverMacroManagerDB
		local reload = setup({ body }, false, saved)
		reload:refresh()
		reload.env.C_Item.GetItemIconByID = function() return nil end
		local state = reload.namespace.SmartConsumableSnapshot("food")
		assert.equals(8952, state.displayId)
		assert.is_nil(state.id)
		assert.equals(0, state.count)
		assert.is_nil(reload:action(1))
		assert.equals(108952, reload.namespace.SmartConsumableEntryVisual("food"))
		reload:carry({ 117 })
		reload:setting("foodEnabled", false)
		assert.equals(8952, reload.config.lastFood)
	end)

	it("keeps a verified food appearance when initial or remembered item artwork is unavailable", function()
		local world = setup()
		world.env.C_Item.GetItemIconByID = function() return nil end
		assert.equals(133970, world.namespace.SmartConsumableSnapshot("food").displayIcon)
		assert.equals(133970, world.namespace.SmartConsumableEntryVisual("food"))
		world:carry({ 8952 })
		world:refresh()
		world:carry({})
		world:refresh()
		world.env.C_Item.GetItemIconByID = function() error("artwork unavailable") end
		assert.equals(133970, world.namespace.SmartConsumableSnapshot("food").displayIcon)
		assert.is_nil(world.namespace.SmartConsumableSnapshot("food").id)
		assert.is_nil(world:action(1))
	end)

	it("adds multiple chosen buff foods without changing automatic ranking, water or duplicate quantities", function()
		local world = setup()
		world:carry({ 117, 1113, 13932, 13932, 13935, 250067, 159 })
		world:refresh()
		assert.is_true(world.namespace.SetExtraFoodSelected(13935, true))
		assert.is_true(world.namespace.SetExtraFoodSelected(13932, true))
		assert.equals("1113", world:action(1))
		assert.equals(5, world.namespace.SmartConsumableSnapshot("food").totalCount)
		world:setting("foodPriority", "RESTORATION")
		assert.equals("13932", world:action(1))
		assert.equals("159", world:action(2))
		assert.is_false(world.config.buffFood)
		assert.is_true(world.namespace.SetExtraFoodSelected(117, true))
		assert.equals(5, world.namespace.SmartConsumableSnapshot("food").totalCount)
		assert.is_true(world.namespace.SetExtraFoodSelected(13932, false))
		assert.equals("13935", world:action(1))
		assert.equals(3, world.namespace.SmartConsumableSnapshot("food").totalCount)
		assert.is_true(world.namespace.SetExtraFoodSelected(117, false))
		assert.equals(3, world.namespace.SmartConsumableSnapshot("food").totalCount)
	end)

	it("retains chosen-food level, usability, metadata and combined gates and updates after bag events", function()
		local world = setup()
		world:carry({ 117, 13932, 19301, 1251 })
		world:refresh()
		world.namespace.SetExtraFoodSelected(13932, true)
		world.namespace.SetExtraFoodSelected(19301, true)
		world.config.foodPriority = "RESTORATION"
		world:setting("combined", "NEITHER")
		assert.equals("13932", world:action(1))
		world.items[13932].level = 80
		world:refresh()
		assert.equals("117", world:action(1))
		world.items[13932].level, world.usable[13932] = 0, false
		world:refresh()
		assert.equals("117", world:action(1))
		world.usable[13932], world.items[13932].loading = true, true
		world:refresh()
		assert.equals("117", world:action(1))
		world.items[13932].loading = nil
		world:event("ITEM_DATA_LOAD_RESULT", 13932, true)
		world:tick()
		assert.equals("13932", world:action(1))
		world:carry({ 117, 1251 })
		world:event("BAG_UPDATE_DELAYED")
		world:tick()
		assert.equals("117", world:action(1))
		assert.same({ 13932, 19301 }, world.config.extraFoods)
		assert.equals(117, world.namespace.SmartConsumableSnapshot("food", true).id)
		assert.equals(1251, world.namespace.SmartConsumableSnapshot("bandage").id)
	end)

	it("sanitizes remembered food and choices and preserves valid choices across a namespace reload", function()
		local world = setup(nil, false, { smartConsumables = {
			lastFood = 159, lastFoodIcon = "invalid",
			extraFoods = { 13932, 13932, "13935", 159, 999991, math.huge, 0 / 0, 13935 },
		} })
		assert.is_nil(world.config.lastFood)
		assert.is_nil(world.config.lastFoodIcon)
		assert.same({ 13932, 13935 }, world.config.extraFoods)
		assert.is_false(world.namespace.SetExtraFoodSelected(159, true))
		assert.is_false(world.namespace.SetExtraFoodSelected(999991, true))
		assert.is_false(world.namespace.SetExtraFoodSelected(250067, true))
		world:carry({ 13932 })
		world:refresh()
		assert.equals("13932", world:action(1))
		local reload = setup(nil, false, world.env.ForeverMacroManagerDB)
		reload:refresh()
		assert.same({ 13932, 13935 }, reload.config.extraFoods)
		assert.equals(13932, reload.namespace.SmartConsumableSnapshot("food").displayId)
		assert.is_nil(reload:action(1))
		assert.is_true(reload.namespace.SetExtraFoodSelected(13932, false))
		assert.same({ 13935 }, reload.config.extraFoods)
	end)

	it("rechecks immediate food depletion and failures without arming remembered identity or losing bandages", function()
		local world = setup()
		world:carry({ 13932, 1251 })
		world:refresh()
		world.namespace.SetExtraFoodSelected(13932, true)
		assert.equals(13932, world.namespace.SmartConsumableSnapshot("food").id)
		world.counts[13932] = 0
		local state = world.namespace.SmartConsumableSnapshot("food", true)
		assert.is_nil(state.id)
		assert.equals(13932, state.displayId)
		assert.is_nil(state.problem)
		assert.equals(1251, world.namespace.SmartConsumableSnapshot("bandage").id)
		world.env.C_Item.GetItemInfo = function() error("query unavailable") end
		state = world.namespace.SmartConsumableSnapshot("food", true)
		assert.is_nil(state.id)
		assert.matches("query unavailable", state.problem)
		world:refresh()
		assert.is_nil(world:action(1))
		assert.equals(13932, world.namespace.SmartConsumableSnapshot("food").displayId)
	end)

	it("defers chosen-food changes during combat without querying bags and applies current choices on exit", function()
		local world = setup()
		world:carry({ 117, 13932 })
		world:refresh()
		world.namespace.SetExtraFoodSelected(13932, true)
		local edits, scans = #world.edits, world.bagScans
		world.combat = true
		assert.is_true(world.namespace.SetExtraFoodSelected(13932, false))
		assert.is_false(world.namespace.SetExtraFoodSelected(13935, true))
		assert.equals(edits, #world.edits)
		assert.equals(scans, world.bagScans)
		assert.is_true(world.namespace.SmartConsumableSnapshot("food", true).pending)
		world.combat = false
		world:event("PLAYER_REGEN_ENABLED")
		world:tick()
		assert.equals("117", world:action(1))
		assert.same({}, world.config.extraFoods)
	end)
	it("admits restricted bandages only in their native localized battleground and fails closed on area-query failure", function()
		local world = setup({ "/fmm-best-bandage" })
		world:carry({ 1251, 19066, 20234 })
		world.env.C_Map = { GetAreaInfo = function(id)
			return ({ [3277] = "Goulet", [3358] = "Bassin" })[id]
		end }
		local name, kind = "Goulet", "none"
		world.env.GetInstanceInfo = function() return name, kind end
		world:refresh()
		assert.equals(1251, world.namespace.SmartConsumableSnapshot("bandage").id)
		kind = "pvp"
		world:event("ZONE_CHANGED_NEW_AREA")
		world:tick()
		assert.equals(19066, world.namespace.SmartConsumableSnapshot("bandage").id)
		name = "Bassin"
		world:refresh()
		assert.equals(20234, world.namespace.SmartConsumableSnapshot("bandage").id)
		world.env.C_Map.GetAreaInfo = function() error("temporarily unavailable") end
		world:refresh()
		assert.equals(1251, world.namespace.SmartConsumableSnapshot("bandage").id)
		world.env.C_Map = nil
		world:refresh()
		assert.equals(1251, world.namespace.SmartConsumableSnapshot("bandage").id)
	end)

	it("coalesces bandage metadata requests, reports unknown IDs and recovers on item-data events", function()
		local world = setup({ "/fmm-best-bandage" })
		world:carry({ 1251, 14530, 999991 })
		world.items[999991].subclass = 7
		world.items[14530].loading = true
		world:refresh()
		world:refresh()
		assert.same({ 14530 }, world.itemRequests)
		assert.equals(1251, world.namespace.SmartConsumableSnapshot("bandage").id)
		assert.matches("Unsupported carried bandages %(skipped%): 999991", world:state())
		world.items[14530].loading = nil
		world:event("ITEM_DATA_LOAD_RESULT", 14530, true)
		world:tick()
		assert.equals(14530, world.namespace.SmartConsumableSnapshot("bandage").id)
	end)

	it("creates and reuses a Shared bandage macro without consuming or touching character slots", function()
		local world = setup({})
		world:carry({ 1251 })
		world.namespace.PickupSmartConsumable("bandage")
		assert.equals(1, world.creates)
		assert.equals("FMM Bandage", world.pickups[1].name)
		assert.matches("/fmm%-smart%-tooltip\n/fmm%-best%-bandage\n", world.pickups[1].body)
		assert.matches("/use %[@player,nocombat%] item:1251", world.pickups[1].body)
		world.cursor = nil
		world.namespace.PickupSmartConsumable("bandage")
		assert.equals(1, world.creates)
		assert.equals(world.pickups[1], world.pickups[2])
		assert.same({}, world.character)
	end)

	it("preserves edited bandage ownership and unrelated macro bytes while warning instead of replacing", function()
		local world = setup({ "/fmm-best-bandage\n/say keep" })
		world:carry({ 1251 })
		world:refresh()
		world:macro(1).body = world:macro(1).body:gsub("@player,nocombat", "@target,nocombat")
		local edited = world:macro(1).body
		world:carry({ 14530 })
		world:refresh()
		assert.equals(edited, world:macro(1).body)
		assert.matches("Edited ownership block preserved", world:state())
	end)

	it("selects the strongest usable bandage at First Aid rank, counting only unlocked carried units", function()
		local world = setup({ "/fmm-smart-tooltip\n/fmm-best-bandage" })
		world:carry({ 1251, 14529, 14530, 23684, 1251 })
		world.bags[-1] = { 23684 }
		world.counts[23684] = 100
		world.rank = 200
		world.stacks["0:1"] = { itemID = 1251, stackCount = 3, isLocked = false }
		world.stacks["0:5"] = { itemID = 1251, stackCount = 2, isLocked = false }
		world:refresh()
		local state = world.namespace.SmartConsumableSnapshot("bandage")
		assert.equals(14529, state.id)
		assert.equals(6, state.totalCount)
		assert.matches("/use %[@player,nocombat%] item:14529", world:macro(1).body)
		world.rank = 225
		world.usable[23684] = false
		world.stacks["0:3"] = { itemID = 14530, stackCount = 20, isLocked = true }
		world:refresh()
		assert.equals(14529, world.namespace.SmartConsumableSnapshot("bandage").id)
		world.stacks["0:3"].isLocked = false
		world:event("ITEM_LOCK_CHANGED")
		world:tick()
		assert.equals(14530, world.namespace.SmartConsumableSnapshot("bandage").id)
		world.usable[23684] = true
		world:refresh()
		assert.equals(23684, world.namespace.SmartConsumableSnapshot("bandage").id)
	end)

	it("uses explicit native target conditions and preserves ownership, reload recovery and independent disable", function()
		local world = setup({ "/fmm-best-bandage\n/say preserved" })
		world:carry({ 1251 })
		world:refresh()
		world:setting("enabled", false)
		assert.matches("/use %[@player,nocombat%] item:1251", world:macro(1).body)
		world.namespace.SetSmartConsumableSetting("bandageTarget", "TARGET")
		assert.matches("/use %[@target,help,nodead,nocombat%]%[@player,nocombat%] item:1251", world:macro(1).body)
		local reload = setup({ world:macro(1).body })
		reload:carry({ 1251 })
		reload:refresh()
		assert.matches("/say preserved$", reload:macro(1).body)
		assert.matches("/use %[@player,nocombat%] item:1251", reload:macro(1).body)
		reload:setting("bandageEnabled", false)
		assert.is_nil(reload:macro(1).body:find("/use", 1, true))
		assert.matches("/say preserved$", reload:macro(1).body)
	end)

	it("clears bandage actions for missing APIs, metadata, First Aid and invalid stacks, then recovers", function()
		local world = setup({ "/fmm-best-bandage" })
		world:carry({ 14530 })
		world:refresh()
		assert.equals(14530, world.namespace.SmartConsumableSnapshot("bandage").id)
		world.skillMissing = true
		world:refresh()
		assert.is_nil(world.namespace.SmartConsumableSnapshot("bandage").id)
		world.skillMissing = false
		world.items[14530].loading = true
		world:refresh()
		assert.is_nil(world.namespace.SmartConsumableSnapshot("bandage").id)
		world.items[14530].loading = nil
		world.stacks["0:1"] = { itemID = 14530, stackCount = 2 }
		world:refresh()
		assert.is_nil(world.namespace.SmartConsumableSnapshot("bandage").id)
		world.stacks["0:1"].isLocked = false
		world:refresh()
		assert.equals(14530, world.namespace.SmartConsumableSnapshot("bandage").id)
		world.env.C_SkillInfo = nil
		world:refresh()
		assert.is_nil(world.namespace.SmartConsumableSnapshot("bandage").id)
		assert.is_nil(world:macro(1).body:find("/use", 1, true))
	end)

	it("defers combat changes and keeps the slash handler refresh-only with native nocombat protection", function()
		local world = setup({ "/fmm-best-bandage" })
		world:carry({ 1251 })
		world:refresh()
		local body, edits = world:macro(1).body, #world.edits
		world.combat = true
		world:carry({ 14530 })
		world.env.SlashCmdList.FOREVERMACROMANAGERBESTBANDAGE()
		world.namespace.SetSmartConsumableSetting("bandageTarget", "TARGET")
		assert.equals(body, world:macro(1).body)
		assert.equals(edits, #world.edits)
		assert.is_true(world.namespace.SmartConsumableSnapshot("bandage").pending)
		world.combat = false
		world:event("PLAYER_REGEN_ENABLED")
		world:tick()
		assert.matches("%[@target,help,nodead,nocombat%]%[@player,nocombat%] item:14530", world:macro(1).body)
	end)

	it("sums usable bag units once across duplicate stacks and separates kinds without changing ranking", function()
		local world = setup()
		world.level = 10
		world:carry({ 117, 117, 1113, 159, 2288, 8952, 8075, 250067, 999991 })
		world.bags[1], world.bags[-1] = { 117, 159, 19301 }, { 8079 }
		world.items[19301], world.items[8079] = {}, {}
		world.counts = {
			[117] = 13, [1113] = 4, [159] = 5, [2288] = 7, [19301] = 3,
			[8952] = 50, [8075] = 30, [250067] = 60, [999991] = 99, [8079] = 100,
		}
		world.items[8075].level, world.usable[8952] = 35, false
		world:refresh()
		local food = world.namespace.SmartConsumableSnapshot("food")
		local water = world.namespace.SmartConsumableSnapshot("water")
		assert.equals(20, food.totalCount)
		assert.equals(15, water.totalCount)
		assert.equals(1113, food.id)
		assert.equals(4, food.count)
		assert.equals(2288, water.id)
		assert.equals(7, water.count)
		assert.equals("1113", world:action(1))
		assert.equals("2288", world:action(2))
		world:setting("foodPriority", "RESTORATION")
		food = world.namespace.SmartConsumableSnapshot("food")
		assert.equals(19301, food.id)
		assert.equals(3, food.count)
		assert.equals(20, food.totalCount)
	end)

	it("notifies coherent selected/total quantities for nonselected bag changes and defers them in combat", function()
		local world = setup()
		world:carry({ 117, 1113, 159 })
		world.counts[117], world.counts[1113], world.counts[159] = 4, 2, 5
		world:refresh()
		local latest
		world.namespace.WatchSmartConsumables(function()
			latest = {
				food = world.namespace.SmartConsumableSnapshot("food"),
				water = world.namespace.SmartConsumableSnapshot("water"),
			}
		end)
		local edits = #world.edits
		world.counts[117] = 9
		world:event("BAG_UPDATE_DELAYED")
		world:tick()
		assert.equals(1113, latest.food.id)
		assert.equals(2, latest.food.count)
		assert.equals(11, latest.food.totalCount)
		assert.equals(5, latest.water.totalCount)
		assert.equals(edits, #world.edits)
		world.combat, world.counts[117] = true, 1
		local scans = world.bagScans
		world:refresh()
		assert.is_true(latest.food.pending)
		assert.equals(11, latest.food.totalCount)
		assert.equals(scans, world.bagScans)
		world.combat = false
		world:event("PLAYER_REGEN_ENABLED")
		world:tick()
		assert.is_false(latest.food.pending)
		assert.equals(2, latest.food.count)
		assert.equals(3, latest.food.totalCount)
		world:setting("foodEnabled", false)
		assert.is_false(latest.food.enabled)
		world:carry({})
		world:refresh()
		assert.is_nil(latest.food.id)
		assert.equals(0, latest.food.count)
		assert.equals(0, latest.food.totalCount)
		assert.equals(0, latest.water.totalCount)
	end)

	it("clears selected and total quantities together when a later bag query fails, then recovers", function()
		local world = setup()
		world:carry({ 117, 159 })
		world:refresh()
		local getSlots = world.env.C_Container.GetContainerNumSlots
		world.env.C_Container.GetContainerNumSlots = function(bag)
			if bag == 1 then return nil end
			return getSlots(bag)
		end
		world:refresh()
		for _, kind in ipairs({ "food", "water" }) do
			local item = world.namespace.SmartConsumableSnapshot(kind)
			assert.is_nil(item.id)
			assert.equals(0, item.count)
			assert.equals(0, item.totalCount)
		end
		world.env.C_Container.GetContainerNumSlots = getSlots
		world:refresh()
		assert.equals(1, world.namespace.SmartConsumableSnapshot("food").totalCount)
		assert.equals(1, world.namespace.SmartConsumableSnapshot("water").totalCount)
	end)

	it("selects different food/water policies and strongest conjured tiers from carried items", function()
		local world = setup()
		world:carry({ 1113, 8075, 8952, 2288, 8079, 18300 })
		world:refresh()
		assert.equals("8075", world:action(1))
		assert.equals("8079", world:action(2))
		world:setting("foodPriority", "RESTORATION")
		assert.equals("8952", world:action(1))
		assert.equals("8079", world:action(2))
		world:carry({ 1113, 8952, 2288, 18300 })
		world:setting("waterPriority", "RESTORATION")
		assert.equals("18300", world:action(2))
		assert.equals(18300, world.namespace.SmartConsumableSnapshot("water").displayId)
		world:setting("waterPriority", "CONJURED")
		assert.equals(2288, world.namespace.SmartConsumableSnapshot("water").displayId)
		world:setting("waterEnabled", false)
		world:carry({ 18300 })
		world:refresh()
		assert.equals(2288, world.config.lastWater)
		world:carry({})
		world:setting("waterEnabled", true)
		assert.equals(2288, world.namespace.SmartConsumableSnapshot("water").displayId)
		assert.is_nil(world:action(2))
	end)

	it("excludes buff food by default and includes verified Forever cooking effects on request", function()
		local world = setup()
		world:carry({ 117, 250067 })
		world:refresh()
		assert.equals("117", world:action(1))
		assert.equals(1, world.namespace.SmartConsumableSnapshot("food").totalCount)
		world:setting("buffFood", true)
		assert.equals("250067", world:action(1))
		assert.equals(2, world.namespace.SmartConsumableSnapshot("food").totalCount)
	end)

	for _, policy in ipairs({
		{ "BOTH", "19301", "19301", 2, 2 }, { "FOOD", "19301", "159", 2, 1 },
		{ "WATER", "117", "19301", 1, 2 }, { "NEITHER", "117", "159", 1, 1 },
	}) do
		it("applies combined-item policy " .. policy[1] .. " independently of restoration ranking", function()
			local world = setup()
			world:carry({ 117, 159, 19301 })
			world.config.foodPriority, world.config.waterPriority = "RESTORATION", "RESTORATION"
			world:setting("combined", policy[1])
			assert.equals(policy[2], world:action(1))
			assert.equals(policy[3], world:action(2))
			assert.equals(policy[4], world.namespace.SmartConsumableSnapshot("food").totalCount)
			assert.equals(policy[5], world.namespace.SmartConsumableSnapshot("water").totalCount)
		end)
	end

	it("breaks equal-restoration ties deterministically without depending on bag order", function()
		local world = setup()
		world:carry({ 4540, 117 })
		world:refresh()
		assert.equals("117", world:action(1))
		world:carry({ 117, 4540 })
		world:refresh()
		assert.equals("117", world:action(1))
	end)

	it("filters uncarried, unusable and above-level items using native data", function()
		local world = setup()
		world.level = 10
		world:carry({ 1113, 8075, 8952 })
		world.items[8075].level = 35
		world.usable[8952] = false
		world.counts[22895], world.items[22895] = 100, {}
		world:refresh()
		assert.equals("1113", world:action(1))
	end)

	it("requests asynchronous item metadata once and refreshes after it arrives", function()
		local world = setup()
		world:carry({ 2288, 8079 })
		world.counts[2288], world.counts[8079] = 7, 12
		world.items[8079].loading = true
		world:refresh()
		world:refresh()
		assert.equals("2288", world:action(2))
		assert.equals(7, world.namespace.SmartConsumableSnapshot("water").totalCount)
		assert.same({ 8079 }, world.itemRequests)
		world.items[8079].loading = nil
		world:event("ITEM_DATA_LOAD_RESULT", 8079, true)
		world:tick()
		assert.equals("8079", world:action(2))
		assert.equals(12, world.namespace.SmartConsumableSnapshot("water").count)
		assert.equals(19, world.namespace.SmartConsumableSnapshot("water").totalCount)
	end)

	it("lists every unknown carried food/drink by localized name and ID, never guessing an effect", function()
		local world = setup()
		world:carry({ 999992, 159, 999991 })
		world.items[999991].name = "Étrange repas"
		world.items[999992].loading = true
		world:refresh()
		assert.equals("159", world:action(2))
		assert.is_nil(world:action(1))
		assert.is_truthy(world:state():find("Étrange repas (999991)", 1, true))
		assert.is_truthy(world:state():find("item:999992 (999992)", 1, true))
	end)

	it("preserves unrelated actions, blank lines, Unicode and CRLF bytes through refresh and opt-out", function()
		local original = "/say été\r\n\r\n/fmm-best-water\r\n/use item:117\r\n/say fin\r\n"
		local world = setup({ original })
		world:carry({ 8079 })
		world:refresh()
		local managed = world:macro(1).body
		assert.equals(original:sub(1, original:find("/fmm-best-water", 1, true) + #"/fmm-best-water" - 1),
			managed:sub(1, original:find("/fmm-best-water", 1, true) + #"/fmm-best-water" - 1))
		assert.is_truthy(managed:find("\r\n/use item:117\r\n/say fin\r\n", 1, true))
		world:macro(1).body = managed:gsub("/fmm%-best%-water", "/say opted out")
		world:refresh()
		assert.equals(original:gsub("/fmm%-best%-water", "/say opted out"), world:macro(1).body)
	end)

	it("recognizes native case-insensitive helper spelling without rewriting the user's prefix", function()
		local prefix = " /FMM-BEST-FOOD  "
		local world = setup({ prefix .. "\n/say safe" })
		world:carry({ 117 })
		world:refresh()
		assert.equals("117", world:action(1))
		assert.equals(prefix, world:macro(1).body:sub(1, #prefix))
	end)

	it("removes only generated actions for per-helper and master disable, then restores on enable", function()
		local world = setup({ "/fmm-best-food\n/use item:159", "/fmm-best-water" })
		world:carry({ 117, 159 })
		world:refresh()
		world:setting("foodEnabled", false)
		assert.is_nil(world:action(1))
		assert.is_truthy(world:macro(1).body:find("/use item:159", 1, true))
		assert.equals("159", world:action(2))
		world:setting("enabled", false)
		assert.is_nil(world:action(2))
		world:setting("foodEnabled", true)
		world:setting("enabled", true)
		assert.equals("117", world:action(1))
		assert.equals("159", world:action(2))
	end)

	it("defers all writes and bag queries in combat and cleans disabled actions after combat", function()
		local world = setup()
		world:carry({ 117, 159 })
		world:refresh()
		local body, edits = world:macro(1).body, #world.edits
		world.combat = true
		world.env.C_Container.GetContainerNumSlots = function() error("No combat inventory queries") end
		world:setting("enabled", false)
		world.env.SlashCmdList.FOREVERMACROMANAGERBESTFOOD()
		world.namespace.PickupSmartConsumable("food")
		assert.equals(body, world:macro(1).body)
		assert.equals(edits, #world.edits)
		assert.equals(0, #world.pickups)
		assert.is_truthy(world:state():find("cleanup pending", 1, true))
		world.combat = false
		world.env.C_Container.GetContainerNumSlots = function(bag) return #(world.bags[bag] or {}) end
		world:event("PLAYER_REGEN_ENABLED")
		world:tick()
		assert.is_nil(world:action(1))
		assert.is_nil(world:action(2))
	end)

	it("does not truncate a near-limit multibyte macro to make room", function()
		local original = "/fmm-best-food\n/say " .. string.rep("é", 100)
		local world = setup({ original })
		world:carry({ 117 })
		world:refresh()
		assert.equals(original, world:macro(1).body)
		assert.is_truthy(world:state():find("255 bytes", 1, true))
		assert.equals(0, #world.edits)
	end)

	it("accepts an exactly 255-byte result and rejects a longer replacement without touching user bytes", function()
		local expected = "/fmm-best-food\n#fmm-sc:1\n/use [nocombat] item:117\n#fmm-end:1"
		local suffix = "\n/say " .. string.rep("x", 255 - #expected - #"\n/say ")
		local world = setup({ "/fmm-best-food" .. suffix })
		world:carry({ 117 })
		world:refresh()
		assert.equals(expected .. suffix, world:macro(1).body)
		assert.equals(255, #world:macro(1).body)
		world.config.buffFood = true
		world:carry({ 250067 })
		world:refresh()
		assert.equals(expected .. suffix, world:macro(1).body)
		assert.is_truthy(world:state():find("255 bytes", 1, true))
	end)

	it("preserves edited ownership blocks and does not add a competing action", function()
		local world = setup()
		world:carry({ 117 })
		world:refresh()
		world:macro(1).body = world:macro(1).body:gsub("item:117", "item:4540")
		local edited = world:macro(1).body
		world:setting("enabled", false)
		assert.equals(edited, world:macro(1).body)
		assert.is_truthy(world:state():find("Edited ownership block preserved", 1, true))
	end)

	for _, separator in ipairs({ "\n", "\r\n" }) do
		for _, populated in ipairs({ false, true }) do
			it("recovers a canonical " .. (populated and "populated" or "empty") .. " block after losing local records with "
				.. (separator == "\n" and "LF" or "CRLF"), function()
				local original = "/say été" .. separator .. "/fmm-best-food" .. separator .. "/use item:159"
				local world = setup({ original })
				world:carry(populated and { 117 } or {})
				world:refresh()
				local generated = world:macro(1).body
				world = setup({ generated }, false, {})
				world:carry({ 8952 })
				world:event("PLAYER_LOGIN")
				world:tick()
				assert.equals("8952", world:action(1))
				assert.is_truthy(world:macro(1).body:find("#fmm-sc:1" .. separator, 1, true))
				assert.is_truthy(world:macro(1).body:find(separator .. "/use item:159", 1, true))
				world:setting("enabled", false)
				assert.is_nil(world:action(1))
				world:macro(1).body = world:macro(1).body:gsub("/fmm%-best%-food", "/say opted out")
				world:refresh()
				assert.equals(original:gsub("/fmm%-best%-food", "/say opted out"), world:macro(1).body)
			end)
		end
	end

	it("persists recovered ownership even when the current generated action needs no edit", function()
		local world = setup({ "/fmm-best-food" })
		world:carry({ 117 })
		world:refresh()
		local generated = world:macro(1).body
		world = setup({ generated }, false, {})
		world:carry({ 117 })
		world:refresh()
		assert.equals(0, #world.edits)
		assert.is_nil(world:state():find("ownership block", 1, true))
		local edited = generated:gsub("item:117", "item:4540")
		world = setup({ edited }, false, world.env.ForeverMacroManagerDB)
		world:carry({ 8952 })
		world:setting("enabled", false)
		assert.equals(edited, world:macro(1).body)
		assert.is_truthy(world:state():find("Edited ownership block preserved", 1, true))
	end)

	it("recovers a missing record during later bag refresh without allocating a new identity", function()
		local world = setup({ "/fmm-best-water" })
		world:carry({ 159 })
		world:refresh()
		world.config.records = {}
		world:carry({ 18300 })
		world:event("BAG_UPDATE_DELAYED")
		world:tick()
		assert.equals("18300", world:action(1))
		assert.equals("1", world:macro(1).body:match("#fmm%-sc:(%d+)"))
		world:setting("waterEnabled", false)
		assert.is_nil(world:action(1))
	end)

	it("cleans a canonical stale action when already disabled before the first recovery", function()
		local body = "/fmm-best-food\n#fmm-sc:1\n/use [nocombat] item:117\n#fmm-end:1\n/use item:159"
		local world = setup({ body }, false, { smartConsumables = { enabled = false } })
		world:carry({ 8952 })
		world:refresh()
		assert.equals("/fmm-best-food\n#fmm-sc:1\n#fmm-end:1\n/use item:159", world:macro(1).body)
		assert.is_nil(world:action(1))
		world:setting("enabled", true)
		assert.equals("8952", world:action(1))
	end)

	for _, edited in ipairs({
		"/fmm-best-food\n#fmm-sc:1 \n/use [nocombat] item:117\n#fmm-end:1",
		"/fmm-best-food\n#fmm-sc:1\n/use [nocombat] item:117\n#fmm-end:1 ",
		"/fmm-best-food\n#fmm-sc:1\n/use item:117\n#fmm-end:1",
		"/fmm-best-food\n#fmm-sc:1\n/say inside\n/use [nocombat] item:117\n#fmm-end:1",
		"/fmm-best-food\n/say between\n#fmm-sc:1\n/use [nocombat] item:117\n#fmm-end:1",
		"/fmm-best-food\n#fmm-sc:1\r\n/use [nocombat] item:117\n#fmm-end:1",
		"/fmm-best-food\n/fmm-best-water\n#fmm-sc:1\n/use [nocombat] item:117\n#fmm-end:1",
		"/fmm-best-food\n#fmm-sc:1\n/use [nocombat] item:117\n#fmm-end:1\n#fmm-sc:2\n#fmm-end:2",
	}) do
		it("does not adopt an edited shape without a local record: " .. edited:gsub("\r", "\\r"):gsub("\n", "\\n"), function()
			local world = setup({ edited }, false, {})
			world:carry({ 8952 })
			world:refresh()
			world:setting("enabled", false)
			assert.equals(edited, world:macro(1).body)
			assert.equals(0, #world.edits)
			assert.is_nil(next(world.config.records))
			assert.is_truthy(world:state():find("ownership", 1, true))
		end)
	end

	it("does not adopt copied canonical blocks after losing local records", function()
		local body = "/fmm-best-food\n#fmm-sc:1\n/use [nocombat] item:117\n#fmm-end:1"
		local world = setup({ body, body }, false, {})
		world:carry({ 8952 })
		world:refresh()
		world:setting("enabled", false)
		assert.equals(body, world:macro(1).body)
		assert.equals(body, world:macro(2).body)
		assert.equals(0, #world.edits)
		assert.is_nil(next(world.config.records))
		assert.is_truthy(world:state():find("Copied or unrecognized", 1, true))
	end)

	for _, record in ipairs({ false, {} }) do
		it("does not replace a present invalid ownership record with canonical adoption: " .. type(record), function()
			local body = "/fmm-best-food\n#fmm-sc:1\n/use [nocombat] item:117\n#fmm-end:1"
			local world = setup({ body }, false, { smartConsumables = { records = { ["1"] = record } } })
			world:carry({ 8952 })
			world:refresh()
			assert.equals(body, world:macro(1).body)
			assert.equals(record, world.config.records["1"])
			assert.is_truthy(world:state():find("Copied or unrecognized", 1, true))
		end)
	end

	for _, token in ipairs({ "0", "01" }) do
		it("does not adopt a non-generated numeric identity " .. token, function()
			local body = "/fmm-best-food\n#fmm-sc:" .. token .. "\n/use [nocombat] item:117\n#fmm-end:" .. token
			local world = setup({ body }, false, {})
			world:carry({ 8952 })
			world:refresh()
			assert.equals(body, world:macro(1).body)
			assert.is_nil(next(world.config.records))
		end)
	end

	for _, edit in ipairs({
		{ "edited opening delimiter", function(body) return body:gsub("#fmm%-sc:1", "#fmm-sc:1 ") end },
		{ "orphan closing delimiter", function(body) return body:gsub("#fmm%-sc:1\n", "") end },
	}) do
		it("preserves an " .. edit[1] .. " through refresh, reload and disable", function()
			local world = setup({ "/fmm-best-food" })
			world:carry({ 117 })
			world:refresh()
			local edited = edit[2](world:macro(1).body)
			world:macro(1).body = edited
			world:carry({ 8952 })
			world:refresh()
			assert.equals(edited, world:macro(1).body)
			assert.is_truthy(world:state():find("ownership", 1, true))
			world:setting("enabled", false)
			assert.equals(edited, world:macro(1).body)
			world = setup({ edited }, false, world.env.ForeverMacroManagerDB)
			world:carry({ 8952 })
			world:refresh()
			world:setting("enabled", true)
			world:setting("enabled", false)
			assert.equals(edited, world:macro(1).body)
			assert.equals(0, #world.edits)
			assert.is_truthy(world:state():find("ownership", 1, true))
		end)
	end

	for _, saved in ipairs({ "empty", "stale" }) do
		for _, shape in ipairs({ "unknown block", "malformed opening", "orphan closing" }) do
			it("reserves IDs in a retained " .. shape .. " with " .. saved .. " configuration", function()
				local token = saved == "empty" and "1" or "7"
				local retained = "/say retained\n"
				if shape ~= "orphan closing" then
					retained = retained .. "#fmm-sc:" .. token .. (shape == "malformed opening" and " " or "")
						.. "\n/use [nocombat] item:117\n"
				end
				if shape ~= "malformed opening" then retained = retained .. "#fmm-end:" .. token end
				local db = saved == "empty" and {} or {
					smartConsumables = { nextToken = 6, records = { ["9"] = {} } },
				}
				local world = setup({ retained, "/fmm-best-water" }, false, db)
				world:carry({ 159 })
				world:refresh()
				local allocated = world:macro(2).body:match("#fmm%-sc:(%d+)")
				assert.equals(tostring(tonumber(token) + 1), allocated)
				assert.equals(retained, world:macro(1).body)
				world:carry({ 18300 })
				world:refresh()
				assert.equals("18300", world:action(2))
				assert.equals(allocated, world:macro(2).body:match("#fmm%-sc:(%d+)"))
				world = setup({ retained, world:macro(2).body }, false, world.env.ForeverMacroManagerDB)
				world:carry({ 18300 })
				world:refresh()
				world:setting("enabled", false)
				assert.equals(retained, world:macro(1).body)
				assert.is_nil(world:action(2))
				assert.equals(allocated, world:macro(2).body:match("#fmm%-sc:(%d+)"))
			end)
		end
	end

	it("rejects duplicated ownership tokens without touching either copied macro", function()
		local world = setup({ "/fmm-best-food" })
		world:carry({ 117 })
		world:refresh()
		local body = world:macro(1).body
		world.account[2] = { name = "Copy", body = body, icon = 134400 }
		world:carry({ 8952 })
		world:refresh()
		assert.equals(body, world:macro(1).body)
		assert.equals(body, world:macro(2).body)
		assert.is_truthy(world:state():find("Copied or unrecognized", 1, true))
	end)

	it("rejects macros containing both helpers instead of executing both consumables", function()
		local body = "/fmm-best-food\n/fmm-best-water"
		local world = setup({ body })
		world:carry({ 117, 159 })
		world:refresh()
		assert.equals(body, world:macro(1).body)
		assert.is_truthy(world:state():find("only one food/water", 1, true))
	end)

	it("tracks embedded identity through macro renames and shifted native indices", function()
		local world = setup()
		world:carry({ 117, 159 })
		world:refresh()
		local food, water = world.account[1], world.account[2]
		food.name = "Renamed"
		world.account = { { name = "Earlier", body = "/say unrelated", icon = 1 }, water, food }
		world:carry({ 8952, 18300 })
		world:event("UPDATE_MACROS")
		world:tick()
		assert.equals("18300", world:action(2))
		assert.equals("8952", world:action(3))
		assert.equals("/say unrelated", world:macro(1).body)
	end)

	it("uses only Shared slots and creates/reuses exactly the two draggable entries", function()
		local world = setup({})
		world.character[1] = { name = "Character", body = "/fmm-best-food", icon = 2 }
		world:carry({ 117, 159 })
		world.namespace.PickupSmartConsumable("food")
		local food = world.pickups[1]
		food.name = "Z custom name"
		world.cursor = nil
		world.namespace.PickupSmartConsumable("water")
		local water = world.pickups[2]
		assert.equals(2, world.creates)
		assert.equals("/fmm-best-food", world.character[1].body)
		world.cursor = nil
		world.namespace.PickupSmartConsumable("food")
		assert.equals(food, world.pickups[3])
		assert.are_not.equal(water, food)
		assert.equals(2, world.creates)
	end)

	it("reuses manually opted-in Shared macros instead of matching a display name", function()
		local world = setup({ "/say existing", "/fmm-smart-tooltip\n/fmm-best-food" })
		world.account[1].name = "FMM Food"
		world:carry({ 117 })
		world.namespace.PickupSmartConsumable("food")
		assert.equals(world.account[2], world.pickups[1])
		assert.is_nil(world.creates)
	end)

	it("keeps a stable draggable macro even with empty bags and no generated action", function()
		local world = setup({})
		world.namespace.PickupSmartConsumable("water")
		local macro = world.pickups[1]
		macro.name = "Renamed empty"
		world.cursor = nil
		world.namespace.PickupSmartConsumable("water")
		assert.equals(macro, world.pickups[2])
		assert.equals(1, world.creates)
		world:carry({ 159 })
		world:refresh()
		assert.equals("159", world:action(1))
	end)

	it("refuses full Shared storage and occupied cursors without falling back to character slots", function()
		local world = setup({})
		world.cursor = "item"
		world.namespace.PickupSmartConsumable("food")
		assert.is_nil(world.creates)
		world.cursor = nil
		world.env.GetNumMacros = function() return 120, 0 end
		world.env.GetMacroInfo = function() return "Other", 1, "/say safe" end
		world.namespace.PickupSmartConsumable("food")
		assert.is_nil(world.creates)
		assert.is_truthy(world.messages[#world.messages]:find("Shared macro storage is full", 1, true))
	end)

	it("does not let maintenance's UPDATE_MACROS discard an unrelated native draft", function()
		local world = setup({ "/say saved", "/fmm-best-food" })
		local editor = world:editorFor(1)
		world.env.MacroFrameText:SetText("/say unsaved")
		world:carry({ 117 })
		world:refresh()
		assert.equals(0, #world.edits)
		assert.equals("/say unsaved", world.env.MacroFrameText:GetText())
		editor:SaveMacro()
		assert.is_nil(world:action(2), "Save post-hook must defer until native SaveMacro returns")
		world:tick()
		assert.equals("117", world:action(2))
		assert.equals("/say unsaved", world:macro(1).body)
	end)

	it("regenerates after editor saves without replacing user suffixes", function()
		local world = setup({ "/fmm-best-food" })
		world:carry({ 117 })
		world:refresh()
		local editor = world:editorFor(1)
		world.env.MacroFrameText:SetText(world:macro(1).body .. "\n/say added")
		world:carry({ 8952 })
		editor:SaveMacro()
		world:tick()
		assert.equals("8952", world:action(1))
		assert.is_truthy(world:macro(1).body:find("\n/say added", 1, true))
	end)

	it("defers edits for an open native icon picker, then applies them after it closes", function()
		local world = setup({ "/fmm-best-food" })
		world:editorFor(1)
		local popup = world.env.MacroPopupFrame
		popup:Show()
		world:carry({ 117 })
		world:refresh()
		assert.equals(0, #world.edits)
		popup:Hide()
		world:event("UPDATE_MACROS")
		world:tick()
		assert.equals("117", world:action(1))
	end)

	it("settles synchronous UPDATE_MACROS reentrancy without repeated writes", function()
		local world = setup()
		world:carry({ 117, 159 })
		world:refresh()
		local edits = #world.edits
		for _ = 1, 10 do world:tick() end
		assert.equals(edits, #world.edits)
	end)

	it("rechecks combat between native writes and before creating a draggable entry", function()
		local world = setup({ "/fmm-best-food" })
		world:carry({ 117 })
		world.afterEdit = function() world.combat = true end
		world.namespace.PickupSmartConsumable("water")
		assert.equals(1, #world.edits)
		assert.is_nil(world.creates)
		assert.equals(0, #world.pickups)
	end)

	it("releases the refresh guard after a native edit failure", function()
		local world = setup({ "/fmm-best-food" })
		world:carry({ 117 })
		world.editFailure = true
		world:refresh()
		assert.equals("/fmm-best-food", world:macro(1).body)
		assert.is_truthy(world:state():find("native rejected edit", 1, true))
		world.editFailure = false
		world:refresh()
		assert.equals("117", world:action(1))
	end)

	it("refreshes on helper press while preserving the execution prefix, without protected use", function()
		local prefix = "/fmm-smart-tooltip\n/fmm-best-water"
		local world = setup({ prefix .. "\n/say suffix" })
		world:carry({ 2288 })
		world:refresh()
		world:carry({ 8079 })
		world.env.SlashCmdList.FOREVERMACROMANAGERBESTWATER()
		assert.equals("8079", world:action(1))
		assert.equals(prefix, world:macro(1).body:sub(1, #prefix))
		assert.is_truthy(world:macro(1).body:find("\n/say suffix", 1, true))
	end)

	it("models both possible same-press engine read timings rather than claiming native execution proof", function()
		local function model(snapshotEngine)
			local world = setup({ "/fmm-smart-tooltip\n/fmm-best-water" })
			world:carry({ 2288 })
			world:refresh()
			local snapshot = world:macro(1).body
			world:carry({ 8079 })
			local position, actions = 1, {}
			while true do
				local body = snapshotEngine and snapshot or world:macro(1).body
				if position > #body then break end
				local last = body:find("\n", position, true) or (#body + 1)
				local line = body:sub(position, last - 1)
				position = last + 1
				if line == "/fmm-best-water" then world.env.SlashCmdList.FOREVERMACROMANAGERBESTWATER() end
				local id = line:match("^/use %[nocombat%] item:(%d+)$")
				if id then actions[#actions + 1] = id end
			end
			assert.equals("8079", world:action(1))
			return actions
		end
		assert.same({ "8079" }, model(false))
		assert.same({ "2288" }, model(true))
	end)

	it("uses native chosen icons only in custom mode without rewriting the chosen macro icon", function()
		local world = setup()
		world:carry({ 117, 159 })
		world:refresh()
		world:macro(1).icon = 777
		assert.equals(100117, world.namespace.SmartConsumableDisplayIcon(1, 100117))
		world:setting("foodIcon", "MACRO")
		assert.equals(777, world.namespace.SmartConsumableDisplayIcon(1, 100117))
		assert.equals(777, world.namespace.SmartConsumableEntryVisual("food"))
		assert.equals(777, world:macro(1).icon)
		world:setting("foodIcon", "AUTO")
		assert.equals(100117, world.namespace.SmartConsumableEntryVisual("food"))
		assert.equals(777, world:macro(1).icon)
	end)

	it("clears a stale generated action when no eligible carried item remains", function()
		local world = setup()
		world:carry({ 117 })
		world:refresh()
		world:carry({})
		world:event("BAG_UPDATE_DELAYED")
		world:tick()
		assert.is_nil(world:action(1))
		assert.is_truthy(world:state():find("No eligible supported item", 1, true))
	end)

	it("still cleans owned actions on disable when an item API refuses a query", function()
		local world = setup({ "/fmm-best-food" })
		world:carry({ 117 })
		world:refresh()
		world.env.C_Item.GetItemInfo = function() error("unavailable") end
		world:setting("enabled", false)
		assert.is_nil(world:action(1))
		assert.is_truthy(world:state():find("Item data query failed", 1, true))
	end)

	it("cleans an existing owned action if an edit introduces ambiguous helpers", function()
		local world = setup({ "/fmm-best-food" })
		world:carry({ 117 })
		world:refresh()
		world:macro(1).body = world:macro(1).body .. "\n/fmm-best-water"
		world:setting("enabled", false)
		assert.is_nil(world:action(1))
		assert.is_truthy(world:state():find("only one food/water", 1, true))
	end)

	it("follows an explicitly changed helper while retaining all unrelated macro text", function()
		local world = setup({ "/fmm-best-food\n/say unchanged" })
		world:carry({ 117, 159 })
		world:refresh()
		world:macro(1).body = world:macro(1).body:gsub("/fmm%-best%-food", "/fmm-best-water")
		world:refresh()
		assert.equals("159", world:action(1))
		assert.is_truthy(world:macro(1).body:find("/say unchanged", 1, true))
	end)

	it("chooses a unique default name across both scopes without renaming existing macros", function()
		local world = setup({ "/say existing" })
		world.account[1].name = "FMM Food"
		world.character[1] = { name = "FMM Food 2", body = "/say character", icon = 1 }
		world.namespace.PickupSmartConsumable("food")
		assert.equals("FMM Food 3", world.pickups[1].name)
		assert.equals("FMM Food", world.account[1].name)
	end)

	it("can reload persisted ownership and clear the previous character's selection on login", function()
		local world = setup({ "/fmm-best-water" })
		world:carry({ 8079 })
		world:refresh()
		local body, saved = world:macro(1).body, world.env.ForeverMacroManagerDB
		local reloaded = setup({ body }, false, saved)
		reloaded:event("PLAYER_LOGIN")
		reloaded:tick()
		assert.is_nil(reloaded:action(1))
		reloaded:carry({ 159 })
		reloaded:event("BAG_UPDATE_DELAYED")
		reloaded:tick()
		assert.equals("159", reloaded:action(1))
	end)

	it("synchronizes Smart Consumables options in Custom and native Settings, including unknown diagnostics", function()
		local world = setup(nil, true)
		world:editorFor(1)
		local panel = world:panel()
		for _, child in ipairs(panel.children) do
			if child.kind == "Button" and child:GetText() == "Custom" then child:Click() end
		end
		world:carry({ 117, 999999 })
		world:refresh()
		local native = "ForeverMacroManagerAnnounceSmart"
		local custom = "ForeverMacroManagerCustomAnnounceSmart"
		world.named[custom .. "Enabled"]:Click()
		assert.is_false(world.config.enabled)
		assert.is_false(world.named[native .. "Enabled"]:GetChecked())
		world.named[native .. "Enabled"]:Click()
		world.named[custom .. "FoodPriority"].menu[2].action()
		assert.equals("RESTORATION", world.config.foodPriority)
		assert.equals("Highest total restoration first", world.named[native .. "FoodPriority"].text)
		assert.same({ "LeftButton" }, world.named[custom .. "food"].dragButtons)
		world.named[custom .. "food"]:Fire("OnDragStart")
		assert.equals(world:macro(1), world.pickups[1])
		local statusCount = 0
		for _, frame in ipairs(world.frames) do
			if frame.kind == "FontString" and frame.text and frame.text:find("Local 999999 (999999)", 1, true) then
				statusCount = statusCount + 1
			end
		end
		assert.equals(2, statusCount)
		assert.is_true(world.named[native .. "food"].parent ~= world.settings.panel)
	end)

	it("shares selected item counts/tooltips with SmartTooltip while honoring custom icons immediately", function()
		local world = setup({ "/fmm-smart-tooltip\n/fmm-best-water" }, true)
		local env = world.env
		env.GetActionInfo = function() return "macro", 1 end
		env.C_ActionBar = { GetActionTexture = function() return 999 end }
		env.SecureCmdOptionParse = function(expression) return expression:match("^%[nocombat%] (.+)$") end
		local registry = env.CreateFrame("Frame")
		env.ActionBarButtonEventsFrame = registry
		function registry:RegisterFrame() end
		local button = env.CreateFrame("Button")
		button.action, button.icon, button.Count = 1, button:CreateTexture(), button:CreateFontString()
		function button:Update() end
		function button:UpdateCount() self.Count:SetText("native") end
		function button:OnEvent() end
		function button:SetTooltip() env.GameTooltip:SetOwner(self) end
		registry.frames = { button }
		function env.GameTooltip:GetOwner() return self.owner end
		function env.GameTooltip:SetHyperlink(link) self.link = link end
		world:carry({ 8079 })
		world.counts[8079] = 7
		world:refresh()
		world:event("PLAYER_ENTERING_WORLD")
		button:SetTooltip()
		assert.equals(108079, button.icon:GetTexture())
		assert.equals("7", button.Count:GetText())
		assert.equals("item:8079", env.GameTooltip.link)
		world:macro(1).icon = 777
		world:setting("waterIcon", "MACRO")
		assert.equals(777, button.icon:GetTexture())
		assert.equals("7", button.Count:GetText())
		assert.equals("item:8079", env.GameTooltip.link)
	end)
end)
