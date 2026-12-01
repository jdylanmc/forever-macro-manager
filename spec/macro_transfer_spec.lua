local Wow = require("spec.support.wow")

local function setup()
	local world = Wow.new()
	local editor = world:editor(true)
	local env = world.env
	local shared = { { name = "Z existing", icon = 90, body = "/say existing" } }
	local source = { name = "A transfer", icon = 134400, body = "#showtooltip\n/cast Charge" }
	local other = { name = "B other", icon = 91, body = "/say other" }
	local character = { source, other }
	local actions = { [1] = source, [73] = source, [180] = source, [220] = source, [4] = other,
		[5] = { kind = "spell", id = 100 }, [6] = shared[1] }
	local keybindings = { ["1"] = "ACTIONBUTTON1", ["SHIFT-4"] = "MULTIACTIONBAR1BUTTON1" }
	local cursor
	local clickBindings = {
		{ type = 2, macro = source, button = "LeftButton", modifiers = 1 },
		{ type = 2, macro = other, button = "RightButton", modifiers = 2 },
		{ type = 1, actionID = 100, button = "MiddleButton", modifiers = 0 },
	}
	local function macro(index)
		return index > 120 and character[index - 120] or shared[index]
	end
	local function indexOf(object)
		for i, value in ipairs(shared) do if value == object then return i end end
		for i, value in ipairs(character) do if value == object then return 120 + i end end
	end
	env.Constants = { MacroConsts = { MAX_ACCOUNT_MACROS = 120, MAX_CHARACTER_MACROS = 30 } }
	env.GetNumMacros = function() return #shared, #character end
	env.GetMacroInfo = function(index)
		local value = macro(index)
		if value then return value.name, 999, value.body end -- Resolved icon differs from chosen question mark.
	end
	env.C_Macro = { GetSelectedMacroIcon = function(index) return macro(index) and macro(index).icon end }
	env.Enum.ClickBindingType = { Macro = 2 }
	env.C_ClickBindings = {
		GetProfileInfo = function()
			local result = {}
			for i, binding in ipairs(clickBindings) do
				result[i] = { type = binding.type, actionID = binding.macro and indexOf(binding.macro) or binding.actionID,
					button = binding.button, modifiers = binding.modifiers }
			end
			return result
		end,
		SetProfileByInfo = function(profile)
			if world.bindingError then error("native binding rejected") end
			if world.bindingNoop then return end
			clickBindings = {}
			for i, binding in ipairs(profile) do
				clickBindings[i] = { type = binding.type, actionID = binding.actionID,
					macro = binding.type == 2 and macro(binding.actionID) or nil,
					button = binding.button, modifiers = binding.modifiers }
			end
		end,
	}
	env.InClickBindingMode = function() return world.bindingMode or false end
	env.GetCursorInfo = function() if cursor then return cursor.kind, cursor.id end end
	env.ClearCursor = function() cursor = nil end
	env.C_GamepadUI = {
		GetFirstGamepadActionStorageSlotIndex = function() return 217 end,
		IsValidGamepadActionStorageSlotIndex = function(slot) return slot >= 217 and slot <= 300 end,
	}
	env.GetActionInfo = function(slot)
		local value = actions[slot]
		if value then
			if value.kind then return value.kind, value.id end
			if world.resolvedActions then return "macro", 100, "spell" end
			return "macro", indexOf(value)
		end
	end
	function editor:GetMacroDataIndex(index) return self.macroBase + index end
	function editor:UpdateButtons() end
	function editor:Update() self:UpdateButtons() end
	function editor:SelectMacro(index)
		if not index or index > #character then index = #character > 0 and 1 or nil end
		self.selectedIndex = index
		if index then env.MacroFrameText:SetText(character[index].body) end
		self:UpdateButtons()
	end
	local function update()
		editor:Update()
		editor:SelectMacro(editor.selectedIndex)
	end
	env.CreateMacro = function(name, icon, body, perCharacter)
		assert.is_false(perCharacter)
		world.createCalls = (world.createCalls or 0) + 1
		if world.createError then error("native create rejected") end
		if world.createNil then return end
		local created = { name = name, icon = icon, body = body }
		shared[#shared + 1] = created
		table.sort(shared, function(a, b) return a.name < b.name end)
		update() -- UPDATE_MACROS is synchronous.
		if world.afterCreate then world.afterCreate() end
		return indexOf(created)
	end
	env.PickupMacro = function(index)
		world.pickups = (world.pickups or 0) + 1
		if world.pickupError then error("native pickup rejected") end
		cursor = { kind = "macro", id = index }
		world.placingTransfer = true
	end
	env.PickupAction = function(slot)
		if world.inspectError then error("native action pickup rejected") end
		local action = actions[slot]
		actions[slot] = nil
		cursor = action and { kind = "macro", id = indexOf(action) } or nil
		world.placingTransfer = false
	end
	env.PlaceAction = function(slot)
		world.placements = (world.placements or 0) + 1
		if world.inspectPlaceFailure and not world.placingTransfer then
			world.inspectPlaceFailure = false
			error("native inspection restore rejected once")
		end
		if world.failSlot == slot and world.placingTransfer then error("native placement rejected") end
		local previous = actions[slot]
		actions[slot] = macro(cursor.id)
		cursor = previous and { kind = previous.kind or "macro", id = previous.id or indexOf(previous) } or nil
	end
	env.DeleteMacro = function(index)
		world.deleteCalls = (world.deleteCalls or 0) + 1
		if world.deleteError then error("native deletion rejected") end
		if world.deleteNoop then return end
		local deleted = table.remove(character, index - 120)
		for slot, value in pairs(actions) do if value == deleted then actions[slot] = nil end end
		update()
	end
	editor.macroBase = 120
	editor:SelectMacro(1)
	for line in io.lines("ForeverMacroManager.toc") do
		if line:match("%.lua$") then world:load(line) end
	end
	return {
		world = world, editor = editor, env = env, shared = shared, character = character,
		source = source, other = other, actions = actions, keybindings = keybindings,
		copy = world.named.ForeverMacroManagerTransfer1, move = world.named.ForeverMacroManagerTransfer2,
		cursor = function(value) cursor = value end,
	}
end

describe("native character to shared transfer", function()
	it("copies the selected macro's chosen icon and saved text without changing actions or key bindings", function()
		local t = setup()
		local existing = t.shared[1]
		t.copy:Click()
		assert.same({ name = "A transfer", icon = 134400, body = "#showtooltip\n/cast Charge" }, t.shared[1])
		assert.equals(existing, t.shared[2])
		assert.equals(t.source, t.character[1])
		assert.equals(t.source, t.actions[1])
		assert.equals(t.source, t.actions[220])
		assert.equals("ACTIONBUTTON1", t.keybindings["1"])
		assert.equals(1, t.editor:GetSelectedIndex())
		assert.is_nil(t.world.pickups)
		assert.is_nil(t.world.deleteCalls)
		assert.equals(0, #t.world.errors)
		assert.equals(121, t.env.C_ClickBindings.GetProfileInfo()[1].actionID)
	end)

	it("moves every placement including inactive stance and gamepad storage before deleting the original", function()
		local t = setup()
		local existing = t.shared[1]
		t.move:Click()
		for _, slot in ipairs({ 1, 73, 180, 220 }) do assert.equals(t.shared[1], t.actions[slot]) end
		assert.equals(t.other, t.actions[4])
		assert.same({ kind = "spell", id = 100 }, t.actions[5])
		assert.equals(existing, t.actions[6])
		assert.equals(existing, t.shared[2])
		assert.same({ t.other }, t.character)
		assert.equals("ACTIONBUTTON1", t.keybindings["1"])
		assert.equals("MULTIACTIONBAR1BUTTON1", t.keybindings["SHIFT-4"])
		assert.is_nil(t.env.GetCursorInfo())
		assert.equals(1, t.editor:GetSelectedIndex())
		assert.equals(0, #t.world.errors)
		assert.same({
			{ type = 2, actionID = 1, button = "LeftButton", modifiers = 1 },
			{ type = 2, actionID = 121, button = "RightButton", modifiers = 2 },
			{ type = 1, actionID = 100, button = "MiddleButton", modifiers = 0 },
		}, t.env.C_ClickBindings.GetProfileInfo())
	end)

	it("uses native data indices for a non-first selection", function()
		local t = setup()
		t.editor:SelectMacro(2)
		t.move:Click()
		assert.equals("B other", t.shared[1].name)
		assert.same({ t.source }, t.character)
		assert.equals(t.shared[1], t.actions[4])
		assert.equals(t.source, t.actions[1])
		assert.equals(0, #t.world.errors)
	end)

	it("selects the preceding character macro after moving the last of several entries", function()
		local t = setup()
		t.character[3] = { name = "C last", icon = 92, body = "/say last" }
		t.editor:SelectMacro(3)
		t.move:Click()
		assert.equals(2, t.editor:GetSelectedIndex())
		assert.equals(t.other.body, t.env.MacroFrameText:GetText())
		assert.equals(t.source, t.actions[1])
		assert.equals(0, #t.world.errors)
	end)

	it("resolves legacy action spell/item IDs through the cursor without mistaking unrelated macros for the source", function()
		local t = setup()
		t.world.resolvedActions = true
		local existing = t.shared[1]
		t.move:Click()
		for _, slot in ipairs({ 1, 73, 180, 220 }) do assert.equals(t.shared[1], t.actions[slot]) end
		assert.equals(t.other, t.actions[4])
		assert.equals(existing, t.actions[6])
		assert.is_nil(t.env.GetCursorInfo())
		assert.equals(0, #t.world.errors)
	end)

	it("restores an inspected action when its first native placement attempt fails", function()
		local t = setup()
		t.world.resolvedActions, t.world.inspectPlaceFailure = true, true
		t.move:Click()
		assert.equals(t.source, t.actions[1])
		assert.equals(t.other, t.actions[4])
		assert.equals(t.source, t.character[1])
		assert.is_nil(t.env.GetCursorInfo())
		assert.is_nil(t.world.deleteCalls)
		assert.equals(1, #t.world.errors)
	end)

	it("creates a distinct duplicate name without overwriting an existing shared macro", function()
		local t = setup()
		local existing = t.shared[1]
		existing.name = t.source.name
		t.copy:Click()
		assert.equals(2, #t.shared)
		assert.equals("/say existing", existing.body)
		assert.equals(90, existing.icon)
		assert.equals(t.source, t.character[1])
		assert.equals(0, #t.world.errors)
	end)

	it("clears native selection after moving the last character macro", function()
		local t = setup()
		table.remove(t.character, 2)
		t.env.C_ClickBindings.SetProfileByInfo({})
		t.editor:SelectMacro(1)
		t.move:Click()
		assert.equals("A transfer", t.shared[1].name)
		assert.equals(0, #t.character)
		assert.is_nil(t.editor:GetSelectedIndex())
		assert.is_false(t.move:IsShown())
	end)

	it("requires an explicit native save or cancel without touching the draft or selection", function()
		local t = setup()
		t.env.MacroFrameText:SetText("/say pending")
		t.env.MacroFrameText:SetCursorPosition(5)
		t.move:Click()
		assert.matches("Save or cancel", t.world.errors[1])
		assert.equals("/say pending", t.env.MacroFrameText:GetText())
		assert.equals(5, t.env.MacroFrameText:GetCursorPosition())
		assert.equals("#showtooltip\n/cast Charge", t.source.body)
		assert.is_nil(t.world.createCalls)
	end)

	it("hides transfer controls for shared/no selection and retains themed native button behavior", function()
		local t = setup()
		assert.equals(452, t.editor:GetHeight())
		assert.is_true(t.move:IsShown())
		t.editor.macroBase = 0
		t.editor:UpdateButtons()
		assert.is_false(t.copy:IsShown())
		assert.is_false(t.move:IsShown())
		t.editor.macroBase = 120
		t.editor:UpdateButtons()
		assert.is_true(t.copy:IsShown())

		local entry
		local hub = { Follows = function() return true end, Theme = function() return "TEST" end,
			Color = function() end, Sync = function() end }
		t.env.LibForeverThemes = {
			MINOR = 13, THEMES = { CLASSIC = {}, TEST = {} }, Hub = function() return hub end,
			Register = function(_, value) entry = value end, ValidColor = function() end,
			Back = function() end, Tint = function() end, Accent = function() return { 1, 0.3, 0.2, 1 } end,
			Rim = function() end, LatinClient = function() return false end,
		}
		local nativeClick = t.copy.scripts.OnClick
		t.copy.normalTexture = t.copy:CreateTexture(nil, "BORDER")
		t.world.namespace.RegisterTheme()
		assert.same({ 1, 0.3, 0.2, 1 }, t.copy.normalTexture.tint)
		entry.Switch("CLASSIC")
		assert.same({ 1, 1, 1, 1 }, t.copy.normalTexture.tint)
		assert.equals(nativeClick, t.copy.scripts.OnClick)
		t.copy:Click()
		assert.equals(2, #t.shared)
	end)

	it("never clears an unrelated cursor payload arriving during native creation", function()
		local t = setup()
		t.world.afterCreate = function() t.cursor({ kind = "item", id = 42 }) end
		t.move:Click()
		assert.same({ "item", 42 }, { t.env.GetCursorInfo() })
		assert.equals(t.source, t.character[1])
		assert.is_nil(t.world.deleteCalls)
		assert.equals(1, #t.world.errors)
	end)

	it("does not delete the source if native creation produced a mismatched copy", function()
		local t = setup()
		t.world.afterCreate = function() t.shared[1].body = "truncated" end
		t.move:Click()
		assert.equals(t.source, t.character[1])
		assert.equals(t.source, t.actions[1])
		assert.is_nil(t.world.deleteCalls)
		assert.matches("creation could not be verified", t.world.errors[1])
	end)

	for _, mode in ipairs({ "combat", "full", "popup", "binding", "cursor", "selection" }) do
		it("rejects " .. mode .. " before any macro or action mutation", function()
			local t = setup()
			if mode == "combat" then t.world.combat = true
			elseif mode == "full" then
				for i = 2, 120 do t.shared[i] = { name = "Shared " .. i, icon = i, body = "" } end
			elseif mode == "popup" then t.env.MacroPopupFrame:Show()
			elseif mode == "binding" then t.world.bindingMode = true
			elseif mode == "cursor" then t.cursor({ kind = "item", id = 42 })
			else t.editor.selectedIndex = nil end
			t.move:Click()
			assert.equals(1, #t.world.errors)
			assert.is_nil(t.world.createCalls)
			assert.is_nil(t.world.pickups)
			assert.is_nil(t.world.deleteCalls)
			assert.equals(t.source, t.character[1])
			assert.equals(t.source, t.actions[1])
			if mode == "cursor" then
				assert.same({ "item", 42 }, { t.env.GetCursorInfo() })
			end
		end)
	end

	for _, mode in ipairs({ "createError", "createNil", "pickupError", "failSlot", "bindingError",
		"bindingNoop", "deleteError", "deleteNoop", "combatAfterCreate" }) do
		it("keeps the original and reports " .. mode .. " rather than silently losing it", function()
			local t = setup()
			if mode == "failSlot" then t.world.failSlot = 73
			elseif mode == "combatAfterCreate" then t.world.afterCreate = function() t.world.combat = true end
			else t.world[mode] = true end
			t.move:Click()
			assert.equals(t.source, t.character[1])
			assert.equals(t.other, t.actions[4])
			assert.same({ kind = "spell", id = 100 }, t.actions[5])
			assert.equals(1, #t.world.errors)
			assert.is_nil(t.env.GetCursorInfo())
			if mode ~= "deleteError" and mode ~= "deleteNoop" then assert.is_nil(t.world.deleteCalls) end
		end)
	end
end)
