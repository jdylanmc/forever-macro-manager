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
	local smart, smartControls, smartStatus
	if ns.InitializeSmartConsumables then
		smart = ns.InitializeSmartConsumables()
		smartControls = {}
		label("Smart Consumables — Shared macros")
		label("Click or drag Food/Water/Bandage onto a Blizzard action bar. Creates or reuses one Shared macro per helper, never character slots.\n"
			.. "You can also save /fmm-smart-tooltip then /fmm-best-food, /fmm-best-water or /fmm-best-bandage in a Shared macro.")
		local function check(suffix, caption, key)
			smartControls[key] = checkbox("Smart" .. suffix, caption, key, ns.SetSmartConsumableSetting)
		end
		local function dropdown(suffix, caption, key, options)
			label(caption)
			local control = CreateFrame("DropdownButton", prefix .. "Smart" .. suffix, panel, "WowStyle1DropdownTemplate")
			control:SetSize(340, 26)
			items[#items + 1] = { object = control, maxWidth = 340 }
			control:SetupMenu(function(_, root)
				for _, option in ipairs(options) do
					local value, title = option[1], option[2]
					root:CreateRadio(title, function() return smart[key] == value end, function()
						ns.SetSmartConsumableSetting(key, value)
					end)
				end
			end)
			smartControls[key] = { control = control, options = options }
		end
		check("Enabled", "Enable Smart Food / Water", "enabled")
		check("FoodEnabled", "Enable Best Food", "foodEnabled")
		check("WaterEnabled", "Enable Best Water", "waterEnabled")
		local priorities = { { "CONJURED", "Conjured first, then strongest" }, { "RESTORATION", "Highest total restoration first" } }
		dropdown("FoodPriority", "Food priority", "foodPriority", priorities)
		dropdown("WaterPriority", "Water priority", "waterPriority", priorities)
		check("BuffFood", "Include buff foods (may spend valuable buffs)", "buffFood")
		local foodChoices = CreateFrame("Button", prefix .. "SmartFoodChoices", panel, "UIPanelButtonTemplate")
		foodChoices:SetSize(340, 28)
		foodChoices:SetText("Best Food — choose additional foods")
		foodChoices:SetScript("OnClick", function(self) ns.ShowFoodChoiceMenu(self) end)
		items[#items + 1] = { object = foodChoices, maxWidth = 340 }
		label("Add multiple supported restorative foods from bags, including individual buff foods even when excluded globally.\n"
			.. "Automatic choices and ranking stay active. Saved absent choices can be unchecked in the same menu.")
		dropdown("Combined", "Combined health/mana items", "combined", {
			{ "BOTH", "Eligible for food and water" }, { "FOOD", "Food only" },
			{ "WATER", "Water only" }, { "NEITHER", "Exclude combined items" },
		})
		local icons = { { "AUTO", "Automatic: selected item's icon" }, { "MACRO", "Custom: native macro picker choice" } }
		dropdown("FoodIcon", "Food icon", "foodIcon", icons)
		dropdown("WaterIcon", "Water icon", "waterIcon", icons)
		label("Best Bandage — independent of Food / Water; outside combat only")
		check("BandageEnabled", "Enable Best Bandage", "bandageEnabled")
		dropdown("BandageTarget", "Bandage target (native conditions at click)", "bandageTarget", {
			{ "SELF", "Always self" }, { "TARGET", "Living friendly target, otherwise self" },
		})
		dropdown("BandageIcon", "Bandage macro icon", "bandageIcon", icons)
		label("For Custom icons, select the Shared macro in /macro, then Edit and choose an icon in the native picker.\n"
			.. "Keep /fmm-smart-tooltip for matching item counts/tooltips; legacy resolved actions need unique macro names.")
		for _, kind in ipairs({ "food", "water", "bandage" }) do
			local button = CreateFrame("Button", prefix .. "Smart" .. kind, panel, "UIPanelButtonTemplate")
			button:SetSize(300, 30)
			button:SetText(({ food = "Best Food", water = "Best Water", bandage = "Best Bandage" })[kind] .. " — drag/click")
			button:RegisterForDrag("LeftButton")
			local function pickup() ns.PickupSmartConsumable(kind) end
			button:SetScript("OnDragStart", pickup)
			button:SetScript("OnClick", pickup)
			button.Icon = button:CreateTexture(nil, "ARTWORK")
			button.Icon:SetSize(24, 24)
			button.Icon:SetPoint("LEFT", button, "LEFT", 4, 0)
			button.Count = button:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
			button.Count:SetPoint("BOTTOMRIGHT", button.Icon, "BOTTOMRIGHT", 0, 0)
			items[#items + 1] = { object = button, maxWidth = 300 }
			smartControls[kind] = button
		end
		label("Only supported, carried, usable items at your level are selected. Highest total health/mana wins within the chosen policy;\n"
			.. "ties prefer conjured, then lower item ID. Combined exclusions still apply; only individually chosen foods bypass buff exclusion.")
		label("Bandages: highest supported total healing, then lower item ID; unlocked carried units only, at your First Aid rank.\n"
			.. "Default target is self. Target mode falls back for absent, hostile or dead targets, not range/cooldown failures.\n"
			.. "Cooldown and Recently Bandaged remain native checks. Unsupported bandages are skipped and listed below.")
		label("Disable removes only unchanged addon-owned generated actions, outside combat. Combat and unsaved editor/picker work defer maintenance.\n"
			.. "Generated actions include [nocombat]. Do not edit the #fmm-sc/#fmm-end block; edited/copied blocks are preserved with a warning.\n"
			.. "Press refreshes the saved macro, never directly uses an item. A changed item may require a second press: live engine timing is not proven.")
		smartStatus = label("")
		ns.WatchSmartConsumables(function()
			panel:Refresh("smart")
			if panel:GetWidth() > 0 then panel:Layout(panel:GetWidth()) end
		end)
	end
	if ns.ShowBrokerMenu then
		label("Titan Panel entries")
		label("FMM opens macros/settings. FMM Food and FMM Water show selected-item icons and counts.\n"
			.. "Show, hide and position each independently in Titan's plugin/bar configuration; hiding one does not disable another.\n"
			.. "Click a whole consumable entry outside combat to consume; hover for its native item tooltip. Right-click for settings.\n"
			.. "Combat hides consume targets. Other LibDataBroker displays provide status and settings only.")
	end
	local specControls, specStatus
	if ns.InitializeSpecGear then
		specControls = {}
		label("Spec / Gear — this character")
		label("Use the independent Spec / Gear Titan entry or /fmm-spec-swap to toggle Primary / Secondary.\n"
			.. "Choose existing native equipment sets below. Spec only is the default; manual talent changes never equip gear.")
		for index = 1, 2 do
			local groupIndex = index
			label(ns.SpecGearGroupName(index))
			local control = CreateFrame("DropdownButton", prefix .. "SpecGear" .. index, panel, "WowStyle1DropdownTemplate")
			control:SetSize(340, 26)
			items[#items + 1] = { object = control, maxWidth = 340 }
			control:SetupMenu(function(_, root)
				local state = ns.SpecGearSnapshot()
				root:CreateRadio("Spec only (no gear change)", function() return state.mappings[groupIndex] == nil end,
					function() ns.SetSpecGearMapping(groupIndex, nil) end)
				for _, set in ipairs(state.sets or {}) do
					local id = set.id
					root:CreateRadio(set.name, function() return state.mappings[groupIndex] == id end,
						function() ns.SetSpecGearMapping(groupIndex, id) end)
				end
				if not state.sets then root:CreateTitle("Native equipment sets unavailable.") end
			end)
			specControls[index] = control
		end
		specStatus = label("")
		ns.WatchSpecGear(function()
			panel:Refresh("specGear")
			if panel:GetWidth() > 0 then panel:Layout(panel:GetWidth()) end
		end)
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
		if smart and (not key or key == "smart") then
			for setting, control in pairs(smartControls) do
				if control.options then
					for _, option in ipairs(control.options) do
						if option[1] == smart[setting] then control.control:OverrideText(option[2]) end
					end
				elseif setting == "food" or setting == "water" or setting == "bandage" then
					local icon, count = ns.SmartConsumableEntryVisual(setting)
					control.Icon:SetTexture(icon)
					control.Count:SetText(count)
				else control:SetChecked(smart[setting]) end
			end
			smartStatus:SetText(ns.SmartConsumableState())
		end
		if specControls and (not key or key == "specGear") then
			local state = ns.SpecGearSnapshot()
			for index, control in ipairs(specControls) do
				local id = state.mappings[index]
				local caption = id ~= nil and "Mapped set deleted / unavailable" or "Spec only (no gear change)"
				for _, set in ipairs(state.sets or {}) do if set.id == id then caption = set.name end end
				control:OverrideText(caption)
			end
			specStatus:SetText(ns.SpecGearGroupName(state.group) .. " — " .. state.gear
				.. (state.pending and "\nSwitch pending; mappings locked." or "")
				.. (state.status and ("\n" .. state.status) or ""))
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
