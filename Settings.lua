local _, ns = ...
local OUTPUTS = {
	{ "AUTO", "Auto (raid, otherwise party)" },
	{ "RAID", "Raid only" },
	{ "PARTY", "Party only (not raid)" },
	{ "PREVIEW", "Local preview (no chat)" },
}

function ns.RegisterAnnouncementSettings(config)
	local panel = CreateFrame("Frame")
	panel:Hide()
	local function label(content, y)
		local font = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		font:SetPoint("TOPLEFT", panel, "TOPLEFT", 20, y)
		font:SetWidth(540)
		font:SetJustifyH("LEFT")
		font:SetText(content)
		return font
	end
	local function checkbox(name, content, key, y)
		local control = CreateFrame("CheckButton", name, panel, "UICheckButtonTemplate")
		control:SetSize(26, 26)
		control:SetPoint("TOPLEFT", panel, "TOPLEFT", 18, y)
		local caption = control:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		caption:SetPoint("LEFT", control, "RIGHT", 4, 0)
		caption:SetText(content)
		control:SetScript("OnClick", function(self)
			config[key] = self:GetChecked() == true
			ns.ClearAnnouncement()
		end)
		return control
	end

	label("Forever Macro Manager — Cast announcements", -20)
	label("Account-wide. Put /fmmannounce <spell> immediately before /cast in a macro.", -54)
	local enabled = checkbox("ForeverMacroManagerAnnounceEnabled", "Enable cast announcements", "enabled", -88)
	label("Output", -132)
	local output = CreateFrame("DropdownButton", "ForeverMacroManagerAnnounceOutput", panel, "WowStyle1DropdownTemplate")
	output:SetPoint("TOPLEFT", panel, "TOPLEFT", 20, -152)
	output:SetSize(300, 26)
	output:SetupMenu(function(_, root)
		for _, option in ipairs(OUTPUTS) do
			local value, caption = option[1], option[2]
			root:CreateRadio(caption, function() return config.output == value end, function()
				config.output = value
				ns.ClearAnnouncement()
			end)
		end
	end)
	label("Message template — {spell} and {target}; press Enter or leave the field to save.", -204)
	local template = CreateFrame("EditBox", "ForeverMacroManagerAnnounceTemplate", panel, "InputBoxTemplate")
	template:SetPoint("TOPLEFT", panel, "TOPLEFT", 26, -230)
	template:SetSize(520, 28)
	template:SetAutoFocus(false)
	template:SetMaxLetters(200)
	template:SetText(config.template)
	local function save(self)
		local value = self:GetText()
		if ns.ValidAnnouncementTemplate(value) then
			if config.template ~= value then
				config.template = value
				ns.ClearAnnouncement()
			end
		else
			ns.AnnouncementNotice("template not saved: use 1–200 bytes, no control characters or | markup.")
			self:SetText(config.template)
		end
	end
	template:SetScript("OnEditFocusLost", save)
	template:SetScript("OnEnterPressed", function(self) save(self); self:ClearFocus() end)
	template:SetScript("OnEscapePressed", function(self) self:SetText(config.template); self:ClearFocus() end)
	panel.OnCommit = function() save(template) end
	panel:SetScript("OnHide", function() save(template); template:ClearFocus() end)
	local fallback = checkbox("ForeverMacroManagerAnnounceSay", "Best-effort SAY when no eligible group (off by default)", "sayFallback", -278)
	label("SAY may fail outdoors: event-driven chat can require a hardware action.\n"
		.. "No bypass, delayed send or retry. Group chat is also subject to Blizzard restrictions.\n"
		.. "Local preview never sends SAY. Raid/Party only never switches to the other group type.", -316)
	label("Only a matching successful player cast with a readable SENT target is announced.\n"
		.. "Arms expire after 2 seconds; in-flight casts after 15 seconds. Secret/missing data,\n"
		.. "failures and interruptions are skipped. No current-target guesses.", -392)
	local preview = CreateFrame("Button", "ForeverMacroManagerAnnouncePreview", panel, "UIPanelButtonTemplate")
	preview:SetSize(180, 26)
	preview:SetPoint("TOPLEFT", panel, "TOPLEFT", 20, -466)
	preview:SetText("Preview template locally")
	preview:SetScript("OnClick", function() save(template); ns.PreviewAnnouncement() end)
	panel:SetScript("OnShow", function()
		enabled:SetChecked(config.enabled)
		fallback:SetChecked(config.sayFallback)
		template:SetText(config.template)
	end)
	local category = Settings.RegisterCanvasLayoutCategory(panel, "Forever Macro Manager")
	Settings.RegisterAddOnCategory(category)
	ns.AnnouncementSettingsCategory = category
end
