local _, Private = ...
local L = Private.L

local concat = table.concat
local ipairs = ipairs
local max = math.max
local next = next
local strmatch = string.match
local tinsert = table.insert
local tremove = table.remove
local wipe = table.wipe

local C_Timer_After = C_Timer.After
local CreateFrame = CreateFrame
local GetBestMapForUnit = C_Map.GetBestMapForUnit
local GetContainerItemID = C_Container.GetContainerItemID
local GetContainerNumSlots = C_Container.GetContainerNumSlots
local GetInventoryItemID = GetInventoryItemID
local GetInventoryItemTexture = GetInventoryItemTexture
local GetItemCount = C_Item.GetItemCount
local GetItemInfoInstant = C_Item.GetItemInfoInstant
local GetNumGroupMembers = GetNumGroupMembers
local GetNumTrackingTypes = C_Minimap.GetNumTrackingTypes
local GetSpellName = C_Spell.GetSpellName
local GetSpellTexture = C_Spell.GetSpellTexture
local GetTemporaryEnchantmentInfo = C_PaperDollInfo.GetTemporaryEnchantmentInfo
local GetTrackingInfo = C_Minimap.GetTrackingInfo
local GetUnitAuraBySpellID = C_UnitAuras.GetUnitAuraBySpellID
local InCombatLockdown = InCombatLockdown
local IsInGroup = IsInGroup
local IsInInstance = IsInInstance
local IsInRaid = IsInRaid
local IsMounted = IsMounted
local IsResting = IsResting
local IsSpellKnown = C_SpellBook.IsSpellKnown
local ShouldAurasBeSecret = C_Secrets.ShouldAurasBeSecret
local UnitClass = UnitClass
local UnitExists = UnitExists
local UnitGUID = UnitGUID
local UnitIsConnected = UnitIsConnected
local UnitIsDead = UnitIsDead
local UnitIsDeadOrGhost = UnitIsDeadOrGhost
local UnitOnTaxi = UnitOnTaxi
local issecretvalue = issecretvalue

local GameFontNormal = GameFontNormal
local UIParent = UIParent
local INVSLOT_MAINHAND = INVSLOT_MAINHAND
local INVSLOT_OFFHAND = INVSLOT_OFFHAND
local NUM_BAG_SLOTS = NUM_BAG_SLOTS
local FlowLayoutAxis = AnchorUtil.FlowLayoutAxis
local ItemEnchantmentSlot = AuraContainerItemEnchantmentSlot
local ItemClassWeapon = Enum.ItemClass.Weapon
local WeaponFishingPole = Enum.ItemWeaponSubclass.Fishingpole

-- Slot start point and the point it follows on the previous slot
-- The container point, the point it closes the slot on and the offset sign
-- Center is the holder point a centered row stays in the middle of
local Growth = {
	CENTER = { start = 'TOPLEFT', after = 'TOPRIGHT', box = 'TOPRIGHT', boxEnd = 'TOPLEFT', x = 1, y = 0, center = 'TOP' },
	CENTER_VERTICAL = { start = 'TOPLEFT', after = 'BOTTOMLEFT', box = 'BOTTOMLEFT', boxEnd = 'TOPLEFT', x = 0, y = -1, vertical = true, center = 'LEFT' },
	RIGHT = { start = 'TOPLEFT', after = 'TOPRIGHT', box = 'TOPRIGHT', boxEnd = 'TOPLEFT', x = 1, y = 0 },
	LEFT = { start = 'TOPRIGHT', after = 'TOPLEFT', box = 'TOPLEFT', boxEnd = 'TOPRIGHT', x = -1, y = 0 },
	DOWN = { start = 'TOPLEFT', after = 'BOTTOMLEFT', box = 'BOTTOMLEFT', boxEnd = 'TOPLEFT', x = 0, y = -1, vertical = true },
	UP = { start = 'BOTTOMLEFT', after = 'TOPLEFT', box = 'TOPLEFT', boxEnd = 'BOTTOMLEFT', x = 0, y = 1, vertical = true },
}

local EnchantSlots = {
	MainHand = INVSLOT_MAINHAND,
	OffHand = INVSLOT_OFFHAND,
}

-- Display order, data reminders with their group counters, and the custom pool indexed like classDB.custom
local objects = {}
local baseObjects = {}
local customObjects = {}
Private.BaseObjects = baseObjects
Private.CustomObjects = customObjects
local partyUnits, raidUnits = {}, {}
for i = 1, 4 do partyUnits[i] = 'party' .. i end
for i = 1, 40 do raidUnits[i] = 'raid' .. i end
local trackable = {}
local castMap = {}

local inCombat, instanceType, playerGUID, petMissing, trackingActive = false, 'none', nil, false, false
local layoutDirty, refreshPending, groupPending, watchingGroup = true, false, false, false
local clickPending, watchingClicks = false, false

local holder = CreateFrame('Frame', 'LuckyMokRemindersAnchor', UIParent)
holder:SetFrameStrata('MEDIUM')
holder:SetClampedToScreen(true)
holder:SetMovable(true)
holder:SetDontSavePosition(true)
holder:Hide()
Private.Holder = holder

-- Drag handle over the whole preview row, it only anchors to the holder and moves it
local mover = CreateFrame('Frame', nil, holder)
mover:SetFrameLevel(holder:GetFrameLevel() + 50)
mover:EnableMouse(true)
mover:RegisterForDrag('LeftButton')
mover:Hide()

local overlay = mover:CreateTexture(nil, 'OVERLAY')
overlay:SetAllPoints()
overlay:SetColorTexture(0.29, 0.92, 0.17, 0.35)

local overlayText = mover:CreateFontString(nil, 'OVERLAY', 'GameFontNormalSmall')
overlayText:SetPoint('BOTTOM', mover, 'TOP', 0, 2)
overlayText:SetText(Private.Name)

mover:SetScript('OnDragStart', function()
	holder:StartMoving()
end)

mover:SetScript('OnDragStop', function()
	holder:StopMovingOrSizing()

	local db = Private.db
	local point, _, relativePoint, x, y = holder:GetPoint()
	db.point, db.relativePoint, db.x, db.y = point, relativePoint, x, y
end)

-- Aura buttons stay invisible, they only exist so the container resizes
local function InitializeAuraFrame(button)
	button:EnableMouse(false)
end

local function GetCellSize()
	local db = Private.db
	local size = db.iconSize

	if not db.showText then
		return size, size
	end

	local textHeight = db.textSize + 4
	if db.textPosition == 'CENTER' then
		return size, max(size, textHeight)
	end

	if db.textPosition == 'LEFT' or db.textPosition == 'RIGHT' then
		return size + 2 + db.textWidth, max(size, textHeight)
	end

	return max(size, db.textWidth), size + 2 + textHeight
end

-- Lookup set of data spell or item IDs plus the extra spell IDs a reminder counts as well
local function IDMap(ids, extra)
	local map = {}
	for _, id in ipairs(ids) do
		map[id] = true
	end

	if extra then
		for _, spellID in ipairs(extra) do
			map[spellID] = true
		end
	end

	return map
end

-- Parented to UIParent so a hidden holder does not pause the container and leave a stale size
local function CreateContainer()
	local container = CreateFrame('AuraContainer', nil, UIParent, 'CustomAuraContainerTemplate, DisableUntrustedLayoutScriptsTemplate')
	container:SetSize(1, 1)
	container:Hide()
	container:SetEditModePreviewEnabled(false)
	container:SetUnit('player')

	return container
end

-- Shared by all reminders, 1px plus one stride long per present aura, so its middle is half of the hidden length
local center = CreateContainer()
center:SetFlowLayoutPadding(1, 0, 1, 0)

local function UpdateCenter(object, stride)
	if object.stride == stride then return end

	local def = object.def
	local layout = { elementWidth = stride, elementHeight = stride }

	if object.kind == 'enchant' then
		if not object.stride then
			center:AddItemEnchantment(ItemEnchantmentSlot[def.enchant], { initializeFrame = InitializeAuraFrame })
		end

		center:SetItemEnchantmentLayout(layout)
	else
		if not object.stride then
			center:AddAuraGroup(def.key, 'HELPFUL', {
				candidateFilters = { includeSpellIDs = IDMap(def.spells, object.settings.extra) },
				initializeFrame = InitializeAuraFrame,
				maxFrameCount = 1,
			})
		end

		center:SetAuraGroupLayout(def.key, layout)
	end

	object.stride = stride
end

local function CreateObject(kind, def, settings)
	local object = { kind = kind, def = def, settings = settings, active = false, missing = 0 }

	-- Slots clip their content, a slot squeezed to zero size by its container hides the reminder
	local slot = CreateFrame('Frame', nil, holder, 'DisableUntrustedLayoutScriptsTemplate')
	slot:SetClipsChildren(true)
	slot:Hide()
	object.slot = slot

	local content = CreateFrame('Frame', nil, slot, 'DisableUntrustedLayoutScriptsTemplate')
	object.content = content

	local border = content:CreateTexture(nil, 'BACKGROUND')
	border:SetColorTexture(0, 0, 0, 1)
	object.border = border

	local icon = content:CreateTexture(nil, 'ARTWORK')
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	icon:SetPoint('TOPLEFT', border, 'TOPLEFT', 1, -1)
	icon:SetPoint('BOTTOMRIGHT', border, 'BOTTOMRIGHT', -1, 1)
	object.icon = icon

	local text = content:CreateFontString(nil, 'OVERLAY')
	text:SetWordWrap(false)
	object.text = text

	if kind == 'group' then
		local count = content:CreateFontString(nil, 'OVERLAY')
		count:SetPoint('BOTTOMRIGHT', border, 'BOTTOMRIGHT', -2, 3)
		count:SetTextColor(1, 1, 1)
		object.count = count
	elseif kind == 'aura' or kind == 'enchant' then
		local container = CreateContainer()
		object.container = container

		if kind == 'enchant' then
			container:AddItemEnchantment(ItemEnchantmentSlot[def.enchant], { initializeFrame = InitializeAuraFrame })
		else
			container:AddAuraGroup('reminder', 'HELPFUL', {
				candidateFilters = { includeSpellIDs = IDMap(def.spells, settings.extra) },
				initializeFrame = InitializeAuraFrame,
				maxFrameCount = 1,
			})
		end
	end

	return object
end

function Private:GetName(object)
	local def = object.def
	return def.label or GetSpellName(def.name or def.spells[1])
end

function Private:GetIcon(object)
	local def = object.def
	if def.enchant then
		return GetInventoryItemTexture('player', EnchantSlots[def.enchant]) or 134400
	end

	return GetSpellTexture(def.icon or def.spells[1]) or 134400
end

local function ApplyStyle(object, cellWidth, cellHeight, growth, extent)
	local db = Private.db
	local size = db.iconSize
	local textHeight = db.textSize + 4
	local position = db.showText and db.textPosition
	local border, text, content = object.border, object.text, object.content
	local customText = object.settings.text

	content:ClearAllPoints()
	content:SetPoint(growth.start, object.slot, growth.start)
	content:SetSize(cellWidth, cellHeight)

	border:ClearAllPoints()
	border:SetSize(size, size)
	text:ClearAllPoints()

	if position == 'BOTTOM' then
		border:SetPoint('TOP', content, 'TOP')
		text:SetPoint('TOP', border, 'BOTTOM', 0, -2)
		text:SetSize(cellWidth, textHeight)
		text:SetJustifyH('CENTER')
	elseif position == 'TOP' then
		border:SetPoint('BOTTOM', content, 'BOTTOM')
		text:SetPoint('BOTTOM', border, 'TOP', 0, 2)
		text:SetSize(cellWidth, textHeight)
		text:SetJustifyH('CENTER')
	elseif position == 'LEFT' then
		border:SetPoint('RIGHT', content, 'RIGHT')
		text:SetPoint('RIGHT', border, 'LEFT', -2, 0)
		text:SetSize(db.textWidth, textHeight)
		text:SetJustifyH('RIGHT')
	elseif position == 'RIGHT' then
		border:SetPoint('LEFT', content, 'LEFT')
		text:SetPoint('LEFT', border, 'RIGHT', 2, 0)
		text:SetSize(db.textWidth, textHeight)
		text:SetJustifyH('LEFT')
	else
		border:SetPoint('CENTER', content, 'CENTER')
		text:SetPoint('CENTER', border, 'CENTER')
		text:SetSize(size, textHeight)
		text:SetJustifyH('CENTER')
	end

	local font = GameFontNormal:GetFont()
	local color = db.textColor
	text:SetFont(font, db.textSize, db.textOutline == 'NONE' and '' or db.textOutline)
	text:SetTextColor(color.r, color.g, color.b)
	text:SetText(customText ~= '' and customText or Private:GetName(object) or '')
	text:SetShown(db.showText)

	if object.count then
		object.count:SetFont(font, max(8, size * 0.45), 'OUTLINE')
	end

	object.icon:SetTexture(Private:GetIcon(object))

	-- Present aura makes the container exactly one stride plus the 1px empty size wide, closing the slot
	local container = object.container
	if container and object.extent ~= extent then
		object.extent = extent

		local layout = { elementWidth = extent, elementHeight = extent }
		if object.kind == 'enchant' then
			container:SetItemEnchantmentLayout(layout)
		else
			container:SetAuraGroupLayout('reminder', layout)
		end
	end

	if container and growth.center then
		UpdateCenter(object, extent - 1)
	end
end

local function GetStride(cellWidth, cellHeight, growth)
	return (growth.vertical and cellHeight or cellWidth) + Private.db.spacing
end

function Private:UpdateStyle()
	local db = Private.db
	local growth = Growth[db.growth] or Growth.RIGHT
	local cellWidth, cellHeight = GetCellSize()
	local extent = GetStride(cellWidth, cellHeight, growth) + 1

	holder:SetSize(cellWidth, cellHeight)

	for _, object in ipairs(objects) do
		ApplyStyle(object, cellWidth, cellHeight, growth, extent)
	end

	layoutDirty = true
	Private:Refresh()
end

function Private:UpdatePosition()
	local db = Private.db
	holder:ClearAllPoints()
	holder:SetPoint(db.point, UIParent, db.relativePoint, db.x, db.y)
end

function Private:ResetPosition()
	local db, defaults = Private.db, Private.Defaults
	db.point, db.relativePoint, db.x, db.y = defaults.point, defaults.relativePoint, defaults.x, defaults.y
	Private:UpdatePosition()
end

function Private:SetUnlocked(unlocked)
	Private.unlocked = unlocked
	mover:SetShown(unlocked)

	local lockButton = Private.LockButton
	if lockButton then
		lockButton:SetText(unlocked and L["Lock"] or L["Unlock"])
	end

	layoutDirty = true
	Private:Refresh()
end

-- Chains every active slot to the previous one, container slots shrink to zero while their aura is present
function Private:Layout()
	layoutDirty = false

	local growth = Growth[Private.db.growth] or Growth.RIGHT
	local cellWidth, cellHeight = GetCellSize()
	local stride = GetStride(cellWidth, cellHeight, growth)
	local preview = Private.unlocked
	local previous, shown = nil, 0

	for _, object in ipairs(objects) do
		local slot, container = object.slot, object.container
		slot:ClearAllPoints()

		if container then
			container:ClearAllPoints()
		end

		-- Only active reminders may move the row
		if container and growth.center then
			local counted = object.active and not preview
			if object.kind == 'enchant' then
				center:SetItemEnchantmentEnabled(ItemEnchantmentSlot[object.def.enchant], counted)
			else
				center:SetAuraGroupEnabled(object.def.key, counted)
			end
		end

		if object.active then
			local anchor = previous or (growth.center and center or holder)
			local anchorPoint = previous and growth.after or growth.center or growth.start
			slot:SetPoint(growth.start, anchor, anchorPoint)

			if container and not preview then
				container:SetPoint(growth.box, anchor, anchorPoint, growth.x * (stride + 1), growth.y * (stride + 1))
				container:Show()
				slot:SetPoint(growth.after, container, growth.boxEnd)
			else
				if container then
					container:Hide()
				end

				if growth.vertical then
					slot:SetHeight(stride)
				else
					slot:SetWidth(stride)
				end
			end

			if growth.vertical then
				slot:SetWidth(cellWidth)
			else
				slot:SetHeight(cellHeight)
			end

			slot:Show()
			previous = slot
			shown = shown + 1
		else
			slot:Hide()

			if container then
				container:Hide()
			end
		end
	end

	-- Starts where the row would with every reminder showing, the first slot follows its middle
	if growth.center then
		local offset = (Private.db.spacing - shown * stride - 1) / 2
		center:SetFlowLayoutAxis(growth.vertical and FlowLayoutAxis.Vertical or FlowLayoutAxis.Horizontal)
		center:ClearAllPoints()
		center:SetPoint(growth.start, holder, growth.center, growth.x * offset, growth.y * offset)
	end

	center:SetShown(growth.center ~= nil)

	-- Preview slots are all fixed size, so the drag handle can span the row without reading secret geometry
	if preview then
		local length = max(shown, 1) * stride
		local point = growth.center or growth.start
		mover:ClearAllPoints()
		mover:SetPoint(point, holder, point)
		mover:SetSize(growth.vertical and cellWidth or length, growth.vertical and length or cellHeight)
	end
end

local function CheckLoad(load)
	if load == 'GROUP' then
		return IsInGroup()
	elseif load == 'INSTANCE' then
		return instanceType == 'party' or instanceType == 'raid'
	elseif load == 'RAID' then
		return instanceType == 'raid'
	elseif load == 'COMBAT' then
		return inCombat
	end

	return true
end

local function HasAura(unit, spells)
	for _, spellID in ipairs(spells) do
		if GetUnitAuraBySpellID(unit, spellID) then
			return true
		end
	end

	return false
end

-- Reagents hold a reminder back until one is in the bags, items hide it while one is
local function HasItem(items)
	for _, itemID in ipairs(items) do
		if GetItemCount(itemID) > 0 then
			return true
		end
	end

	return false
end

-- Only called while auras are not secret, a lookup on a secret aura would read as missing
local function CountMissing(def, extra)
	local inRaid = IsInRaid()
	local units = inRaid and raidUnits or partyUnits
	local total = inRaid and GetNumGroupMembers() or (GetNumGroupMembers() - 1)
	local manaOnly = def.group == 'MANA'
	local playerMap = GetBestMapForUnit('player')
	local missing = 0

	for i = 1, total do
		local unit = units[i]
		if unit and UnitExists(unit) and UnitIsConnected(unit) and not UnitIsDeadOrGhost(unit) then
			local guid = UnitGUID(unit)
			local _, unitClass = UnitClass(unit)

			if not issecretvalue(guid) and guid ~= playerGUID and not issecretvalue(unitClass) and (not manaOnly or Private.ManaClasses[unitClass]) then
				-- Members on another map report no auras, skip them when both maps are known
				local unitMap = GetBestMapForUnit(unit)
				if not (unitMap and playerMap and unitMap ~= playerMap) and not HasAura(unit, def.spells) and not HasAura(unit, extra) then
					missing = missing + 1
				end
			end
		end
	end

	return missing
end

-- Click buttons follow their icon, InsecureActionButtonTemplate is not protected and only acts out of combat
local clickEvents = CreateFrame('Frame')

local function FindInBags(items)
	for bag = 0, NUM_BAG_SLOTS do
		for slot = 1, GetContainerNumSlots(bag) do
			local itemID = GetContainerItemID(bag, slot)
			if itemID and items[itemID] then
				return itemID
			end
		end
	end
end

-- Rogues reuse the poison family last seen on the weapon, highest rank first, the rest take bag order
local function GetItem(object)
	local family = Private.PoisonEnchants[object.settings.lastEnchant]
	if family then
		for _, itemID in ipairs(family) do
			if GetItemCount(itemID) > 0 then
				return itemID
			end
		end
	end

	return FindInBags(object.items)
end

-- The last cast candidate while known, else the first known one, by name so the highest rank casts
local function GetSpell(object)
	local last, first = object.settings.lastCast
	for _, spellID in ipairs(object.candidates) do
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

	if object.items then
		local itemID = GetItem(object)
		if not itemID then return end

		-- A poison waits for a target, the weapon slot gives it one
		if def.enchant then
			return 'macro', '/use item:' .. itemID .. '\n/use ' .. EnchantSlots[def.enchant]
		end

		return 'item', 'item:' .. itemID
	end

	local name = object.candidates and GetSpell(object)
	if name then
		return 'spell', name
	end
end

-- A present aura or enchant closes the slot, a poison seen on the weapon is kept for the next click
local function IsMissing(object)
	if object.kind == 'enchant' then
		local info = GetTemporaryEnchantmentInfo(EnchantSlots[object.def.enchant])
		if info and Private.PoisonEnchants[info.enchantID] then
			object.settings.lastEnchant = info.enchantID
		end

		return not info
	elseif object.kind == 'aura' then
		local extra = object.settings.extra
		return not HasAura('player', object.def.spells) and not (extra and HasAura('player', extra))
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

-- Auras are only readable out of combat, in combat the buttons hide so they never catch the mouse
local function UpdateClicks()
	clickPending = false

	local enabled = not inCombat and not Private.unlocked and holder:IsShown() and not ShouldAurasBeSecret()
	local watch = false

	for _, object in ipairs(objects) do
		local actionType, value

		if object.settings.click and object.kind ~= 'group' then
			watch = Private.db.enabled

			if enabled and object.active and IsMissing(object) then
				actionType, value = GetAction(object)
			end
		end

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

clickEvents:SetScript('OnEvent', function(_, event, _, _, spellID)
	if event == 'UNIT_SPELLCAST_SUCCEEDED' then
		local mapped = not issecretvalue(spellID) and castMap[spellID]
		if not mapped then return end

		for object in next, mapped do
			object.settings.lastCast = spellID
		end
	end

	-- Next frame, so a button over a slot its aura just closed is gone before a second click
	if not inCombat and not clickPending then
		clickPending = true
		C_Timer_After(0, UpdateClicks)
	end
end)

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

local function IsLoaded(object)
	local def, settings = object.def, object.settings
	if not settings.enabled or not object.available or not CheckLoad(settings.load) then return false end
	if def.pet and (not petMissing or IsMounted()) then return false end
	if def.tracking and trackingActive then return false end
	if object.reagents and not HasItem(object.reagents) then return false end

	return not (def.items and HasItem(def.items))
end

function Private:Refresh()
	refreshPending = false

	local db = Private.db
	local preview = Private.unlocked
	local hidden = not preview and (not db.enabled or UnitIsDeadOrGhost('player') or (db.hideTaxi and UnitOnTaxi('player')) or (db.hideResting and IsResting()) or (db.hideCombat and inCombat))
	holder:SetShown(not hidden)

	local restricted = ShouldAurasBeSecret()
	local wantsGroup, changed = false, layoutDirty

	for _, object in ipairs(objects) do
		local settings, active = object.settings

		if object.kind == 'group' then
			local wanted = not hidden and not preview and object.parent.loaded and settings.group and IsInGroup()
			local missing = 0

			if wanted then
				wantsGroup = true

				if not restricted then
					missing = CountMissing(object.def, settings.extra)
				end
			end

			if object.missing ~= missing then
				object.missing = missing
				object.count:SetText(missing)
			end

			active = missing > 0
		else
			-- Containers run without the holder, turning the addon off has to unload them
			object.loaded = db.enabled and IsLoaded(object)

			if preview then
				active = settings.enabled and object.available or false
			else
				active = object.loaded
			end
		end

		if object.active ~= active then
			object.active = active
			changed = true
		end
	end

	SetGroupWatch(wantsGroup and not restricted)

	if changed then
		Private:Layout()
	end

	UpdateClicks()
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

local function IsKnown(spells)
	for _, spellID in ipairs(spells) do
		if IsSpellKnown(spellID) then
			return true
		end
	end

	return false
end

local function HasWeapon(slot)
	local itemID = GetInventoryItemID('player', slot)
	if not itemID then
		return false
	end

	local _, _, _, _, _, classID, subClassID = GetItemInfoInstant(itemID)
	return classID == ItemClassWeapon and subClassID ~= WeaponFishingPole
end

local function UpdateKnown()
	for _, object in ipairs(baseObjects) do
		local def = object.def
		if def.class and object.kind ~= 'group' then
			object.available = IsKnown(def.known or def.spells) and not (def.notKnown and IsKnown(def.notKnown))
		end
	end
end

local function UpdateEquipment()
	for _, object in ipairs(baseObjects) do
		if object.kind == 'enchant' then
			object.available = HasWeapon(EnchantSlots[object.def.enchant]) and (not object.known or IsKnown(object.known))
			object.icon:SetTexture(Private:GetIcon(object))
		end
	end
end

local function UpdateZone()
	local _, zoneType = IsInInstance()
	instanceType = zoneType or 'none'
end

local function UpdatePet()
	local missing = not UnitExists('pet') or UnitIsDead('pet')
	if petMissing ~= missing then
		petMissing = missing
		Private:ScheduleRefresh()
	end
end

-- Any active tracking spell is the player's choice and hides every tracking reminder
-- Townsfolk and quest filters are not spells and never count
local function UpdateTracking()
	wipe(trackable)
	trackingActive = false

	for index = 1, GetNumTrackingTypes() do
		local info = GetTrackingInfo(index)
		if info and info.type == 'spell' then
			if info.active then
				trackingActive = true
			end

			if info.spellID then
				trackable[info.spellID] = true
			end
		end
	end

	for _, object in ipairs(baseObjects) do
		local tracking = object.def.tracking
		if tracking then
			object.available = false

			for _, spellID in ipairs(tracking) do
				if trackable[spellID] then
					object.available = true
				end
			end
		end
	end
end

-- Swaps the spell list on the reminder container and its group on the shared center container
local function SetFilters(object, filters)
	object.container:SetAuraGroupCandidateFilters('reminder', filters)

	if object.stride then
		center:SetAuraGroupCandidateFilters(object.def.key, filters)
	end
end

local function RebuildOrder()
	wipe(objects)

	for _, object in ipairs(baseObjects) do
		tinsert(objects, object)
	end

	local custom = Private.classDB.custom
	for i = 1, #custom do
		tinsert(objects, customObjects[i])
	end

	for i = #custom + 1, #customObjects do
		local object = customObjects[i]
		object.active = false
		object.slot:Hide()
		object.slot:ClearAllPoints()
		object.container:Hide()
		object.container:ClearAllPoints()

		if object.stride then
			center:SetAuraGroupEnabled(object.def.key, false)
		end
	end

	-- Every spell a click may cast points back to its reminders, for the last cast choice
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

-- Custom pool objects are reused, a new spell list only swaps the candidate filter
function Private:SyncCustom()
	for i, entry in ipairs(Private.classDB.custom) do
		local object = customObjects[i]
		local def = { key = 'custom' .. i, spells = entry.spells }

		if not object then
			object = CreateObject('aura', def, entry)
			customObjects[i] = object
		elseif object.def.spells ~= entry.spells then
			SetFilters(object, { includeSpellIDs = IDMap(entry.spells) })
		end

		object.def = def
		object.settings = entry
		object.candidates = entry.spells
		object.available = true
	end

	RebuildOrder()
	Private:UpdateStyle()
end

-- The group counter shares the settings table and reads the list on its next count
function Private:SetExtraSpells(object, spells)
	object.settings.extra = spells
	SetFilters(object, { includeSpellIDs = IDMap(object.def.spells, spells) })
	Private:Refresh()
end

function Private:AddCustom(spells)
	tinsert(Private.classDB.custom, { spells = spells, enabled = true, load = 'ALWAYS', text = '' })
	Private:SyncCustom()
end

function Private:RemoveCustom(index)
	tremove(Private.classDB.custom, index)
	Private:SyncCustom()
end

local function BuildObjects()
	local class = Private.Class
	local reminders = Private.classDB.reminders

	for _, def in ipairs(Private.Reminders) do
		if not def.class or def.class == class then
			local settings = reminders[def.key]
			local object = CreateObject((def.enchant and 'enchant') or (def.spells and 'aura') or 'plain', def, settings)
			object.available = not def.class and not def.enchant
			object.reagents = def.reagents or (def.classReagents and def.classReagents[class])
			object.known = def.classKnown and def.classKnown[class]
			object.candidates = def.cast or object.known or def.known or def.spells

			-- Items a click uses, weapon reminders take the class reagents (rogue poisons)
			local items = def.use or (def.enchant and object.reagents)
			object.items = items and IDMap(items)
			tinsert(baseObjects, object)

			if def.group then
				local counter = CreateObject('group', def, settings)
				counter.parent = object
				tinsert(baseObjects, counter)
			end
		end
	end
end

events:RegisterEvent('PLAYER_LOGIN')
events:SetScript('OnEvent', function(_, event, arg1)
	if event == 'UNIT_AURA' or event == 'UNIT_CONNECTION' or event == 'UNIT_FLAGS' then
		if not groupPending and arg1 and not issecretvalue(arg1) and (strmatch(arg1, '^party%d') or strmatch(arg1, '^raid%d')) then
			groupPending = true
			C_Timer_After(1, RefreshGroup)
		end
	elseif event == 'UNIT_PET' or event == 'UNIT_HEALTH' then
		UpdatePet()
	elseif event == 'PLAYER_REGEN_DISABLED' then
		inCombat = true
		Private:Refresh()
	elseif event == 'PLAYER_REGEN_ENABLED' then
		inCombat = false
		Private:Refresh()
	elseif event == 'SPELLS_CHANGED' then
		UpdateKnown()
		UpdateEquipment()
		UpdateTracking()
		Private:ScheduleRefresh()
	elseif event == 'MINIMAP_UPDATE_TRACKING' then
		UpdateTracking()
		Private:ScheduleRefresh()
	elseif event == 'PLAYER_EQUIPMENT_CHANGED' then
		UpdateEquipment()
		Private:ScheduleRefresh()
	elseif event == 'PLAYER_ENTERING_WORLD' or event == 'ZONE_CHANGED_NEW_AREA' then
		UpdateZone()
		UpdatePet()
		UpdateTracking()
		Private:ScheduleRefresh()
	elseif event == 'PLAYER_CONTROL_LOST' or event == 'PLAYER_CONTROL_GAINED' then
		-- Taxi state can lag behind the control event
		Private:ScheduleRefresh()
		C_Timer_After(1, Private.Refresh)
	elseif event == 'PLAYER_LOGIN' then
		Private:InitializeDB()

		playerGUID = UnitGUID('player')
		inCombat = InCombatLockdown()

		BuildObjects()
		UpdateKnown()
		UpdateEquipment()
		UpdateZone()
		UpdatePet()
		UpdateTracking()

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
			end
		end
	else
		Private:ScheduleRefresh()
	end
end)
