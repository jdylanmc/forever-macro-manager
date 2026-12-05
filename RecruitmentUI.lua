local _, ns = ...
local events = CreateFrame("Frame")
local category

function ns.OpenRecruitmentSettings()
	if category then Settings.OpenToCategory(category:GetID()) end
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
	help:SetText("One message per line; 1–255 UTF-8 bytes of plain text each. No blank lines or | markup.\n"
		.. "Save replaces the pool and resets the shuffle. Clear and Save disables recruitment.\n"
		.. "Hardware click / macro: /fmmrecruit — one attempt to literal channel 1, no fallback or retry.\n"
		.. "Blizzard may block chat; submission does not confirm delivery. Saving never sends.")
	local scroll = CreateFrame("ScrollFrame", "ForeverMacroManagerRecruitmentScroll", panel, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 20, -150)
	scroll:SetPoint("BOTTOMRIGHT", -40, 100)
	local editor = CreateFrame("EditBox", "ForeverMacroManagerRecruitmentEditor", scroll)
	editor:SetMultiLine(true)
	editor:SetFontObject("ChatFontNormal")
	editor:SetAutoFocus(false)
	editor:SetHeight(1)
	editor:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	editor:SetScript("OnTextChanged", function() scroll:UpdateScrollChildRect() end)
	editor:SetScript("OnCursorChanged", function(_, _, y, _, height)
		local top, current = -y, scroll:GetVerticalScroll()
		if top < current then scroll:SetVerticalScroll(top)
		elseif top + height > current + scroll:GetHeight() then
			scroll:SetVerticalScroll(math.max(0, top + height - scroll:GetHeight()))
		end
	end)
	scroll:SetScrollChild(editor)
	local function layout() editor:SetWidth(math.max(100, scroll:GetWidth() - 8)) end
	scroll:SetScript("OnSizeChanged", layout)
	local status = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	status:SetPoint("BOTTOMLEFT", 16, 16)
	status:SetPoint("BOTTOMRIGHT", -16, 16)
	status:SetJustifyH("LEFT")
	local function reload()
		local messages, problem = ns.RecruitmentMessages()
		editor:SetText(messages and table.concat(messages, "\n") or "")
		editor:SetCursorPosition(0)
		scroll:SetVerticalScroll(0)
		status:SetText(problem or "Edit, then Save. Reload saved discards unsaved edits. Neither sends chat.")
	end
	local save = CreateFrame("Button", "ForeverMacroManagerRecruitmentSave", panel, "UIPanelButtonTemplate")
	save:SetSize(150, 26)
	save:SetPoint("BOTTOMLEFT", 16, 64)
	save:SetText("Save message pool")
	save:SetScript("OnClick", function()
		local ok, problem = ns.SaveRecruitmentText(editor:GetText())
		status:SetText(ok and "Saved account-wide; shuffle reset. No chat sent." or ("Not saved: " .. problem))
		editor:ClearFocus()
	end)
	local reset = CreateFrame("Button", "ForeverMacroManagerRecruitmentReload", panel, "UIPanelButtonTemplate")
	reset:SetSize(150, 26)
	reset:SetPoint("LEFT", save, "RIGHT", 12, 0)
	reset:SetText("Reload saved")
	reset:SetScript("OnClick", reload)
	panel:SetScript("OnShow", function() layout(); reload() end)
	panel:SetScript("OnHide", function() editor:ClearFocus() end)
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
