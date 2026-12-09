local Wow = require("spec.support.wow")

local function menuNode()
	local node = { entries = {} }
	local function add(self, caption, selected, action)
		local entry = menuNode()
		entry.caption, entry.selected, entry.action = caption, selected, action
		self.entries[#self.entries + 1] = entry
		return entry
	end
	function node:CreateTitle(caption) return add(self, caption) end
	function node:CreateDivider() return add(self, "---") end
	function node:CreateButton(caption, action) return add(self, caption, nil, action) end
	function node:CreateCheckbox(caption, selected, action) return add(self, caption, selected, action) end
	node.CreateRadio = node.CreateCheckbox
	return node
end

local function entry(node, caption)
	for _, value in ipairs(node.entries) do
		if value.caption == caption then return value end
	end
	error("Missing menu entry: " .. caption)
end

local function setup(libraryState, saved)
	local world = Wow.new()
	local env = world.env
	env.ForeverMacroManagerDB = saved
	world.bags, world.counts, world.objects, world.creations = { [0] = {} }, {}, {}, 0
	local broker = {}
	function broker:GetDataObjectByName(name) return world.objects[name] end
	function broker:NewDataObject(name, value)
		assert.is_nil(world.objects[name], "Each broker identity must be registered once")
		world.creations = world.creations + 1
		world.objects[name] = value
		return value
	end
	function world:library(state)
		env.LibStub = state ~= "missing" and function(name, silent)
			assert.equals("LibDataBroker-1.1", name)
			assert.is_true(silent)
			if state == "ready" then return broker end
		end or nil
	end
	world:library(libraryState or "missing")
	env.ShowMacroFrame = function()
		assert.is_false(world.combat == true)
		world.macroOpens = (world.macroOpens or 0) + 1
	end
	env.GetNumMacros = function()
		world.macroScans = (world.macroScans or 0) + 1
		return 0, 0
	end
	env.C_Item.GetItemInfo = function(id)
		return "Item " .. id, nil, nil, nil, 1, nil, nil, nil, nil, nil, nil, 0, 5
	end
	env.C_Item.GetItemInfoInstant = function(id) return id, nil, nil, nil, nil, 0, 5 end
	env.C_Item.IsUsableItem = function() return true end
	env.C_Item.GetItemCount = function(id) return world.counts[id] or 0 end
	env.C_Item.GetItemIconByID = function(id) return id + 100000 end
	env.MenuUtil = { CreateContextMenu = function(_, generator)
		world.menu = menuNode()
		generator(nil, world.menu)
	end }
	for _, name in ipairs({ "UseItemByName", "UseAction", "RunMacroText", "CastSpellByName",
		"PickupMacro", "CreateMacro", "EditMacro", "DeleteMacro" }) do
		env[name] = function() error("Broker must not execute or create/pick up macros: " .. name) end
	end
	for line in io.lines("ForeverMacroManager.toc") do
		if line:match("%.lua$") then world:load(line) end
	end
	world:event("ADDON_LOADED", "ForeverMacroManager")
	world:tick()
	function world:object() return self.objects.ForeverMacroManager end
	function world:context()
		self:object().OnClick(env.UIParent, "RightButton")
		return self.menu
	end
	function world:carry(ids, counts)
		self.bags[0], self.counts = ids, counts
		self:event("BAG_UPDATE_DELAYED")
		self:tick()
	end
	return world, env.ForeverMacroManagerDB
end

describe("optional Titan / LibDataBroker entry", function()
	it("exposes additional restorative foods in settings and menus and can remove a persisted absent choice", function()
		local world, db = setup("ready")
		world:carry({ 117, 13932, 13935, 159, 999991 }, {
			[117] = 4, [13932] = 2, [13935] = 3, [159] = 5, [999991] = 1,
		})
		entry(world:context(), "Best Food — choose additional foods").action()
		local foundWater = false
		for _, row in ipairs(world.menu.entries) do
			if row.caption == "Item 159 x5" or row.caption == "Item 999991 x1" then foundWater = true end
		end
		assert.is_false(foundWater)
		entry(world.menu, "Item 13932 x2").action()
		entry(world.menu, "Item 13935 x3").action()
		assert.same({ 13932, 13935 }, db.smartConsumables.extraFoods)
		assert.is_false(db.smartConsumables.buffFood)
		world:carry({}, {})
		world.named.ForeverMacroManagerAnnounceSmartFoodChoices:Click()
		assert.is_true(entry(world.menu, "Item 13932 x0").selected())
		entry(world.menu, "Item 13932 x0").action()
		assert.same({ 13935 }, db.smartConsumables.extraFoods)
		local reload = setup("ready", db)
		reload.namespace.ShowFoodChoiceMenu(reload.env.UIParent)
		assert.is_true(entry(reload.menu, "Item 13935 x0").selected())
		entry(reload.menu, "Item 13935 x0").action()
		assert.same({}, db.smartConsumables.extraFoods)
	end)

	it("persists the bandage target menu and independent enable switch across namespace reload", function()
		local world, db = setup("ready")
		world.namespace.ShowBandageMenu(world.env.UIParent)
		assert.is_true(entry(world.menu, "Always self").selected())
		entry(world.menu, "Living friendly target, otherwise self").action()
		entry(world.menu, "Enable Best Bandage (independent of food/water)").action()
		assert.is_true(db.smartConsumables.enabled)
		assert.is_false(db.smartConsumables.bandageEnabled)
		local reload = setup("ready", db)
		reload.namespace.ShowBandageMenu(reload.env.UIParent)
		assert.is_true(entry(reload.menu, "Living friendly target, otherwise self").selected())
		assert.is_false(entry(reload.menu, "Always self").selected())
		assert.is_false(entry(reload.menu, "Enable Best Bandage (independent of food/water)").selected())
	end)

	it("keeps all normal settings and previews usable with no optional libraries", function()
		local world, db = setup()
		assert.is_nil(world:object())
		assert.equals(0, world.creations)
		world.env.SlashCmdList.FOREVERMACROMANAGER()
		assert.equals(42, world.openedCategory)
		world.namespace.PreviewAnnouncement()
		assert.matches("%[local preview%]", world.messages[#world.messages])
		assert.same({}, world.chat)
		assert.is_true(db.smartConsumables.enabled)
	end)

	it("registers once when LibStub and its library arrive late, retaining identity across world/addon events", function()
		local world = setup()
		world:library("empty")
		world:event("ADDON_LOADED", "AnUnrelatedAddon")
		assert.is_nil(world:object())
		world:library("ready")
		world:event("ADDON_LOADED", "Titan")
		assert.equals(7, world.creations)
		local object = world:object()
		assert.equals("launcher", object.type)
		assert.equals("FMM", object.label)
		assert.equals("FMM Food", world.objects.ForeverMacroManagerFood.label)
		assert.equals("FMM Water", world.objects.ForeverMacroManagerWater.label)
		assert.equals("Food Buffs", world.objects.ForeverMacroManagerFoodBuffs.label)
		assert.equals("Spec / Gear", world.objects.ForeverMacroManagerSpecGear.label)
		assert.equals("FMM Best Bandage", world.objects.ForeverMacroManagerBandage.label)
		for _ = 1, 3 do
			world:event("PLAYER_LOGIN")
			world:event("PLAYER_ENTERING_WORLD")
			world:event("ADDON_LOADED", "Titan")
		end
		assert.equals(7, world.creations)
		assert.equals(object, world:object())
	end)

	it("projects selected and usable bag quantities per kind from snapshots without per-frame inventory queries", function()
		local world = setup("ready")
		local food, water = world.objects.ForeverMacroManagerFood, world.objects.ForeverMacroManagerWater
		world:carry({ 117, 159 }, { [117] = 4, [159] = 7 })
		assert.equals("x4 (4)", food.text)
		assert.equals("x7 (7)", water.text)
		assert.equals(100117, food.icon)
		assert.equals(100159, water.icon)
		assert.is_nil(world:object().text)
		world:carry({ 1113, 117, 159, 2288 }, { [1113] = 2, [117] = 4, [159] = 3, [2288] = 7 })
		assert.equals("x2 (6)", food.text)
		assert.equals("x7 (10)", water.text)
		assert.equals(101113, food.icon)
		world.counts[117], world.counts[159] = 9, 1
		world:event("BAG_UPDATE_DELAYED")
		world:tick()
		assert.equals("x2 (11)", food.text)
		assert.equals("x7 (8)", water.text)
		local tip = { lines = {} }
		function tip:SetItemByID(id) self.item = id end
		function tip:AddLine(line) self.lines[#self.lines + 1] = line end
		food.OnTooltipShow(tip)
		assert.equals(1113, tip.item)
		assert.matches("Total usable food in bags: x11 (includes selected item).", table.concat(tip.lines, "\n"), 1, true)
		local scans, getCount = world.bagScans, world.env.C_Item.GetItemCount
		world.env.C_Item.GetItemCount = function() error("Frame updates must use cached quantities") end
		for _ = 1, 3 do world:tick() end
		world.env.C_Item.GetItemCount = getCount
		assert.equals(scans, world.bagScans)
		assert.equals("x2 (11)", food.text)
		assert.equals("x7 (8)", water.text)
		world:carry({}, {})
		assert.equals("x0", food.text)
		assert.equals("x0", water.text)
		assert.equals(101113, food.icon)
		assert.equals(102288, water.icon)
	end)

	it("synchronizes menu toggles with both native settings and the Custom form", function()
		local world, db = setup("ready")
		local ns = world.namespace
		local custom = ns.CreateAnnouncementSettings(world.env.UIParent, db, "BrokerCustom")
		custom:Show()
		entry(world:context(), "Enable Best Food").action()
		assert.is_false(db.smartConsumables.foodEnabled)
		assert.is_false(world.named.ForeverMacroManagerAnnounceSmartFoodEnabled:GetChecked())
		assert.is_false(world.named.BrokerCustomSmartFoodEnabled:GetChecked())
		assert.equals("off", world.objects.ForeverMacroManagerFood.text)
		world.named.BrokerCustomSmartFoodEnabled:Click()
		assert.is_true(entry(world:context(), "Enable Best Food").selected())
		entry(world:context(), "Enable cast announcements").action()
		assert.is_false(world.named.BrokerCustomEnabled:GetChecked())
		assert.is_false(world.named.ForeverMacroManagerAnnounceEnabled:GetChecked())
		assert.is_nil(world:object().text)
		world.named.ForeverMacroManagerAnnounceEnabled:Click()
		local outputs = entry(world:context(), "Cast-announcement output")
		entry(outputs, "PREVIEW").action()
		assert.equals("PREVIEW", db.output)
		assert.equals("Local preview (no chat)", world.named.BrokerCustomOutput.text)
		assert.is_nil(world:object().text)
	end)

	it("configures and clears character gear mappings from the independent entry's native menu", function()
		local world = setup("ready")
		world.env.C_EquipmentSet = {
			GetEquipmentSetIDs = function() return { 7 } end,
			GetEquipmentSetInfo = function() return "Healing gear", 1, 7, false, 10, 0, 10, 0, 0 end,
		}
		local object = world.objects.ForeverMacroManagerSpecGear
		object.OnClick(world.env.UIParent, "RightButton")
		local row = entry(world.menu, "Secondary")
		entry(row, "Healing gear").action()
		assert.equals(7, world.env.ForeverMacroManagerCharacterDB.specGear[2])
		assert.is_nil(world.env.ForeverMacroManagerDB.specGear)
		object.OnClick(world.env.UIParent, "RightButton")
		entry(entry(world.menu, "Secondary"), "Spec only (no gear change)").action()
		assert.is_nil(world.env.ForeverMacroManagerCharacterDB.specGear[2])
	end)

	it("ignores obsolete main-entry display settings without migrating or exposing them", function()
		local world, db = setup("ready", {
			broker = { icon = "NONE", label = "FULL", showFood = false, showWater = false },
		})
		world.namespace.CreateAnnouncementSettings(world.env.UIParent, db, "BrokerCustom")
		assert.is_nil(world.named.BrokerCustomBrokershowFood)
		assert.is_nil(world.named.ForeverMacroManagerAnnounceBrokerlabel)
		assert.is_nil(world.named.ForeverMacroManagerAnnounceBrokershowAnnouncements)
		assert.equals("NONE", db.broker.icon)
		assert.is_false(db.broker.showFood)
		assert.equals(134400, world:object().icon)
		assert.equals("FMM", world:object().label)
		assert.equals("x0", world.objects.ForeverMacroManagerFood.text)
		local reload, restored = setup("ready", db)
		assert.equals(7, reload.creations)
		assert.equals("NONE", restored.broker.icon)
		assert.equals("FMM", reload:object().label)
		assert.equals(134400, reload:object().icon)
	end)

	it("retains known safe artwork when the selected item's icon becomes secret or unreadable", function()
		local world, db = setup("ready")
		world.namespace.CreateAnnouncementSettings(world.env.UIParent, db, "BrokerCustom")
		world:carry({ 159 }, { [159] = 8 })
		assert.equals(100159, world.objects.ForeverMacroManagerWater.icon)
		local texture = {}
		world.secrets[texture] = true
		world.env.C_Item.GetItemIconByID = function() return texture end
		world:event("PLAYER_ENTERING_WORLD")
		assert.equals(100159, world.objects.ForeverMacroManagerWater.icon)
		world.env.C_Item.GetItemIconByID = function() return "|T999:16|t" end
		world:event("PLAYER_ENTERING_WORLD")
		assert.equals(100159, world.objects.ForeverMacroManagerWater.icon)
		assert.equals("x8 (8)", world.objects.ForeverMacroManagerWater.text)
		assert.equals(7, world.creations)
	end)

	it("clears an armed cast through menu setting changes, using the existing announcement semantics", function()
		local world = setup("ready")
		world.spells[139] = { spellID = 139, name = "Renew" }
		world.party = true
		world.env.SlashCmdList.FOREVERMACROMANAGERANNOUNCE("139")
		world:event("UNIT_SPELLCAST_SENT", "player", "Friend", "Cast-1", 139)
		entry(world:context(), "Best-effort SAY fallback").action()
		world:event("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 139)
		assert.same({}, world.chat)
		assert.is_true(world.env.ForeverMacroManagerDB.sayFallback)
	end)

	it("opens existing UI only and previews locally without group chat, even with SAY fallback", function()
		local world = setup("ready")
		world.party = true
		world.namespace.SetAnnouncementSetting("sayFallback", true)
		world.namespace.SetAnnouncementSetting("output", "RAID")
		world:object().OnClick(world.env.UIParent, "LeftButton")
		assert.equals(1, world.macroOpens)
		entry(world:context(), "Open macro window").action()
		assert.equals(2, world.macroOpens)
		entry(world:context(), "All settings").action()
		assert.equals(42, world.openedCategory)
		entry(world:context(), "Preview announcement locally (no chat)").action()
		assert.matches("%[local preview%]", world.messages[#world.messages])
		assert.same({}, world.chat)
		local tip = { lines = {} }
		function tip:AddLine(line) self.lines[#self.lines + 1] = line end
		function tip:AddDoubleLine(left, right) self:AddLine(left .. ": " .. right) end
		world:object().OnTooltipShow(tip)
		assert.matches("independent Titan entries", table.concat(tip.lines, "\n"), 1, true)
	end)

	it("does not scan or mutate macros in combat; toggles defer existing maintenance and status recovers", function()
		local world = setup("ready")
		world:carry({ 117 }, { [117] = 3 })
		world.combat = true
		local bags, macros = world.bagScans, world.macroScans
		world:event("PLAYER_REGEN_DISABLED")
		assert.equals("pending (combat)", world.objects.ForeverMacroManagerFood.text)
		local tip = { lines = {} }
		function tip:AddLine(line) self.lines[#self.lines + 1] = line end
		function tip:AddDoubleLine(left, right) self:AddLine(left .. ": " .. right) end
		world:object().OnTooltipShow(tip)
		assert.is_nil(table.concat(tip.lines, "\n"):find("x3", 1, true))
		entry(world:context(), "Enable Best Food").action()
		world:object().OnClick(world.env.UIParent, "LeftButton")
		entry(world:context(), "Open macro window").action()
		assert.is_nil(world.macroOpens)
		assert.equals(bags, world.bagScans)
		assert.equals(macros, world.macroScans)
		assert.equals("off", world.objects.ForeverMacroManagerFood.text)
		entry(world:context(), "Enable Best Food").action()
		world.counts[117] = 1
		world:event("BAG_UPDATE_DELAYED")
		world:tick()
		assert.equals(bags, world.bagScans)
		world.combat = false
		world:event("PLAYER_REGEN_ENABLED")
		world:tick()
		assert.equals("x1 (1)", world.objects.ForeverMacroManagerFood.text)
		assert.equals(7, world.creations)
	end)
end)
