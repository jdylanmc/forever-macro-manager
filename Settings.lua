local _, ns = ...
local OUTPUTS = {
	{ "AUTO", "Auto (raid, otherwise party)" },
	{ "RAID", "Raid only" },
	{ "PARTY", "Party only (not raid)" },
	{ "PREVIEW", "Local preview (no chat)" },
}
local views = {}
local listeners = {}

function ns.WatchAnnouncementSettings(listener)
	listeners[#listeners + 1] = listener
end

function ns.AnnouncementSettingsChanged(key)
	ns.ClearAnnouncement()
	for _, view in ipairs(views) do view:Refresh(key) end
	for _, listener in ipairs(listeners) do listener() end
end

function ns.CreateAnnouncementSettings(parent, config, prefix)
	local panel = CreateFrame("Frame", nil, parent)
	panel:Hide()
	local items = {}
	local function label(content)
		local font = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		font:SetJustifyH("LEFT")
		font:SetNonSpaceWrap(true)
		font:SetText(content)
		ns.ThemeText(font, "body")
		items[#items + 1] = { object = font, label = true }
		return font
	end
	local function checkbox(suffix, content, key, onChange)
		local control = CreateFrame("CheckButton", prefix .. suffix, panel, "UICheckButtonTemplate")
		control:SetSize(26, 26)
		local caption = control:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		caption:SetPoint("TOPLEFT", control, "TOPRIGHT", 4, -4)
		caption:SetJustifyH("LEFT")
		caption:SetNonSpaceWrap(true)
		caption:SetText(content)
		ns.ThemeText(caption, "body")
		items[#items + 1] = { object = control, caption = caption }
		control:SetScript("OnClick", function(self)
			if onChange then onChange(key, self:GetChecked() == true)
			else ns.SetAnnouncementSetting(key, self:GetChecked() == true) end
		end)
		return control
	end

	label("Forever Macro Manager — Cast announcements")
	label("Account-wide. Put /fmmannounce <spell> immediately before /cast in a macro.")
	if ns.OpenRecruitmentSettings then
		local recruitment = CreateFrame("Button", prefix .. "Recruitment", panel, "UIPanelButtonTemplate")
		recruitment:SetSize(300, 26)
		recruitment:SetText("Guild Recruitment — edit messages")
		recruitment:SetScript("OnClick", ns.OpenRecruitmentSettings)
		items[#items + 1] = { object = recruitment, maxWidth = 300 }
	end
	local enabled = checkbox("Enabled", "Enable cast announcements", "enabled")
	label("Output")
	local output = CreateFrame("DropdownButton", prefix .. "Output", panel, "WowStyle1DropdownTemplate")
	output:SetSize(300, 26)
	items[#items + 1] = { object = output, maxWidth = 300 }
	output:SetupMenu(function(_, root)
		for _, option in ipairs(OUTPUTS) do
			local value, caption = option[1], option[2]
			root:CreateRadio(caption, function() return config.output == value end, function()
				ns.SetAnnouncementSetting("output", value)
			end)
		end
	end)
	label("Message template — {spell} and {target}; press Enter or leave the field to save.")
	local template = CreateFrame("EditBox", prefix .. "Template", panel, "InputBoxTemplate")
	template:SetSize(520, 28)
	items[#items + 1] = { object = template, inset = 6 }
	template:SetAutoFocus(false)
	template:SetMaxLetters(200)
	template:SetText(config.template)
	local function save(self)
		local value = self:GetText()
		if ns.ValidAnnouncementTemplate(value) then
			if config.template ~= value then
				ns.SetAnnouncementSetting("template", value)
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
	local fallback = checkbox("Say", "Best-effort SAY when no eligible group (off by default)", "sayFallback")
	label("SAY may fail outdoors: event-driven chat can require a hardware action.\n"
		.. "No bypass, delayed send or retry. Group chat is also subject to Blizzard restrictions.\n"
		.. "Local preview never sends SAY. Raid/Party only never switches to the other group type.")
	label("Only a matching successful player cast with a readable SENT target is announced.\n"
		.. "Arms expire after 2 seconds; in-flight casts after 15 seconds. Secret/missing data,\n"
		.. "failures and interruptions are skipped. No current-target guesses.")
	local preview = CreateFrame("Button", prefix .. "Preview", panel, "UIPanelButtonTemplate")
	preview:SetSize(180, 26)
	items[#items + 1] = { object = preview, maxWidth = 180 }
	preview:SetText("Preview template locally")
	preview:SetScript("OnClick", function() save(template); ns.PreviewAnnouncement() end)
	label("Best Food, Best Water, Best Bandage, Food Buffs and Spec Swapping live in Doctor's Titan Extensions.\n"
		.. "Enable both updated addons once to import legacy preferences. Existing macros and saved data are retained.\n"
		.. "Macro Manager alone leaves these helpers unchanged; install Doctor's for dynamic maintenance.")
	if ns.ShowBrokerMenu then
		label("Titan Panel entries")
		label("FMM is Macro Manager's only Titan entry and opens macros/settings.\n"
			.. "Guild Recruitment settings: /fmmrecruit settings.\n"
			.. "Show, hide and position FMM in Titan's plugin/bar configuration.\n"
			.. "Consumable and Spec Swapping entries belong to Doctor's Titan Extensions.")
	end
	function panel:Refresh(key)
		if not key or key == "enabled" then enabled:SetChecked(config.enabled) end
		if not key or key == "sayFallback" then fallback:SetChecked(config.sayFallback) end
		if not key or key == "template" then template:SetText(config.template) end
		if not key or key == "output" then
			for _, option in ipairs(OUTPUTS) do
				if option[1] == config.output then output:OverrideText(option[2]) end
			end
		end
	end
	function panel:Layout(width)
		self:SetWidth(width)
		local y = 0
		for _, item in ipairs(items) do
			local object, inset = item.object, item.inset or 0
			object:ClearAllPoints()
			object:SetPoint("TOPLEFT", self, "TOPLEFT", inset, -y)
			local height = object:GetHeight()
			if item.label then
				object:SetWidth(math.max(1, width))
				height = object:GetStringHeight()
			elseif item.caption then
				item.caption:SetWidth(math.max(1, width - 32))
				height = math.max(height, item.caption:GetStringHeight() + 4)
			else
				object:SetWidth(math.max(1, math.min(item.maxWidth or width, width - inset * 2)))
			end
			y = y + height + 12
		end
		self:SetHeight(y)
	end
	panel:SetScript("OnShow", function() panel:Refresh() end)
	views[#views + 1] = panel
	panel:Refresh()
	return panel
end

function ns.RegisterAnnouncementSettings(config)
	ns.AnnouncementConfig = config
	local panel = CreateFrame("Frame")
	panel:Hide()
	local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", panel, "TOPLEFT", 20, -20)
	scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -32, 20)
	local form = ns.CreateAnnouncementSettings(scroll, config, "ForeverMacroManagerAnnounce")
	scroll:SetScrollChild(form)
	local function layout()
		form:Layout(math.max(1, scroll:GetWidth() > 1 and scroll:GetWidth() or 540))
	end
	scroll:SetScript("OnSizeChanged", layout)
	scroll:HookScript("OnShow", layout)
	layout()
	form:Show()
	panel.OnCommit = form.OnCommit
	ns.TrackTheme(panel, false, layout)
	local category = Settings.RegisterCanvasLayoutCategory(panel, "Forever Macro Manager")
	Settings.RegisterAddOnCategory(category)
	ns.AnnouncementSettingsCategory = category
end
