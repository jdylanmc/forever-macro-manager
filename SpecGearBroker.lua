local _, ns = ...
local events = CreateFrame("Frame")
local object

local function tooltip(tip)
	local state = ns.SpecGearSnapshot()
	tip:AddLine("Spec / Gear")
	tip:AddLine(ns.SpecGearGroupName(state.group) .. " — " .. state.gear, 1, 1, 1, true)
	tip:AddLine("Left-click: toggle Primary / Secondary. Right-click: character gear mappings.", 1, 1, 1, true)
	tip:AddLine("Only this toggle equips mapped gear. Manual talent changes never do.", 1, 1, 1, true)
	if state.pending then tip:AddLine("Switch pending.", 1, 1, 1) end
	if state.status then tip:AddLine(state.status, 1, 1, 1, true) end
end

local function menu(_, root)
	local state = ns.SpecGearSnapshot()
	root:CreateTitle("Spec / Gear — this character")
	for index = 1, 2 do
		local groupIndex = index
		local row = root:CreateButton(ns.SpecGearGroupName(index))
		row:CreateRadio("Spec only (no gear change)", function() return state.mappings[groupIndex] == nil end,
			function() ns.SetSpecGearMapping(groupIndex, nil) end)
		for _, set in ipairs(state.sets or {}) do
			local id = set.id
			row:CreateRadio(set.name, function() return state.mappings[groupIndex] == id end,
				function() ns.SetSpecGearMapping(groupIndex, id) end)
		end
		local mapped = state.mappings[index]
		if mapped ~= nil then
			local found = false
			for _, set in ipairs(state.sets or {}) do if set.id == mapped then found = true end end
			if not found then row:CreateTitle("Mapped set deleted / unavailable; choose another or Spec only.") end
		end
	end
	if not state.sets then root:CreateTitle("Native equipment sets unavailable.") end
	if state.pending then root:CreateTitle("Switch pending; mappings cannot change yet.") end
end

function ns.ShowSpecGearMenu(frame)
	MenuUtil.CreateContextMenu(frame, menu)
end

local function project()
	if not object then return end
	local state = ns.SpecGearSnapshot()
	object.text = ns.SpecGearGroupName(state.group) .. " — " .. state.gear .. (state.pending and " (pending)" or "")
end

local function register()
	if not object and LibStub then
		local broker = LibStub("LibDataBroker-1.1", true)
		if broker then
			object = broker:GetDataObjectByName("ForeverMacroManagerSpecGear")
				or broker:NewDataObject("ForeverMacroManagerSpecGear", {
					type = "data source", label = "Spec / Gear", icon = 136243,
					OnTooltipShow = tooltip,
					OnClick = function(frame, button)
						if button == "LeftButton" then ns.ToggleSpecGear()
						elseif button == "RightButton" then ns.ShowSpecGearMenu(frame) end
					end,
				})
		end
	end
	project()
end

ns.WatchSpecGear(project)
for _, event in ipairs({ "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD" }) do events:RegisterEvent(event) end
events:SetScript("OnEvent", register)
