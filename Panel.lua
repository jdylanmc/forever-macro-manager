local _, ns = ...

local GAP, MARGIN = 8, 8
local WIDTH, HEIGHT, MIN_WIDTH, MIN_HEIGHT = 480, 560, 280, 192

local function rect(frame)
	local left, right, top, bottom = frame:GetLeft(), frame:GetRight(), frame:GetTop(), frame:GetBottom()
	if not (left and right and top and bottom) then
		return nil
	end
	local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
	return {
		left = left * scale,
		right = right * scale,
		top = top * scale,
		bottom = bottom * scale,
	}
end

local function clamp(value, low, high)
	return math.max(low, math.min(value, high))
end

local function insertExample(editor, sample)
	local box = MacroFrameText
	local message
	if InCombatLockdown() then
		message = "Cannot insert a macro example during combat."
	elseif not box or not editor:GetSelectedIndex() or not box:IsVisible() or not box:IsEnabled()
		or (MacroPopupFrame and MacroPopupFrame:IsShown()) then
		message = "Select an editable macro and close its name/icon picker first."
	elseif box:IsInIMECompositionMode() then
		message = "Finish composing text before inserting a macro example."
	else
		local maxLetters, maxBytes = box:GetMaxLetters(), box:GetMaxBytes()
		-- UTF-8 leading bytes count characters; Lua's length operator counts bytes.
		local _, sampleLetters = sample:gsub("[^\128-\193]", "")
		-- There is no native selection-range getter. Never guess its available space.
		if (maxLetters > 0 and box:GetNumLetters() + sampleLetters > maxLetters)
			or (maxBytes > 0 and #box:GetText() + #sample > maxBytes) then
			message = "Not enough space for this whole example. Shorten the draft first; selection size cannot be checked."
		end
	end
	if message then
		UIErrorsFrame:AddMessage(message, 1, 0.2, 0.2)
		return
	end
	box:Insert(sample)
	box:SetFocus()
end

function ns.CreatePanel(editor)
	local panel = CreateFrame("Frame", "ForeverMacroManagerCheatSheet", editor, "BackdropTemplate")
	panel:SetBackdrop({
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 16,
		insets = { left = 4, right = 4, top = 4, bottom = 4 },
	})
	panel:SetClampedToScreen(true)
	panel:EnableMouse(true)

	local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 14, -14)
	title:SetText("Macro library")
	ns.ThemeText(title, "heading")

	local tabs = {}
	local selectedTab, selectedClass = "General", nil
	local _, playerClass = UnitClass("player")
	for _, class in ipairs(ns.MACRO_LIBRARY.classes) do
		if class.id == playerClass then selectedClass = class.id end
	end
	selectedClass = selectedClass or ns.MACRO_LIBRARY.classes[1].id
	local classSelector = CreateFrame("DropdownButton", nil, panel, "WowStyle1DropdownTemplate")
	classSelector:SetSize(180, 22)
	classSelector:SetPoint("TOPLEFT", 14, -66)

	local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("BOTTOMRIGHT", -32, 14)
	local content = CreateFrame("Frame", nil, scroll)
	scroll:SetScrollChild(content)
	local rows = {}
	local settings
	local activeRows = 0
	local function createRow()
		local frame = CreateFrame("Frame", nil, content)
		local text = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		text:SetPoint("TOPLEFT")
		text:SetJustifyH("LEFT")
		text:SetJustifyV("TOP")
		text:SetNonSpaceWrap(true)
		local button = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
		button:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
		local row = { frame = frame, text = text, button = button }
		button:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText("Add to current macro")
			GameTooltip:AddLine(row.whole and "Insert the complete macro at the cursor."
				or "Insert this exact line at the cursor. No line break is added.", 1, 1, 1, true)
			GameTooltip:Show()
		end)
		button:SetScript("OnLeave", function() GameTooltip:Hide() end)
		button:SetScript("OnClick", function()
			if row.sample then insertExample(editor, row.sample) end
		end)
		return row
	end
	local function addRow(line, heading, sample, whole)
		activeRows = activeRows + 1
		local row = rows[activeRows]
		if not row then
			row = createRow()
			rows[activeRows] = row
		end
		row.blank, row.sample, row.whole = line == "", sample, whole
		-- Imported macro text is data, including any WoW display markup.
		row.text:SetText((line:gsub("|", "||")))
		if heading then row.text:SetTextColor(1, 0.82, 0)
		elseif sample then row.text:SetTextColor(0.35, 0.85, 1)
		else row.text:SetTextColor(1, 1, 1) end
		ns.ThemeText(row.text, heading and "heading" or (sample and "code" or "body"))
		row.button:SetShown(sample ~= nil)
		row.button:SetSize(whole and 82 or 22, 22)
		row.button:SetText(whole and "Add macro" or "+")
		row.frame:Show()
	end
	local function addMacro(macro)
		addRow(macro.title, true, macro.body, true)
		if macro.description then addRow(macro.description) end
		for line in (macro.body .. "\n"):gmatch("(.-)\n") do
			addRow(line, false, line ~= "" and line or nil)
		end
		addRow("")
	end

	local function clampScroll()
		scroll:SetVerticalScroll(clamp(scroll:GetVerticalScroll(), 0, scroll:GetVerticalScrollRange()))
	end
	local function resizeContent()
		local width = math.max(1, scroll:GetWidth())
		content:SetWidth(width)
		local offset = 0
		if settings and selectedTab == "Custom" then
			settings:Layout(width)
			offset = settings:GetHeight() + 8
		end
		for index = 1, activeRows do
			local row = rows[index]
			row.frame:SetWidth(width)
			row.frame:ClearAllPoints()
			row.frame:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -offset)
			row.text:SetWidth(math.max(1, width - (row.sample and row.button:GetWidth() + 8 or 0)))
			local height = row.blank and 8 or math.max(row.text:GetStringHeight(), row.sample and 22 or 0) + 4
			row.frame:SetHeight(height)
			offset = offset + height
		end
		content:SetHeight(offset + 8)
		clampScroll()
	end
	local function layoutHeader(width)
		local columns = width < 400 and 2 or 4
		local tabWidth = (width - 28) / columns
		for index, tab in ipairs(tabs) do
			tab:SetSize(tabWidth, 22)
			tab:ClearAllPoints()
			tab:SetPoint("TOPLEFT", 14 + ((index - 1) % columns) * tabWidth,
				-38 - math.floor((index - 1) / columns) * 28)
		end
		local tabBottom = columns == 2 and -94 or -66
		local hasClass = selectedTab == "Class Specific" or selectedTab == "Custom"
		classSelector:SetShown(hasClass)
		classSelector:SetWidth(math.max(1, math.min(180, width - 28)))
		classSelector:ClearAllPoints()
		classSelector:SetPoint("TOPLEFT", 14, tabBottom)
		scroll:ClearAllPoints()
		scroll:SetPoint("TOPLEFT", 14, tabBottom - (hasClass and 30 or 2))
		scroll:SetPoint("BOTTOMRIGHT", -32, 14)
	end
	local function render()
		activeRows = 0
		if selectedTab == "Custom" and not settings and ns.AnnouncementConfig then
			settings = ns.CreateAnnouncementSettings(content, ns.AnnouncementConfig, "ForeverMacroManagerCustomAnnounce")
			settings:SetPoint("TOPLEFT", content, "TOPLEFT", 0, 0)
			settings:HookScript("OnSizeChanged", resizeContent)
		end
		if settings then settings:SetShown(selectedTab == "Custom") end
		if selectedTab == "General" then
			for _, section in ipairs(ns.REFERENCE) do
				addRow(section.title, true)
				for line in (section.text .. "\n"):gmatch("(.-)\n") do
					addRow(line, false, line:match("^[/#%[]") and line or nil)
				end
				addRow("")
			end
		elseif selectedTab == "Class Specific" then
			for _, macro in ipairs(ns.MACRO_LIBRARY.classMacros[selectedClass]) do addMacro(macro) end
		elseif selectedTab == "Professions" then
			for _, profession in ipairs(ns.MACRO_LIBRARY.professions) do
				addRow(profession.title, true)
				addRow("")
				for _, macro in ipairs(profession.macros) do addMacro(macro) end
			end
		else
			for _, section in ipairs(ns.CUSTOM_REFERENCE) do
				addRow(section.title, true)
				for line in (section.text .. "\n"):gmatch("(.-)\n") do
					addRow(line, false, line:match("^/") and line or nil)
				end
				addRow("")
			end
			addRow("General examples", true)
			for _, macro in ipairs(ns.ORIGINAL_RECIPES.GENERAL) do addMacro(macro) end
			for _, class in ipairs(ns.MACRO_LIBRARY.classes) do
				if class.id == selectedClass then addRow(class.name .. " examples", true) end
			end
			for _, macro in ipairs(ns.CLASS_SAMPLES[selectedClass] or {}) do addMacro(macro) end
			for _, macro in ipairs(ns.ORIGINAL_RECIPES[selectedClass]) do addMacro(macro) end
			for _, profession in ipairs(ns.MACRO_LIBRARY.professions) do
				local recipes = ns.ORIGINAL_RECIPES[profession.title]
				if recipes then
					addRow(profession.title, true)
					for _, macro in ipairs(recipes) do addMacro(macro) end
				end
			end
		end
		for index = activeRows + 1, #rows do
			rows[index].sample = nil
			rows[index].frame:Hide()
		end
		for _, tab in ipairs(tabs) do
			if tab:GetText() == selectedTab then tab:Disable() else tab:Enable() end
		end
		layoutHeader(panel:GetWidth() > 0 and panel:GetWidth() or WIDTH)
		scroll:SetVerticalScroll(0)
		resizeContent()
		ns.RefreshTheme()
	end
	for _, label in ipairs({ "General", "Class Specific", "Professions", "Custom" }) do
		local tab = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
		tab:SetText(label)
		tab:SetScript("OnClick", function()
			if selectedTab == label then return end
			selectedTab = label
			render()
		end)
		tabs[#tabs + 1] = tab
	end
	classSelector:SetupMenu(function(_, root)
		for _, class in ipairs(ns.MACRO_LIBRARY.classes) do
			local id = class.id
			root:CreateRadio(class.name, function() return selectedClass == id end, function()
				if selectedClass == id then return end
				selectedClass = id
				render()
			end)
		end
	end)
	render()
	scroll:EnableMouseWheel(true)
	scroll:HookScript("OnMouseWheel", clampScroll)
	scroll:HookScript("OnSizeChanged", resizeContent)
	scroll:HookScript("OnScrollRangeChanged", clampScroll)

	function panel:Layout()
		if not editor:IsShown() then
			return
		end
		local bounds = rect(editor)
		if not bounds then
			return
		end
		-- Use screen units even when another addon changes the editor's scale.
		self:SetScale(UIParent:GetEffectiveScale() / editor:GetEffectiveScale())
		local screenWidth, screenHeight = UIParent:GetWidth(), UIParent:GetHeight()
		local leftEdge, rightEdge = bounds.left, bounds.right
		local topEdge, bottomEdge = bounds.top, bounds.bottom
		if MacroPopupFrame and MacroPopupFrame:IsShown() then
			local popupBounds = rect(MacroPopupFrame)
			if popupBounds then
				leftEdge = math.min(leftEdge, popupBounds.left)
				rightEdge = math.max(rightEdge, popupBounds.right)
				topEdge = math.max(topEdge, popupBounds.top)
				bottomEdge = math.min(bottomEdge, popupBounds.bottom)
			end
		end
		local width, height = WIDTH, math.min(HEIGHT, screenHeight - 2 * MARGIN)
		local left, bottom
		if screenWidth - rightEdge - GAP - MARGIN >= MIN_WIDTH then
			width = math.min(width, screenWidth - rightEdge - GAP - MARGIN)
			left, bottom = rightEdge + GAP, bounds.top - height
		elseif leftEdge - GAP - MARGIN >= MIN_WIDTH then
			width = math.min(width, leftEdge - GAP - MARGIN)
			left, bottom = leftEdge - GAP - width, bounds.top - height
		elseif bottomEdge - GAP - MARGIN >= MIN_HEIGHT then
			height = math.min(height, bottomEdge - GAP - MARGIN)
			left, bottom = bounds.left, bottomEdge - GAP - height
		elseif screenHeight - topEdge - GAP - MARGIN >= MIN_HEIGHT then
			height = math.min(height, screenHeight - topEdge - GAP - MARGIN)
			left, bottom = bounds.left, topEdge + GAP
		else
			-- Extremely small viewports cannot hold both panels without overlap.
			left, bottom = rightEdge + GAP, bounds.top - height
		end
		width = math.min(width, screenWidth - 2 * MARGIN)
		self:SetSize(width, height)
		layoutHeader(width)
		self:ClearAllPoints()
		self:SetPoint("BOTTOMLEFT", editor, "BOTTOMLEFT",
			clamp(left, MARGIN, screenWidth - width - MARGIN) - bounds.left,
			clamp(bottom, MARGIN, screenHeight - height - MARGIN) - bounds.bottom)
		resizeContent()
	end

	panel:HookScript("OnShow", function() panel:Layout() end)
	ns.TrackTheme(panel, true, function() panel:Layout() end)
	panel:Layout()
	return panel
end
