local _, ns = ...
local events = CreateFrame("Frame")
local config, busy, pending
local requested, listeners = {}, {}
local selected, totals, unknown, problems = {}, {}, {}, {}
local foodInventory, scanProblem, bandageProblem = {}, nil, nil
local refreshInventory
local QUESTION_MARK = 134400
local DEFAULT_FOOD = 117
-- Reviewed food artwork: docs/icon-keywords.json, INV_Misc_Food_14.blp.
local FOOD_ICON = 133970
local CONSUMABLE_CLASS, FOOD_DRINK_SUBCLASS = 0, 5
local kinds = { "food", "water" }
local memoryKeys = { food = "lastFood", water = "lastWater", bandage = "lastBandage" }
local defaults = {
	enabled = true, foodEnabled = true, waterEnabled = true,
	bandageEnabled = true, bandageTarget = "SELF", bandageIcon = "AUTO",
	foodPriority = "CONJURED", waterPriority = "CONJURED",
	buffFood = false, combined = "BOTH", foodIcon = "AUTO", waterIcon = "AUTO",
}
local choices = {
	bandageTarget = { SELF = true, TARGET = true }, bandageIcon = { AUTO = true, MACRO = true },
	foodPriority = { CONJURED = true, RESTORATION = true },
	waterPriority = { CONJURED = true, RESTORATION = true },
	combined = { BOTH = true, FOOD = true, WATER = true, NEITHER = true },
	foodIcon = { AUTO = true, MACRO = true }, waterIcon = { AUTO = true, MACRO = true },
}

local function validSetting(key, value)
	return defaults[key] ~= nil and type(value) == type(defaults[key])
		and (not choices[key] or choices[key][value] == true)
end

local function public(value)
	return not issecretvalue or not issecretvalue(value)
end

local function text(value)
	return public(value) and type(value) == "string"
end

local function number(value)
	return public(value) and type(value) == "number"
end

local function supportedFood(id)
	return number(id) and id == id and id > 0 and id < math.huge and id % 1 == 0
		and ns.CONSUMABLES[id] and ns.CONSUMABLES[id].health > 0
end

local function extraFood(id)
	for _, current in ipairs(config.extraFoods) do if current == id then return true end end
	return false
end

local function validIcon(icon)
	return number(icon) and icon > 0 and icon < math.huge and icon % 1 == 0
end

local function nativeIcon(id)
	local ok, icon = pcall(C_Item.GetItemIconByID, id)
	if ok and validIcon(icon) then return icon end
end

local function displayIcon(kind, id)
	local key = memoryKeys[kind]
	local icon = id and nativeIcon(id)
	if icon and config[key] == id then config[key .. "Icon"] = icon end
	return icon or (id and config[key] == id and config[key .. "Icon"])
		or (kind == "food" and FOOD_ICON or QUESTION_MARK)
end

local function enabled(kind)
	if kind == "bandage" then return config.bandageEnabled end
	return config.enabled and config[kind .. "Enabled"]
end

local function remember(kind, item)
	if not item or not enabled(kind) then return end
	local key = memoryKeys[kind]
	if config[key] ~= item.id then config[key .. "Icon"] = nil end
	config[key] = item.id
	config[key .. "Icon"] = nativeIcon(item.id) or config[key .. "Icon"]
end

local function refreshBandages()
	local ok, item, total, skipped = pcall(ns.ScanBandages)
	selected.bandage, totals.bandage = ok and item or nil, ok and total or 0
	bandageProblem = not ok and "Bandage inventory / First Aid unavailable; bandage actions cleared." or nil
	if ok then remember("bandage", item) end
	return skipped
end

local function notice(message)
	DEFAULT_CHAT_FRAME:AddMessage("Forever Macro Manager: " .. message)
end

local function notify()
	for _, listener in ipairs(listeners) do listener() end
end

local function request()
	pending = true
	events:SetScript("OnUpdate", function(self)
		self:SetScript("OnUpdate", nil)
		if pending then ns.RefreshSmartConsumables() end
	end)
end

function ns.WatchSmartConsumables(listener)
	listeners[#listeners + 1] = listener
end

function ns.InitializeSmartConsumables()
	if config then return config end
	local db = ForeverMacroManagerDB
	if type(db.smartConsumables) ~= "table" then db.smartConsumables = {} end
	config = db.smartConsumables
	for key, value in pairs(defaults) do
		if not validSetting(key, config[key]) then config[key] = value end
	end
	local foods, seen = {}, {}
	if type(config.extraFoods) == "table" then
		for _, id in ipairs(config.extraFoods) do
			if supportedFood(id) and not seen[id] then foods[#foods + 1], seen[id] = id, true end
		end
	end
	config.extraFoods = foods
	for kind, key in pairs(memoryKeys) do
		local id = config[key]
		local valid = validIcon(id) and (kind == "bandage" and ns.BANDAGES and ns.BANDAGES[id]
			or kind ~= "bandage" and ns.CONSUMABLES[id] and ns.CONSUMABLES[id][kind == "food" and "health" or "mana"] > 0)
		if not valid then config[key] = nil end
		if not config[key] or not validIcon(config[key .. "Icon"]) then config[key .. "Icon"] = nil end
	end
	if type(config.records) ~= "table" then config.records = {} end
	if type(config.entries) ~= "table" then config.entries = {} end
	if type(config.nextToken) ~= "number" or config.nextToken ~= config.nextToken
		or config.nextToken < 0 or config.nextToken > 1000000000 then
		config.nextToken = 0
	end
	request()
	return config
end

function ns.SetSmartConsumableSetting(key, value)
	if not config or not validSetting(key, value) then return false end
	config[key] = value
	ns.RefreshSmartConsumables()
	return true
end

function ns.SmartConsumableSnapshot(kind, immediate)
	if not config or (kind ~= "food" and kind ~= "water" and kind ~= "bandage") then return end
	if kind == "bandage" and immediate and not InCombatLockdown() then
		refreshBandages()
	end
	if kind ~= "bandage" and immediate and not InCombatLockdown() then refreshInventory() end
	local item = selected[kind]
	local displayId = item and item.id or config[memoryKeys[kind]] or (kind == "food" and DEFAULT_FOOD or nil)
	return {
		enabled = enabled(kind), pending = InCombatLockdown(),
		id = item and item.id, name = item and item.name, count = item and item.count or 0,
		totalCount = totals[kind] or 0,
		displayId = displayId, displayIcon = displayIcon(kind, displayId),
		problem = kind == "bandage" and bandageProblem or kind ~= "bandage" and scanProblem or nil,
		action = kind == "bandage" and item and ns.BandageAction(item.id, config.bandageTarget) or nil,
		targetMode = kind == "bandage" and config.bandageTarget or nil,
	}
end

local function eligible(item, kind)
	local amount = kind == "food" and item.health or item.mana
	if amount <= 0 or (item.buff and not config.buffFood and not (kind == "food" and extraFood(item.id))) then
		return false
	end
	if item.health > 0 and item.mana > 0 then
		return config.combined == "BOTH" or config.combined == kind:upper()
	end
	return true
end

local function better(candidate, previous, kind)
	if not previous then return true end
	if config[kind .. "Priority"] == "CONJURED" and candidate.conjured ~= previous.conjured then
		return candidate.conjured
	end
	local stat = kind == "food" and "health" or "mana"
	if candidate[stat] ~= previous[stat] then return candidate[stat] > previous[stat] end
	if candidate.conjured ~= previous.conjured then return candidate.conjured end
	return candidate.id < previous.id
end

local function scanBags()
	selected, totals, unknown, foodInventory = { bandage = selected.bandage }, { bandage = totals.bandage }, {}, {}
	local seen = {}
	local level = UnitLevel("player")
	if not number(level) then return "Player level is unavailable; generated actions cleared." end
	for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS do
		local slots = C_Container.GetContainerNumSlots(bag)
		if not number(slots) then return "Bag data is unavailable; generated actions cleared." end
		for slot = 1, slots do
			local id = C_Container.GetContainerItemID(bag, slot)
			if number(id) and not seen[id] then
				seen[id] = true
				local name, _, _, _, minimum, _, _, _, _, _, _, class, subclass = C_Item.GetItemInfo(id)
				if not text(name) and not (ns.BANDAGES and ns.BANDAGES[id]) then
					if not requested[id] then
						requested[id] = true
						C_Item.RequestLoadItemDataByID(id)
					end
				end
				local _, _, _, _, _, instantClass, instantSubclass = C_Item.GetItemInfoInstant(id)
				if not number(class) then class = instantClass end
				if not number(subclass) then subclass = instantSubclass end
				local data = ns.CONSUMABLES[id]
				if data and data.health > 0 then
					local count = C_Item.GetItemCount(id, false, false, false, false)
					if number(count) and count > 0 and count < math.huge then
						foodInventory[id] = { name = text(name) and name or ("item:" .. id), count = count }
					end
				end
				if number(class) and number(subclass) and class == CONSUMABLE_CLASS
					and subclass == FOOD_DRINK_SUBCLASS and not data then
					unknown[#unknown + 1] = { id = id, name = text(name) and name or ("item:" .. id) }
				elseif data and text(name) and number(minimum) and minimum <= level
					and number(class) and number(subclass) and class == CONSUMABLE_CLASS and subclass == FOOD_DRINK_SUBCLASS then
					local usable = C_Item.IsUsableItem(id)
					local count = C_Item.GetItemCount(id, false, false, false, false)
					if public(usable) and usable == true and number(count) and count > 0 then
						local candidate = { id = id, name = name, count = count,
							health = data.health, mana = data.mana, conjured = data.conjured, buff = data.buff }
						for _, kind in ipairs(kinds) do
							if eligible(candidate, kind) then
								totals[kind] = (totals[kind] or 0) + count
								if better(candidate, selected[kind], kind) then selected[kind] = candidate end
							end
						end
					end
				end
			end
		end
	end
	table.sort(unknown, function(a, b) return a.id < b.id end)
end

refreshInventory = function()
	local readable, failure = pcall(scanBags)
	if not readable then failure = "Item data query failed; generated actions cleared: " .. tostring(failure) end
	scanProblem = failure
	if failure then
		selected, totals, foodInventory = { bandage = selected.bandage }, { bandage = totals.bandage }, {}
	else
		for _, kind in ipairs(kinds) do remember(kind, selected[kind]) end
	end
end

function ns.SetExtraFoodSelected(id, value)
	if not config or not supportedFood(id) or type(value) ~= "boolean" then return false end
	if not InCombatLockdown() then refreshInventory() end
	for index, current in ipairs(config.extraFoods) do
		if current == id then
			if not value then table.remove(config.extraFoods, index) end
			ns.RefreshSmartConsumables()
			return true
		end
	end
	if not value or InCombatLockdown() or not foodInventory[id] then return false end
	config.extraFoods[#config.extraFoods + 1] = id
	ns.RefreshSmartConsumables()
	return true
end

local function foodMenu(frame, root)
	ns.RefreshSmartConsumables()
	root:CreateTitle("Best Food — additional choices")
	root:CreateTitle("Adds to automatic choices; selected buff foods bypass Include buff foods.")
	root:CreateTitle("Saved choices (uncheck to remove, including absent foods)")
	local seen = {}
	local function row(id, item)
		seen[id] = true
		local name = item and item.name
		if not name then
			local ok, result = pcall(C_Item.GetItemInfo, id)
			if ok then name = result end
		end
		if not text(name) then name = "item:" .. id end
		root:CreateCheckbox(name .. " x" .. (item and item.count or 0),
			function() return extraFood(id) end,
			function() ns.SetExtraFoodSelected(id, not extraFood(id)) end)
	end
	for _, id in ipairs(config.extraFoods) do row(id, foodInventory[id]) end
	root:CreateTitle("Add from bags (supported restorative foods)")
	local ids = {}
	for id in pairs(foodInventory) do if not seen[id] then ids[#ids + 1] = id end end
	table.sort(ids)
	for _, id in ipairs(ids) do row(id, foodInventory[id]) end
	if not next(foodInventory) then root:CreateTitle("No supported restorative foods in bags.") end
	if InCombatLockdown() then root:CreateTitle("Inventory refresh pending until combat ends.") end
	if scanProblem then root:CreateTitle(scanProblem) end
	root:CreateButton("All consumable settings", function() ns.ShowBrokerMenu(frame) end)
end

function ns.ShowFoodChoiceMenu(frame)
	if not config then ns.InitializeSmartConsumables() end
	MenuUtil.CreateContextMenu(frame, foodMenu)
end

-- Keep offsets into the original bytes; never reserialize the user's lines.
local function parse(body)
	local result = { markers = {}, tokens = {}, endings = {}, observed = {}, body = body }
	local position = 1
	while position <= #body do
		local newline = body:find("\n", position, true)
		local last = newline and newline - 1 or #body
		if body:sub(last, last) == "\r" then last = last - 1 end
		local line = body:sub(position, last)
		local kind = line:lower():match("^%s*/fmm%-best%-(%a+)%s*$")
		if kind == "food" or kind == "water" or kind == "bandage" then
			result.markers[#result.markers + 1] = { kind = kind, last = last,
				separator = newline and body:sub(last + 1, newline) or "\n" }
		end
		local token = line:match("^#fmm%-sc:(%d+)$")
		if token then result.tokens[#result.tokens + 1] = token end
		local ending = line:match("^#fmm%-end:(%d+)$")
		if ending then result.endings[#result.endings + 1] = ending end
		local lower = line:lower()
		if (lower:find("#fmm-sc", 1, true) or lower:find("#fmm-end", 1, true)) and not token and not ending then
			result.malformed = true
		end
		for delimiter, observed in lower:gmatch("#fmm%-(%a+)%s*:%s*(%d+)") do
			if delimiter == "sc" or delimiter == "end" then
				observed = observed:gsub("^0+", "")
				result.observed[observed ~= "" and observed or "0"] = true
			end
		end
		if not newline then break end
		position = newline + 1
	end
	return result
end

local function macros()
	local result, tokens, reserved = {}, {}, {}
	local count = GetNumMacros()
	for index = 1, count do
		local name, _, body = GetMacroInfo(index)
		if text(name) and text(body) then
			local entry = parse(body)
			entry.index, entry.name = index, name
			result[#result + 1] = entry
			for _, token in ipairs(entry.tokens) do tokens[token] = (tokens[token] or 0) + 1 end
			for token in pairs(entry.observed) do reserved[token] = true end
		end
	end
	return result, tokens, reserved
end

local function editorBlocked()
	if MacroPopupFrame and MacroPopupFrame:IsShown() then return "Close the native name/icon picker." end
	if not MacroFrame or not MacroFrame:IsShown() or not MacroFrame.GetMacroDataIndex then return end
	if MacroFrameText:IsInIMECompositionMode() then return "Finish composing native macro text." end
	local selection = MacroFrame:GetSelectedIndex()
	if not selection then return end
	local _, _, body = GetMacroInfo(MacroFrame:GetMacroDataIndex(selection))
	if MacroFrameText:GetText() ~= body then return "Save or cancel the native macro draft." end
end

local function fragment(token, action, separator)
	return separator .. "#fmm-sc:" .. token .. separator
		.. (action and action .. separator or "") .. "#fmm-end:" .. token
end

local function validAction(kind, action)
	if kind == "bandage" then
		local id = action:match(" item:([1-9]%d*)$")
		return id and (action == ns.BandageAction(id, "SELF") or action == ns.BandageAction(id, "TARGET"))
	end
	return action:match("^/use %[nocombat%] item:%d+$")
end

local function recoverRecord(entry, marker, token)
	if not marker or not token:match("^[1-9]%d*$") then return end
	local separator, first = marker.separator, marker.last + 1
	local header = separator .. "#fmm-sc:" .. token .. separator
	if entry.body:sub(first, first + #header - 1) ~= header then return end
	local action = entry.body:sub(first + #header):match("^(/use [^\r\n]+)")
	if action and not validAction(marker.kind, action) then return end
	local owned = fragment(token, action, separator)
	if entry.body:sub(first, first + #owned - 1) ~= owned then return end
	return { kind = marker.kind, fragment = owned, separator = separator, action = action }
end

local function newToken(reserved)
	repeat
		config.nextToken = math.floor(config.nextToken) + 1
	until not config.records[tostring(config.nextToken)] and not reserved[tostring(config.nextToken)]
	local token = tostring(config.nextToken)
	reserved[token] = true
	return token
end

local function plan(entry, counts, reserved)
	local marker = #entry.markers == 1 and entry.markers[1] or nil
	local markerProblem = #entry.markers > 1 and "Use only one food/water/bandage helper per macro." or nil
	if entry.malformed or #entry.endings ~= #entry.tokens
		or (#entry.tokens == 1 and entry.endings[1] ~= entry.tokens[1]) then
		return nil, "Malformed or orphan ownership delimiter; preserved macro requires manual block removal."
	end
	if #entry.tokens > 1 then return nil, "Multiple ownership blocks; preserve and resolve them in the editor." end
	local token = entry.tokens[1]
	local record = token and config.records[token]
	if token and record == nil and counts[token] == 1 then
		record = recoverRecord(entry, marker, token)
		-- Shared macros survive loss of local SavedVariables, even when no native edit is needed.
		if record then config.records[token] = record end
	end
	if token and (counts[token] ~= 1 or type(record) ~= "table" or type(record.fragment) ~= "string"
		or (record.separator ~= "\n" and record.separator ~= "\r\n")
		or (record.kind ~= "food" and record.kind ~= "water" and record.kind ~= "bandage")
		or (record.action ~= nil and (type(record.action) ~= "string"
			or not validAction(record.kind, record.action)))) then
		return nil, "Copied or unrecognized ownership block; remove that block manually before opting in."
	end
	if record and (record.fragment ~= fragment(token, record.action, record.separator)) then
		return nil, "Ownership record is invalid; preserved macro requires manual block removal."
	end
	local body, separator = entry.body, marker and marker.separator or "\n"
	local first, last
	if record then
		first, last = body:find(record.fragment, 1, true)
		if not first or body:find(record.fragment, last + 1, true) then
			return nil, "Edited ownership block preserved. Remove its comments/action manually to resume."
		end
		separator = record.separator
	end
	if not marker and not record then return nil, markerProblem end
	local action
	if marker and enabled(marker.kind) and selected[marker.kind] then
		local id = selected[marker.kind].id
		action = marker.kind == "bandage" and ns.BandageAction(id, config.bandageTarget) or ("/use [nocombat] item:" .. id)
	end
	token = token or newToken(reserved)
	local replacement = marker and fragment(token, action, separator) or ""
	local updated
	if record then
		updated = body:sub(1, first - 1) .. replacement .. body:sub(last + 1)
	else
		updated = body:sub(1, marker.last) .. replacement .. body:sub(marker.last + 1)
	end
	if #updated > 255 then return nil, "Not enough space: generated block would exceed 255 bytes." end
	return { body = updated, token = token, record = marker and {
		kind = marker.kind, fragment = replacement, separator = separator, action = action,
	} or nil }, markerProblem
end

local function write(entry, change)
	if entry.body == change.body then return true end
	if InCombatLockdown() or editorBlocked() then return false, "Maintenance deferred; combat or native editor changed." end
	local _, _, body = GetMacroInfo(entry.index)
	if body ~= entry.body then return false, "Macro changed during refresh; retry after saving." end
	local ok, index = pcall(EditMacro, entry.index, nil, nil, change.body)
	if not ok then return false, "Native macro update failed: " .. tostring(index) end
	local _, _, actual = GetMacroInfo(index or entry.index)
	if actual ~= change.body then return false, "Native macro update could not be verified." end
	config.records[change.token] = change.record
	return true
end

local function maintain()
	problems = {}
	refreshInventory()
	if scanProblem then problems[#problems + 1] = scanProblem end
	if ns.ScanBandages then
		local skipped = refreshBandages()
		if bandageProblem then problems[#problems + 1] = bandageProblem
		elseif #skipped > 0 then
			problems[#problems + 1] = "Unsupported carried bandages (skipped): " .. table.concat(skipped, ", ")
		end
	end
	local entries, counts, reserved = macros()
	for token in pairs(config.records) do
		if not counts[token] then config.records[token] = nil end
	end
	for kind, token in pairs(config.entries) do
		if not counts[token] then config.entries[kind] = nil end
	end
	local blocked = editorBlocked()
	for _, entry in ipairs(entries) do
		local change, problem = plan(entry, counts, reserved)
		if change and change.body ~= entry.body then
			if blocked then
				problem = "Pending maintenance: " .. blocked
			else
				local ok, failure = write(entry, change)
				problem = failure or problem
				if not ok then pending = true end
			end
		end
		if problem then problems[#problems + 1] = entry.name .. ": " .. problem end
	end
end

function ns.RefreshSmartConsumables()
	if not config then return end
	if busy then request(); return end
	if InCombatLockdown() then
		pending = true
		problems = { "Combat: updates/disable cleanup pending until combat ends. Generated actions use [nocombat]." }
		notify()
		if ns.RefreshSmartTooltip then ns.RefreshSmartTooltip() end
		return
	end
	pending, busy = false, true
	local ok, failure = pcall(maintain)
	busy = false
	if not ok then problems = { "Maintenance failed safely: " .. tostring(failure) } end
	notify()
	if ns.RefreshSmartTooltip then ns.RefreshSmartTooltip() end
end

local function entryIndex(kind)
	local entries, counts = macros()
	local token = config.entries[kind]
	for _, entry in ipairs(entries) do
		if #entry.markers == 1 and entry.markers[1].kind == kind then
			if #entry.tokens == 1 and entry.tokens[1] == token and counts[token] == 1 then return entry.index end
		end
	end
	local found
	for _, entry in ipairs(entries) do
		if #entry.markers == 1 and entry.markers[1].kind == kind then
			if found then return nil, "Multiple Shared helpers exist; drag the intended macro from the native editor." end
			found = entry.index
		end
	end
	return found
end

local function uniqueName(kind)
	local base = kind == "bandage" and "FMM Bandage" or (kind == "food" and "FMM Food" or "FMM Water")
	local used = {}
	local account, character = GetNumMacros()
	local function add(index)
		local name = GetMacroInfo(index)
		if text(name) then used[name] = true end
	end
	for index = 1, account do add(index) end
	for index = 1, character do add(Constants.MacroConsts.MAX_ACCOUNT_MACROS + index) end
	local name, suffix = base, 1
	while used[name] do suffix = suffix + 1; name = base .. " " .. suffix end
	return name
end

function ns.PickupSmartConsumable(kind)
	if not config or (kind ~= "food" and kind ~= "water" and kind ~= "bandage") then return end
	if InCombatLockdown() then notice("Cannot create or pick up a managed macro in combat."); return end
	local blocked = editorBlocked()
	if blocked then notice(blocked); return end
	if GetCursorInfo() then notice("Clear the cursor before picking up a managed macro."); return end
	ns.RefreshSmartConsumables()
	if InCombatLockdown() or editorBlocked() or GetCursorInfo() then
		notice("Macro pickup deferred: combat, editor or cursor state changed.")
		return
	end
	local index, problem = entryIndex(kind)
	if problem then notice(problem); return end
	if not index then
		if GetNumMacros() >= Constants.MacroConsts.MAX_ACCOUNT_MACROS then notice("Shared macro storage is full."); return end
		-- The returned index, not its name or an assumed appended slot, is authoritative.
		local ok
		local name = uniqueName(kind)
		busy = true
		ok, index = pcall(CreateMacro, name, QUESTION_MARK,
			"/fmm-smart-tooltip\n/fmm-best-" .. kind, false)
		busy = false
		if not ok or not number(index) then notice("Could not create the Shared macro."); return end
		ns.RefreshSmartConsumables()
	end
	-- Re-resolve after every macro mutation: native storage can be reordered.
	index, problem = entryIndex(kind)
	if not index then notice(problem or "Managed macro unavailable."); return end
	local _, _, body = GetMacroInfo(index)
	local entry = parse(body)
	if #entry.tokens == 1 then config.entries[kind] = entry.tokens[1] end
	if not InCombatLockdown() and not GetCursorInfo() then PickupMacro(index) end
end

function ns.SmartConsumableDisplayIcon(index, automatic)
	if not config then return automatic end
	local _, _, body = GetMacroInfo(index)
	if not text(body) then return automatic end
	local entry = parse(body)
	local marker = #entry.markers == 1 and entry.markers[1]
	if marker and config[marker.kind .. "Icon"] == "MACRO" then
		local icon = C_Macro.GetSelectedMacroIcon(index)
		if public(icon) then return icon or automatic end
	end

	return automatic
end

function ns.SmartConsumableEntryVisual(kind)
	local state = ns.SmartConsumableSnapshot(kind)
	local icon = state.displayIcon
	if config[kind .. "Icon"] == "MACRO" then
		local index = entryIndex(kind)
		if index then icon = C_Macro.GetSelectedMacroIcon(index) end
	end
	if not public(icon) then icon = QUESTION_MARK end
	return icon or QUESTION_MARK, state.enabled and tostring(state.count) or "0"
end

function ns.SmartConsumableState()
	local lines = { "Catalogue r" .. ns.CONSUMABLE_CATALOGUE_REVISION .. ": "
		.. ns.CONSUMABLE_CATALOGUE_SIZE .. " supported items; not every food/drink." }
	for _, kind in ipairs({ "food", "water", "bandage" }) do
		local item = selected[kind]
		lines[#lines + 1] = kind .. ": " .. (enabled(kind)
			and (item and (item.name .. " (" .. item.id .. ") x" .. item.count) or "No eligible supported item.")
			or "Disabled; owned actions are removed when safe.")
	end
	if #unknown == 0 then lines[#lines + 1] = "Unknown carried food/drink: none."
	else
		lines[#lines + 1] = "Skipped unknown carried food/drink (report IDs for catalogue updates):"
		for _, item in ipairs(unknown) do lines[#lines + 1] = item.name .. " (" .. item.id .. ")" end
	end
	for _, problem in ipairs(problems) do lines[#lines + 1] = problem end
	return table.concat(lines, "\n")
end

local attached
local function attachEditor()
	if not MacroFrame or attached == MacroFrame then return end
	attached = MacroFrame
	if MacroFrame.SaveMacro then hooksecurefunc(MacroFrame, "SaveMacro", request) end
	MacroFrame:HookScript("OnHide", request)
	if MacroPopupFrame then MacroPopupFrame:HookScript("OnHide", request) end
	if MacroFrameText then MacroFrameText:HookScript("OnTextChanged", request) end
end

SLASH_FOREVERMACROMANAGERBESTFOOD1 = "/fmm-best-food"
SLASH_FOREVERMACROMANAGERBESTWATER1 = "/fmm-best-water"
SLASH_FOREVERMACROMANAGERBESTBANDAGE1 = "/fmm-best-bandage"
-- Refresh only. The native macro's following /use owns all item execution.
SlashCmdList.FOREVERMACROMANAGERBESTFOOD = ns.RefreshSmartConsumables
SlashCmdList.FOREVERMACROMANAGERBESTWATER = ns.RefreshSmartConsumables
SlashCmdList.FOREVERMACROMANAGERBESTBANDAGE = ns.RefreshSmartConsumables
for _, event in ipairs({
	"PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED", "UPDATE_MACROS",
	"GET_ITEM_INFO_RECEIVED", "ITEM_DATA_LOAD_RESULT", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED",
	"PLAYER_LEVEL_UP", "ADDON_LOADED", "SKILL_LINES_CHANGED", "ITEM_LOCK_CHANGED", "ZONE_CHANGED_NEW_AREA",
}) do events:RegisterEvent(event) end
events:SetScript("OnEvent", function(_, event)
	if event == "BAG_UPDATE_DELAYED" then requested = {} end
	if event == "BAG_UPDATE_DELAYED" and ns.ResetBandageRequests then ns.ResetBandageRequests() end
	if event == "ADDON_LOADED" or event == "PLAYER_LOGIN" then attachEditor() end
	if event == "PLAYER_REGEN_DISABLED" then
		if pending then ns.RefreshSmartConsumables() end
	else request() end
end)
