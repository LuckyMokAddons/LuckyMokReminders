local _, Private = ...

local floor = math.floor
local ipairs = ipairs
local max = math.max
local min = math.min
local tinsert = table.insert
local wipe = table.wipe

local CreateFrame = CreateFrame
local GetItemCount = C_Item.GetItemCount
local GetItemIconByID = C_Item.GetItemIconByID
local GetItemReagentQualityInfo = C_TradeSkillUI.GetItemReagentQualityInfo
local GetSpellName = C_Spell.GetSpellName
local GetSpellTexture = C_Spell.GetSpellTexture
local IsSpellKnown = C_SpellBook.IsSpellKnown

local GameFontNormal = GameFontNormal
local GameTooltip = GameTooltip
local UIParent = UIParent

local holder = Private.Holder

-- Spell and item IDs a missing reminder can use, names only has the spells
local ids, names, indexByName = {}, {}, {}

local function CollectItems(object, items)
	for _, itemID in ipairs(items) do
		if GetItemCount(itemID) > 0 and Private:CanUseItem(object, itemID) then
			tinsert(ids, itemID)
		end
	end
end

local function CollectChoices(object)
	wipe(ids)
	wipe(names)
	wipe(indexByName)

	local def = object.def

	-- Ranks share a name and a cast by name takes the highest, the last known one gives the tooltip
	if def.enchant or not def.use then
		for _, spellID in ipairs(object.hasShield and object.shield or object.candidates or {}) do
			local name = IsSpellKnown(spellID) and GetSpellName(spellID)
			if name then
				local index = indexByName[name] or #ids + 1
				ids[index], names[index], indexByName[name] = spellID, name, index
			end
		end
	end

	-- Oils and stones never go on a shield
	if not def.use or object.hasShield then return end

	if def.enchant and object.reagents then
		CollectItems(object, object.reagents)
	end

	CollectItems(object, def.use)
end

-- Owned by UIParent, SetOwner errors on a button with a forbidden layout aspect
-- Not cached in a local, that would skip the ElvUI hook on it
local function ShowTooltip(button)
	GameTooltip_SetDefaultAnchor(GameTooltip, UIParent)

	if button.isSpell then
		GameTooltip:SetSpellByID(button.id)
	else
		GameTooltip:SetItemByID(button.id)
	end

	GameTooltip:Show()
end

-- Parented to the holder, a slot would clip them
local function CreateChoice()
	local button = CreateFrame('Button', nil, holder, 'InsecureActionButtonTemplate, DisableUntrustedLayoutScriptsTemplate')
	button:RegisterForClicks('LeftButtonUp')
	button:SetAttribute('useOnKeyDown', false)
	button:SetAttribute('unit', 'player')
	button:SetScript('OnEnter', ShowTooltip)
	button:SetScript('OnLeave', GameTooltip_Hide)

	local border = button:CreateTexture(nil, 'BACKGROUND')
	border:SetAllPoints()
	border:SetColorTexture(0, 0, 0, 1)

	local icon = button:CreateTexture(nil, 'ARTWORK')
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	icon:SetPoint('TOPLEFT', 1, -1)
	icon:SetPoint('BOTTOMRIGHT', -1, 1)
	button.icon = icon

	local highlight = button:CreateTexture(nil, 'HIGHLIGHT')
	highlight:SetAllPoints(icon)
	highlight:SetColorTexture(1, 1, 1, 0.25)

	local quality = button:CreateTexture(nil, 'OVERLAY')
	quality:SetPoint('TOPLEFT', -2, 2)
	button.quality = quality

	local count = button:CreateFontString(nil, 'OVERLAY')
	count:SetPoint('BOTTOMRIGHT', 0, 1)
	count:SetTextColor(1, 1, 1)
	button.count = count

	return button
end

local function SetChoice(object, button, index)
	local db = Private.db
	local id, name, size = ids[index], names[index], db.choiceSize
	button.id, button.isSpell = id, name ~= nil

	button.count:SetFont(GameFontNormal:GetFont(), max(8, size * 0.45), db.countOutline == 'NONE' and '' or db.countOutline)

	if name then
		button:SetAttribute('type', 'spell')
		button:SetAttribute('spell', name)
		button.icon:SetTexture(GetSpellTexture(id))
		button.count:SetText('')
		button.quality:Hide()
		return
	end

	-- A weapon item waits for a target, the slot gives it one
	if object.def.enchant then
		button:SetAttribute('type', 'macro')
		button:SetAttribute('macrotext', '/use item:' .. id .. '\n/use ' .. object.inventorySlot)
	else
		button:SetAttribute('type', 'item')
		button:SetAttribute('item', 'item:' .. id)
	end

	local owned = GetItemCount(id)
	button.icon:SetTexture(GetItemIconByID(id))
	button.count:SetText(owned > 1 and owned or '')

	local info = GetItemReagentQualityInfo(id)
	if info then
		button.quality:SetAtlas(info.iconSmall)
		button.quality:SetSize(size * 0.6, size * 0.6)
	end

	button.quality:SetShown(info ~= nil)
end

-- Beside the icon in a vertical row, else above or below it, on the side without the text
local function PlaceChoice(object, button, index, total)
	local db = Private.db
	local size = db.choiceSize
	local stride = size + 2
	local textPosition = db.showText and db.textPosition

	button:SetSize(size, size)
	button:ClearAllPoints()

	if Private.vertical then
		local perColumn = max(1, floor((db.iconSize + 2) / stride))
		local column, row = floor((index - 1) / perColumn), (index - 1) % perColumn
		local rows = min(perColumn, total - column * perColumn)
		local x, y = column * stride + 2, ((rows - 1) / 2 - row) * stride

		if textPosition == 'RIGHT' then
			button:SetPoint('RIGHT', object.border, 'LEFT', -x, y)
		else
			button:SetPoint('LEFT', object.border, 'RIGHT', x, y)
		end
	else
		local perRow = max(1, floor((Private.cellWidth + 2) / stride))
		local row, column = floor((index - 1) / perRow), (index - 1) % perRow
		local columns = min(perRow, total - row * perRow)
		local x, y = (column - (columns - 1) / 2) * stride, row * stride + 2

		if textPosition == 'BOTTOM' then
			button:SetPoint('BOTTOM', object.content, 'TOP', x, y)
		else
			button:SetPoint('TOP', object.content, 'BOTTOM', x, -y)
		end
	end
end

-- Smaller icons next to a missing reminder, one for everything the player can use on it
function Private:UpdateChoices(object, shown)
	local buttons, total = object.choices, 0

	if shown then
		CollectChoices(object)

		-- A single known spell is no choice, a single item still is worth a click
		total = (object.def.use or #ids > 1) and #ids or 0

		buttons = buttons or {}
		object.choices = buttons

		for index = 1, total do
			local button = buttons[index] or CreateChoice()
			buttons[index] = button

			SetChoice(object, button, index)
			PlaceChoice(object, button, index, total)
			button:Show()

			-- A used up item hands its button to the next one under a still mouse
			if button:IsMouseMotionFocus() then
				ShowTooltip(button)
			end
		end
	end

	if buttons then
		for index = total + 1, #buttons do
			buttons[index]:Hide()
		end
	end
end
