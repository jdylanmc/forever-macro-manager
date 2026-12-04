local Wow = require("spec.support.wow")
local ACTIVATION_SPELLS = { 63645, 63644 }

local function setup(saved)
	local world = Wow.new()
	local env, ns = world.env, world.namespace
	world.group, world.groupCount = 1, 2
	world.switches, world.uses, world.objects = {}, {}, {}
	world.sets = {
		[0] = { name = "Tank", equipped = true, missing = 0 },
		[7] = { name = "Healer", equipped = false, missing = 0 },
	}
	env.ForeverMacroManagerCharacterDB = saved
	env.GetNumSpecGroups = function() return world.groupCount end
	env.UnitCastingInfo = function()
		world.castReads = (world.castReads or 0) + 1
		if world.casting then return "Changing talents" end
	end
	env.UnitChannelInfo = function() if world.channeling then return "Channel" end end
	env.C_SpecializationInfo = {
		GetActiveSpecGroup = function() return world.group end,
		SetActiveSpecGroup = function(index)
			world.switches[#world.switches + 1] = index
			world.casting = true
			if not world.deferCast then
				world:event("UNIT_SPELLCAST_SENT", "player", "", "switch-" .. #world.switches, ACTIVATION_SPELLS[index])
			end
			if world.onSwitch then world.onSwitch(index) end
			-- No return value in the native API.
		end,
	}
	env.C_EquipmentSet = {
		GetEquipmentSetIDs = function()
			local ids = {}
			for id in pairs(world.sets) do ids[#ids + 1] = id end
			return ids
		end,
		GetEquipmentSetInfo = function(id)
			local set = world.sets[id]
			if set then return set.name, 1, id, set.equipped, 10, 0, 10, set.missing, 0 end
		end,
		EquipmentSetContainsLockedItems = function(id) return world.sets[id].locked or false end,
		UseEquipmentSet = function(id)
			world.uses[#world.uses + 1] = id
			world:event("EQUIPMENT_SWAP_PENDING")
			if world.onUse then return world.onUse(id) end
			return true
		end,
	}
	env.LibStub = function()
		return {
			GetDataObjectByName = function(_, name) return world.objects[name] end,
			NewDataObject = function(_, name, object) world.objects[name] = object; return object end,
		}
	end
	ns.AnnouncementNotice = function(message) world.messages[#world.messages + 1] = message end
	world:load("SpecGear.lua")
	world:load("SpecGearBroker.lua")
	world:event("PLAYER_LOGIN")
	function world:activate(index, previous)
		self.group = index
		self:event("ACTIVE_TALENT_GROUP_CHANGED", index, previous)
	end
	function world:stop(guid)
		self.casting = false
		local spellID = ACTIVATION_SPELLS[self.switches[#self.switches]]
		self:event("UNIT_SPELLCAST_SUCCEEDED", "player", guid or ("switch-" .. #self.switches), spellID)
		self:event("UNIT_SPELLCAST_STOP", "player", guid or ("switch-" .. #self.switches), spellID)
	end
	function world:completeGear(id, result)
		if result then
			for other, set in pairs(self.sets) do set.equipped = other == id end
		end
		self:event("EQUIPMENT_SWAP_FINISHED", result, id)
	end
	return world, ns
end

describe("native spec and gear toggle", function()
	it("never dispatches other units' spellcast traffic while idle or pending, preserving the player switch", function()
		local world, ns = setup({ specGear = { [2] = 7 } })
		local dispatched = 0
		for _, frame in ipairs(world.frames) do
			if frame.registered.UNIT_SPELLCAST_SENT then
				frame:HookScript("OnEvent", function(_, event)
					if event:find("^UNIT_SPELLCAST_") then dispatched = dispatched + 1 end
				end)
			end
		end
		local function otherUnits()
			for _, unit in ipairs({ "target", "party1", "nameplate1" }) do
				world:event("UNIT_SPELLCAST_SENT", unit, "", "other-cast", 63644)
				for _, event in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP",
					"UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_FAILED_QUIET",
					"UNIT_SPELLCAST_INTERRUPTED" }) do
					world:event(event, unit, "other-cast", 63644)
				end
			end
		end
		otherUnits()
		assert.equals(0, dispatched)
		ns.ToggleSpecGear()
		assert.equals(1, dispatched)
		otherUnits()
		assert.equals(1, dispatched)
		world:stop()
		world:activate(2, 1)
		world:tick()
		assert.equals(3, dispatched)
		assert.same({ 7 }, world.uses)
	end)

	it("uses native group activation with no return, waits for group and cast exit, then confirms actual gear", function()
		local world, ns = setup()
		ns.SetSpecGearMapping(2, 7)
		assert.is_true(ns.ToggleSpecGear())
		assert.same({ 2 }, world.switches)
		assert.same({}, world.uses)
		world:activate(2, 1)
		assert.same({}, world.uses)
		world:stop()
		world:tick()
		assert.same({ 7 }, world.uses)
		assert.is_true(ns.SpecGearSnapshot().pending)
		assert.equals("Tank", ns.SpecGearSnapshot().gear)
		world:completeGear(7, true)
		assert.is_false(ns.SpecGearSnapshot().pending)
		assert.equals("Healer", ns.SpecGearSnapshot().gear)
	end)

	it("supports reverse toggles and native set ID zero", function()
		local world, ns = setup({ specGear = { [1] = 0 } })
		world.group = 2
		ns.ToggleSpecGear()
		world:stop()
		assert.same({}, world.uses)
		world:activate(1, 2)
		world:tick()
		assert.same({ 1 }, world.switches)
		assert.same({}, world.uses)
		assert.matches("already equipped", ns.SpecGearSnapshot().status)
	end)

	it("defaults to spec only and ignores all manual group changes, including after reload", function()
		local world, ns = setup()
		ns.ToggleSpecGear()
		world:stop()
		world:activate(2, 1)
		world:tick()
		assert.same({}, world.uses)
		assert.matches("spec%-only", ns.SpecGearSnapshot().status)
		ns.SetSpecGearMapping(1, 0)
		world:activate(1, 2)
		assert.same({}, world.uses)
		local reloaded, fresh = setup(world.env.ForeverMacroManagerCharacterDB)
		reloaded:activate(2, 1)
		assert.same({}, reloaded.uses)
		assert.is_false(fresh.SpecGearSnapshot().pending)
	end)

	it("persists mappings in character SavedVariables, not the account database", function()
		local world, ns = setup()
		world.env.ForeverMacroManagerDB = { unrelated = true }
		ns.SetSpecGearMapping(1, 0)
		ns.SetSpecGearMapping(2, 7)
		assert.same({ specGear = { [1] = 0, [2] = 7 } }, world.env.ForeverMacroManagerCharacterDB)
		assert.same({ unrelated = true }, world.env.ForeverMacroManagerDB)
		local _, other = setup()
		assert.same({}, other.SpecGearSnapshot().mappings)
	end)

	it("rejects repeated presses and mapping edits without duplicating or redirecting the pending request", function()
		local world, ns = setup()
		ns.SetSpecGearMapping(2, 7)
		ns.ToggleSpecGear()
		assert.is_false(ns.ToggleSpecGear())
		assert.is_false(ns.SetSpecGearMapping(2, 0))
		world:stop()
		world:activate(2, 1)
		world:tick()
		assert.same({ 2 }, world.switches)
		assert.same({ 7 }, world.uses)
	end)

	for _, event in ipairs({ "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_FAILED_QUIET", "UNIT_SPELLCAST_INTERRUPTED" }) do
		it("cancels on correlated " .. event .. " and ignores later activation", function()
			local world, ns = setup({ specGear = { [2] = 7 } })
			ns.ToggleSpecGear()
			world:event(event, "player", "switch-1", 63644)
			world:stop()
			world:activate(2, 1)
			assert.same({}, world.uses)
			assert.is_false(ns.SpecGearSnapshot().pending)
		end)
	end

	it("ignores stale cast completions and failures from a previous request", function()
		local world, ns = setup({ specGear = { [2] = 7 } })
		ns.ToggleSpecGear()
		world:event("UNIT_SPELLCAST_INTERRUPTED", "player", "switch-1", 63644)
		world.casting = false
		ns.ToggleSpecGear()
		world:event("UNIT_SPELLCAST_FAILED", "player", "switch-1", 63644)
		world:event("UNIT_SPELLCAST_STOP", "player", "switch-1", 63644)
		world:activate(2, 1)
		assert.same({}, world.uses)
		world:stop("switch-2")
		world:tick()
		assert.same({ 7 }, world.uses)
	end)

	it("cancels rather than adopting an unrelated player cast", function()
		local world, ns = setup({ specGear = { [2] = 7 } })
		ns.ToggleSpecGear()
		world:event("UNIT_SPELLCAST_START", "player", "other-cast", 123)
		world:stop()
		world:activate(2, 1)
		assert.same({}, world.uses)
		assert.is_false(ns.SpecGearSnapshot().pending)
	end)

	it("does not mistake unrelated units or stale equipment completions for this request", function()
		local world, ns = setup({ specGear = { [2] = 7 } })
		ns.ToggleSpecGear()
		world:event("UNIT_SPELLCAST_FAILED", "target", "switch-1", 63644)
		world:stop()
		world:activate(2, 1)
		world:tick()
		world:event("EQUIPMENT_SWAP_FINISHED", true, 0)
		assert.is_true(ns.SpecGearSnapshot().pending)
		world:completeGear(7, true)
		assert.is_false(ns.SpecGearSnapshot().pending)
	end)

	it("rejects combat and cancels in-flight work permanently on combat entry", function()
		local world, ns = setup({ specGear = { [2] = 7 } })
		world.combat = true
		assert.is_false(ns.ToggleSpecGear())
		assert.same({}, world.switches)
		world.combat = false
		ns.ToggleSpecGear()
		world.combat = true
		world:event("PLAYER_REGEN_DISABLED")
		world:stop()
		world:activate(2, 1)
		world:tick()
		world.combat = false
		world:event("PLAYER_REGEN_ENABLED")
		assert.same({}, world.uses)
	end)

	for _, defect in ipairs({ "deleted", "missing", "locked" }) do
		it("skips a " .. defect .. " destination set without claiming it is equipped", function()
			local world, ns = setup({ specGear = { [2] = 7 } })
			ns.ToggleSpecGear()
			if defect == "deleted" then world.sets[7] = nil
			elseif defect == "missing" then world.sets[7].missing = 1
			else world.sets[7].locked = true end
			world:stop()
			world:activate(2, 1)
			world:tick()
			assert.same({}, world.uses)
			assert.equals("Tank", ns.SpecGearSnapshot().gear)
			assert.is_false(ns.SpecGearSnapshot().pending)
		end)
	end

	it("reports native equipment rejection and failed completion without projecting the mapping", function()
		local world, ns = setup({ specGear = { [2] = 7 } })
		world.onUse = function() return false end
		ns.ToggleSpecGear()
		world:stop()
		world:activate(2, 1)
		world:tick()
		assert.matches("request failed", ns.SpecGearSnapshot().status)
		assert.equals("Tank", ns.SpecGearSnapshot().gear)
	end)

	it("checks the actual equipped flag even if the native finish event says success", function()
		local world, ns = setup({ specGear = { [2] = 7 } })
		ns.ToggleSpecGear()
		world:stop()
		world:activate(2, 1)
		world:tick()
		world:event("EQUIPMENT_SWAP_FINISHED", true, 7)
		assert.matches("incomplete", ns.SpecGearSnapshot().status)
		assert.equals("Tank", ns.SpecGearSnapshot().gear)
	end)

	it("handles synchronous native activation and equipment completion without losing correlation", function()
		local world, ns = setup({ specGear = { [2] = 7 } })
		world.onSwitch = function(index)
			world.casting = false
			world:event("UNIT_SPELLCAST_SUCCEEDED", "player", "switch-1", 63644)
			world:activate(index, 1)
		end
		world.onUse = function(id) world:completeGear(id, true); return true end
		ns.ToggleSpecGear()
		assert.same({}, world.uses)
		world:tick()
		assert.same({ 7 }, world.uses)
		assert.is_false(ns.SpecGearSnapshot().pending)
		assert.equals("Healer", ns.SpecGearSnapshot().gear)
	end)

	it("bounds silent requests and never treats time passage as activation", function()
		local world, ns = setup({ specGear = { [2] = 7 } })
		ns.ToggleSpecGear()
		world.now = 16
		world:tick()
		world:stop()
		world:activate(2, 1)
		assert.same({}, world.uses)
		assert.is_false(ns.SpecGearSnapshot().pending)
	end)

	it("fails closed on unavailable native APIs and unreadable equipment state", function()
		local world, ns = setup({ specGear = { [2] = 7 } })
		world.env.C_SpecializationInfo.SetActiveSpecGroup = nil
		assert.is_false(ns.ToggleSpecGear())
		assert.same({}, world.switches)
		world.env.C_EquipmentSet.GetEquipmentSetIDs = function() error("unavailable") end
		assert.equals("Gear unavailable", ns.SpecGearSnapshot().gear)
	end)

	it("uses the same one-shot path for slash and independently registered broker clicks", function()
		local world, ns = setup()
		local object = world.objects.ForeverMacroManagerSpecGear
		assert.is_truthy(object)
		world.env.SlashCmdList.FOREVERMACROMANAGERSPECSWAP()
		assert.same({ 2 }, world.switches)
		world:stop()
		world:activate(2, 1)
		world:tick()
		object.OnClick(nil, "LeftButton")
		assert.same({ 2, 1 }, world.switches)
		assert.matches("Secondary", object.text)
		assert.matches("Tank", object.text)
		assert.is_true(ns.SpecGearSnapshot().pending)
	end)

	it("waits through native STOP teardown with bounded native-state checks", function()
		local world, ns = setup({ specGear = { [2] = 7 } })
		ns.ToggleSpecGear()
		world:activate(2, 1)
		world:event("UNIT_SPELLCAST_SUCCEEDED", "player", "switch-1", 63644)
		world:event("UNIT_SPELLCAST_STOP", "player", "switch-1", 63644)
		assert.same({}, world.uses)
		world.casting = false
		world:tick()
		assert.same({ 7 }, world.uses)
		for _ = 1, 10 do world:tick() end
		assert.same({ 7 }, world.uses)
	end)

	it("never completes expired work even when its activation event precedes the expiry frame", function()
		local world, ns = setup({ specGear = { [2] = 7 } })
		ns.ToggleSpecGear()
		world.casting, world.now = false, 20
		world:activate(2, 1)
		assert.same({}, world.uses)
		assert.is_false(ns.SpecGearSnapshot().pending)
	end)

	it("does not adopt a manual group change after a silently rejected request with no cast identity", function()
		local world, ns = setup({ specGear = { [2] = 7 } })
		world.env.C_SpecializationInfo.SetActiveSpecGroup = function(index)
			world.switches[#world.switches + 1] = index
		end
		ns.ToggleSpecGear()
		world:activate(2, 1)
		assert.same({}, world.uses)
		assert.is_false(ns.SpecGearSnapshot().pending)
	end)

	for _, event in ipairs({ "PLAYER_LEAVING_WORLD", "PLAYER_ENTERING_WORLD", "EQUIPMENT_SWAP_PENDING" }) do
		it("cancels outstanding intent on " .. event, function()
			local world, ns = setup({ specGear = { [2] = 7 } })
			ns.ToggleSpecGear()
			world:event(event)
			world:stop()
			world:activate(2, 1)
			assert.same({}, world.uses)
			assert.is_false(ns.SpecGearSnapshot().pending)
		end)
	end

	it("rejects single-group, casting and channeling starts without invoking the native toggle", function()
		local world, ns = setup()
		world.groupCount = 1
		assert.is_false(ns.ToggleSpecGear())
		world.groupCount, world.casting = 2, true
		assert.is_false(ns.ToggleSpecGear())
		world.casting, world.channeling = false, true
		assert.is_false(ns.ToggleSpecGear())
		assert.same({}, world.switches)
	end)

	it("skips gear if the native locked-item check throws", function()
		local world, ns = setup({ specGear = { [2] = 7 } })
		world.env.C_EquipmentSet.EquipmentSetContainsLockedItems = function() error("unavailable") end
		ns.ToggleSpecGear()
		world:stop()
		world:activate(2, 1)
		world:tick()
		assert.same({}, world.uses)
		assert.matches("locked or unavailable", ns.SpecGearSnapshot().status)
	end)

	it("shows actual mixed and multiple matching sets and responds to manual gear events", function()
		local world, ns = setup({ specGear = { [2] = 7 } })
		local object = world.objects.ForeverMacroManagerSpecGear
		world.sets[0].equipped = false
		world:event("PLAYER_EQUIPMENT_CHANGED", 1)
		assert.matches("Mixed / no set", object.text, 1, true)
		world.sets[0].equipped, world.sets[7].equipped = true, true
		world:event("EQUIPMENT_SETS_CHANGED")
		assert.equals("Tank / Healer", ns.SpecGearSnapshot().gear)
		assert.matches("Tank / Healer", object.text, 1, true)
		assert.same({}, world.uses)
	end)

	it("treats native error and false completion as failure with actual equipment still displayed", function()
		local world, ns = setup({ specGear = { [2] = 7 } })
		ns.ToggleSpecGear()
		world:stop()
		world:activate(2, 1)
		world:tick()
		world:completeGear(7, false)
		assert.is_false(ns.SpecGearSnapshot().pending)
		assert.equals("Tank", ns.SpecGearSnapshot().gear)
		assert.matches("failed or is incomplete", ns.SpecGearSnapshot().status)
	end)

	it("synchronizes character mappings between native settings and the Custom form", function()
		local world, ns = setup()
		ns.ThemeText = function() end
		world:load("Settings.lua")
		local config = { enabled = false, sayFallback = false, template = "{spell}", output = "AUTO" }
		ns.CreateAnnouncementSettings(world.env.UIParent, config, "NativeSpec")
		ns.CreateAnnouncementSettings(world.env.UIParent, config, "CustomSpec")
		local native = world.named.NativeSpecSpecGear2
		local custom = world.named.CustomSpecSpecGear2
		native.menu[3].action()
		assert.equals("Healer", native.text)
		assert.equals("Healer", custom.text)
		custom.menu[1].action()
		assert.equals("Spec only (no gear change)", native.text)
		assert.is_nil(world.env.ForeverMacroManagerCharacterDB.specGear[2])
	end)

	it("never substitutes STOP for successful completion of the initiating cast", function()
		local world, ns = setup({ specGear = { [2] = 7 } })
		ns.ToggleSpecGear()
		world.casting = false
		world:event("UNIT_SPELLCAST_STOP", "player", "switch-1", 63644)
		world:activate(2, 1)
		world:tick()
		assert.same({}, world.uses)
		world:event("UNIT_SPELLCAST_SUCCEEDED", "player", "switch-1", 63644)
		world:tick()
		assert.same({ 7 }, world.uses)
	end)

	it("rejects a stale group event whose previous group does not match the request", function()
		local world, ns = setup({ specGear = { [2] = 7 } })
		ns.ToggleSpecGear()
		world:stop()
		world:activate(2, 2)
		assert.same({}, world.uses)
		assert.is_false(ns.SpecGearSnapshot().pending)
	end)

	it("cancels throwing native activation and never runs late equipment work", function()
		local world, ns = setup({ specGear = { [2] = 7 } })
		world.env.C_SpecializationInfo.SetActiveSpecGroup = function() error("native rejected") end
		assert.is_false(ns.ToggleSpecGear())
		world:activate(2, 1)
		assert.same({}, world.uses)
		assert.is_false(ns.SpecGearSnapshot().pending)
	end)

	it("reports missing mapped-equipment API after spec success without touching equipment", function()
		local world, ns = setup({ specGear = { [2] = 7 } })
		ns.ToggleSpecGear()
		world.env.C_EquipmentSet.UseEquipmentSet = nil
		world:stop()
		world:activate(2, 1)
		world:tick()
		assert.same({}, world.uses)
		assert.matches("equipment API unavailable", ns.SpecGearSnapshot().status)
	end)

	it("correlates the expected native activation cast when first SENT and START arrive after the API returns", function()
		local world, ns = setup({ specGear = { [2] = 7 } })
		world.deferCast = true
		ns.ToggleSpecGear()
		world:event("UNIT_SPELLCAST_SENT", "player", "", "switch-1", 63644)
		world:event("UNIT_SPELLCAST_START", "player", "switch-1", 63644)
		world:stop()
		world:activate(2, 1)
		world:tick()
		assert.same({ 7 }, world.uses)
	end)

	it("can identify the expected delayed native START without receiving SENT", function()
		local world, ns = setup({ specGear = { [2] = 7 } })
		world.deferCast = true
		ns.ToggleSpecGear()
		world:event("UNIT_SPELLCAST_START", "player", "switch-1", 63644)
		world:stop()
		world:activate(2, 1)
		world:tick()
		assert.same({ 7 }, world.uses)
	end)

	it("waits for native cast teardown beyond the first deferred frame after confirmed activation and success", function()
		local world, ns = setup({ specGear = { [2] = 7 } })
		ns.ToggleSpecGear()
		world:activate(2, 1)
		world:event("UNIT_SPELLCAST_SUCCEEDED", "player", "switch-1", 63644)
		world:event("UNIT_SPELLCAST_STOP", "player", "switch-1", 63644)
		world:tick()
		assert.same({}, world.uses)
		world.casting, world.now = false, 0.3
		world:tick()
		assert.same({ 7 }, world.uses)
	end)

	it("does not adopt an unrelated delayed first cast even if the group later matches", function()
		local world, ns = setup({ specGear = { [2] = 7 } })
		world.deferCast = true
		ns.ToggleSpecGear()
		world:event("UNIT_SPELLCAST_SENT", "player", "", "unrelated", 123)
		world:event("UNIT_SPELLCAST_SUCCEEDED", "player", "unrelated", 123)
		world.casting = false
		world:activate(2, 1)
		world:tick()
		assert.same({}, world.uses)
		assert.is_false(ns.SpecGearSnapshot().pending)
	end)

	it("cancels a superseded native group request before synchronous manual activation can equip addon gear", function()
		local world, ns = setup({ specGear = { [2] = 7 } })
		world.deferCast = true
		ns.ToggleSpecGear()
		world.deferCast = false
		world.onSwitch = function(index)
			world:stop("switch-2")
			world:activate(index, 1)
		end
		world.env.C_SpecializationInfo.SetActiveSpecGroup(2)
		world:tick()
		assert.same({}, world.uses)
		assert.is_false(ns.SpecGearSnapshot().pending)
		assert.matches("Another talent%-group request", ns.SpecGearSnapshot().status)
	end)

	it("ignores an old activation SENT before the delayed cast belonging to a fresh request", function()
		local world, ns = setup({ specGear = { [2] = 7 } })
		ns.ToggleSpecGear()
		world:event("UNIT_SPELLCAST_INTERRUPTED", "player", "switch-1", 63644)
		world.casting, world.deferCast = false, true
		ns.ToggleSpecGear()
		world:event("UNIT_SPELLCAST_SENT", "player", "", "switch-1", 63644)
		world:event("UNIT_SPELLCAST_SENT", "player", "", "switch-2", 63644)
		world:stop("switch-2")
		world:activate(2, 1)
		world:tick()
		assert.same({ 7 }, world.uses)
	end)

	it("does not infer success from polling and stops all teardown checks at the request deadline", function()
		local world, ns = setup({ specGear = { [2] = 7 } })
		ns.ToggleSpecGear()
		world:activate(2, 1)
		world:event("UNIT_SPELLCAST_SUCCEEDED", "player", "switch-1", 63644)
		world:tick()
		world.now = 2
		world:tick()
		assert.same({}, world.uses)
		world.now = 16
		world:tick()
		world.casting, world.now = false, 17
		world:tick()
		assert.same({}, world.uses)
		assert.is_false(ns.SpecGearSnapshot().pending)
	end)

	it("rate-limits native cast teardown queries while the confirmed request is still casting", function()
		local world, ns = setup({ specGear = { [2] = 7 } })
		ns.ToggleSpecGear()
		world:activate(2, 1)
		world:event("UNIT_SPELLCAST_SUCCEEDED", "player", "switch-1", 63644)
		world:tick()
		local reads = world.castReads
		world.now = 0.05
		for _ = 1, 50 do world:tick() end
		assert.equals(reads, world.castReads)
		world.now = 0.1
		world:tick()
		assert.equals(reads + 1, world.castReads)
		assert.same({}, world.uses)
	end)
end)
