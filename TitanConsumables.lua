local _, ns = ...
local ICON = 134400
local entries = {
	{ kind = "food", name = "ForeverMacroManagerFood", label = "FMM Food" },
	{ kind = "water", name = "ForeverMacroManagerWater", label = "FMM Water" },
}
local root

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

local function tooltip(tip, entry, route)
	local item, status = selection(entry)
	if item then
		tip:SetItemByID(item.id)
		tip:AddLine(entry.label .. " x" .. item.count, 1, 1, 1)
	else
		tip:AddLine(entry.label .. ": " .. status, 1, 1, 1)
	end
	tip:AddLine("Titan left-click: consume outside combat. Right-click: settings.", 1, 1, 1, true)
	if entry.status then tip:AddLine(entry.status, 1, 1, 1, true) end
	tip:AddLine("Temporary click trace: hover=" .. route .. ". Receipts do not confirm item use.", 1, 0.82, 0, true)
end

local function showTooltip(button, entry)
	GameTooltip:SetOwner(button, "ANCHOR_BOTTOM")
	tooltip(GameTooltip, entry, "secure overlay")
	GameTooltip:Show()
end

local function project(entry)
	if not entry.object then return end
	local item, status = selection(entry)
	local icon = item and C_Item.GetItemIconByID(item.id)
	entry.object.icon = number(icon) and icon > 0 and icon % 1 == 0 and icon or ICON
	entry.object.text = item and "x" .. item.count or status
end

local function geometry(entry)
	local frame = _G["TitanPanel" .. entry.name .. "Button"]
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
		local item = selection(entry)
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

local function traceValue(value)
	if issecretvalue and issecretvalue(value) then return "secret" end
	if type(value) == "string" then return value:gsub("[%c|]", ""):sub(1, 80) end
	if value == nil or type(value) == "boolean" or number(value) then return tostring(value) end
	return "?"
end

local function layer(frame)
	return frame and (traceValue(frame:GetFrameStrata()) .. "/" .. traceValue(frame:GetFrameLevel())) or "absent"
end

-- Temporary, local-only receipt tracing. Never dispatch or infer item use here.
local function clickTrace(entry, route, down, display)
	local button, source = entry.button, _G["TitanPanel" .. entry.name .. "Button"]
	local reason, broker = entry.clickReason, route == "BROKER"
	if broker then
		targets()
		reason = InCombatLockdown() and "combat" or entry.status or "overlay did not receive this click"
		if display ~= source then route = "BROKER(other display)" end
	end
	local prefix = entry.label .. " DIAG "
	local message = prefix .. route .. ": visible=" .. (button and traceValue(button:IsVisible()) or "absent")
		.. " type1=" .. traceValue(button and button:GetAttribute("type1"))
		.. " item1=" .. traceValue(button and button:GetAttribute("item1"))
	if route == "OVERLAY" then
		message = message .. " down=" .. traceValue(down)
			.. " keyDown=" .. traceValue(button:GetAttribute("useOnKeyDown")) .. "; receipt only; item use unconfirmed"
	end
	if reason then message = message .. "; " .. reason end
	UIErrorsFrame:AddMessage(message, 1, 0.82, 0)
	ns.AnnouncementNotice(message)
	if broker or (route == "PRE" and reason) then
		local details = prefix .. "layers: source=" .. layer(source) .. " overlay=" .. layer(button) .. " root=" .. layer(root)
		UIErrorsFrame:AddMessage(details, 1, 0.82, 0)
		ns.AnnouncementNotice(details)
	end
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
					elseif mouse == "LeftButton" then clickTrace(entry, "BROKER", nil, frame) end
				end,
				OnTooltipShow = function(tip) tooltip(tip, entry, "broker display") end,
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
	-- Keep the working prototype's independent layer instead of copying Titan's.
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
			entry.clickReason = nil
			if not InCombatLockdown() then
				local previous, current = entry.bounds, targets()[entry.kind]
				if not same(previous, current) then
					local reason = entry.status or "target not armed"
					if previous and current then
						if previous.id ~= current.id then reason = "selection changed"
						elseif previous.strata ~= current.strata or previous.level ~= current.level then reason = "Titan layer changed"
						else reason = "Titan bounds/frame changed" end
					end
					disarm(entry)
					entry.clickReason = "PreClick disarmed: " .. reason
				end
			end
			if mouse == "LeftButton" then clickTrace(entry, "PRE") end
		end)
		-- Preserve SecureActionButtonTemplate's native OnClick item dispatch.
		button:HookScript("OnClick", function(self, mouse, down)
			if mouse == "RightButton" then ns.ShowBrokerMenu(self)
			elseif mouse == "LeftButton" then clickTrace(entry, "OVERLAY", down) end
		end)
		button:SetScript("OnEnter", function(self) showTooltip(self, entry) end)
		button:SetScript("OnLeave", function(self)
			if GameTooltip:GetOwner() == self then GameTooltip:Hide() end
		end)
	end
end

local function sync()
	if InCombatLockdown() then return end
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
local events = CreateFrame("Frame")
for _, event in ipairs({ "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED",
	"PLAYER_REGEN_DISABLED" }) do events:RegisterEvent(event) end
events:SetScript("OnEvent", function()
	register()
	sync()
end)
events:SetScript("OnUpdate", sync)
