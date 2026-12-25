local _, Private = ...

local ipairs = ipairs
local strmatch = string.match
local tinsert = table.insert
local tremove = table.remove
local wipe = table.wipe

local C_Timer_After = C_Timer.After
local CreateFrame = CreateFrame
local InCombatLockdown = InCombatLockdown
local IsInGroup = IsInGroup
local IsResting = IsResting
local UnitGUID = UnitGUID
local UnitIsDeadOrGhost = UnitIsDeadOrGhost
local UnitOnTaxi = UnitOnTaxi
local issecretvalue = issecretvalue

local objects = Private.Objects
local baseObjects = Private.BaseObjects
local customObjects = Private.CustomObjects
local holder = Private.Holder

local refreshPending, groupPending, watchingGroup = false, false, false

local events = CreateFrame('Frame')

local function SetGroupWatch(watch)
	if watchingGroup == watch then return end
	watchingGroup = watch

	if watch then
		events:RegisterEvent('UNIT_AURA')
		events:RegisterEvent('UNIT_CONNECTION')
		events:RegisterEvent('UNIT_FLAGS')
	else
		events:UnregisterEvent('UNIT_AURA')
		events:UnregisterEvent('UNIT_CONNECTION')
		events:UnregisterEvent('UNIT_FLAGS')
	end
end

function Private:Refresh()
	refreshPending = false

	local db = Private.db
	local preview = Private.unlocked
	local hidden = not preview and (not db.enabled or UnitIsDeadOrGhost('player') or (db.hideTaxi and UnitOnTaxi('player')) or (db.hideResting and IsResting()) or (db.hideCombat and Private.inCombat))
	holder:SetShown(not hidden)

	local wantsGroup, changed = false, Private.layoutDirty

	for _, object in ipairs(objects) do
		local settings = object.settings
		local active

		if object.kind == 'group' then
			local wanted = not hidden and not preview and object.parent.loaded and settings.group and IsInGroup()
			local missing = 0

			if wanted and not Private:HasSecretAuras(object) then
				wantsGroup = true
				missing = Private:CountMissing(object.def, settings.extra)
			end

			if object.missing ~= missing then
				object.missing = missing
				object.count:SetText(missing)
			end

			active = missing > 0
		else
			-- Containers run without the holder, turning the addon off has to unload them
			object.loaded = db.enabled and Private:IsLoaded(object)

			if preview then
				active = settings.enabled and object.available or false
			else
				active = object.loaded

				if active and not hidden and object.def.target then
					wantsGroup = wantsGroup or not Private:HasSecretAuras(object)
					active = Private:NeedsTarget(object)
				end
			end
		end

		if object.active ~= active then
			object.active = active
			changed = true
		end
	end

	SetGroupWatch(wantsGroup)

	if changed then
		Private:Layout()
	end

	Private:UpdateClicks()
end

function Private:ScheduleRefresh()
	if refreshPending then return end
	refreshPending = true

	C_Timer_After(0.1, Private.Refresh)
end

-- Own timer, so the slow group recount never holds back a regular refresh
local function RefreshGroup()
	groupPending = false
	Private:Refresh()
end

-- Custom pool objects are reused, a new spell list only swaps the candidate filter
local function SyncCustomEntry(index, entry)
	local object = customObjects[index]
	local def = { key = 'custom' .. index, spells = entry.spells }

	if not object then
		object = Private:CreateObject('aura', def, entry)
		customObjects[index] = object
	elseif object.def.spells ~= entry.spells then
		Private:SetFilters(object, entry.spells)
	end

	object.def = def
	object.settings = entry
	object.candidates = entry.spells
	object.available = true
	tinsert(objects, object)
end

function Private:SyncCustom()
	wipe(objects)

	for _, object in ipairs(baseObjects) do
		tinsert(objects, object)
	end

	local general, custom = Private.generalDB.custom, Private.classDB.custom
	for i, entry in ipairs(general) do
		SyncCustomEntry(i, entry)
	end

	for i, entry in ipairs(custom) do
		SyncCustomEntry(#general + i, entry)
	end

	for i = #general + #custom + 1, #customObjects do
		Private:ReleaseObject(customObjects[i])
	end

	Private:UpdateCastMap()
	Private:UpdateStyle()
end

-- Settings of another class have no object, the group counter shares the table and reads the list on its next count
function Private:SetExtraSpells(settings, spells)
	settings.extra = spells

	for _, object in ipairs(baseObjects) do
		if object.settings == settings and object.kind == 'aura' then
			Private:SetFilters(object, object.def.spells, spells)
		end
	end

	Private:Refresh()
end

-- Loading the section again fills the defaults of the new entry
function Private:AddCustom(section, spells)
	tinsert(Private:LoadSection(section).custom, { spells = spells })
	Private:LoadSection(section)
	Private:SyncCustom()
end

function Private:RemoveCustom(section, index)
	tremove(Private:LoadSection(section).custom, index)
	Private:SyncCustom()
end

local function BuildObjects()
	local class = Private.Class

	for _, def in ipairs(Private.Reminders) do
		if not def.class or def.class == class then
			local db = Private:IsInSection(def, class) and Private.classDB or Private.generalDB
			local settings = db.reminders[def.key]
			local object = Private:CreateObject((def.enchant and 'enchant') or (def.target and 'target') or (def.spells and 'aura') or 'plain', def, settings)
			object.available = not def.class and not def.enchant
			object.reagents = def.reagents or (def.classReagents and def.classReagents[class])
			object.known = def.classKnown and def.classKnown[class]
			object.shield = def.classShield and def.classShield[class]
			object.candidates = def.cast or (def.classCast and def.classCast[class]) or object.known or def.known or def.spells

			-- Items a click uses, weapon reminders take the class reagents first (rogue poisons)
			local items = (def.enchant and object.reagents) or def.use
			object.items = items and Private:IDMap(items)
			tinsert(baseObjects, object)

			if def.group then
				local counter = Private:CreateObject('group', def, settings)
				counter.parent = object
				tinsert(baseObjects, counter)
			end
		end
	end
end

events:RegisterEvent('PLAYER_LOGIN')
events:SetScript('OnEvent', function(_, event, arg1, _, spellID)
	if event == 'UNIT_AURA' or event == 'UNIT_CONNECTION' or event == 'UNIT_FLAGS' then
		-- UNIT_AURA hides its unit in combat, any change recounts then
		if not groupPending and (issecretvalue(arg1) or arg1 == 'player' or strmatch(arg1, '^party%d') or strmatch(arg1, '^raid%d')) then
			groupPending = true
			C_Timer_After(1, RefreshGroup)
		end
	elseif event == 'UNIT_PET' or event == 'UNIT_HEALTH' then
		Private:UpdatePet()
	elseif event == 'SPELL_UPDATE_COOLDOWN' then
		Private:UpdateCooldown()
	elseif event == 'UNIT_SPELLCAST_SUCCEEDED' then
		Private:UpdateCast(spellID)
	elseif event == 'PLAYER_REGEN_DISABLED' then
		Private.inCombat = true
		Private:Refresh()
	elseif event == 'PLAYER_REGEN_ENABLED' then
		Private.inCombat = false
		Private:Refresh()
	elseif event == 'SPELLS_CHANGED' then
		Private:UpdateKnown()
		Private:UpdateEquipment()
		Private:UpdateTracking()
		Private:ScheduleRefresh()
	elseif event == 'MINIMAP_UPDATE_TRACKING' then
		Private:UpdateTracking()
		Private:ScheduleRefresh()
	elseif event == 'PLAYER_EQUIPMENT_CHANGED' then
		Private:UpdateEquipment()
		Private:ScheduleRefresh()
	elseif event == 'PLAYER_ENTERING_WORLD' or event == 'ZONE_CHANGED_NEW_AREA' then
		-- The global cooldown never runs through a loading screen, a zone change can catch it
		if event == 'PLAYER_ENTERING_WORLD' then
			Private:UpdateCooldown()
		end

		Private:UpdateZone()
		Private:UpdatePet()
		Private:UpdateTracking()
		Private:ScheduleRefresh()
	elseif event == 'PLAYER_CONTROL_LOST' or event == 'PLAYER_CONTROL_GAINED' then
		-- Taxi state can lag behind the control event
		Private:ScheduleRefresh()
		C_Timer_After(1, Private.Refresh)
	elseif event == 'PLAYER_LOGIN' then
		Private:InitializeDB()

		Private.playerGUID = UnitGUID('player')
		Private.inCombat = InCombatLockdown()

		BuildObjects()
		Private:UpdateKnown()
		Private:UpdateEquipment()
		Private:UpdateZone()
		Private:UpdatePet()
		Private:UpdateTracking()

		Private:UpdatePosition()
		Private:SyncCustom()
		Private:CreateOptions()

		events:RegisterEvent('PLAYER_ENTERING_WORLD')
		events:RegisterEvent('ZONE_CHANGED_NEW_AREA')
		events:RegisterEvent('GROUP_ROSTER_UPDATE')
		events:RegisterEvent('PLAYER_REGEN_DISABLED')
		events:RegisterEvent('PLAYER_REGEN_ENABLED')
		events:RegisterEvent('PLAYER_UPDATE_RESTING')
		events:RegisterEvent('PLAYER_DEAD')
		events:RegisterEvent('PLAYER_ALIVE')
		events:RegisterEvent('PLAYER_UNGHOST')
		events:RegisterEvent('PLAYER_CONTROL_LOST')
		events:RegisterEvent('PLAYER_CONTROL_GAINED')
		events:RegisterEvent('SPELLS_CHANGED')
		events:RegisterEvent('PLAYER_EQUIPMENT_CHANGED')
		events:RegisterEvent('MINIMAP_UPDATE_TRACKING')
		events:RegisterEvent('ADDON_RESTRICTION_STATE_CHANGED')
		events:RegisterEvent('PLAYER_MOUNT_DISPLAY_CHANGED')

		for _, object in ipairs(baseObjects) do
			if object.def.pet then
				events:RegisterUnitEvent('UNIT_PET', 'player')
				events:RegisterUnitEvent('UNIT_HEALTH', 'pet')
			elseif object.reagents or object.def.items then
				events:RegisterEvent('BAG_UPDATE_DELAYED')
			elseif object.def.cooldown then
				events:RegisterEvent('SPELL_UPDATE_COOLDOWN')
				events:RegisterUnitEvent('UNIT_SPELLCAST_SUCCEEDED', 'player')
			end
		end
	else
		Private:ScheduleRefresh()
	end
end)
