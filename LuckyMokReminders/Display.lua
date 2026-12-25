local _, Private = ...
local L = Private.L

local ipairs = ipairs
local max = math.max

local CreateFrame = CreateFrame
local GetInventoryItemTexture = GetInventoryItemTexture
local GetSpellName = C_Spell.GetSpellName
local GetSpellTexture = C_Spell.GetSpellTexture

local GameFontNormal = GameFontNormal
local UIParent = UIParent
local INVSLOT_MAINHAND = INVSLOT_MAINHAND
local INVSLOT_OFFHAND = INVSLOT_OFFHAND
local FlowLayoutAxis = AnchorUtil.FlowLayoutAxis
local ItemEnchantmentSlot = _G.AuraContainerItemEnchantmentSlot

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

local objects = Private.Objects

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
function Private:IDMap(ids, extra)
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

-- Both weapon enchants share one layout, every aura group has its own
local enchantStride

local function UpdateCenter(object, stride)
	local def = object.def

	if object.kind == 'enchant' then
		if not object.stride then
			center:AddItemEnchantment(ItemEnchantmentSlot[def.enchant], { initializeFrame = InitializeAuraFrame })
		end

		if enchantStride ~= stride then
			enchantStride = stride
			center:SetItemEnchantmentLayout({ elementWidth = stride, elementHeight = stride })
		end
	elseif object.stride ~= stride then
		if not object.stride then
			center:AddAuraGroup(def.key, 'HELPFUL', {
				candidateFilters = { includeSpellIDs = Private:IDMap(def.spells, object.settings.extra) },
				initializeFrame = InitializeAuraFrame,
				maxFrameCount = 1,
			})
		end

		center:SetAuraGroupLayout(def.key, { elementWidth = stride, elementHeight = stride })
	end

	object.stride = stride
end

-- Created once the reminder first shows, every aura group brings ten aura buttons along
local function UpdateContainer(object, stride)
	local def, container = object.def, object.container

	if not container then
		container = CreateContainer()
		object.container = container

		if object.kind == 'enchant' then
			container:AddItemEnchantment(ItemEnchantmentSlot[def.enchant], { initializeFrame = InitializeAuraFrame })
		else
			container:AddAuraGroup('reminder', 'HELPFUL', {
				candidateFilters = { includeSpellIDs = Private:IDMap(def.spells, object.settings.extra) },
				initializeFrame = InitializeAuraFrame,
				maxFrameCount = 1,
			})
		end
	end

	-- Present aura makes the container exactly one stride plus the 1px empty size wide, closing the slot
	local extent = stride + 1
	if object.extent ~= extent then
		object.extent = extent

		local layout = { elementWidth = extent, elementHeight = extent }
		if object.kind == 'enchant' then
			container:SetItemEnchantmentLayout(layout)
		else
			container:SetAuraGroupLayout('reminder', layout)
		end
	end
end

function Private:CreateObject(kind, def, settings)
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
	elseif kind == 'enchant' then
		object.inventorySlot = EnchantSlots[def.enchant]
	end

	return object
end

-- A removed custom reminder stays in the pool, unloaded and out of the centered row
function Private:ReleaseObject(object)
	object.active = false
	object.slot:Hide()
	object.slot:ClearAllPoints()

	if object.container then
		object.container:Hide()
		object.container:ClearAllPoints()
	end

	if object.stride then
		center:SetAuraGroupEnabled(object.def.key, false)
	end
end

-- Swaps the spell list on the reminder container and its group on the shared center container
function Private:SetFilters(object, spells, extra)
	if not object.container then return end

	local filters = { includeSpellIDs = Private:IDMap(spells, extra) }
	object.container:SetAuraGroupCandidateFilters('reminder', filters)

	if object.stride then
		center:SetAuraGroupCandidateFilters(object.def.key, filters)
	end
end

function Private:GetName(def)
	return def.label or GetSpellName(def.name or def.spells[1])
end

function Private:GetIcon(def)
	if def.enchant then
		return GetInventoryItemTexture('player', EnchantSlots[def.enchant]) or 134400
	end

	return GetSpellTexture(def.icon or def.spells[1]) or 134400
end

local function ApplyStyle(object, cellWidth, cellHeight, growth)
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
	text:SetText(customText ~= '' and customText or object.def.text or Private:GetName(object.def) or '')
	text:SetShown(db.showText)

	if object.count then
		object.count:SetFont(font, max(8, size * 0.45), db.countOutline == 'NONE' and '' or db.countOutline)
	end

	object.icon:SetTexture(Private:GetIcon(object.def))
end

function Private:UpdateStyle()
	local db = Private.db
	local growth = Growth[db.growth] or Growth.RIGHT
	local cellWidth, cellHeight = GetCellSize()

	holder:SetSize(cellWidth, cellHeight)
	Private.vertical, Private.cellWidth = growth.vertical, cellWidth

	for _, object in ipairs(objects) do
		ApplyStyle(object, cellWidth, cellHeight, growth)
	end

	Private.layoutDirty = true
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

	Private.layoutDirty = true
	Private:Refresh()
end

-- Chains every active slot to the previous one, container slots shrink to zero while their aura is present
function Private:Layout()
	Private.layoutDirty = false

	local growth = Growth[Private.db.growth] or Growth.RIGHT
	local cellWidth, cellHeight = GetCellSize()
	local stride = (growth.vertical and cellHeight or cellWidth) + Private.db.spacing
	local preview = Private.unlocked
	local previous, shown = nil, 0

	for _, object in ipairs(objects) do
		if object.active and not preview and (object.kind == 'aura' or object.kind == 'enchant') then
			UpdateContainer(object, stride)

			if growth.center then
				UpdateCenter(object, stride)
			end
		end

		local slot, container = object.slot, object.container
		slot:ClearAllPoints()

		if container then
			container:ClearAllPoints()
		end

		-- Only active reminders may move the row
		if object.stride and growth.center then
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
