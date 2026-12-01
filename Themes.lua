local _, ns = ...
local FOLDER = "ForeverMacroManager"
local roots, texts, originals, own = {}, {}, {}, {}
local current, color, registered, palette = "CLASSIC", nil, nil, nil

local function readableAccent(accent)
	local r, g, b = accent[1], accent[2], accent[3]
	if r * 0.21 + g * 0.72 + b * 0.07 < 0.35 then
		return { r + (1 - r) * 0.7, g + (1 - g) * 0.7, b + (1 - b) * 0.7, 1 }
	end
	return accent
end

local function remember(object, key, getter)
	local record = originals[object]
	if not record then record = {}; originals[object] = record end
	if not record[key] then record[key] = { getter(object) } end
	return record[key]
end

local function restore()
	for object, record in pairs(originals) do
		if record.alpha then object:SetAlpha(unpack(record.alpha)) end
		if record.tint then object:SetVertexColor(unpack(record.tint)) end
		if record.desaturated then object:SetDesaturated(record.desaturated[1]) end
	end
	originals = {}
	for _, root in ipairs(roots) do
		if root.art then root.art:Hide(); root.shade:Hide() end
	end
end

local function textStyle(text, record)
	if record.font then text:SetFont(unpack(record.font)) end
	text:SetTextColor(unpack(record.color))
	if not palette then return end
	if record.role == "heading" then
		text:SetTextColor(unpack(palette.accent))
		if palette.font and record.font then
			text:SetFont(palette.font, record.font[2], record.font[3])
		end
	end
end

-- Call after assigning a row's semantic colour; pooled rows can change roles.
function ns.ThemeText(text, role)
	local record = texts[text]
	if not record then
		record = { font = text.GetFont and { text:GetFont() } or nil }
		texts[text] = record
	end
	record.role, record.color = role, { text:GetTextColor() }
	textStyle(text, record)
end

local function tint(texture, tone)
	if not texture or own[texture] or not texture.SetVertexColor then return end
	remember(texture, "tint", texture.GetVertexColor)
	if texture.SetDesaturated then
		remember(texture, "desaturated", texture.IsDesaturated)
		texture:SetDesaturated(true)
	end
	texture:SetVertexColor(unpack(tone or palette.accent))
end

local function decorate(frame, start)
	if frame ~= start and frame.ForeverMacroManagerThemeRoot then return end
	local surface = frame == start or frame == start.BorderBox or frame == start.NineSlice or frame == start.Inset
		or (start.Inset and frame == start.Inset.NineSlice)
	if frame.GetRegions then
		for _, region in ipairs({ frame:GetRegions() }) do
			if not own[region] and region.GetObjectType and region:GetObjectType() == "Texture" then
				local layer = region:GetDrawLayer()
				local canvas = surface and (region == frame.Center or region == frame.Bg
					or region == frame.Background or region == frame.BG)
				if layer == "BACKGROUND" or canvas then
					if surface then
						remember(region, "alpha", region.GetAlpha)
						region:SetAlpha(0)
					else
						tint(region, palette.surface)
					end
				elseif layer == "BORDER" then
					tint(region)
				end
			end
		end
	end
	-- State textures keep Blizzard's hover/pressed/disabled behavior and geometry.
	for _, getter in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture" }) do
		if frame[getter] then
			local texture = frame[getter](frame)
			-- Macro/icon selector buttons carry real icons, not window chrome.
			if not frame.Icon and not frame.icon and not frame.iconTexture then tint(texture) end
		end
	end
	if frame.GetChildren then
		for _, child in ipairs({ frame:GetChildren() }) do decorate(child, start) end
	end
end

local function repaint()
	restore()
	local lib = LibForeverThemes
	palette = nil
	if registered and lib and lib.Hub() and current ~= "CLASSIC" and lib.THEMES[current] then
		local art = lib.THEMES[current]
		palette = {
			texture = lib.Back(art, current, color),
			tint = lib.Tint(art, current, color) or { 1, 1, 1, 1 },
			accent = readableAccent((art.wedge and lib.WedgeColor(art, current, color))
				or lib.Accent(current, color) or lib.Rim(current, color) or art.rim or { 1, 0.82, 0 }),
			font = lib.LatinClient() and lib.FontPath(art.font) or nil,
		}
		local accent = palette.accent
		palette.surface = { accent[1] * 0.25, accent[2] * 0.25, accent[3] * 0.25, 1 }
	end
	if palette then
		for _, root in ipairs(roots) do
			if root.background then
				if not root.art then
					root.art = root.frame:CreateTexture(nil, "BACKGROUND", nil, -7)
					root.art:SetAllPoints(root.frame)
					root.shade = root.frame:CreateTexture(nil, "BACKGROUND", nil, -6)
					root.shade:SetAllPoints(root.frame)
					root.shade:SetColorTexture(0, 0, 0, 0.72)
					own[root.art], own[root.shade] = true, true
				end
				root.art:SetTexture(palette.texture and lib.Texture(palette.texture) or nil)
				root.art:SetVertexColor(unpack(palette.tint))
				root.art:Show()
				root.shade:Show()
			end
			decorate(root.frame, root.frame)
		end
	end
	for text, record in pairs(texts) do textStyle(text, record) end
	for _, root in ipairs(roots) do
		if root.layout then root.layout() end
	end
end

function ns.RegisterTheme()
	local lib = LibForeverThemes
	if registered or not lib or (lib.MINOR or 0) < 13 or not lib.Hub or not lib.Hub() then return end
	local hub = lib.Hub()
	-- Join at the hub's current choice so its first-seen adoption keeps following.
	if hub.Follows(FOLDER) then
		current = lib.THEMES[hub.Theme()] and hub.Theme() or "CLASSIC"
		color = lib.ValidColor(current, hub.Color())
	end
	registered = true
	lib.Register(FOLDER, {
		title = "Forever Macro Manager",
		Current = function() return current end,
		Switch = function(theme)
			if not lib.THEMES[theme] then return false, "UNKNOWN" end
			if current ~= theme then current, color = theme, lib.ValidColor(theme) end
			repaint()
			return true
		end,
		Colors = function(theme) return lib.Colors(theme) end,
		Color = function(theme) return theme == current and color or lib.ValidColor(theme) end,
		SetColor = function(value, theme)
			theme = theme or current
			if theme ~= current or lib.ValidColor(theme, value) ~= value then return false, "UNKNOWN" end
			color = value
			repaint()
			return true
		end,
	})
	repaint()
	hub.Sync()
end

ns.RefreshTheme = repaint

function ns.TrackTheme(frame, background, layout)
	frame.ForeverMacroManagerThemeRoot = true
	roots[#roots + 1] = { frame = frame, background = background, layout = layout }
	frame:HookScript("OnShow", repaint)
	ns.RegisterTheme()
	repaint()
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", ns.RegisterTheme)
