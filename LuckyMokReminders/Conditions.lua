local _, Private = ...

local ipairs = ipairs
local wipe = table.wipe

local C_Timer_After = C_Timer.After
local CanUseItem = C_PlayerInfo.CanUseItem
local GetAuraDataBySpellName = C_UnitAuras.GetAuraDataBySpellName
local GetBestMapForUnit = C_Map.GetBestMapForUnit
local GetInventoryItemID = GetInventoryItemID
local GetItemCooldown = C_Container.GetItemCooldown
local GetItemCount = C_Item.GetItemCount
local GetItemInfoInstant = C_Item.GetItemInfoInstant
local GetNumGroupMembers = GetNumGroupMembers
local GetNumTrackingTypes = C_Minimap.GetNumTrackingTypes
local GetSpellCooldown = C_Spell.GetSpellCooldown
local GetSpellName = C_Spell.GetSpellName
local GetTime = GetTime
local GetTrackingInfo = C_Minimap.GetTrackingInfo
local GetUnitAuraBySpellID = C_UnitAuras.GetUnitAuraBySpellID
local IsInGroup = IsInGroup
local IsInInstance = IsInInstance
local IsInRaid = IsInRaid
local IsMounted = IsMounted
local IsSpellInRange = C_Spell.IsSpellInRange
local IsSpellKnown = C_SpellBook.IsSpellKnown
local ShouldAurasBeSecret = C_Secrets.ShouldAurasBeSecret
local ShouldSpellAuraBeSecret = C_Secrets.ShouldSpellAuraBeSecret
local SpellHasRange = C_Spell.SpellHasRange
local UnitClass = UnitClass
local UnitDistanceSquared = UnitDistanceSquared
local UnitExists = UnitExists
local UnitGUID = UnitGUID
local UnitGroupRolesAssigned = UnitGroupRolesAssigned
local UnitIsConnected = UnitIsConnected
local UnitIsDead = UnitIsDead
local UnitIsDeadOrGhost = UnitIsDeadOrGhost
local issecretvalue = issecretvalue

local ArmorShield = Enum.ItemArmorSubclass.Shield
local ItemClassArmor = Enum.ItemClass.Armor
local ItemClassWeapon = Enum.ItemClass.Weapon
local WeaponFishingPole = Enum.ItemWeaponSubclass.Fishingpole

local baseObjects = Private.BaseObjects
local partyUnits, raidUnits = {}, {}
for i = 1, 4 do partyUnits[i] = 'party' .. i end
for i = 1, 40 do raidUnits[i] = 'raid' .. i end
local trackable, tracked = {}, {}
Private.Trackable = trackable

-- Scenario covers delves, everything not listed (player housing too) is the world
local zones = { party = 'dungeon', scenario = 'dungeon', raid = 'raid', arena = 'pvp', pvp = 'pvp' }
local currentZone, petMissing = 'world', false

function Private:HasAura(unit, spells)
	for _, spellID in ipairs(spells) do
		if GetUnitAuraBySpellID(unit, spellID) then
			return true
		end
	end

	return false
end

local function IsAnySecret(spells)
	for _, spellID in ipairs(spells) do
		if ShouldSpellAuraBeSecret(spellID) then
			return true
		end
	end

	return false
end

-- A lookup on a secret aura returns nothing and would read as missing, never secret ones work in every state
function Private:HasSecretAuras(object)
	if not ShouldAurasBeSecret() then return false end

	local spells, extra = object.def.spells, object.settings.extra
	return (spells and IsAnySecret(spells)) or (extra and IsAnySecret(extra)) or false
end

-- The first listed item that is in the bags
function Private:GetOwnedItem(items)
	for _, itemID in ipairs(items) do
		if GetItemCount(itemID) > 0 then
			return itemID
		end
	end
end

-- Checks the settings, level and class, and for some weapon items the type of the held weapon
function Private:CanUseItem(object, itemID)
	local types, excluded = Private.WeaponTypes[itemID], object.settings.excluded
	if excluded and excluded[itemID] then return false end

	return CanUseItem(itemID) and (not types or types[object.weaponType] or false)
end

local function IsKnown(spells)
	for _, spellID in ipairs(spells) do
		if IsSpellKnown(spellID) then
			return true
		end
	end

	return false
end

-- Weapon and shield, both false for a fishing pole or a held item
local function GetHeldType(slot)
	local itemID = GetInventoryItemID('player', slot)
	if not itemID then
		return false, false
	end

	local _, _, _, _, _, classID, subClassID = GetItemInfoInstant(itemID)
	return classID == ItemClassWeapon and subClassID ~= WeaponFishingPole, classID == ItemClassArmor and subClassID == ArmorShield, subClassID
end

-- Reagents hold a reminder back until one is in the bags, items hide it while one is
function Private:IsLoaded(object)
	local def, settings = object.def, object.settings
	local show = settings.show
	if not settings.enabled or not object.available or not show[currentZone] then return false end
	if (show.group and not IsInGroup()) or (show.combat and not Private.inCombat) then return false end
	if def.pet and (not petMissing or IsMounted()) then return false end
	if object.tracked then return false end
	if object.reagents and not Private:GetOwnedItem(object.reagents) then return false end

	return not (def.items and Private:GetOwnedItem(def.items))
end

local function GetGroupUnits()
	if IsInRaid() then
		return raidUnits, GetNumGroupMembers()
	end

	return partyUnits, GetNumGroupMembers() - 1
end

-- Every rank of the buff shares its name, the PLAYER filter leaves only the own one
local function HasTargetAura(unit, object)
	local filter = object.settings.anyone and 'HELPFUL' or 'HELPFUL|PLAYER'
	local aura = GetAuraDataBySpellName(unit, GetSpellName(object.def.spells[1]), filter)
	if not aura then return false end

	object.expires = aura.expirationTime
	return true
end

local function IsHealer(unit)
	local role = UnitGroupRolesAssigned(unit)
	return not issecretvalue(role) and role == 'HEALER'
end

-- The first living healer, a dead one still keeps the reminder up
local function GetHealer()
	local units, total = GetGroupUnits()
	local dead

	for i = 1, total do
		local unit = units[i]
		if unit and UnitIsConnected(unit) and IsHealer(unit) then
			if not UnitIsDeadOrGhost(unit) then
				return unit
			end

			dead = dead or unit
		end
	end

	return dead
end

-- True while nobody in the group has a buff that goes on one member (Soulstone) and it is ready
-- With the healer setting only healers count, a group without one needs nothing
function Private:NeedsTarget(object)
	if Private.inCombat then return false end

	local healer = object.settings.healer
	object.healer = healer and GetHealer()
	if healer and not object.healer then return false end

	-- Between Mythic+ pulls the buff is secret, its last known end stands in for it
	local def = object.def
	if Private:HasSecretAuras(object) then
		return def.duration ~= nil and not object.onCooldown and not (object.expires and GetTime() < object.expires)
	end

	if not healer and HasTargetAura('player', object) then return false end

	local units, total = GetGroupUnits()
	for i = 1, total do
		local unit = units[i]
		if unit and UnitExists(unit) and (not healer or IsHealer(unit)) and HasTargetAura(unit, object) then
			return false
		end
	end

	object.expires = nil

	-- A stone in the bags has its own cooldown, anything up to 2 seconds is the global one
	local itemID = def.use and Private:GetOwnedItem(def.use)
	if itemID then
		local _, duration = GetItemCooldown(itemID)
		if duration and duration > 2 then return false end
	end

	return not object.onCooldown
end

-- Battle Shout has no range, only a 100 yard radius
-- Instances report no distance, there the map has to do
local function IsInRange(unit, spell)
	if SpellHasRange(spell) then
		return IsSpellInRange(spell, unit)
	end

	local distance, checked = UnitDistanceSquared(unit)
	if checked then
		return distance <= 10000
	end

	local unitMap, playerMap = GetBestMapForUnit(unit), GetBestMapForUnit('player')
	return not (unitMap and playerMap and unitMap ~= playerMap)
end

-- Only called while HasSecretAuras is false
function Private:CountMissing(object)
	local def, extra = object.def, object.settings.extra
	local spell = GetSpellName(object.parent.candidates[1])
	local units, total = GetGroupUnits()
	local manaOnly = def.group == 'MANA'
	local missing = 0

	for i = 1, total do
		local unit = units[i]
		if unit and UnitExists(unit) and UnitIsConnected(unit) and not UnitIsDeadOrGhost(unit) then
			local guid = UnitGUID(unit)
			local _, unitClass = UnitClass(unit)

			if not issecretvalue(guid) and guid ~= Private.playerGUID and not issecretvalue(unitClass) and (not manaOnly or Private.ManaClasses[unitClass]) then
				if IsInRange(unit, spell) and not Private:HasAura(unit, def.spells) and not Private:HasAura(unit, extra) then
					missing = missing + 1
				end
			end
		end
	end

	return missing
end

function Private:UpdateKnown()
	for _, object in ipairs(baseObjects) do
		local def = object.def
		if def.class and object.kind ~= 'group' then
			object.available = IsKnown(def.known or def.spells) and not (def.notKnown and IsKnown(def.notKnown))
		end
	end
end

function Private:UpdateEquipment()
	for _, object in ipairs(baseObjects) do
		if object.kind == 'enchant' then
			local weapon, shield, weaponType = GetHeldType(object.inventorySlot)
			object.hasShield, object.weaponType = shield, weaponType

			if shield then
				object.available = object.shield ~= nil and IsKnown(object.shield)
			else
				object.available = weapon and (not object.known or IsKnown(object.known))
			end

			object.icon:SetTexture(Private:GetIcon(object.def))
		end
	end
end

function Private:UpdateZone()
	local _, instanceType = IsInInstance()
	currentZone = zones[instanceType] or 'world'
end

function Private:UpdatePet()
	local missing = not UnitExists('pet') or UnitIsDead('pet')
	if petMissing ~= missing then
		petMissing = missing
		Private:ScheduleRefresh()
	end
end

-- No event marks the end of a cooldown, isOnGCD is only valid inside the event and stays out of this
local function RecheckCooldown()
	for _, object in ipairs(baseObjects) do
		if object.onCooldown then
			local info = GetSpellCooldown(object.def.cooldown)
			if info and info.isActive then
				C_Timer_After(10, RecheckCooldown)
			else
				object.onCooldown = false
				Private:ScheduleRefresh()
			end
		end
	end
end

-- The global cooldown does not count
function Private:UpdateCooldown()
	for _, object in ipairs(baseObjects) do
		if object.def.cooldown then
			local info = GetSpellCooldown(object.def.cooldown)
			local onCooldown = info ~= nil and info.isActive and not info.isOnGCD

			if object.onCooldown ~= onCooldown then
				object.onCooldown = onCooldown
				Private:ScheduleRefresh()

				if onCooldown then
					C_Timer_After(10, RecheckCooldown)
				end
			end
		end
	end
end

function Private:UpdateCast(spellID)
	if issecretvalue(spellID) then return end

	for _, object in ipairs(baseObjects) do
		if object.def.cooldown == spellID then
			object.expires = GetTime() + object.def.duration
			C_Timer_After(object.def.duration, Private.ScheduleRefresh)
		end
	end
end

-- With single tracking any active spell is the player's choice and hides every tracking reminder
-- Townsfolk and quest filters are not spells and never count
function Private:UpdateTracking()
	wipe(trackable)
	wipe(tracked)
	local anyActive = false

	for index = 1, GetNumTrackingTypes() do
		local info = GetTrackingInfo(index)
		if info and info.type == 'spell' then
			if info.active then
				anyActive = true
			end

			if info.spellID then
				trackable[info.spellID] = true
				tracked[info.spellID] = info.active
			end
		end
	end

	for _, object in ipairs(baseObjects) do
		local tracking = object.def.tracking
		if tracking then
			object.available = false
			object.tracked = Private.SingleTracking and anyActive

			for _, spellID in ipairs(tracking) do
				if trackable[spellID] then
					object.available = true
				end

				if tracked[spellID] then
					object.tracked = true
				end
			end
		end
	end
end
