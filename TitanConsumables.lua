local _, ns = ...
local ICON = 134400
local entries = {
	{ kind = "food", name = "ForeverMacroManagerFood", label = "FMM Food",
		frameName = "TitanPanelForeverMacroManagerFoodButton" },
	{ kind = "water", name = "ForeverMacroManagerWater", label = "FMM Water",
		frameName = "TitanPanelForeverMacroManagerWaterButton" },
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

local function selection(entry)
	local state = ns.SmartConsumableSnapshot(entry.kind)
	if not state or not state.enabled then return nil, "off" end
	if state.pending then return nil, "pending (combat)" end
	if not number(state.id) or state.id <= 0 or state.id % 1 ~= 0
		or not number(state.count) or state.count <= 0 then return nil, "none" end
	return state
end

local function tooltip(tip, entry)
	local item, status = selection(entry)
	if item then
		tip:SetItemByID(item.id)
		tip:AddLine(entry.label .. ": selected x" .. item.count, 1, 1, 1)
		tip:AddLine("Total usable " .. entry.kind .. " in bags: x" .. item.totalCount
			.. " (includes selected item).", 1, 1, 1, true)
	else
		tip:AddLine(entry.label .. ": " .. status, 1, 1, 1)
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
	local icon = item and C_Item.GetItemIconByID(item.id)
	entry.object.icon = number(icon) and icon > 0 and icon % 1 == 0 and icon or ICON
	entry.object.text = item and ("x" .. item.count .. " (x" .. item.totalCount .. ")") or status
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

local function targets()
	local result, rectangles = {}, {}
	for _, entry in ipairs(entries) do
		local rect, status = geometry(entry)
		rectangles[entry.kind] = rect
		local item = rect and selection(entry)
		if rect and item then
			rect.id = item.id
			result[entry.kind] = rect
			entry.status = nil
		else
			entry.status = status or "Consume target unavailable: no enabled selection."
		end
	end
	local food, water = rectangles.food, rectangles.water
	if food and water and food.left < water.left + water.width and water.left < food.left + food.width
		and food.bottom < water.bottom + water.height and water.bottom < food.bottom + food.height then
		for _, entry in ipairs(entries) do
			result[entry.kind] = nil
			entry.status = "Consume targets overlap: separate Food and Water in Titan."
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
					if mouse == "RightButton" then ns.ShowBrokerMenu(frame)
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
end

local function disarm(entry)
	local button = entry.button
	if not button or not entry.bounds then return end
	button:SetAttribute("type1", nil)
	button:SetAttribute("item1", nil)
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
		local button = CreateFrame("Button", "ForeverMacroManagerTitan" .. (entry.kind == "food" and "Food" or "Water"),
			root, "SecureActionButtonTemplate")
		entry.button = button
		button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		button:EnableMouse(true)
		button:SetAttribute("useOnKeyDown", false)
		button:Hide()
		button:SetScript("PreClick", function(_, mouse)
			if not InCombatLockdown() then
				if not same(entry.bounds, targets()[entry.kind]) then
					disarm(entry)
					entry.status = entry.status or "Consume target changed; try again once it settles."
					if mouse == "LeftButton" then unavailable(entry, entry.status) end
				end
			end
		end)
		-- Preserve SecureActionButtonTemplate's native OnClick item dispatch.
		button:HookScript("OnClick", function(self, mouse)
			if mouse == "RightButton" then ns.ShowBrokerMenu(self) end
		end)
		button:SetScript("OnEnter", function(self) showTooltip(self, entry) end)
		button:SetScript("OnLeave", function(self)
			if GameTooltip:GetOwner() == self then GameTooltip:Hide() end
		end)
	end
end

local function hasFrames()
	for _, entry in ipairs(entries) do
		local frame = _G[entry.frameName]
		if entry.object and frame and frame.ldb_obj == entry.object then return true end
	end
	return false
end

local function sync()
	local combat = InCombatLockdown()
	local active = not combat and hasFrames()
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
	local current = targets()
	if not root then
		if not current.food and not current.water then return end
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
			button:SetAttribute("type1", "item")
			button:SetAttribute("item1", "item:" .. rect.id)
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
end

local function discover()
	discoveryQueued = false
	sync()
end

ns.WatchSmartConsumables(function()
	for _, entry in ipairs(entries) do project(entry) end
	sync()
	for _, entry in ipairs(entries) do
		if entry.button and GameTooltip:GetOwner() == entry.button then
			if InCombatLockdown() or not entry.button:IsVisible() then GameTooltip:Hide()
			else showTooltip(entry.button, entry) end
		end
	end
end)
for _, event in ipairs({ "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED",
	"PLAYER_REGEN_DISABLED" }) do events:RegisterEvent(event) end
events:SetScript("OnEvent", function(_, event)
	register()
	sync()
	-- Titan creates existing broker frames in its login handler, which may run after ours.
	if not tracking and not discoveryQueued and not InCombatLockdown()
		and (entries[1].object or entries[2].object)
		and (event == "ADDON_LOADED" or event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD") then
		discoveryQueued = true
		C_Timer.After(0, discover)
	end
end)
