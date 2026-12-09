local _, ns = ...
local ICON = 134400
local entries = {
	{ kind = "food", name = "ForeverMacroManagerFood", label = "FMM Food",
		frameName = "TitanPanelForeverMacroManagerFoodButton" },
	{ kind = "water", name = "ForeverMacroManagerWater", label = "FMM Water",
		frameName = "TitanPanelForeverMacroManagerWaterButton" },
	{ kind = "foodBuffs", name = "ForeverMacroManagerFoodBuffs", label = "Food Buffs",
		frameName = "TitanPanelForeverMacroManagerFoodBuffsButton" },
	{ kind = "bandage", name = "ForeverMacroManagerBandage", label = "FMM Best Bandage",
		frameName = "TitanPanelForeverMacroManagerBandageButton" },
}
local root
local events = CreateFrame("Frame")
local update
local tracking, elapsed, discoveryQueued = false, 0, false
local TRACK_INTERVAL = 0.2

local function number(value)
	return not (issecretvalue and issecretvalue(value)) and type(value) == "number"
		and value == value and math.abs(value) < 10000000
end

local function snapshot(entry, immediate)
	if entry.kind == "foodBuffs" then return ns.FoodBuffSnapshot(immediate) end
	return ns.SmartConsumableSnapshot(entry.kind, immediate)
end

local function selection(entry, immediate)
	local state = snapshot(entry, immediate)
	if not state or not state.enabled then return nil, "off" end
	if state.pending then return nil, "pending (combat)" end
	if state.inventoryProblem or (entry.kind ~= "foodBuffs" and state.problem) then return nil, "unavailable" end
	if not number(state.id) or state.id <= 0 or state.id % 1 ~= 0
		or not number(state.count) or state.count <= 0 then return nil, "none" end
	return state
end

local function menu(entry, frame)
	if entry.kind == "foodBuffs" then ns.ShowFoodBuffMenu(frame)
	elseif entry.kind == "food" then ns.ShowFoodChoiceMenu(frame)
	elseif entry.kind == "bandage" then ns.ShowBandageMenu(frame)
	else ns.ShowBrokerMenu(frame) end
end

local function buffText(state)
	if not state or not state.auraAvailable then return "Unavailable" end
	local remaining = state and state.remaining or 0
	if remaining <= 0 then return "No buff" end
	local seconds = math.ceil(remaining)
	return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

local function tooltip(tip, entry)
	local item, status = selection(entry)
	if item then
		tip:SetItemByID(item.id)
		tip:AddLine(entry.label .. ": selected x" .. item.count, 1, 1, 1)
		local totalLabel = entry.kind == "foodBuffs" and "Total selected food in bags" or ("Total usable " .. entry.kind .. " in bags")
		tip:AddLine(totalLabel .. ": x" .. item.totalCount
			.. " (includes selected item).", 1, 1, 1, true)
	else
		local state = snapshot(entry)
		if status == "none" and state and state.displayId then
			tip:SetItemByID(state.displayId)
		end
		tip:AddLine(entry.label .. ": " .. (status == "none" and "x0 usable" or status), 1, 1, 1)
		if status == "none" and state and state.displayId then
			tip:AddLine("Remembered display only; no consume action.", 1, 1, 1, true)
		end
	end
	if entry.kind == "foodBuffs" then
		local state = snapshot(entry)
		tip:AddLine("Selected-food Well Fed: " .. buffText(state), 1, 1, 1)
		tip:AddLine("Total counts only selected foods. Right-click: selection, priority and buff protection.", 1, 1, 1, true)
		if state and state.blocked then tip:AddLine("Prevent use while buffed: use blocked.", 1, 1, 1) end
		if state and state.problem then tip:AddLine(state.problem, 1, 1, 1, true) end
	end
	if entry.kind == "bandage" then
		local state = snapshot(entry)
		tip:AddLine(state and state.targetMode == "TARGET" and "Target: living friendly target, otherwise self." or "Target: always self.", 1, 1, 1, true)
		tip:AddLine("Strongest supported unlocked bandage; requires First Aid. Outside combat only.", 1, 1, 1, true)
		tip:AddLine("Target is resolved natively on click. Cooldown, Recently Bandaged and range may reject use; no retry.", 1, 1, 1, true)
		if state and state.problem then tip:AddLine(state.problem, 1, 1, 1, true) end
	end
	if entry.kind == "food" or entry.kind == "water" then
		local state = snapshot(entry)
		if entry.kind == "food" then
			tip:AddLine("Right-click: add or remove individual restorative foods, including buff foods.", 1, 1, 1, true)
		end
		if state and state.problem then tip:AddLine(state.problem, 1, 1, 1, true) end
	end
	tip:AddLine("Titan left-click: consume outside combat. Right-click: settings.", 1, 1, 1, true)
	if entry.status then tip:AddLine(entry.status, 1, 1, 1, true) end
end

local function showTooltip(button, entry)
	GameTooltip:SetOwner(button, "ANCHOR_BOTTOM")
	tooltip(GameTooltip, entry)
	GameTooltip:Show()
end

local function project(entry)
	if not entry.object then return end
	local item, status = selection(entry)
	local state = item or snapshot(entry)
	local icon = state and state.displayIcon
	if not icon and item then
		local ok, native = pcall(C_Item.GetItemIconByID, item.id)
		if ok then icon = native end
	end
	entry.object.icon = number(icon) and icon > 0 and icon % 1 == 0 and icon or ICON
	local text = item and ("x" .. item.count .. " (" .. item.totalCount .. ")") or status
	if status == "none" then text = "x0" end
	if entry.kind == "foodBuffs" then
		if item or status == "none" or status == "pending (combat)" then
			text = "x" .. (state and state.count or 0) .. " (" .. (state and state.totalCount or 0) .. ")"
		end
		text = text .. " [" .. buffText(state) .. "]"
	end
	entry.object.text = text
end

local function geometry(entry)
	local frame = _G[entry.frameName]
	if not entry.object or not frame or frame.ldb_obj ~= entry.object or not frame:IsVisible() then
		return nil, "Consume target unavailable: Titan entry absent or hidden."
	end
	local left, bottom, width, height = frame:GetLeft(), frame:GetBottom(), frame:GetWidth(), frame:GetHeight()
	local scale, uiScale = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
	local level = frame:GetFrameLevel()
	if not number(left) or not number(bottom) or not number(width) or not number(height)
		or width <= 0 or height <= 0 or not number(scale) or scale <= 0
		or not number(uiScale) or uiScale <= 0 or not number(level) then
		return nil, "Consume target unavailable: invalid Titan bounds or scale."
	end
	local ratio = scale / uiScale
	left, bottom, width, height = left * ratio, bottom * ratio, width * ratio, height * ratio
	if not number(left) or not number(bottom) or not number(width) or not number(height)
		or width <= 0 or height <= 0 then return nil, "Consume target unavailable: invalid scaled Titan bounds." end
	return { frame = frame, left = left, bottom = bottom, width = width, height = height,
		strata = frame:GetFrameStrata(), level = level + 1 }
end

local function targets(immediate)
	local result, rectangles = {}, {}
	for _, entry in ipairs(entries) do
		local rect, status = geometry(entry)
		rectangles[entry.kind] = rect
		local item = rect and selection(entry, immediate)
		if rect and item then
			rect.id = item.id
			rect.action = item.action
			rect.blocked = item.blocked == true
			result[entry.kind] = rect
			entry.status = rect.blocked and (item.problem or "Prevent use while buffed: use blocked.") or nil
		else
			entry.status = status or "Consume target unavailable: no enabled selection."
		end
	end
	for index, first in ipairs(entries) do
		for other = index + 1, #entries do
			local second = entries[other]
			local a, b = rectangles[first.kind], rectangles[second.kind]
			if a and b and a.left < b.left + b.width and b.left < a.left + a.width
				and a.bottom < b.bottom + b.height and b.bottom < a.bottom + a.height then
				result[first.kind], result[second.kind] = nil, nil
				first.status = "Consume targets overlap: separate entries in Titan."
				second.status = first.status
			end
		end
	end
	return result
end

local function unavailable(entry, reason)
	entry.status = reason
	local message = entry.label .. ": " .. reason
	UIErrorsFrame:AddMessage(message, 1, 0.82, 0)
	ns.AnnouncementNotice(message)
end

local function register()
	if not LibStub or not ns.AnnouncementConfig then return end
	local library = LibStub("LibDataBroker-1.1", true)
	if not library then return end
	for _, entry in ipairs(entries) do
		if not entry.object then
			entry.object = library:GetDataObjectByName(entry.name) or library:NewDataObject(entry.name, {
				type = "data source", label = entry.label, text = "none", icon = ICON,
				OnClick = function(frame, mouse)
					if mouse == "RightButton" then menu(entry, frame)
					elseif mouse == "LeftButton" then
						targets()
						unavailable(entry, InCombatLockdown() and "Consume target unavailable during combat."
							or entry.status or "Consume target unavailable: secure click target did not receive this click.")
					end
				end,
				OnTooltipShow = function(tip) tooltip(tip, entry) end,
			})
		end
		project(entry)
	end
end

local function same(a, b)
	return a and b and a.frame == b.frame and a.id == b.id and a.left == b.left and a.bottom == b.bottom
		and a.width == b.width and a.height == b.height and a.strata == b.strata and a.level == b.level
		and a.blocked == b.blocked
		and a.action == b.action
end

local function disarm(entry)
	local button = entry.button
	if not button or not entry.bounds then return end
	button:SetAttribute("type1", nil)
	button:SetAttribute("item1", nil)
	if entry.kind == "bandage" then button:SetAttribute("macrotext1", nil) end
	if GameTooltip:GetOwner() == button then GameTooltip:Hide() end
	button:Hide()
	entry.bounds = nil
end

local function create()
	root = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
	root:SetSize(1, 1)
	root:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 0, 0)
	-- Keep consumables in an independent layer instead of copying Titan's.
	root:SetFrameStrata("FULLSCREEN_DIALOG")
	root:EnableMouse(false)
	RegisterStateDriver(root, "visibility", "[combat] hide; show")
	for _, entry in ipairs(entries) do
		local button = CreateFrame("Button", "ForeverMacroManagerTitan" .. entry.name:sub(#"ForeverMacroManager" + 1),
			root, "SecureActionButtonTemplate")
		entry.button = button
		button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		button:EnableMouse(true)
		button:SetAttribute("useOnKeyDown", false)
		button:Hide()
		button:SetScript("PreClick", function(_, mouse)
			if not InCombatLockdown() then
				if not same(entry.bounds, targets(true)[entry.kind]) then
					disarm(entry)
					entry.status = entry.status or "Consume target changed; try again once it settles."
					if mouse == "LeftButton" then unavailable(entry, entry.status) end
				elseif mouse == "LeftButton" and entry.bounds.blocked then
					unavailable(entry, entry.status)
				end
			end
		end)
		-- Preserve native secure dispatch; bandage macro conditions resolve the target on hardware input.
		button:HookScript("OnClick", function(self, mouse)
			if mouse == "RightButton" then menu(entry, self) end
		end)
		button:SetScript("OnEnter", function(self) showTooltip(self, entry) end)
		button:SetScript("OnLeave", function(self)
			if GameTooltip:GetOwner() == self then GameTooltip:Hide() end
		end)
	end
end

local function hasFrame(entry)
	local frame = _G[entry.frameName]
	return entry.object ~= nil and frame ~= nil and frame.ldb_obj == entry.object
end

local function hasFrames()
	for _, entry in ipairs(entries) do if hasFrame(entry) then return true end end
	return false
end

local function sync()
	local combat = InCombatLockdown()
	local active = (not combat and hasFrames()) or hasFrame(entries[3])
	if active ~= tracking then
		tracking, elapsed = active, 0
		events:SetScript("OnUpdate", active and update or nil)
	end
	if not active then
		if not combat then
			for _, entry in ipairs(entries) do
				disarm(entry)
				entry.status = "Consume target unavailable: Titan entry absent or hidden."
			end
		end
		return
	end
	if combat then return end
	local current = targets()
	if not root then
		if not next(current) then return end
		create()
	end
	for _, entry in ipairs(entries) do
		local rect = current[entry.kind]
		if not rect then
			disarm(entry)
		elseif not same(entry.bounds, rect) then
			local button = entry.button
			button:ClearAllPoints()
			button:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", rect.left, rect.bottom)
			button:SetSize(rect.width, rect.height)
			if entry.kind == "bandage" then
				button:SetAttribute("type1", rect.action and "macro" or nil)
				button:SetAttribute("macrotext1", rect.action)
			else
				button:SetAttribute("type1", not rect.blocked and "item" or nil)
				button:SetAttribute("item1", not rect.blocked and ("item:" .. rect.id) or nil)
			end
			button:Show()
			entry.bounds = rect
		end
	end
end

update = function(_, delta)
	elapsed = elapsed + delta
	if elapsed < TRACK_INTERVAL then return end
	elapsed = 0
	sync()
	if tracking then project(entries[3]) end
end

local function discover()
	discoveryQueued = false
	sync()
end

local function changed()
	for _, entry in ipairs(entries) do project(entry) end
	sync()
	for _, entry in ipairs(entries) do
		if entry.button and GameTooltip:GetOwner() == entry.button then
			if InCombatLockdown() or not entry.button:IsVisible() then GameTooltip:Hide()
			else showTooltip(entry.button, entry) end
		end
	end
end
ns.WatchSmartConsumables(changed)
ns.WatchFoodBuffs(changed)
for _, event in ipairs({ "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED",
	"PLAYER_REGEN_DISABLED" }) do events:RegisterEvent(event) end
events:SetScript("OnEvent", function(_, event)
	register()
	sync()
	-- Titan creates existing broker frames in its login handler, which may run after ours.
	if not tracking and not discoveryQueued and not InCombatLockdown()
		and (entries[1].object or entries[2].object or entries[3].object or entries[4].object)
		and (event == "ADDON_LOADED" or event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD") then
		discoveryQueued = true
		C_Timer.After(0, discover)
	end
end)
