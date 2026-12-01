local _, ns = ...

local function report(message)
	UIErrorsFrame:AddMessage(message, 1, 0.2, 0.2)
end

local function selectedCharacterMacro(editor)
	local selection = editor:GetSelectedIndex()
	if not selection then return end
	local index = editor:GetMacroDataIndex(selection)
	local limit = Constants.MacroConsts.MAX_ACCOUNT_MACROS
	local _, count = GetNumMacros()
	if index > limit and index <= limit + count then return index end
end

local function blocked(editor)
	if InCombatLockdown() then return "Cannot transfer macros during combat." end
	local index = selectedCharacterMacro(editor)
	if not index then return "Select a character-specific macro first." end
	if MacroPopupFrame and MacroPopupFrame:IsShown() then
		return "Close the name/icon picker before transferring a macro."
	end
	if InClickBindingMode() then return "Finish click-binding mode before transferring a macro." end
	if MacroFrameText:IsInIMECompositionMode() then return "Finish composing text before transferring a macro." end
	local _, _, body = GetMacroInfo(index)
	if MacroFrameText:GetText() ~= body then return "Save or cancel your macro edits before transferring." end
	if GetCursorInfo() then return "Clear the cursor before transferring a macro." end
	local count = GetNumMacros()
	if count >= Constants.MacroConsts.MAX_ACCOUNT_MACROS then return "Shared macro storage is full." end
end

local function requireSafe()
	if InCombatLockdown() then error("Combat started; transfer stopped.", 0) end
	if GetCursorInfo() then error("The cursor is occupied; transfer stopped.", 0) end
end

local function restoreInspection(state)
	local slot = state.inspectionSlot
	if not slot then return end
	local kind = GetCursorInfo()
	if kind then
		if kind ~= "macro" or GetActionInfo(slot) or InCombatLockdown() then
			error("Could not restore an inspected action. Keep the cursor macro and restore its slot before retrying.", 0)
		end
		PlaceAction(slot)
	end
	if GetCursorInfo() or not GetActionInfo(slot) then error("Could not restore an inspected action.", 0) end
	state.inspectionSlot = nil
end

local function actionMacroIndex(slot, state)
	local kind, id, subtype = GetActionInfo(slot)
	if kind ~= "macro" then return end
	if not subtype then return id end
	-- Legacy resolved spell/item payloads are not macro indices. The cursor exposes the real index.
	requireSafe()
	state.inspectionSlot = slot
	PickupAction(slot)
	local cursorKind, macroIndex = GetCursorInfo()
	if cursorKind ~= "macro" then error("Could not identify an action-bar macro.", 0) end
	restoreInspection(state)
	return macroIndex
end

local function macroSlots(index, state)
	local slots = {}
	local function check(slot)
		if actionMacroIndex(slot, state) == index then slots[#slots + 1] = slot end
	end
	-- The gamepad namespace starts after keyboard/mouse storage, including inactive bars.
	local first = C_GamepadUI.GetFirstGamepadActionStorageSlotIndex()
	for slot = 1, first - 1 do check(slot) end
	local slot = first
	while C_GamepadUI.IsValidGamepadActionStorageSlotIndex(slot) do
		check(slot)
		slot = slot + 1
	end
	return slots
end

local function clearOwnedCursor(state)
	restoreInspection(state)
	if not state.cursor then return end
	local kind, id = GetCursorInfo()
	if kind == "macro" and (id == state.source or id == state.destination) then ClearCursor() end
	if not GetCursorInfo() then state.cursor = false end
end

local function replaceSlot(slot, state)
	local source, destination = state.source, state.destination
	requireSafe()
	if actionMacroIndex(slot, state) ~= source then error("An action-bar slot changed; transfer stopped.", 0) end
	local _, previousID, previousSubtype = GetActionInfo(slot)
	state.cursor = true
	PickupMacro(destination)
	local kind, id = GetCursorInfo()
	if kind ~= "macro" or id ~= destination then error("Could not pick up the shared macro.", 0) end
	local actionKind, actionID, actionSubtype = GetActionInfo(slot)
	if actionKind ~= "macro" or actionID ~= previousID or actionSubtype ~= previousSubtype then
		error("An action-bar slot changed; transfer stopped.", 0)
	end
	PlaceAction(slot)
	clearOwnedCursor(state)
	if actionMacroIndex(slot, state) ~= destination then error("Could not update an action-bar slot.", 0) end
end

local function sameMacro(index, name, icon, body)
	local actualName, _, actualBody = GetMacroInfo(index)
	return actualName == name and actualBody == body and C_Macro.GetSelectedMacroIcon(index) == icon
end

local function transferClickBindings(source, destination)
	local profile, changed = {}, false
	for index, binding in ipairs(C_ClickBindings.GetProfileInfo()) do
		local copy = {}
		for key, value in pairs(binding) do copy[key] = value end
		if binding.type == Enum.ClickBindingType.Macro and binding.actionID == source then
			copy.actionID, changed = destination, true
		end
		profile[index] = copy
	end
	if not changed then return end
	requireSafe()
	C_ClickBindings.SetProfileByInfo(profile)
	local actual = C_ClickBindings.GetProfileInfo()
	if #actual ~= #profile then error("Click-binding update could not be verified.", 0) end
	for _, expected in ipairs(profile) do
		local matched = false
		for _, binding in ipairs(actual) do
			if binding.button == expected.button and binding.modifiers == expected.modifiers
				and binding.type == expected.type and binding.actionID == expected.actionID then
				matched = true
				break
			end
		end
		if not matched then error("Click-binding update could not be verified.", 0) end
	end
end

local function transfer(editor, move)
	local message = blocked(editor)
	if message then report(message); return end
	local selectedIndex = editor:GetSelectedIndex()
	local source = selectedCharacterMacro(editor)
	local name, _, body = GetMacroInfo(source)
	local icon = C_Macro.GetSelectedMacroIcon(source)
	local beforeShared, beforeCharacter = GetNumMacros()
	local state = { source = source }
	local ok, failure = pcall(function()
		requireSafe()
		local destination = CreateMacro(name, icon, body, false)
		state.destination = destination
		local shared, character = GetNumMacros()
		if type(destination) ~= "number" or destination < 1
			or destination > Constants.MacroConsts.MAX_ACCOUNT_MACROS
			or shared ~= beforeShared + 1 or character ~= beforeCharacter
			or not sameMacro(destination, name, icon, body) then
			error("Shared macro creation could not be verified.", 0)
		end
		if not move then return end
		local slots = macroSlots(source, state)
		for _, slot in ipairs(slots) do replaceSlot(slot, state) end
		transferClickBindings(source, destination)
		-- Verify every placement before the only destructive step.
		for _, slot in ipairs(slots) do
			if actionMacroIndex(slot, state) ~= destination then error("An action-bar slot changed; transfer stopped.", 0) end
		end
		requireSafe()
		if not sameMacro(source, name, icon, body) or not sameMacro(destination, name, icon, body) then
			error("A transferred macro changed; transfer stopped.", 0)
		end
		DeleteMacro(source)
		local _, remaining = GetNumMacros()
		if remaining ~= beforeCharacter - 1 then error("Source deletion could not be verified.", 0) end
	end)
	local cleared = pcall(clearOwnedCursor, state)
	if not cleared then
		report("Could not restore an action or clear the transfer cursor. Restore any held macro to its slot; check both lists.")
		return
	end
	if not ok then
		-- Retain any created copy: never risk deleting user data during recovery.
		report(tostring(failure) .. " Check both macro lists; any created shared copy is retained.")
		return
	end
	if move then
		editor:Update()
		local selection = beforeCharacter > 1 and math.min(selectedIndex, beforeCharacter - 1) or nil
		editor:SelectMacro(selection, true)
		MacroFrameText:ClearFocus()
	end
	DEFAULT_CHAT_FRAME:AddMessage(move and "Macro moved to Shared; action-bar placements kept."
		or "Macro copied to Shared; the character macro is unchanged.")
end

function ns.AttachMacroTransfer(editor)
	-- Only attach to the native mixin, not an incomplete editor replacement.
	if not editor.GetMacroDataIndex or not editor.UpdateButtons then return end
	local buttons = {}
	local function refresh()
		local shown = selectedCharacterMacro(editor) ~= nil
		for _, button in ipairs(buttons) do button:SetShown(shown) end
	end
	for index, label in ipairs({ "Copy to Shared", "Move to Shared" }) do
		local button = CreateFrame("Button", "ForeverMacroManagerTransfer" .. index, editor, "UIPanelButtonTemplate")
		button:SetSize(148, 22)
		button:SetPoint("TOPLEFT", 12 + (index - 1) * 156, -388)
		button:SetText(label)
		button:SetScript("OnClick", function() transfer(editor, index == 2) end)
		button:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(label)
			GameTooltip:AddLine(blocked(editor) or (index == 2
				and "Create a shared macro, keep its action-bar placements, then remove the character original."
				or "Create a shared macro without changing the character original or its action bars."), 1, 1, 1, true)
			GameTooltip:Show()
		end)
		button:SetScript("OnLeave", function() GameTooltip:Hide() end)
		buttons[#buttons + 1] = button
	end
	-- One extra row below the native text area; native bottom-anchored controls move with the window.
	editor:SetHeight(editor:GetHeight() + 28)
	hooksecurefunc(editor, "UpdateButtons", refresh)
	editor:HookScript("OnShow", refresh)
	refresh()
end
