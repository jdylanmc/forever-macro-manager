local Wow = require("spec.support.wow")

local CAT = "#showtooltip Prowl\n/dismount\n/cast [noform:3] Cat Form\n/cast [form:3,nostealth,nocombat] Prowl"
local EUREKA = [[#showtooltip Heroic Strike
/run SetCVar("Sound_EnableErrorSpeech",0)if FMMET then FMMET:Cancel()end FMMET=C_Timer.NewTimer(1,function()SetCVar("Sound_EnableErrorSpeech",1)end)
/startattack
/cast Eureka!
/cast Heroic Strike]]

local function loadLibrary(class)
	local world = Wow.new()
	world.playerClassID = class or "DRUID"
	world:editor(true)
	for line in io.lines("ForeverMacroManager.toc") do
		if line:match("%.lua$") then world:load(line) end
	end
	world:event("ADDON_LOADED", "ForeverMacroManager")
	return world
end

local function button(world, label, title)
	for _, frame in ipairs(world.frames) do
		if frame.kind == "Button" and frame:IsVisible() and frame:GetText() == label then
			if not title then return frame end
			for _, child in ipairs(frame.parent.children) do
				if child.kind == "FontString" and child:GetText() == title then return frame end
			end
		end
	end
	error("Missing control: " .. label .. " / " .. (title or ""))
end

local function visibleText(world, text)
	for _, frame in ipairs(world.frames) do
		if frame.kind == "FontString" and frame:IsVisible() and frame:GetText() == text then return true end
	end
	return false
end

local function controls(world)
	local selector, scroll
	for _, frame in ipairs(world:panel().children) do
		if frame.kind == "DropdownButton" then selector = frame end
		if frame.kind == "ScrollFrame" then scroll = frame end
	end
	return selector, scroll
end

local function countButtons(world, label)
	local count = 0
	for _, frame in ipairs(world.frames) do
		if frame.kind == "Button" and frame:IsVisible() and frame:GetText() == label then count = count + 1 end
	end
	return count
end

describe("tabbed macro library", function()
	it("shows four tabs and keeps addon cards and help out of the native reference", function()
		local world = loadLibrary()
		local labels = {}
		for _, frame in ipairs(world:panel().children) do
			if frame.kind == "Button" then labels[#labels + 1] = frame:GetText() end
		end
		assert.same({ "General", "Class Specific", "Professions", "Custom" }, labels)
		assert.is_false(controls(world):IsVisible())
		assert.is_true(visibleText(world, "/cast Spell Name"))
		assert.is_false(visibleText(world, "Dismount, Cat Form and Prowl"))
		assert.is_false(visibleText(world, "Alchemy"))
		assert.is_false(visibleText(world, "/fmmannounce Spell Name"))
		assert.equals(0, countButtons(world, "Add macro"))
		button(world, "+", "[help,nodead]"):Click()
		assert.equals("[help,nodead]", world.env.MacroFrameText:GetText())
	end)

	it("defaults to the player's class and offers every class without cross-class cards", function()
		local world = loadLibrary("ROGUE")
		button(world, "Class Specific"):Click()
		local selector = controls(world)
		assert.is_true(selector:IsVisible())
		assert.equals(9, #selector.menu)
		assert.is_true(selector.menu[6].selected())
		assert.equals(83, countButtons(world, "Add macro"))
		assert.is_false(visibleText(world, "Dismount, Cat Form and Prowl"))
		selector.menu[1].action()
		assert.is_true(selector.menu[1].selected())
		assert.is_false(selector.menu[6].selected())
		assert.equals(78, countButtons(world, "Add macro"))
		assert.is_true(visibleText(world, "Dismount, Cat Form and Prowl"))
		assert.is_false(visibleText(world, "/cast Spell Name"))
		button(world, "General"):Click()
		button(world, "Class Specific"):Click()
		assert.is_true(selector.menu[1].selected())
	end)

	it("groups every profession and Camping with whole-macro and individual-line controls", function()
		local world = loadLibrary()
		button(world, "Professions"):Click()
		assert.is_false(controls(world):IsVisible())
		for _, title in ipairs({ "Alchemy", "Blacksmithing", "Enchanting", "Engineering",
			"Herbalism", "Leatherworking", "Mining", "Skinning", "Tailoring", "Cooking", "First Aid", "Fishing", "Camping" }) do
			assert.is_true(visibleText(world, title), title)
		end
		assert.is_false(visibleText(world, "Dismount, Cat Form and Prowl"))
		button(world, "Add macro", "Open Alchemy"):Click()
		assert.equals("#showtooltip Alchemy\n/cast Alchemy", world.env.MacroFrameText:GetText())
		world.env.MacroFrameText:SetText("")
		button(world, "+", "/cast Alchemy"):Click()
		assert.equals("/cast Alchemy", world.env.MacroFrameText:GetText())
	end)

	it("keeps all 730 imported class entries in their original tab without addon cards", function()
		local world = loadLibrary()
		button(world, "Class Specific"):Click()
		local selector = controls(world)
		for index, count in ipairs({ 78, 85, 83, 80, 81, 83, 78, 82, 80 }) do
			selector.menu[index].action()
			assert.equals(count, countButtons(world, "Add macro"), selector.menu[index].label)
			assert.is_false(visibleText(world, "Party control notice"))
			assert.is_false(visibleText(world, "Eureka! + Heroic Strike"))
		end
	end)

	it("groups original examples and addon help in Custom, sharing the class choice", function()
		local world = loadLibrary()
		assert.is_false(visibleText(world, "Party control notice"))
		button(world, "Class Specific"):Click()
		assert.is_false(visibleText(world, "Party control notice"))
		assert.is_false(visibleText(world, "Bear stun preparation"))
		button(world, "Professions"):Click()
		assert.is_false(visibleText(world, "Party control notice"))
		assert.is_false(visibleText(world, "Build a fire or sit"))
		button(world, "Custom"):Click()
		assert.is_true(visibleText(world, "General examples"))
		assert.is_true(visibleText(world, "Druid examples"))
		assert.is_true(visibleText(world, "Party control notice"))
		assert.is_true(visibleText(world, "Bear stun preparation"))
		assert.is_true(visibleText(world, "Build a fire or sit"))
		assert.is_true(visibleText(world, "/fmmannounce Spell Name"))
		assert.is_false(visibleText(world, "/cast Spell Name"))
		assert.equals(40, countButtons(world, "Add macro"))
		controls(world).menu[9].action()
		assert.is_false(visibleText(world, "Bear stun preparation"))
		assert.is_true(visibleText(world, "Eureka! + Heroic Strike"))
		button(world, "Class Specific"):Click()
		assert.is_true(controls(world).menu[9].selected())
		assert.equals(80, countButtons(world, "Add macro"))
	end)

	it("inserts the guarded literal focus-follow macro and its individual lines natively", function()
		local world = loadLibrary()
		local edit = world.env.MacroFrameText
		local body = "#showtooltip\n/stopmacro [@focus,noexists][@focus,nohelp][@focus,dead]\n/follow focus"
		button(world, "Custom"):Click()
		button(world, "Add macro", "Follow a chosen ally"):Click()
		assert.equals(body, edit:GetText())
		assert.equals(1, edit.insertCalls)
		for _, line in ipairs({ "/stopmacro [@focus,noexists][@focus,nohelp][@focus,dead]", "/follow focus" }) do
			edit:SetText("a OLD b")
			edit:HighlightText(2, 5)
			button(world, "+", line):Click()
			assert.equals("a " .. line .. " b", edit:GetText())
			assert.equals(2 + #line, edit:GetCursorPosition())
			assert.is_nil(edit.selectionStart)
		end
		assert.equals(3, edit.insertCalls)
		assert.equals(0, #world.errors)
	end)

	it("inserts non-cancelling feral re-shifts as a full card and a selectable cast line", function()
		local world = loadLibrary("DRUID")
		local edit = world.env.MacroFrameText
		local options = "[form:3] !Cat Form; [form:1] !Dire Bear Form"
		button(world, "Custom"):Click()
		button(world, "Add macro", "Deliberate feral re-shift"):Click()
		assert.equals("#showtooltip " .. options .. "\n/cast " .. options, edit:GetText())
		assert.equals(1, edit.insertCalls)
		edit:SetText("a OLD b")
		edit:HighlightText(2, 5)
		button(world, "+", "/cast " .. options):Click()
		assert.equals("a /cast " .. options .. " b", edit:GetText())
		assert.equals(8 + #options, edit:GetCursorPosition())
		assert.is_nil(edit.selectionStart)
		assert.equals(2, edit.insertCalls)
		assert.equals(0, #world.errors)
	end)

	for _, category in ipairs({
		{ group = "GENERAL", title = "Party control notice",
			body = "#showtooltip\n/party Holding %t for control; choose another target." },
		{ group = "DRUID", title = "Bear stun preparation",
			body = "#showtooltip\n/cast [noform:1] Dire Bear Form\n/cast [form:1] Bash" },
		{ group = "HUNTER", title = "Keep ranged fire active",
			body = "#showtooltip\n/cast [nodead,harm] !Auto Shot" },
		{ group = "MAGE", title = "Channel-safe Arcane Blast",
			body = "#showtooltip\n/cast [nochanneling] Arcane Blast" },
		{ group = "PALADIN", title = "Vigil on a friendly focus",
			body = "#showtooltip\n/cast [@focus,nodead,help][nodead,help] Light's Vigil" },
		{ group = "PRIEST", title = "Target chooses damage or heal",
			body = "#showtooltip [harm] Smite; Flash Heal\n/cast [harm] Smite; Flash Heal" },
		{ group = "ROGUE", title = "Choose a poison hand",
			body = "#showtooltip\n/use POISON ITEM\n/use [mod:shift] 17; 16" },
		{ group = "SHAMAN", title = "Offensive pointer dispel",
			body = "#showtooltip\n/cast [@mouseover,nodead,harm][nodead,harm] Purge" },
		{ group = "WARLOCK", title = "Channel-safe Drain Life",
			body = "#showtooltip\n/cast [nochanneling] Drain Life" },
		{ group = "WARRIOR", title = "Equip a two-hander",
			body = "#showtooltip\n/equipslot 16 TWO HAND WEAPON" },
		{ group = "Fishing", title = "Prepare a pole lure",
			body = "#showtooltip\n/stopmacro [channeling][combat]\n/equipslot 16 POLE ITEM\n/stopmacro [noequipped:Fishing Pole]\n/use LURE ITEM\n/use 16" },
		{ group = "Herbalism", title = "Choose gathering tracking",
			body = "#showtooltip\n/cast [nomod:shift] Find Herbs; Find Minerals" },
		{ group = "Camping", title = "Place Reagent Bot",
			body = "#showtooltip\n/stopmacro [combat]\n/use Reagent Bot" },
	}) do
		it("inserts full and individual original payloads through native selection in " .. category.group, function()
			local world = loadLibrary(category.group)
			local edit = world.env.MacroFrameText
			button(world, "Custom"):Click()
			edit:SetText("a OLD b")
			edit:HighlightText(2, 5)
			button(world, "Add macro", category.title):Click()
			assert.equals("a " .. category.body .. " b", edit:GetText())
			assert.equals(2 + #category.body, edit:GetCursorPosition())
			assert.equals(1, edit.insertCalls)
			assert.is_nil(edit.selectionStart)
			for line in (category.body .. "\n"):gmatch("(.-)\n") do
				edit:SetText("")
				button(world, "+", line):Click()
				assert.equals(line, edit:GetText())
			end
			assert.is_true(edit.focused)
			assert.equals(0, #world.errors)
		end)

		it("guards original full and line controls without draft mutation in " .. category.group, function()
			for _, whole in ipairs({ true, false }) do
				for _, state in ipairs({ "unavailable", "unselected", "disabled", "hidden", "popup", "composing", "combat", "letters", "bytes" }) do
					local world = loadLibrary(category.group)
					local edit = world.env.MacroFrameText
					button(world, "Custom"):Click()
					local payload = whole and category.body or category.body:match("[^\n]+$")
					local add = button(world, whole and "Add macro" or "+", whole and category.title or payload)
					edit:SetText("keep")
					edit:SetCursorPosition(2)
					edit:HighlightText(1, 3)
					if state == "unavailable" then world.env.MacroFrameText = nil
					elseif state == "unselected" then world.env.MacroFrame.selectedIndex = nil
					elseif state == "disabled" then edit.enabled = false
					elseif state == "hidden" then edit:Hide()
					elseif state == "popup" then world.env.MacroPopupFrame:Show()
					elseif state == "composing" then edit.composing = true
					elseif state == "combat" then world.combat = true
					elseif state == "letters" then edit.maxLetters = #payload + 3
					else edit.maxBytes = #payload + 3 end
					local changes = edit.nativeTextChanges
					add:Click()
					assert.equals("keep", edit:GetText(), state)
					assert.equals(2, edit:GetCursorPosition(), state)
					assert.equals(1, edit.selectionStart, state)
					assert.equals(3, edit.selectionEnd, state)
					assert.equals(changes, edit.nativeTextChanges, state)
					assert.is_nil(edit.insertCalls, state)
					assert.equals(1, #world.errors, state)
				end
			end
		end)
	end

	it("shows the curated sample only in Warrior's Custom group", function()
		local world = loadLibrary("WARRIOR")
		assert.is_false(visibleText(world, "Eureka! + Heroic Strike"))
		button(world, "Class Specific"):Click()
		assert.is_false(visibleText(world, "Eureka! + Heroic Strike"))
		assert.equals(80, countButtons(world, "Add macro"))
		button(world, "Custom"):Click()
		assert.is_true(visibleText(world, "Eureka! + Heroic Strike"))
		assert.equals(49, countButtons(world, "Add macro"))
		local selector = controls(world)
		selector.menu[1].action()
		assert.is_false(visibleText(world, "Eureka! + Heroic Strike"))
		assert.equals(40, countButtons(world, "Add macro"))
		selector.menu[9].action()
		assert.is_true(visibleText(world, "Eureka! + Heroic Strike"))
	end)

	it("inserts the exact full Warrior sample into an empty draft or native selection", function()
		for _, selected in ipairs({ false, true }) do
			local world = loadLibrary("WARRIOR")
			local edit = world.env.MacroFrameText
			edit:SetText("")
			if selected then
				edit:SetText("a SELECT b")
				edit:SetCursorPosition(8)
				edit:HighlightText(2, 8)
			end
			button(world, "Custom"):Click()
			local changes = edit.nativeTextChanges
			button(world, "Add macro", "Eureka! + Heroic Strike"):Click()
			assert.equals(selected and "a " .. EUREKA .. " b" or EUREKA, edit:GetText())
			assert.equals((selected and 2 or 0) + #EUREKA, edit:GetCursorPosition())
			assert.equals(1, edit.insertCalls)
			assert.equals(changes + 1, edit.nativeTextChanges)
			assert.is_nil(edit.selectionStart)
			assert.is_true(edit.focused)
			assert.equals(0, #world.errors)
		end
	end)

	it("defers spoken-error restoration until one second after the last Warrior sample press", function()
		local world = loadLibrary("WARRIOR")
		button(world, "Custom"):Click()
		button(world, "Add macro", "Eureka! + Heroic Strike"):Click()
		local script = world.env.MacroFrameText:GetText():match("\n/run ([^\n]+)")
		local now, speech, timers, changes = 0, 1, {}, {}
		local env = {
			SetCVar = function(name, value)
				assert.equals("Sound_EnableErrorSpeech", name)
				speech = value
				changes[#changes + 1] = value
			end,
			C_Timer = {
				NewTimer = function(delay, callback)
					local timer = { due = now + delay, callback = callback }
					function timer:Cancel() self.cancelled = true end
					timers[#timers + 1] = timer
					return timer
				end,
			},
		}
		local press = setfenv(assert(loadstring(script)), env)
		local function advance(seconds)
			now = now + seconds
			for _, timer in ipairs(timers) do
				if not timer.cancelled and not timer.fired and timer.due <= now then
					timer.fired = true
					timer.callback()
				end
			end
		end
		press()
		assert.equals(0, speech)
		advance(0.5)
		press()
		assert.is_true(timers[1].cancelled)
		advance(0.5)
		assert.equals(0, speech)
		advance(0.5)
		assert.equals(1, speech)
		assert.same({ 0, 0, 1 }, changes)
		press()
		assert.equals(0, speech)
		advance(1)
		assert.equals(1, speech)
		assert.same({ 0, 0, 1, 0, 1 }, changes)
	end)

	it("inserts a complete Cat/Prowl macro as one exact native selection replacement", function()
		local world = loadLibrary()
		local edit = world.env.MacroFrameText
		edit:SetText("one SELECT two")
		edit:SetCursorPosition(10)
		edit:HighlightText(4, 10)
		button(world, "Class Specific"):Click()
		local changes = edit.nativeTextChanges
		button(world, "Add macro", "Dismount, Cat Form and Prowl"):Click()
		assert.equals("one " .. CAT .. " two", edit:GetText())
		assert.equals(4 + #CAT, edit:GetCursorPosition())
		assert.equals(1, edit.insertCalls)
		assert.equals(changes + 1, edit.nativeTextChanges)
		assert.is_nil(edit.selectionStart)
		assert.is_true(edit.focused)
		edit:SetText("")
		button(world, "+", "/cast [noform:3] Cat Form"):Click()
		assert.equals("/cast [noform:3] Cat Form", edit:GetText())
	end)

	it("accepts a whole macro at the letter ceiling and refuses even selected overflow without mutation", function()
		local world = loadLibrary()
		local edit = world.env.MacroFrameText
		button(world, "Class Specific"):Click()
		local add = button(world, "Add macro", "Dismount, Cat Form and Prowl")
		local prefix = string.rep("x", 255 - #CAT)
		edit:SetText(prefix)
		add:Click()
		assert.equals(prefix .. CAT, edit:GetText())
		edit:SetText(prefix .. "x")
		edit:SetCursorPosition(2)
		edit:HighlightText(2, 20)
		local changes = edit.nativeTextChanges
		add:Click()
		assert.equals(prefix .. "x", edit:GetText())
		assert.equals(2, edit:GetCursorPosition())
		assert.equals(2, edit.selectionStart)
		assert.equals(20, edit.selectionEnd)
		assert.equals(changes, edit.nativeTextChanges)
		assert.equals(1, edit.insertCalls)
		assert.equals(1, #world.errors)
	end)

	it("applies native multibyte letter and byte limits to the entire macro", function()
		local world = loadLibrary()
		local edit = world.env.MacroFrameText
		button(world, "Class Specific"):Click()
		local add = button(world, "Add macro", "Dismount, Cat Form and Prowl")
		local prefix = string.rep("é", 255 - #CAT)
		edit:SetText(prefix)
		add:Click()
		assert.equals(prefix .. CAT, edit:GetText())
		edit:SetText(prefix)
		edit.maxBytes = #prefix + #CAT - 1
		add:Click()
		assert.equals(prefix, edit:GetText())
		assert.equals(1, edit.insertCalls)
		assert.equals(1, #world.errors)
	end)

	it("refuses whole macros for every unsafe editor state", function()
		for _, state in ipairs({ "unavailable", "unselected", "disabled", "hidden", "popup", "composing", "combat" }) do
			local world = loadLibrary()
			local edit = world.env.MacroFrameText
			edit:SetText("keep")
			edit:SetCursorPosition(2)
			edit:HighlightText(1, 3)
			button(world, "Class Specific"):Click()
			local add = button(world, "Add macro", "Dismount, Cat Form and Prowl")
			if state == "unavailable" then world.env.MacroFrameText = nil
			elseif state == "unselected" then world.env.MacroFrame.selectedIndex = nil
			elseif state == "disabled" then edit.enabled = false
			elseif state == "hidden" then edit:Hide()
			elseif state == "popup" then world.env.MacroPopupFrame:Show()
			elseif state == "composing" then edit.composing = true
			else world.combat = true end
			add:Click()
			assert.equals("keep", edit:GetText(), state)
			assert.equals(2, edit:GetCursorPosition(), state)
			assert.equals(1, edit.selectionStart, state)
			assert.equals(3, edit.selectionEnd, state)
			assert.is_nil(edit.insertCalls, state)
			assert.equals(1, #world.errors, state)
		end
	end)

	it("resets on tab/class changes, preserves on reopen, and clamps size/range changes", function()
		local world = loadLibrary()
		local selector, scroll = controls(world)
		scroll:Fire("OnMouseWheel", -10000)
		assert.equals((scroll:GetHeight() - 32) / 2, scroll:GetVerticalScroll())
		scroll:Fire("OnMouseWheel", 1)
		assert.equals(0, scroll:GetVerticalScroll())
		scroll:SetVerticalScroll(scroll:GetVerticalScrollRange() - 1)
		scroll:Fire("OnMouseWheel", -1)
		assert.equals(scroll:GetVerticalScrollRange(), scroll:GetVerticalScroll())
		button(world, "Class Specific"):Click()
		assert.equals(0, scroll:GetVerticalScroll())
		scroll:Fire("OnMouseWheel", -10000)
		selector.menu[2].action()
		assert.equals(0, scroll:GetVerticalScroll())
		scroll:Fire("OnMouseWheel", -10000)
		local previous = scroll:GetVerticalScroll()
		world.env.MacroFrame:Hide()
		world.env.MacroFrame:Show()
		assert.equals(previous, scroll:GetVerticalScroll())
		button(world, "Professions"):Click()
		assert.equals(0, scroll:GetVerticalScroll())
		scroll:SetVerticalScroll(1000000)
		world.env.UIParent:SetSize(680, 500)
		world:event("DISPLAY_SIZE_CHANGED")
		assert.equals(scroll:GetVerticalScrollRange(), scroll:GetVerticalScroll())
		scroll:SetVerticalScroll(-12)
		scroll:Fire("OnScrollRangeChanged")
		assert.equals(0, scroll:GetVerticalScroll())
		for script, handler in pairs(scroll.nativeScripts) do
			assert.equals(handler, scroll.scripts[script], script)
		end
		assert.is_true(scroll.nativeWheelCalls > 0)
		assert.equals(1, scroll.nativeRangeCalls)
	end)

	it("reuses the bounded row pool across repeated tab and all-class switches", function()
		local world = loadLibrary()
		local selector = controls(world)
		local function visit()
			button(world, "Class Specific"):Click()
			for _, option in ipairs(selector.menu) do option.action() end
			button(world, "Custom"):Click()
			for _, option in ipairs(selector.menu) do option.action() end
			button(world, "Professions"):Click()
			button(world, "General"):Click()
		end
		visit()
		local frames = #world.frames
		visit()
		visit()
		assert.equals(frames, #world.frames)
		assert.equals(0, countButtons(world, "Add macro"))
		button(world, "+", "/dismount"):Click()
		assert.equals("/dismount", world.env.MacroFrameText:GetText())
	end)

	it("keeps all tab labels, the selector and scrolling content within a narrow panel", function()
		local world = loadLibrary()
		world.env.UIParent:SetSize(280, 500)
		world:event("DISPLAY_SIZE_CHANGED")
		button(world, "Class Specific"):Click()
		local panel = world:panel()
		local selector, scroll = controls(world)
		local previous
		for _, label in ipairs({ "General", "Class Specific", "Professions", "Custom" }) do
			local tab = button(world, label)
			assert.is_true(tab:GetLeft() >= panel:GetLeft(), label)
			assert.is_true(tab:GetRight() <= panel:GetRight(), label)
			if previous and previous:GetTop() == tab:GetTop() then
				assert.equals(previous:GetRight(), tab:GetLeft())
			end
			previous = tab
		end
		assert.is_true(selector:GetRight() <= panel:GetRight())
		assert.is_true(scroll:GetTop() < selector:GetBottom())
		assert.is_true(scroll:GetHeight() > 0)
		assert.is_true(panel:GetRight() <= 280)
		assert.is_true(panel:GetBottom() >= 0)
		button(world, "Custom"):Click()
		local prefix = "ForeverMacroManagerCustomAnnounce"
		for _, suffix in ipairs({ "Enabled", "Say", "Output", "Template", "Preview" }) do
			local control = world.named[prefix .. suffix]
			assert.is_true(control:GetLeft() >= scroll.scrollChild:GetLeft(), suffix)
			assert.is_true(control:GetRight() <= scroll.scrollChild:GetRight(), suffix)
			assert.is_true(control:GetTop() <= scroll.scrollChild:GetTop(), suffix)
			assert.is_true(control:GetBottom() >= scroll.scrollChild:GetBottom(), suffix)
		end
		local fallback = world.named[prefix .. "Say"]
		local caption = fallback.children[1]
		assert.is_true(caption:GetTop() <= fallback:GetTop())
		assert.is_true(caption:GetRight() <= scroll.scrollChild:GetRight())
		assert.is_true(scroll:GetHeight() >= 32)
	end)

	it("escapes imported display markup without changing whole or line insertion payloads", function()
		local world = loadLibrary()
		world.namespace.MACRO_LIBRARY.classMacros.DRUID = {
			{ title = "|Htest|hLabel|h", body = "/say |cffff0000literal|r", description = "|Ticon:16|t" },
		}
		button(world, "Class Specific"):Click()
		assert.is_true(visibleText(world, "||Ticon:16||t"))
		button(world, "Add macro", "||Htest||hLabel||h"):Click()
		assert.equals("/say |cffff0000literal|r", world.env.MacroFrameText:GetText())
		world.env.MacroFrameText:SetText("")
		button(world, "+", "/say ||cffff0000literal||r"):Click()
		assert.equals("/say |cffff0000literal|r", world.env.MacroFrameText:GetText())
	end)
end)
