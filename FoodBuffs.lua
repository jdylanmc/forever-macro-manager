local _, ns = ...
local events = CreateFrame("Frame")
local config
local inventory, listeners, expirations, requested = {}, {}, {}, {}
local inventoryProblem, auraProblem
local auraAvailable = false
local inventoryDirty, auraDirty = false, false

local function public(value)
	return not issecretvalue or not issecretvalue(value)
end

local function number(value)
	return public(value) and type(value) == "number" and value == value and math.abs(value) < math.huge
end

local function validIcon(value)
	return number(value) and value > 0 and value % 1 == 0
end

local function display(chosen)
	local remembered
	for _, id in ipairs(config.selected) do
		if id == config.lastFood then remembered = id end
	end
	if not remembered then config.lastFood, config.lastFoodIcon = nil, nil end
	local id = chosen and chosen.id or remembered or config.selected[1]
	if id then
		if config.lastFood ~= id then config.lastFoodIcon = nil end
		config.lastFood = id
	end
	local ok, icon
	if id then ok, icon = pcall(C_Item.GetItemIconByID, id) end
	if not ok or not validIcon(icon) then icon = nil end
	if not validIcon(config.lastFoodIcon) then config.lastFoodIcon = nil end
	if icon and config.lastFood == id then config.lastFoodIcon = icon end
	return id, icon or (id and config.lastFood == id and config.lastFoodIcon) or nil
end

local function notify()
	for _, listener in ipairs(listeners) do listener() end
end

function ns.WatchFoodBuffs(listener)
	listeners[#listeners + 1] = listener
end

function ns.InitializeFoodBuffs()
	if config then return config end
	if not ForeverMacroManagerDB then return end
	if type(ForeverMacroManagerDB.foodBuffs) ~= "table" then ForeverMacroManagerDB.foodBuffs = {} end
	config = ForeverMacroManagerDB.foodBuffs
	if type(config.preventWhileBuffed) ~= "boolean" then config.preventWhileBuffed = true end
	local order, seen = {}, {}
	if type(config.selected) == "table" then
		for _, id in ipairs(config.selected) do
			if number(id) and ns.FOOD_BUFFS[id] and not seen[id] then
				order[#order + 1], seen[id] = id, true
			end
		end
	end
	config.selected = order
	display()
	return config
end

local function scanInventory()
	local result, seen = {}, {}
	local level = UnitLevel("player")
	if not number(level) then error("Player level unavailable.") end
	for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS do
		local slots = C_Container.GetContainerNumSlots(bag)
		if not number(slots) or slots < 0 then error("Bag data unavailable.") end
		for slot = 1, slots do
			local id = C_Container.GetContainerItemID(bag, slot)
			if number(id) and ns.FOOD_BUFFS[id] and not seen[id] then
				seen[id] = true
				local count = C_Item.GetItemCount(id, false, false, false, false)
				if not number(count) or count < 0 then error("Bag quantity unavailable.") end
				if count > 0 then
					local name, _, _, _, minimum = C_Item.GetItemInfo(id)
					local loaded = public(name) and type(name) == "string" and number(minimum)
					if not loaded and not requested[id] then
						requested[id] = true
						C_Item.RequestLoadItemDataByID(id)
					end
					local usable = C_Item.IsUsableItem(id)
					result[id] = { id = id, name = loaded and name or ("item:" .. id), count = count,
						available = loaded and minimum <= level and public(usable) and usable == true }
				end
			end
		end
	end
	return result
end

local function scanAuras()
	local result, seen = {}, {}
	if #config.selected == 0 then return result end
	if not C_UnitAuras or not C_UnitAuras.GetPlayerAuraBySpellID then error("Player aura API unavailable.") end
	for _, id in ipairs(config.selected) do
		local spell = ns.FOOD_BUFFS[id]
		if not seen[spell] then
			seen[spell] = true
			local aura = C_UnitAuras.GetPlayerAuraBySpellID(spell)
			if not public(aura) then error("Player aura data restricted.") end
			if aura ~= nil then
				if type(aura) ~= "table" or not number(aura.spellId) or aura.spellId ~= spell
					or not number(aura.expirationTime) then
					error("Player aura identity or expiration unavailable.")
				end
				if aura.expirationTime <= 0 then error("Food buff expiration unavailable.") end
				result[spell] = aura.expirationTime
			end
		end
	end
	return result
end

local function refreshAuras()
	local ok, result = pcall(scanAuras)
	auraAvailable = ok
	expirations = ok and result or {}
	auraProblem = not ok and "Food Buffs aura status unavailable; protected use is disabled." or nil
end

local function refreshPending(silent)
	events:SetScript("OnUpdate", nil)
	local bags, auras = inventoryDirty, auraDirty
	inventoryDirty, auraDirty = false, false
	if not ns.InitializeFoodBuffs() then return end
	if bags then
		if InCombatLockdown() then
			-- Retain bag dirtiness for combat exit without polling it every frame.
			inventoryDirty = true
		else
			local ok, result = pcall(scanInventory)
			inventory = ok and result or {}
			inventoryProblem = not ok and "Food Buffs inventory unavailable." or nil
		end
	end
	if auras then refreshAuras() end
	if not silent and (bags or auras) then notify() end
end

local function update()
	refreshPending()
end

local function request(bags, auras)
	inventoryDirty, auraDirty = inventoryDirty or bags, auraDirty or auras
	events:SetScript("OnUpdate", update)
end

function ns.RefreshFoodBuffs(silent)
	inventoryDirty, auraDirty = true, true
	refreshPending(silent)
end

function ns.FoodBuffSnapshot(immediate)
	-- A hardware click rechecks bags and auras before native secure dispatch.
	if immediate or not config then ns.RefreshFoodBuffs(true) end
	if not config then return end
	local chosen, total, remaining = nil, 0, 0
	for _, id in ipairs(config.selected) do
		local item = inventory[id]
		if item then
			total = total + item.count
			if not chosen and item.available then chosen = item end
		end
		local expiration = expirations[ns.FOOD_BUFFS[id]]
		if expiration then remaining = math.max(remaining, expiration - GetTime()) end
	end
	local displayId, displayIcon = display(chosen)
	return { enabled = true, pending = InCombatLockdown(), id = chosen and chosen.id,
		name = chosen and chosen.name, count = chosen and chosen.count or 0, totalCount = total,
		displayId = displayId, displayIcon = displayIcon, inventoryProblem = inventoryProblem,
		remaining = remaining, auraAvailable = auraAvailable,
		blocked = config.preventWhileBuffed and (remaining > 0 or not auraAvailable),
		problem = inventoryProblem or auraProblem }
end

function ns.SetFoodBuffSelected(id, selected)
	if not config or not ns.FOOD_BUFFS[id] or type(selected) ~= "boolean" then return false end
	local pending = inventoryDirty or auraDirty
	if pending then refreshPending(true) end
	for index, current in ipairs(config.selected) do
		if current == id then
			if not selected then table.remove(config.selected, index); ns.RefreshFoodBuffs()
			elseif pending then notify() end
			return true
		end
	end
	if not selected or not inventory[id] then
		if pending then notify() end
		return false
	end
	config.selected[#config.selected + 1] = id
	ns.RefreshFoodBuffs()
	return true
end

function ns.MoveFoodBuff(id, offset)
	if not config or (offset ~= -1 and offset ~= 1) then return false end
	for index, current in ipairs(config.selected) do
		if current == id then
			local other = index + offset
			if other < 1 or other > #config.selected then return false end
			config.selected[index], config.selected[other] = config.selected[other], current
			ns.RefreshFoodBuffs()
			return true
		end
	end
	return false
end

function ns.SetFoodBuffPrevention(value)
	if not config or type(value) ~= "boolean" then return false end
	if inventoryDirty or auraDirty then refreshPending(true) end
	config.preventWhileBuffed = value
	notify()
	return true
end

local function menu(_, root)
	ns.RefreshFoodBuffs(true)
	root:CreateTitle("Food Buffs")
	if not config then return end
	root:CreateCheckbox("Prevent use while buffed", function() return config.preventWhileBuffed end,
		function() ns.SetFoodBuffPrevention(not config.preventWhileBuffed) end)
	root:CreateTitle("Selected foods (highest priority first)")
	for index, id in ipairs(config.selected) do
		local item = inventory[id]
		local name = item and item.name or C_Item.GetItemInfo(id)
		if not public(name) or type(name) ~= "string" then name = "item:" .. id end
		local row = root:CreateButton(index .. ". " .. name .. " x" .. (item and item.count or 0))
		row:CreateButton("Move up", function() ns.MoveFoodBuff(id, -1) end)
		row:CreateButton("Move down", function() ns.MoveFoodBuff(id, 1) end)
		row:CreateButton("Remove", function() ns.SetFoodBuffSelected(id, false) end)
	end
	root:CreateTitle("Add from bags (supported buff foods)")
	local ids = {}
	for id in pairs(inventory) do ids[#ids + 1] = id end
	table.sort(ids)
	for _, id in ipairs(ids) do
		local item = inventory[id]
		local function selected()
			for _, current in ipairs(config.selected) do if current == id then return true end end
			return false
		end
		root:CreateCheckbox(item.name .. " x" .. item.count, selected,
			function() ns.SetFoodBuffSelected(id, not selected()) end)
	end
	if #ids == 0 then root:CreateTitle("No supported buff foods in bags.") end
	if InCombatLockdown() then root:CreateTitle("Inventory refresh pending until combat ends.") end
	local state = ns.FoodBuffSnapshot()
	if state.problem then root:CreateTitle(state.problem) end
end

function ns.ShowFoodBuffMenu(frame)
	MenuUtil.CreateContextMenu(frame, menu)
end

for _, event in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED",
	"GET_ITEM_INFO_RECEIVED", "ITEM_DATA_LOAD_RESULT", "PLAYER_LEVEL_UP", "PLAYER_REGEN_ENABLED",
	"PLAYER_REGEN_DISABLED", "UNIT_AURA" }) do events:RegisterEvent(event) end
events:SetScript("OnEvent", function(_, event, value)
	if event == "UNIT_AURA" then
		if public(value) and value == "player" and config then request(false, true) end
	elseif event == "GET_ITEM_INFO_RECEIVED" or event == "ITEM_DATA_LOAD_RESULT" then
		if number(value) and ns.FOOD_BUFFS[value] then request(true, false) end
	elseif event == "BAG_UPDATE_DELAYED" then
		requested = {}
		request(true, false)
	elseif event == "PLAYER_LEVEL_UP" then request(true, false)
	else request(true, true) end
end)
