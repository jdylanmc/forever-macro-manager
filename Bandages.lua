local _, ns = ...
local requested = {}

local function public(value)
	return not issecretvalue or not issecretvalue(value)
end

local function number(value)
	return public(value) and type(value) == "number" and value == value and math.abs(value) < math.huge
end

local function allowedArea(area)
	if not area then return true end
	if not C_Map or not C_Map.GetAreaInfo or not GetInstanceInfo then return false end
	local instanceOK, name, kind = pcall(GetInstanceInfo)
	local areaOK, required = pcall(C_Map.GetAreaInfo, area)
	return instanceOK and areaOK and public(name) and public(kind) and public(required) and type(required) == "string"
		and required ~= "" and kind == "pvp" and name == required
end

-- Only unlocked carried units count; never infer bag quantities from bank-inclusive totals.
function ns.ScanBandages()
	local items, unknown, seen = {}, {}, {}
	local level = UnitLevel("player")
	if not number(level) then error("Player level unavailable.") end
	local skill = C_SkillInfo.GetSkillLineInfoByID(ns.BANDAGE_SKILL_LINE)
	if not public(skill) then error("First Aid data restricted.") end
	local rank = skill and skill.rank or 0
	if not number(rank) then error("First Aid rank unavailable.") end
	for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS do
		local slots = C_Container.GetContainerNumSlots(bag)
		if not number(slots) or slots < 0 then error("Bag data unavailable.") end
		for slot = 1, slots do
			local id = C_Container.GetContainerItemID(bag, slot)
			if number(id) then
				local data = ns.BANDAGES[id]
				if not seen[id] then
					seen[id] = true
					local _, _, _, _, _, class, subclass = C_Item.GetItemInfoInstant(id)
					if number(class) and number(subclass) and class == 0 and subclass == 7 and not data then
						unknown[#unknown + 1] = id
					end
				end
				if data then
					local info = C_Container.GetContainerItemInfo(bag, slot)
					if not public(info) or type(info) ~= "table" or not public(info.isLocked)
						or type(info.isLocked) ~= "boolean" or not number(info.stackCount)
						or not number(info.itemID) or info.itemID ~= id then error("Bandage stack data unavailable.") end
					if not info.isLocked and info.stackCount > 0 then
						local name, _, _, _, minimum = C_Item.GetItemInfo(id)
						local loaded = public(name) and type(name) == "string" and number(minimum)
						if not loaded and not requested[id] then
							requested[id] = true
							C_Item.RequestLoadItemDataByID(id)
						end
						local usable = C_Item.IsUsableItem(id)
						if loaded and minimum <= level and rank >= data.skill and public(usable) and usable == true
							and allowedArea(data.area) then
							local item = items[id] or { id = id, name = name, count = 0, health = data.health }
							item.count = item.count + info.stackCount
							items[id] = item
						end
					end
				end
			end
		end
	end
	local best, total = nil, 0
	for _, item in pairs(items) do
		total = total + item.count
		if not best or item.health > best.health or (item.health == best.health and item.id < best.id) then best = item end
	end
	table.sort(unknown)
	return best, total, unknown
end

function ns.ResetBandageRequests()
	requested = {}
end

function ns.BandageAction(id, target)
	local conditions = target == "TARGET" and "[@target,help,nodead,nocombat][@player,nocombat]" or "[@player,nocombat]"
	return "/use " .. conditions .. " item:" .. id
end

function ns.ShowBandageMenu(frame)
	MenuUtil.CreateContextMenu(frame, function(_, root)
		local config = ns.InitializeSmartConsumables()
		root:CreateTitle("Best Bandage — outside combat only")
		root:CreateCheckbox("Enable Best Bandage (independent of food/water)", function() return config.bandageEnabled end,
			function() ns.SetSmartConsumableSetting("bandageEnabled", not config.bandageEnabled) end)
		for _, option in ipairs({ { "SELF", "Always self" }, { "TARGET", "Living friendly target, otherwise self" } }) do
			local value, label = option[1], option[2]
			root:CreateRadio(label, function() return config.bandageTarget == value end,
				function() ns.SetSmartConsumableSetting("bandageTarget", value) end)
		end
		root:CreateButton("Pick up Shared bandage macro", function() ns.PickupSmartConsumable("bandage") end)
		root:CreateTitle("Cooldown / Recently Bandaged / range remain native checks; no automatic retry.")
	end)
end
