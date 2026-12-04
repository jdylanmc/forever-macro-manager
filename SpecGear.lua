local _, ns = ...
local events = CreateFrame("Frame")
local config, pending, status
local listeners = {}
local REQUEST_SECONDS = 15
local CAST_CHECK_SECONDS = 0.1
-- Pinned native activation-spell order, corroborated against Forever records; see docs/spec-gear.md.
local ACTIVATION_SPELLS = { 63645, 63644 }
local activationHooked = false
local seenCasts, recentCasts = {}, {}

local function public(value)
	return not issecretvalue or not issecretvalue(value)
end

local function integer(value)
	return public(value) and type(value) == "number" and value >= 0
		and value < math.huge and value % 1 == 0
end

local function group(value)
	return integer(value) and (value == 1 or value == 2)
end

local function text(value)
	return public(value) and type(value) == "string" and value ~= ""
end

local function notify()
	for _, listener in ipairs(listeners) do listener() end
end

local function finish(message)
	pending, status = nil, message
	events:SetScript("OnUpdate", nil)
	if message and ns.AnnouncementNotice then ns.AnnouncementNotice("Spec / Gear: " .. message) end
	notify()
end

local function observeActivationRequests()
	if activationHooked then return true end
	if not hooksecurefunc then return false end
	activationHooked = pcall(hooksecurefunc, C_SpecializationInfo, "SetActiveSpecGroup", function()
		if pending and not pending.invoking then finish("Another talent-group request started; gear skipped.") end
	end)
	return activationHooked
end

function ns.WatchSpecGear(listener)
	listeners[#listeners + 1] = listener
end

function ns.SpecGearGroupName(index)
	if index == 1 then return DUAL_SPEC_PRIMARY or "Primary" end
	if index == 2 then return DUAL_SPEC_SECONDARY or "Secondary" end
	return "Unavailable"
end

function ns.InitializeSpecGear()
	if config then return config end
	if type(ForeverMacroManagerCharacterDB) ~= "table" then ForeverMacroManagerCharacterDB = {} end
	if type(ForeverMacroManagerCharacterDB.specGear) ~= "table" then
		ForeverMacroManagerCharacterDB.specGear = {}
	end
	config = ForeverMacroManagerCharacterDB.specGear
	for index = 1, 2 do
		if not integer(config[index]) then config[index] = nil end
	end
	return config
end

local function activeGroup()
	if not C_SpecializationInfo or not C_SpecializationInfo.GetActiveSpecGroup then return end
	local ok, value = pcall(C_SpecializationInfo.GetActiveSpecGroup)
	if ok and group(value) then return value end
end

local function sets()
	if not C_EquipmentSet or not C_EquipmentSet.GetEquipmentSetIDs or not C_EquipmentSet.GetEquipmentSetInfo then
		return nil
	end
	local ok, ids = pcall(C_EquipmentSet.GetEquipmentSetIDs)
	if not ok or not public(ids) or type(ids) ~= "table" then return nil end
	local result = {}
	for _, id in ipairs(ids) do
		if not integer(id) then return nil end
		local read, name, _, actualID, equipped, _, _, _, lost = pcall(C_EquipmentSet.GetEquipmentSetInfo, id)
		if not read or not text(name) or not integer(actualID) or actualID ~= id
			or not public(equipped) or type(equipped) ~= "boolean" or not integer(lost) then return nil end
		result[#result + 1] = { id = id, name = name:gsub("|", "||"), equipped = equipped, missing = lost }
	end
	table.sort(result, function(a, b) return a.id < b.id end)
	return result
end

function ns.SpecGearSnapshot()
	local available = sets()
	local names = {}
	for _, set in ipairs(available or {}) do
		if set.equipped then names[#names + 1] = set.name end
	end
	return { group = activeGroup(), sets = available, mappings = ns.InitializeSpecGear(),
		gear = available and (#names > 0 and table.concat(names, " / ") or "Mixed / no set") or "Gear unavailable",
		pending = pending ~= nil, status = status }
end

function ns.SetSpecGearMapping(index, id)
	if pending or not group(index) then return false end
	if id ~= nil then
		if not integer(id) then return false end
		local found = false
		for _, set in ipairs(sets() or {}) do if set.id == id then found = true end end
		if not found then return false end
	end
	ns.InitializeSpecGear()[index] = id
	notify()
	return true
end

local function casting()
	if not UnitCastingInfo or not UnitChannelInfo then return nil, "Cast status unavailable." end
	local ok, name = pcall(UnitCastingInfo, "player")
	local channelOK, channel = pcall(UnitChannelInfo, "player")
	if not ok or not channelOK or not public(name) or not public(channel) then
		return nil, "Cast status unavailable."
	end
	return name ~= nil or channel ~= nil
end

local function equip()
	local request = pending
	if not request or not request.activated or request.phase ~= "spec" then return end
	if request.castGUID and not request.castSucceeded then return end
	if GetTime() >= request.expires then finish("Switch timed out; gear skipped."); return end
	if InCombatLockdown() or activeGroup() ~= request.destination then
		finish("Gear skipped: combat or active group changed.")
		return
	end
	local busy, problem = casting()
	if problem then finish(problem); return end
	if busy then
		request.nextCheckAt = GetTime() + CAST_CHECK_SECONDS
		return
	end
	if request.setID == nil then finish("Spec changed; destination is spec-only."); return end
	local destination
	for _, set in ipairs(sets() or {}) do if set.id == request.setID then destination = set end end
	if not destination then finish("Spec changed; mapped equipment set is missing or unavailable."); return end
	if destination.missing > 0 then finish("Spec changed; mapped equipment set has missing items."); return end
	if not C_EquipmentSet.EquipmentSetContainsLockedItems or not C_EquipmentSet.UseEquipmentSet then
		finish("Spec changed; equipment API unavailable.")
		return
	end
	local ok, locked = pcall(C_EquipmentSet.EquipmentSetContainsLockedItems, request.setID)
	if not ok or not public(locked) or locked ~= false then finish("Spec changed; equipment set is locked or unavailable."); return end
	if destination.equipped then finish("Spec changed; equipment set already equipped."); return end
	-- Equipment completion can fire inside UseEquipmentSet.
	request.phase = "gear"
	local used, accepted = pcall(C_EquipmentSet.UseEquipmentSet, request.setID)
	if pending ~= request then return end
	if not used or not public(accepted) or accepted ~= true then
		finish("Spec changed; equipment request failed.")
	else notify() end
end

function ns.ToggleSpecGear()
	ns.InitializeSpecGear()
	if pending then
		if ns.AnnouncementNotice then ns.AnnouncementNotice("Spec / Gear: switch already pending.") end
		return false
	end
	if InCombatLockdown() then finish("Cannot switch in combat."); return false end
	if not GetNumSpecGroups or not C_SpecializationInfo or not C_SpecializationInfo.SetActiveSpecGroup then
		finish("Native talent-group API unavailable."); return false
	end
	local ok, count = pcall(GetNumSpecGroups)
	local current = activeGroup()
	if not ok or not integer(count) or count < 2 or not current then
		finish("Two unlocked native talent groups are required."); return false
	end
	local busy, problem = casting()
	if problem or busy then finish(problem or "Cannot switch while casting or channeling."); return false end
	if not observeActivationRequests() then finish("Talent-group request observer unavailable."); return false end
	local destination = current == 1 and 2 or 1
	local request = { source = current, destination = destination, setID = config[destination],
		spellID = ACTIVATION_SPELLS[destination], phase = "spec", expires = GetTime() + REQUEST_SECONDS,
		nextCheckAt = 0, invoking = true }
	pending, status = request, nil
	events:SetScript("OnUpdate", function()
		if pending == request and GetTime() >= request.expires then
			finish("Switch timed out; no further gear action will run.")
		elseif pending == request and request.phase == "spec" and request.activated
			and (not request.castGUID or request.castSucceeded) and GetTime() >= request.nextCheckAt then
			-- Defer effects past native API post-hooks; only confirmed success can reach this bounded check.
			equip()
		end
	end)
	-- This native API has no return value. Only a matching group event confirms activation.
	local called = pcall(C_SpecializationInfo.SetActiveSpecGroup, destination)
	request.invoking = false
	if not called and pending == request then finish("Talent-group request failed."); return false end
	if pending == request then notify() end
	return called
end

local function castEvent(event, unit, guid, spellID)
	if not pending or pending.phase ~= "spec" or not public(unit) or unit ~= "player" then return end
	if not text(guid) then finish("Switch cast identity unavailable; gear skipped."); return end
	if guid ~= pending.castGUID and seenCasts[guid] then return end
	if event == "UNIT_SPELLCAST_SENT" or event == "UNIT_SPELLCAST_START" then
		if not integer(spellID) or spellID ~= pending.spellID then
			finish("Another cast started or spell identity unavailable; gear skipped.")
		elseif not pending.castGUID then
			pending.castGUID = guid
			seenCasts[guid] = true
			recentCasts[#recentCasts + 1] = guid
			if #recentCasts > 64 then seenCasts[table.remove(recentCasts, 1)] = nil end
		elseif guid ~= pending.castGUID then finish("Another cast started; gear skipped.") end
	elseif integer(spellID) and spellID == pending.spellID
		and (guid == pending.castGUID or not pending.castGUID) then
		if event == "UNIT_SPELLCAST_FAILED" or event == "UNIT_SPELLCAST_FAILED_QUIET"
			or event == "UNIT_SPELLCAST_INTERRUPTED" then
			finish("Talent-group cast failed or was interrupted.")
		elseif guid == pending.castGUID then
			if event == "UNIT_SPELLCAST_SUCCEEDED" then pending.castSucceeded = true end
		end
	end
end

local function onEvent(_, event, ...)
	if pending and GetTime() >= pending.expires then finish("Switch timed out; no further gear action will run.") end
	if event == "PLAYER_LOGIN" then
		ns.InitializeSpecGear()
	elseif event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_LEAVING_WORLD" then
		if pending then finish("Switch cancelled by world transition.") end
	elseif event == "PLAYER_REGEN_DISABLED" then
		if pending then finish("Switch cancelled by combat; gear will not be retried.") end
	elseif event == "ACTIVE_TALENT_GROUP_CHANGED" then
		local current, previous = ...
		if pending then
			if pending.phase == "spec" and not pending.activated and group(current) and group(previous)
				and current == pending.destination and previous == pending.source and activeGroup() == current
				and (pending.castGUID or pending.invoking) then
				pending.activated = true
				pending.nextCheckAt = GetTime()
			else finish("Unexpected talent-group change; gear skipped.") end
		end
	elseif event == "EQUIPMENT_SWAP_FINISHED" then
		local result, id = ...
		if pending and pending.phase == "gear" and integer(id) and id == pending.setID then
			local equipped = false
			for _, set in ipairs(sets() or {}) do if set.id == id then equipped = set.equipped end end
			finish(public(result) and result == true and equipped and "Spec and equipment set changed."
				or "Spec changed; equipment swap failed or is incomplete.")
		end
	elseif event == "EQUIPMENT_SWAP_PENDING" then
		if pending and pending.phase == "spec" then finish("Another equipment swap started; gear skipped.") end
	elseif event:find("^UNIT_SPELLCAST_") then
		-- SENT has an extra target argument before the cast GUID.
		if event == "UNIT_SPELLCAST_SENT" then
			local unit, _, guid, spellID = ...
			castEvent(event, unit, guid, spellID)
		else castEvent(event, ...) end
		return
	end
	notify()
end

for _, event in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD",
	"PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "ACTIVE_TALENT_GROUP_CHANGED",
	"EQUIPMENT_SETS_CHANGED", "PLAYER_EQUIPMENT_CHANGED", "EQUIPMENT_SWAP_PENDING", "EQUIPMENT_SWAP_FINISHED" }) do
	events:RegisterEvent(event)
end
for _, event in ipairs({ "UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP",
	"UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_FAILED_QUIET",
	"UNIT_SPELLCAST_INTERRUPTED" }) do
	events:RegisterUnitEvent(event, "player")
end
events:SetScript("OnEvent", onEvent)

SLASH_FOREVERMACROMANAGERSPECSWAP1 = "/fmm-spec-swap"
SlashCmdList.FOREVERMACROMANAGERSPECSWAP = ns.ToggleSpecGear
