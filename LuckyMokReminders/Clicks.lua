local _, Private = ...

local concat = table.concat
local ipairs = ipairs
local next = next
local tinsert = table.insert
local wipe = table.wipe

local C_Timer_After = C_Timer.After
local CreateFrame = CreateFrame
local GetContainerItemID = C_Container.GetContainerItemID
local GetContainerNumSlots = C_Container.GetContainerNumSlots
local GetItemCount = C_Item.GetItemCount
local GetSpellName = C_Spell.GetSpellName
local GetTemporaryEnchantmentInfo = C_PaperDollInfo.GetTemporaryEnchantmentInfo
local IsSpellKnown = C_SpellBook.IsSpellKnown
local ShouldAurasBeSecret = C_Secrets.ShouldAurasBeSecret
local issecretvalue = issecretvalue

local NUM_BAG_SLOTS = NUM_BAG_SLOTS

local objects = Private.Objects
local holder = Private.Holder
local trackable = Private.Trackable
local castMap = {}

local clickPending, watchingClicks = false, false

-- Click buttons follow their icon, InsecureActionButtonTemplate is not protected and only acts out of combat
local clickEvents = CreateFrame('Frame')

local function FindInBags(object)
	for bag = 0, NUM_BAG_SLOTS do
		for slot = 1, GetContainerNumSlots(bag) do
			local itemID = GetContainerItemID(bag, slot)
			if itemID and object.items[itemID] and Private:CanUseItem(object, itemID) then
				return itemID
			end
		end
	end
end

-- Weapons reuse the poison, oil or stone last seen on them, highest rank first, the rest take bag order
local function GetItem(object)
	for _, itemID in ipairs(Private.EnchantItems[object.settings.lastEnchant] or {}) do
		if GetItemCount(itemID) > 0 and Private:CanUseItem(object, itemID) then
			return itemID
		end
	end

	return FindInBags(object)
end

-- The last cast candidate while known, else the first known one, by name so the highest rank casts
local function GetSpell(object)
	local last = not object.def.ordered and object.settings.lastCast
	local first

	for _, spellID in ipairs(object.hasShield and object.shield or object.candidates) do
		if IsSpellKnown(spellID) then
			if spellID == last then
				return GetSpellName(spellID)
			end

			first = first or spellID
		end
	end

	return first and GetSpellName(first)
end

-- Action type and value for a click, nil while nothing can be cast or used
local function GetAction(object)
	local def = object.def

	if def.macro then
		local lines = {}
		for _, spellID in ipairs(def.macro) do
			if IsSpellKnown(spellID) then
				tinsert(lines, '/cast ' .. GetSpellName(spellID))
			end
		end

		return 'macro', concat(lines, '\n')
	end

	if def.tracking then
		for _, spellID in ipairs(def.tracking) do
			if trackable[spellID] then
				return 'spell', GetSpellName(spellID)
			end
		end

		return
	end

	-- Goes on a friendly group target, else on the healer or the player, a stone has to be made before it can be used
	if def.target then
		local units = '[@target,raid,nodead][@' .. (object.healer and object.healer .. ',nodead' or 'player') .. '] '
		local itemID = def.use and Private:GetOwnedItem(def.use)
		if itemID then
			return 'macro', '/use ' .. units .. 'item:' .. itemID
		end

		local name = GetSpell(object)
		if name and def.use then
			return 'spell', name
		elseif name then
			return 'macro', '/cast ' .. units .. name
		end

		return
	end

	-- A known imbue goes before an item, other reminders with items never cast
	local name = (def.enchant or not object.items) and object.candidates and GetSpell(object)
	if name then
		return 'spell', name
	end

	local itemID = object.items and GetItem(object)
	if not itemID then return end

	-- A weapon item waits for a target, the slot gives it one
	if def.enchant then
		return 'macro', '/use item:' .. itemID .. '\n/use ' .. object.inventorySlot
	end

	return 'item', 'item:' .. itemID
end

-- A present aura or enchant closes the slot, an item seen on the weapon is kept for the next click
local function IsMissing(object)
	if object.kind == 'enchant' then
		local info = GetTemporaryEnchantmentInfo(object.inventorySlot)
		if info and Private.EnchantItems[info.enchantID] then
			object.settings.lastEnchant = info.enchantID
		end

		return not info
	elseif object.kind == 'aura' then
		if Private:HasSecretAuras(object) then return false end

		local extra = object.settings.extra
		return not Private:HasAura('player', object.def.spells) and not (extra and Private:HasAura('player', extra))
	end

	return true
end

local function SetClickWatch(watch)
	if watchingClicks == watch then return end
	watchingClicks = watch

	if watch then
		clickEvents:RegisterUnitEvent('UNIT_AURA', 'player')
		clickEvents:RegisterUnitEvent('UNIT_SPELLCAST_SUCCEEDED', 'player')
		clickEvents:RegisterEvent('WEAPON_ENCHANT_CHANGED')
		clickEvents:RegisterEvent('BAG_UPDATE_DELAYED')
	else
		clickEvents:UnregisterAllEvents()
	end
end

-- Every spell a click may cast points back to its reminders, for the last cast choice
function Private:UpdateCastMap()
	wipe(castMap)
	for _, object in ipairs(objects) do
		if object.candidates then
			for _, spellID in ipairs(object.candidates) do
				castMap[spellID] = castMap[spellID] or {}
				castMap[spellID][object] = true
			end
		end
	end
end

-- In combat the buttons hide so they never catch the mouse
function Private:UpdateClicks()
	clickPending = false

	local enabled = not Private.inCombat and not Private.unlocked and holder:IsShown()
	local watch = false

	for _, object in ipairs(objects) do
		local settings, missing = object.settings, false
		local actionType, value

		-- Clicks also watch while the reminder is not loaded, for the last cast spell and weapon enchant
		if (settings.click or settings.choices) and object.kind ~= 'group' then
			watch = watch or (settings.click and Private.db.enabled) or object.loaded
			missing = enabled and object.active and IsMissing(object)
		end

		if missing and settings.click then
			actionType, value = GetAction(object)
		end

		Private:UpdateChoices(object, missing and settings.choices)

		local button = object.button
		if actionType then
			if not button then
				button = CreateFrame('Button', nil, object.content, 'InsecureActionButtonTemplate, DisableUntrustedLayoutScriptsTemplate')
				button:SetAllPoints()
				button:RegisterForClicks('LeftButtonUp')
				button:SetAttribute('useOnKeyDown', false)
				button:SetAttribute('unit', 'player')
				object.button = button
			end

			button:SetAttribute('type', actionType)
			button:SetAttribute(actionType == 'macro' and 'macrotext' or actionType, value)
			button:Show()
		elseif button then
			button:Hide()
		end
	end

	SetClickWatch(watch)
end

clickEvents:SetScript('OnEvent', function(_, event, _, info, spellID)
	if event == 'UNIT_SPELLCAST_SUCCEEDED' then
		local mapped
		if not issecretvalue(spellID) then
			mapped = castMap[spellID]
		end

		if not mapped then return end

		for object in next, mapped do
			object.settings.lastCast = spellID
		end
	end

	if Private.inCombat or clickPending then return end

	-- Only a gained or lost aura changes a button, the payload is secret while auras are
	if event == 'UNIT_AURA' and not ShouldAurasBeSecret() and not (info.isFullUpdate or info.addedAuras or info.removedAuraInstanceIDs) then return end

	-- Next frame, so a button over a slot its aura just closed is gone before a second click
	clickPending = true
	C_Timer_After(0, Private.UpdateClicks)
end)
