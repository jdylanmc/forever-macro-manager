local Wow = require("spec.support.wow")

local function loadAddon(world)
	for line in io.lines("ForeverMacroManager.toc") do
		if line:match("%.lua$") then world:load(line) end
	end
	world:event("ADDON_LOADED", "ForeverMacroManager")
end

local function hubFor(world, follows)
	local hub = { theme = "TECH", color = "RED", follows = follows ~= false, syncs = 0 }
	function hub.Theme() return hub.theme end
	function hub.Color() return hub.color end
	function hub.Follows(folder)
		assert.equals("ForeverMacroManager", folder)
		return hub.follows
	end
	function hub.Sync() hub.syncs = hub.syncs + 1 end
	local lib = {
		MINOR = 13,
		THEMES = { CLASSIC = {}, TECH = { back = "test", font = "test", rim = { 1, 0.3, 0.2, 1 } } },
	}
	function lib.Hub() return hub end
	function lib.Register(folder, entry)
		assert.equals("ForeverMacroManager", folder)
		hub.entry = entry
	end
	function lib.Colors(theme) return theme == "TECH" and { "RED", "BLUE" } or {} end
	function lib.ValidColor(theme, color)
		return theme == "TECH" and (color == "BLUE" and "BLUE" or "RED") or nil
	end
	function lib.Back(_, theme, color) return theme .. color end
	function lib.Texture(name) return "runtime\\" .. name end
	function lib.Tint() return { 0.6, 0.5, 0.4, 1 } end
	function lib.Accent(_, color) return color == "BLUE" and { 0.2, 0.5, 1, 1 } or nil end
	function lib.Rim() return nil end
	function lib.LatinClient() return true end
	function lib.FontPath() return "theme-wide.ttf" end
	world.env.LibForeverThemes = lib
	return hub
end

local function chrome(parent)
	local background = parent:CreateTexture(nil, "BACKGROUND")
	background:SetAlpha(0.7)
	local border = parent:CreateTexture(nil, "BORDER")
	border:SetVertexColor(0.6, 0.7, 0.8, 0.9)
	local label = parent:CreateFontString()
	label:SetText("Native title")
	label:SetFont("original.ttf", 15, "OUTLINE")
	local icon = parent:CreateTexture(nil, "ARTWORK")
	icon:SetTexture(1234)
	return { background = background, border = border, label = label, icon = icon }
end

local function clickTab(world, text)
	for _, frame in ipairs(world:panel().children) do
		if frame.kind == "Button" and frame:GetText() == text then frame:Click(); return end
	end
	error("Missing tab " .. text)
end

local function heading(world, text)
	for _, frame in ipairs(world.frames) do
		if frame.kind == "FontString" and frame:IsVisible() and frame:GetText() == text then return frame end
	end
	error("Missing heading " .. text)
end

local function textureShown(parent, value)
	for _, frame in ipairs(parent.children) do
		if frame.kind == "Texture" and frame:IsShown() and frame:GetTexture() == value then return true end
	end
	return false
end

describe("optional Forever Themes adapter", function()
	it("keeps popup theme surfaces below the native sibling icon grid across theme changes", function()
		local world = Wow.new()
		local _, popup = world:editor(true)
		world.icons = { { 300, 100 }, { 200 } }
		local selector, border = popup.IconSelector, popup.BorderBox
		-- Source-backed fixture: SharedUIPanelTemplates.xml at
		-- Gethe/wow-ui-source d9c22e32cb240afb82bb2ecefbb78ef935333f59.
		-- Frame level outranks BACKGROUND/ARTWORK; this is not a pixel renderer.
		local selected = border.SelectedIconArea.SelectedIconButton
		local gridButton = world.env.CreateFrame("Button", nil, selector)
		gridButton.Icon = gridButton:CreateTexture(nil, "ARTWORK")
		gridButton.normalTexture = gridButton.Icon
		gridButton.Icon:SetTexture(300)
		local pickerChrome = chrome(border)
		local hub = hubFor(world)
		local nativeShow, nativeOkay = popup.scripts.OnShow, popup.OkayButton_OnClick
		loadAddon(world)
		popup:Show()
		local function assertSurfacesBehindGrid()
			local surfaces = {}
			for _, texture in ipairs(world.frames) do
				if texture.kind == "Texture" and texture:IsVisible()
					and (texture:GetTexture() == "runtime\\TECH" .. hub.entry.Color("TECH")
						or (texture.fill and texture.fill[4] == 0.72)) then
					-- Limit to the popup, excluding the editor and companion.
					local ancestor = texture.parent
					while ancestor and ancestor ~= popup do ancestor = ancestor.parent end
					if ancestor then
						surfaces[#surfaces + 1] = texture
						assert.equals(selector:GetFrameStrata(), texture.parent:GetFrameStrata())
						assert.is_true(texture.parent:GetFrameLevel() < selector:GetFrameLevel(),
							"Full-popup theme surface occludes the lower-level native icon grid")
						assert.is_true(texture.parent:GetFrameLevel() < selected:GetFrameLevel())
					end
				end
			end
			assert.equals(2, #surfaces)
			assert.same({ 1, 1, 1, 1 }, { gridButton.Icon:GetVertexColor() })
			assert.is_false(gridButton.Icon:IsDesaturated())
			assert.same({ 1, 1, 1, 1 }, { selected.Icon:GetVertexColor() })
			assert.equals(0, popup.BG:GetAlpha())
			assert.equals(0, pickerChrome.background:GetAlpha())
			return surfaces
		end
		assertSurfacesBehindGrid()
		hub.entry.SetColor("BLUE", "TECH")
		assertSurfacesBehindGrid()
		popup:Hide()
		popup:Show()
		local surfaces = assertSurfacesBehindGrid()
		hub.entry.Switch("CLASSIC")
		for _, surface in ipairs(surfaces) do assert.is_false(surface:IsShown()) end
		assert.equals(1, popup.BG:GetAlpha())
		assert.equals(0.7, pickerChrome.background:GetAlpha())
		assert.is_false(textureShown(popup, "runtime\\TECHBLUE"))
		hub.entry.Switch("TECH")
		assertSurfacesBehindGrid()
		assert.same({ "INTERFACE\\ICONS\\INV_MISC_QUESTIONMARK", 300, 100, 200 }, selector.selections)
		selector:OnSelection(3)
		popup:OkayButton_OnClick()
		assert.equals(100, world.savedMacro.texture)
		assert.equals(nativeShow, popup.scripts.OnShow)
		assert.equals(nativeOkay, popup.OkayButton_OnClick)
	end)

	for _, identity in ipairs({
		{ theme = "TECH", color = "CYAN", rim = { 0.25, 0.88, 0.94, 0.9 } },
		{ theme = "CONSOLE", color = "MINT", rim = { 0.306, 0.929, 0.69, 1 } },
	}) do
		it("keeps the " .. identity.theme .. "/" .. identity.color .. " runtime identity across colour callbacks", function()
			local world = Wow.new()
			local editor, popup = world:editor(true)
			local native, picker = chrome(editor), chrome(popup.BorderBox)
			local hub = hubFor(world)
			local lib = world.env.LibForeverThemes
			hub.theme, hub.color = identity.theme, identity.color
			lib.THEMES[identity.theme] = { back = "test", font = "test", rim = identity.rim }
			function lib.Colors(theme)
				return theme == identity.theme and { identity.color, "ALTERNATE" } or {}
			end
			function lib.ValidColor(theme, color)
				return theme == identity.theme and (color == "ALTERNATE" and color or identity.color) or nil
			end
			-- Like Lib.Paint, default colours yield no overriding accent/rim.
			function lib.Accent(_, color)
				return color == "ALTERNATE" and { 1, 0.7, 0.2, 1 } or nil
			end
			loadAddon(world)
			local function assertIdentity()
				assert.same(identity.rim, { native.border:GetVertexColor() })
				assert.same(identity.rim, { picker.border:GetVertexColor() })
				assert.same(identity.rim, { heading(world, "Commands"):GetTextColor() })
			end
			assertIdentity()
			assert.is_true(hub.entry.SetColor("ALTERNATE", identity.theme))
			assert.same({ 1, 0.7, 0.2, 1 }, { native.border:GetVertexColor() })
			assert.is_true(hub.entry.SetColor(identity.color, identity.theme))
			assertIdentity()
			assert.is_true(hub.entry.Switch("CLASSIC"))
			for _, original in ipairs({ native, picker }) do
				assert.equals(0.7, original.background:GetAlpha())
				assert.same({ 0.6, 0.7, 0.8, 0.9 }, { original.border:GetVertexColor() })
				assert.is_false(original.border:IsDesaturated())
			end
			assert.same({ 1, 0.82, 0 }, { heading(world, "Commands"):GetTextColor() })
			assert.is_true(hub.entry.Switch(identity.theme))
			assertIdentity()
			assert.same({}, world.chat)
		end)
	end

	it("leaves all native visuals alone without the hub, including a library-only install", function()
		for _, libraryOnly in ipairs({ false, true }) do
			local world = Wow.new()
			local editor, popup = world:editor(true)
			local native = chrome(editor)
			if libraryOnly then
				hubFor(world)
				world.env.LibForeverThemes.Hub = function() return nil end
			end
			loadAddon(world)
			assert.equals(0.7, native.background:GetAlpha())
			assert.same({ 0.6, 0.7, 0.8, 0.9 }, { native.border:GetVertexColor() })
			assert.same({ "original.ttf", 15, "OUTLINE" }, { native.label:GetFont() })
			assert.is_false(textureShown(popup, "runtime\\TECHRED"))
			assert.equals(1, popup.BG:GetAlpha())
			assert.same({}, world.chat)
		end
	end)

	it("uses public theme/color helpers across native windows, controls, and the flyout", function()
		local world = Wow.new()
		local editor, popup = world:editor(true)
		local native = chrome(editor)
		local picker = chrome(popup.BorderBox)
		editor.NineSlice = world.env.CreateFrame("Frame", nil, editor)
		editor.NineSlice.Center = editor.NineSlice:CreateTexture(nil, "BORDER")
		local iconButton = world.env.CreateFrame("Button", nil, editor)
		iconButton.Icon = iconButton:CreateTexture(nil, "ARTWORK")
		iconButton.normalTexture = iconButton.Icon
		local control = world.env.CreateFrame("Button", nil, editor)
		local controlBackground = control:CreateTexture(nil, "BACKGROUND")
		controlBackground:SetAlpha(0.7)
		local hub = hubFor(world)
		loadAddon(world)
		assert.equals("TECH", hub.entry.Current())
		assert.equals("RED", hub.entry.Color("TECH"))
		assert.equals(1, hub.syncs)
		for _, parent in ipairs({ editor, popup, world:panel() }) do
			assert.is_true(textureShown(parent, "runtime\\TECHRED"))
		end
		assert.same({ 1, 0.3, 0.2, 1 }, { native.border:GetVertexColor() })
		assert.same({ 1, 0.3, 0.2, 1 }, { picker.border:GetVertexColor() })
		assert.equals(0, native.background:GetAlpha())
		assert.equals(0, editor.NineSlice.Center:GetAlpha())
		assert.equals("theme-wide.ttf", heading(world, "Commands"):GetFont())
		assert.same({ 0.35, 0.85, 1 }, { heading(world, "/cast Spell Name"):GetTextColor() })
		assert.equals("native.ttf", heading(world, "/cast Spell Name"):GetFont())
		-- Native text fonts (including the macro editbox) belong to the hub's
		-- optional Blizzard-text bridge, not this window adapter.
		assert.same({ "original.ttf", 15, "OUTLINE" }, { native.label:GetFont() })
		assert.equals(1234, native.icon:GetTexture())
		assert.same({ 1, 1, 1, 1 }, { native.icon:GetVertexColor() })
		assert.same({ 1, 1, 1, 1 }, { iconButton.Icon:GetVertexColor() })
		assert.is_false(iconButton.Icon:IsDesaturated())
		assert.equals(0.7, controlBackground:GetAlpha())
		assert.same({ 0.25, 0.075, 0.05, 1 }, { controlBackground:GetVertexColor() })
		assert.is_true(hub.entry.SetColor("BLUE", "TECH"))
		assert.same({ 0.2, 0.5, 1, 1 }, { native.border:GetVertexColor() })
		assert.is_true(textureShown(world:panel(), "runtime\\TECHBLUE"))
		assert.is_false(hub.entry.Switch("UNKNOWN"))
		assert.is_false(hub.entry.SetColor("UNKNOWN", "TECH"))
		assert.equals("BLUE", hub.entry.Color("TECH"))
	end)

	it("uses colour-specific wedge accents and keeps dark theme ink readable", function()
		local world = Wow.new()
		world:editor(true)
		local hub = hubFor(world)
		local lib = world.env.LibForeverThemes
		lib.THEMES.TECH.wedge = true
		lib.WedgeColor = function(_, theme, color)
			assert.equals("TECH", theme)
			return color == "BLUE" and { 0, 0, 1, 1 } or { 0, 0, 0, 1 }
		end
		loadAddon(world)
		assert.same({ 0.7, 0.7, 0.7, 1 }, { heading(world, "Commands"):GetTextColor() })
		hub.entry.SetColor("BLUE", "TECH")
		assert.same({ 0.7, 0.7, 1, 1 }, { heading(world, "Commands"):GetTextColor() })
	end)

	it("registers after late hub/editor loading and respects an unfollowed addon", function()
		local world = Wow.new()
		loadAddon(world)
		local hub = hubFor(world, false)
		world:event("ADDON_LOADED", "ForeverThemes")
		assert.equals("CLASSIC", hub.entry.Current())
		local editor = world:editor(true)
		world:event("ADDON_LOADED", "Blizzard_MacroUI")
		assert.is_false(textureShown(editor, "runtime\\TECHRED"))
		hub.follows = true
		hub.entry.Switch(hub.Theme())
		hub.entry.SetColor(hub.Color(), hub.Theme())
		assert.is_true(textureShown(editor, "runtime\\TECHRED"))
		hub.follows, hub.theme = false, "CLASSIC"
		-- A hub does not call an unfollowed entry; showing a window must not
		-- silently pull its new central choice.
		editor:Hide()
		editor:Show()
		assert.equals("TECH", hub.entry.Current())
		assert.is_true(textureShown(editor, "runtime\\TECHRED"))
	end)

	it("themes later pooled rows and reflows on a live heading-font change", function()
		local world = Wow.new()
		world:editor(true)
		world.fontWidths = { ["theme-wide.ttf"] = 3 }
		local hub = hubFor(world)
		loadAddon(world)
		clickTab(world, "Custom")
		local title = heading(world, "Follow a chosen ally")
		assert.equals("theme-wide.ttf", title:GetFont())
		assert.same({ 1, 0.3, 0.2, 1 }, { title:GetTextColor() })
		local scroll
		for _, child in ipairs(world:panel().children) do
			if child.kind == "ScrollFrame" then scroll = child end
		end
		local themedHeight = scroll.scrollChild:GetHeight()
		assert.is_true(hub.entry.Switch("CLASSIC"))
		assert.is_true(scroll.scrollChild:GetHeight() < themedHeight)
		assert.equals("native.ttf", title:GetFont())
		clickTab(world, "Class Specific")
		hub.entry.Switch("TECH")
		clickTab(world, "Custom")
		assert.equals("theme-wide.ttf", heading(world, "Follow a chosen ally"):GetFont())
		world.env.UIParent:SetSize(280, 500)
		world:event("DISPLAY_SIZE_CHANGED")
		assert.is_true(scroll.scrollChild:GetHeight() > themedHeight)
	end)

	it("restores original visuals on Classic without changing native methods, geometry or insertion", function()
		local world = Wow.new()
		local editor, popup = world:editor(true)
		local native = chrome(editor)
		local picker = chrome(popup.BorderBox)
		local edit = world.env.MacroFrameText
		local onTextChanged, insert = edit.scripts.OnTextChanged, edit.Insert
		local width, height, left = editor:GetWidth(), editor:GetHeight(), editor:GetLeft()
		local hub = hubFor(world)
		loadAddon(world)
		hub.entry.Switch("CLASSIC")
		for _, original in ipairs({ native, picker }) do
			assert.equals(0.7, original.background:GetAlpha())
			assert.same({ 0.6, 0.7, 0.8, 0.9 }, { original.border:GetVertexColor() })
			assert.is_false(original.border:IsDesaturated())
		end
		assert.is_false(textureShown(editor, "runtime\\TECHRED"))
		assert.is_false(textureShown(popup, "runtime\\TECHRED"))
		assert.equals(width, editor:GetWidth())
		assert.equals(height, editor:GetHeight())
		assert.equals(left, editor:GetLeft())
		assert.equals(onTextChanged, edit.scripts.OnTextChanged)
		assert.equals(insert, edit.Insert)
		edit:SetText("one SELECT two")
		edit:HighlightText(4, 10)
		local text = heading(world, "/cast Spell Name")
		for _, frame in ipairs(text.parent.children) do
			if frame.kind == "Button" then frame:Click() end
		end
		assert.equals("one /cast Spell Name two", edit:GetText())
		assert.equals(1, edit.insertCalls)
		assert.same({}, world.chat)
	end)

	it("preserves native insertion guards and icon selection while themed", function()
		local world = Wow.new()
		local _, popup = world:editor(true)
		world.icons = { { 300, 100 }, { 200 } }
		hubFor(world)
		local nativeShow, nativeOkay = popup.scripts.OnShow, popup.OkayButton_OnClick
		loadAddon(world)
		clickTab(world, "Custom")
		local title = heading(world, "Follow a chosen ally")
		local add
		for _, child in ipairs(title.parent.children) do
			if child.kind == "Button" then add = child end
		end
		world.combat = true
		add:Click()
		assert.equals("", world.env.MacroFrameText:GetText())
		assert.equals(1, #world.errors)
		world.combat = false
		add:Click()
		assert.equals("#showtooltip\n/stopmacro [@focus,noexists][@focus,nohelp][@focus,dead]\n/follow focus",
			world.env.MacroFrameText:GetText())
		popup:Show()
		assert.equals(nativeShow, popup.scripts.OnShow)
		assert.equals(nativeOkay, popup.OkayButton_OnClick)
		popup.IconSelector:OnSelection(2)
		popup:OkayButton_OnClick()
		assert.equals(300, world.savedMacro.texture)
		assert.equals(popup.nativeProvider, popup.iconDataProvider)
		assert.same({}, world.chat)
	end)
end)
