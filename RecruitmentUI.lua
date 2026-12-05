local _, ns = ...
local events = CreateFrame("Frame")
local category

function ns.OpenRecruitmentSettings()
	if category then Settings.OpenToCategory(category:GetID()) end
end

local function createCards(panel)
	local cards, serial, loaded = {}, 0, false
	local guidance = "Valid edits save immediately. Invalid drafts stay here until UI reload. Delete every card to disable."
	local scroll = CreateFrame("ScrollFrame", "ForeverMacroManagerRecruitmentScroll", panel, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 20, -150)
	scroll:SetPoint("BOTTOMRIGHT", -40, 88)
	local content = CreateFrame("Frame", nil, scroll)
	scroll:SetScrollChild(content)
	local status = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	status:SetPoint("BOTTOMLEFT", 16, 16)
	status:SetPoint("BOTTOMRIGHT", -16, 16)
	status:SetJustifyH("LEFT")

	local function reveal(card)
		if not card.editor:HasFocus() then return end
		local top = card.offset + 36 - (card.cursorY or 0)
		local height, current = card.cursorHeight or 18, scroll:GetVerticalScroll()
		if top < current then scroll:SetVerticalScroll(top)
		elseif top + height > current + scroll:GetHeight() then
			scroll:SetVerticalScroll(math.max(0, top + height - scroll:GetHeight()))
		end
	end

	local function layout()
		local width, offset = math.max(100, scroll:GetWidth() - 8), 0
		content:SetWidth(width)
		for index, card in ipairs(cards) do
			card.offset = offset
			card.frame:ClearAllPoints()
			card.frame:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -offset)
			card.frame:SetWidth(width)
			card.label:SetText("Message " .. index)
			card.editor:SetWidth(width - 24)
			card.measure:SetWidth(width - 24)
			card.measure:SetText(card.editor:GetText() .. "\n")
			card.editor:SetHeight(math.max(56, card.measure:GetStringHeight() + 8))
			card.feedback:SetWidth(width - 24)
			local height = 36 + card.editor:GetHeight() + card.feedback:GetStringHeight() + 20
			card.frame:SetHeight(height)
			offset = offset + height + 12
		end
		content:SetHeight(math.max(1, offset))
		scroll:UpdateScrollChildRect()
		scroll:SetVerticalScroll(math.max(0, math.min(scroll:GetVerticalScroll(), scroll:GetVerticalScrollRange())))
		for _, card in ipairs(cards) do reveal(card) end
	end
	scroll:SetScript("OnSizeChanged", layout)

	local function persist(edited, value, removed)
		local messages = {}
		for _, card in ipairs(cards) do
			local message = card.saved
			if card == edited then message = value end
			if card ~= removed and message ~= nil then messages[#messages + 1] = message end
		end
		local ok, problem = ns.SaveRecruitmentMessages(messages)
		if ok then status:SetText(guidance) end
		return ok, problem
	end

	local function feedback(card, problem)
		card.feedback:SetText(#card.editor:GetText() .. "/255 UTF-8 bytes — "
			.. (problem and ("Not saved: " .. problem) or (card.saved and "Saved account-wide." or "New draft; enter a message.")))
		card.feedback:SetTextColor(problem and 1 or 0.7, problem and 0.35 or 0.9, problem and 0.35 or 0.7)
	end

	local function addCard(message)
		serial = serial + 1
		local name = "ForeverMacroManagerRecruitmentCard" .. serial
		local card = { saved = message }
		card.frame = CreateFrame("Frame", name, content)
		local background = card.frame:CreateTexture(nil, "BACKGROUND")
		background:SetAllPoints()
		background:SetColorTexture(0.1, 0.1, 0.1, 0.65)
		card.label = card.frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		card.label:SetPoint("TOPLEFT", 12, -12)
		local delete = CreateFrame("Button", name .. "Delete", card.frame, "UIPanelButtonTemplate")
		delete:SetSize(72, 22)
		delete:SetPoint("TOPRIGHT", -8, -6)
		delete:SetText("Delete")
		card.editor = CreateFrame("EditBox", name .. "Editor", card.frame)
		card.editor:SetPoint("TOPLEFT", 12, -36)
		card.editor:SetMultiLine(true)
		card.editor:SetFontObject("ChatFontNormal")
		card.editor:SetAutoFocus(false)
		card.editor:SetText(message or "")
		card.editor:SetCursorPosition(0)
		card.measure = card.frame:CreateFontString(nil, "ARTWORK", "ChatFontNormal")
		card.measure:SetNonSpaceWrap(true)
		card.measure:Hide()
		card.feedback = card.frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		card.feedback:SetPoint("TOPLEFT", card.editor, "BOTTOMLEFT", 0, -8)
		card.feedback:SetJustifyH("LEFT")
		cards[#cards + 1] = card
		feedback(card)
		card.editor:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
		card.editor:SetScript("OnCursorChanged", function(_, _, y, _, height)
			card.cursorY, card.cursorHeight = y, height
			reveal(card)
		end)
		card.editor:SetScript("OnTextChanged", function(self)
			local value = self:GetText()
			local valid, problem = ns.ValidateRecruitmentMessage(value)
			if valid and value ~= card.saved then
				valid, problem = persist(card, value)
				if valid then card.saved = value end
			end
			feedback(card, problem)
			layout()
		end)
		delete:SetScript("OnClick", function()
			if card.saved then
				local ok, problem = persist(nil, nil, card)
				if not ok then feedback(card, problem); layout(); return end
			end
			card.editor:ClearFocus()
			card.frame:Hide()
			for index, item in ipairs(cards) do
				if item == card then table.remove(cards, index); break end
			end
			layout()
		end)
		return card
	end

	local add = CreateFrame("Button", "ForeverMacroManagerRecruitmentAdd", panel, "UIPanelButtonTemplate")
	add:SetSize(150, 26)
	add:SetPoint("BOTTOMLEFT", 16, 52)
	add:SetText("Add message")
	add:SetScript("OnClick", function()
		for _, card in ipairs(cards) do card.editor:ClearFocus() end
		local card = addCard()
		layout()
		card.editor:SetFocus()
		reveal(card)
	end)
	panel:SetScript("OnShow", function()
		if not loaded then
			local messages, problem = ns.RecruitmentMessages()
			for _, message in ipairs(messages or {}) do addCard(message) end
			status:SetText(problem and ("Saved pool unavailable: " .. problem .. " Add a valid message to replace it.")
				or guidance)
			loaded = true
		end
		layout()
	end)
	panel:SetScript("OnHide", function()
		for _, card in ipairs(cards) do card.editor:ClearFocus() end
	end)
end

function ns.RegisterRecruitmentSettings()
	if category then return end
	local panel = CreateFrame("Frame", "ForeverMacroManagerRecruitmentSettings")
	panel:Hide()
	local title = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightLarge")
	title:SetPoint("TOPLEFT", 16, -16)
	title:SetText("Guild Recruitment — account-wide")
	local help = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	help:SetPoint("TOPLEFT", 16, -50)
	help:SetPoint("TOPRIGHT", -32, -50)
	help:SetJustifyH("LEFT")
	help:SetText("One card per message; 1–255 UTF-8 bytes of plain text. No controls, newlines or | markup.\n"
		.. "Each valid edit saves immediately and resets the shuffle. Invalid drafts keep the last saved message.\n"
		.. "Hardware click / macro: /fmmrecruit — one attempt to literal channel 1, no fallback or retry.\n"
		.. "Blizzard may block chat; submission does not confirm delivery. Editing never sends.")
	createCards(panel)
	category = Settings.RegisterCanvasLayoutCategory(panel, "FMM Recruitment")
	Settings.RegisterAddOnCategory(category)
end

local function register()
	if not LibStub then return end
	local broker = LibStub("LibDataBroker-1.1", true)
	if not broker or broker:GetDataObjectByName("ForeverMacroManagerRecruitment") then return end
	broker:NewDataObject("ForeverMacroManagerRecruitment", {
		type = "data source", label = "Recruitment", text = "Channel 1", icon = 134149,
		OnClick = function(_, button)
			if button == "LeftButton" then ns.SendRecruitment()
			elseif button == "RightButton" then ns.OpenRecruitmentSettings() end
		end,
		OnTooltipShow = function(tip)
			tip:AddLine("Guild Recruitment")
			tip:AddLine("Left-click: one random message to channel 1. Right-click: edit account-wide messages.", 1, 1, 1, true)
			tip:AddLine("Uses every entry before reshuffling. Native chat restrictions apply; no delivery confirmation or retry.", 1, 1, 1, true)
		end,
	})
end

for _, event in ipairs({ "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD" }) do events:RegisterEvent(event) end
events:SetScript("OnEvent", register)
