local _, ns = ...
local events = CreateFrame("Frame")
local root
local buttons, bounds = {}, {}
local kinds = { "food", "water" }
local fields = { food = "showFood", water = "showWater" }
local titles = { food = "Food", water = "Water" }

local function readable(value, kind)
	return (not issecretvalue or not issecretvalue(value)) and type(value) == kind
end

local function finite(value)
	return readable(value, "number") and value == value and math.abs(value) < 10000000
end

local function uncolored(value)
	if not readable(value, "string") then return end
	return value:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
end

local function label(value)
	value = uncolored(value)
	-- Only the broker owns inline textures. Custom labels may contain colors, not markup.
	if not value or value:find("[\r\n]") or value:find("|[^ ]") then return end
	return value
end

local function tooltip(self)
	GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
	local item = ns.SmartConsumableSnapshot(self.kind)
	if item and item.enabled and not item.pending and item.id then
		GameTooltip:SetItemByID(item.id)
		GameTooltip:AddLine(titles[self.kind] .. " x" .. item.count, 1, 1, 1)
	else
		GameTooltip:SetText(titles[self.kind] .. " unavailable")
	end
	GameTooltip:AddLine("Left-click: consume outside combat. Right-click: settings.", 1, 1, 1, true)
	GameTooltip:Show()
end

local function create()
	root = CreateFrame("Frame", "ForeverMacroManagerTitanActions", UIParent, "SecureHandlerStateTemplate")
	root:SetSize(1, 1)
	root:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 0, 0)
	for _, kind in ipairs(kinds) do
		local button = CreateFrame("Button", "ForeverMacroManagerTitan" .. titles[kind],
			root, "SecureActionButtonTemplate")
		button.kind = kind
		button:Hide()
		button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		button:SetAttribute("useOnKeyDown", false)
		button:SetScript("OnEnter", tooltip)
		button:SetScript("OnLeave", function() GameTooltip:Hide() end)
		button:HookScript("OnClick", function(self, mouse)
			if mouse == "RightButton" then ns.ShowBrokerMenu(self) end
		end)
		buttons[kind] = button
	end
	-- Titan is never a parent or anchor of a protected frame.
	RegisterStateDriver(root, "visibility", "[combat] hide; show")
end

local function layout()
	local object = ns.BrokerObject
	local frame = _G.TitanPanelForeverMacroManagerButton
	local text = _G.TitanPanelForeverMacroManagerButtonText
	if not object or not frame or frame.ldb_obj ~= object or not frame:IsVisible()
		or not text or not text.GetObjectType or text:GetObjectType() ~= "FontString"
		or text:GetParent() ~= frame or not text:IsVisible() then
		return nil, "Titan food/water clicks unavailable: entry or text absent/hidden."
	end
	local plugins = Titan_G and Titan_G.plugins
	if not plugins or type(plugins.GetVar) ~= "function" then
		return nil, "Titan food/water clicks unavailable: unsupported Titan layout."
	end
	local function setting(key) return plugins.GetVar("ForeverMacroManager", key) end
	local prefix = ""
	if setting("ShowLabelText") then
		if setting("CustomLabelTextShow") then
			prefix = label(setting("CustomLabelText"))
		else
			prefix = label(object.label)
			if prefix and prefix ~= "" then prefix = prefix .. ": " end
		end
	end
	local rendered = uncolored(text:GetText())
	if not setting("ShowRegularText") or not prefix or not rendered
		or rendered ~= prefix .. object.text or text:GetJustifyH() ~= "LEFT"
		or (text.IsTruncated and text:IsTruncated()) then
		return nil, "Titan food/water clicks unavailable: text hidden, changed or unsupported."
	end
	if type(text.GetUnboundedStringWidthForText) ~= "function" then
		return nil, "Titan food/water clicks unavailable: native text measurement missing."
	end
	-- Use the rendered FontString's native context, including its scaling and our textures.
	local function width(value) return text:GetUnboundedStringWidthForText(value) end
	local renderedWidth = width(rendered)
	local textWidth, textHeight = text:GetWidth(), text:GetHeight()
	local nativeWidth = text:GetStringWidth()
	local x, y = text:GetLeft(), text:GetBottom()
	local scale, uiScale = text:GetEffectiveScale(), UIParent:GetEffectiveScale()
	local strata, level = frame:GetFrameStrata(), frame:GetFrameLevel()
	local validStrata = { BACKGROUND = true, LOW = true, MEDIUM = true, HIGH = true,
		DIALOG = true, FULLSCREEN = true, FULLSCREEN_DIALOG = true, TOOLTIP = true }
	if not readable(strata, "string") or not validStrata[strata] or not finite(level) or level < 0 then
		return nil, "Titan food/water clicks unavailable: layer missing."
	end
	for _, value in ipairs({ renderedWidth or false, textWidth or false, textHeight or false, nativeWidth or false,
		x or false, y or false, scale or false, uiScale or false }) do
		if not finite(value) then return nil, "Titan food/water clicks unavailable: geometry missing." end
	end
	if renderedWidth <= 0 or textWidth + 0.5 < renderedWidth or textHeight <= 0
		or math.abs(nativeWidth - renderedWidth) > 0.5 or scale <= 0 or uiScale <= 0 then
		return nil, ("Titan food/water clicks unavailable: clipped or unsupported geometry "
			.. "(measured=%.3f, native=%.3f, available=%.3f, height=%.3f, scales=%.4f/%.4f).")
			:format(renderedWidth, nativeWidth, textWidth, textHeight, scale, uiScale)
	end
	local result, config = {}, ns.InitializeBrokerConfig()
	for _, kind in ipairs(kinds) do
		local item = ns.SmartConsumableSnapshot(kind)
		local segment = ns.BrokerConsumableSegments and ns.BrokerConsumableSegments[kind]
		if config[fields[kind]] and item and item.enabled and not item.pending
			and finite(item.id) and item.id > 0 and item.id % 1 == 0
			and finite(item.count) and item.count > 0 then
			if not segment or segment.id ~= item.id or segment.count ~= item.count
				or object.text:sub(segment.first, segment.last) ~= segment.text then
				return nil, "Titan food/water clicks unavailable: selected section is refreshing."
			end
			local before = width(prefix .. object.text:sub(1, segment.first - 1))
			local through = width(prefix .. object.text:sub(1, segment.last))
			if not finite(before) or not finite(through) or through <= before or through > renderedWidth + 0.5 then
				return nil, "Titan food/water clicks unavailable: native section geometry missing."
			end
			local ratio = scale / uiScale
			result[kind] = { x = (x + before) * ratio, y = y * ratio,
				width = (through - before) * ratio, height = textHeight * ratio, id = item.id,
				strata = strata, level = level + 1 }
		end
	end
	return result, "Titan: left-click Food/Water to consume outside combat; right-click for settings."
end

local function same(a, b)
	return a and b and a.x == b.x and a.y == b.y and a.width == b.width
		and a.height == b.height and a.id == b.id and a.strata == b.strata and a.level == b.level
end

local function disarm(kind)
	local button = buttons[kind]
	if bounds[kind] then
		button:SetAttribute("type1", nil)
		button:SetAttribute("item1", nil)
		button:Hide()
		bounds[kind] = nil
	end
end

local function refresh()
	if InCombatLockdown() then
		ns.TitanConsumableStatus = "Titan food/water clicks hidden in combat; refresh resumes afterward."
		return
	end
	if not ns.BrokerObject then return end
	-- No protected resources are needed unless Titan actually has our broker frame.
	if not root then
		local frame = _G.TitanPanelForeverMacroManagerButton
		if not frame or frame.ldb_obj ~= ns.BrokerObject then
			ns.TitanConsumableStatus = "Food/water clicks require a visible Titan text entry."
			return
		end
		create()
		for _, kind in ipairs(kinds) do
			buttons[kind]:SetScript("PreClick", function(_, mouse)
				if InCombatLockdown() or mouse ~= "LeftButton" then return end
				local current = layout()
				-- A click arriving between a layout/selection change and OnUpdate must not use the old target.
				for _, candidate in ipairs(kinds) do
					if not same(bounds[candidate], current and current[candidate]) then disarm(candidate) end
				end
			end)
		end
	end
	local current, status = layout()
	ns.TitanConsumableStatus = status
	for _, kind in ipairs(kinds) do
		local target, button = current and current[kind], buttons[kind]
		if not target then
			disarm(kind)
		elseif not same(bounds[kind], target) then
			button:SetAttribute("type1", nil)
			button:ClearAllPoints()
			button:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", target.x, target.y)
			button:SetSize(target.width, target.height)
			button:SetFrameStrata(target.strata)
			button:SetFrameLevel(target.level)
			button:SetAttribute("item1", "item:" .. target.id)
			button:SetAttribute("type1", "item")
			button:Show()
			bounds[kind] = target
		end
	end
end

ns.WatchSmartConsumables(refresh)
ns.WatchBrokerSettings(refresh)
for _, event in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "ADDON_LOADED",
	"PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "UI_SCALE_CHANGED" }) do
	events:RegisterEvent(event)
end
events:SetScript("OnEvent", refresh)
events:SetScript("OnUpdate", refresh)
