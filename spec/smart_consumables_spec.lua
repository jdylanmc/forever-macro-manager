local Wow = require("spec.support.wow")

local function setup(bodies, fullPackage, savedConfig)
	local world = Wow.new()
	local env = world.env
	world.account, world.character, world.edits, world.pickups = {}, {}, {}, {}
	world.bags, world.counts, world.items, world.usable = { [0] = {} }, {}, {}, {}
	env.ForeverMacroManagerDB = savedConfig or {}
	for index, body in ipairs(bodies or { "/fmm-smart-tooltip\n/fmm-best-bandage" }) do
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
	it("never cleans a moved owned block or its legacy record, even on disable", function()
		local body = "/fmm-best-food\n#fmm-sc:42\n/use [nocombat] item:117\n#fmm-end:42\n/say preserved"
		local record = { kind = "food", fragment = "\n#fmm-sc:42\n/use [nocombat] item:117\n#fmm-end:42",
			action = "/use [nocombat] item:117", separator = "\n" }
		local world = setup({ body }, false, { smartConsumables = {
			enabled = false, records = { ["42"] = record }, entries = { food = "42" },
		} })
		world:carry({ 1251 })
		world:refresh()
		world.namespace.SetSmartConsumableSetting("bandageEnabled", false)
		assert.equals(body, world:macro(1).body)
		assert.equals(record, world.config.records["42"])
		world:macro(1).body = "/say helper removed but record kept for migration"
		world:refresh()
		assert.equals(record, world.config.records["42"])
		assert.equals("42", world.config.entries.food)
		assert.is_nil(world.env.SlashCmdList.FOREVERMACROMANAGERBESTFOOD)
	end)
	for _, example in ipairs({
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

	for _, example in ipairs({
		{ kind = "bandage", id = 1251 },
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

	it("discards invalid bandage identity but preserves legacy water data for migration", function()
		local world = setup({}, false, { smartConsumables = {
			lastWater = 117, lastWaterIcon = 100117, lastBandage = 159, lastBandageIcon = 100159,
		} })
		for _, kind in ipairs({ "bandage" }) do
			local state = world.namespace.SmartConsumableSnapshot(kind)
			assert.is_nil(state.displayId)
			assert.equals(134400, state.displayIcon)
			assert.is_nil(state.id)
		end
		assert.equals(117, world.config.lastWater)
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

end)
