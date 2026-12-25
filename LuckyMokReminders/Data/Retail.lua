local _, Private = ...
local L = Private.L

Private.DungeonTooltip = L["Includes scenarios and delves."]

-- Weapon enchant items highest quality first, by the temporary enchant each one applies (Retail 12.1.7 DB2)
local phoenixOil = { 243734, 243733 }
local oilOfDawn = { 243736, 243735 }
local enchantedEdge = { 243738, 243737 }
local whetstone = { 237371, 237370 }
local weightstone = { 237369, 237367 }
local zoomshots = { 257750, 257749 }
local boomshots = { 257752, 257751 }

Private.EnchantItems = {
	[8051] = phoenixOil, [8052] = phoenixOil,
	[8053] = oilOfDawn, [8054] = oilOfDawn,
	[8055] = enchantedEdge, [8056] = enchantedEdge,
	[7905] = whetstone, [7906] = whetstone,
	[7907] = weightstone, [7908] = weightstone,
	[8608] = zoomshots, [8609] = zoomshots,
	[8610] = boomshots, [8611] = boomshots,
}

local enchantItems = {
	243734, 243733, 243736, 243735, 243738, 243737, 237371, 237370, 237369, 237367, 257750, 257749, 257752, 257751,
}

-- Weapon subclasses an item goes on, items not listed go on every weapon
local blades = { [0] = true, [1] = true, [6] = true, [7] = true, [8] = true, [9] = true, [13] = true, [15] = true }
local blunts = { [4] = true, [5] = true, [10] = true, [13] = true }
local ranged = { [2] = true, [3] = true, [18] = true }

Private.WeaponTypes = {
	[237371] = blades, [237370] = blades,
	[237369] = blunts, [237367] = blunts,
	[257750] = ranged, [257749] = ranged, [257752] = ranged, [257751] = ranged,
}

-- Every Midnight food that gives a Well Fed aura, feasts are placed and not eaten (Retail 12.1.7 DB2)
local foods = {
	242274, 242275, 242276, 242277, 242278, 242280, 242281, 242282, 242283, 242284, 242285, 242286,
	242287, 242288, 242289, 242290, 242291, 242292, 242293, 242294, 242295, 242296, 242297, 242298,
	242299, 242301, 242302, 242303, 242304, 242305, 242306, 242307, 242308, 242309, 242746, 242747,
	242748, 242749, 242750, 242752, 242753, 242754, 242755, 242756, 242757, 242758, 242759, 242760,
	242761, 242762, 242763, 242764, 242765, 242766, 242767, 242768, 242769, 242770, 242771, 242772,
	242773, 242774, 242775, 242776, 255847, 255848, 268679, 268680, 275258, 275259, 275260, 275261,
	275262, 275263,
}

-- Same fields as Data\Forever.lua, one spell ID per buff (Retail 12.1.7 DB2)
-- Group buffs and rogue poisons are never secret, they stay readable in combat and Mythic+
Private.Reminders = {
	-- Death Knight, only the Unholy version is a permanent pet
	{
		key = 'deathKnightPet', class = 'DEATHKNIGHT', label = L["Pet"], icon = 46584, pet = true,
		known = { 46584 },
	},

	-- Druid
	{
		key = 'markOfTheWild', class = 'DRUID', name = 1126, text = L["Mark"], icon = 1126, group = 'ALL',
		spells = { 1126 },
	},

	-- Evoker, the cast applies a different aura to every class
	{
		key = 'blessingOfTheBronze', class = 'EVOKER', name = 364342, text = L["Bronze"], icon = 364342, group = 'ALL', known = { 364342 },
		spells = { 381732, 381741, 381746, 381748, 381749, 381750, 381751, 381752, 381753, 381754, 381756, 381757, 381758 },
	},

	-- Hunter, Marksmanship only knows Call Pet with Unbreakable Bond
	{
		key = 'hunterPet', class = 'HUNTER', label = L["Pet"], icon = 883, pet = true,
		known = { 883 }, macro = { 883, 982 },
	},

	-- Mage
	{
		key = 'arcaneIntellect', class = 'MAGE', name = 1459, text = L["Intellect"], icon = 1459, group = 'ALL',
		spells = { 1459 },
	},
	{
		key = 'magePet', class = 'MAGE', label = L["Pet"], icon = 31687, pet = true,
		known = { 31687 },
	},

	-- Paladin
	{
		key = 'paladinAura', class = 'PALADIN', label = L["Aura"], icon = 465, disabled = true, choices = true,
		spells = { 465, 317920, 32223 },
	},

	-- Priest
	{
		key = 'fortitude', class = 'PRIEST', name = 21562, text = L["Stamina"], icon = 21562, group = 'ALL',
		spells = { 21562 },
	},
	-- Voidform replaces Shadowform while it lasts
	{
		key = 'shadowform', class = 'PRIEST', name = 232698, icon = 232698, known = { 232698 },
		spells = { 232698, 194249 },
	},

	-- Rogue
	{
		key = 'lethalPoison', class = 'ROGUE', label = L["Lethal"], icon = 2823, choices = true,
		spells = { 2823, 315584, 8679, 381664 },
	},
	{
		key = 'nonLethalPoison', class = 'ROGUE', label = L["Non-Lethal"], icon = 3408, choices = true,
		spells = { 3408, 5761, 381637 },
	},

	-- Shaman, Earth Shield has its own aura next to another shield (Elemental Orbit)
	-- The shield order is fixed, an Earth Shield on the tank must not become the click spell
	{
		key = 'skyfury', class = 'SHAMAN', name = 462854, icon = 462854, group = 'ALL',
		spells = { 462854 },
	},
	{
		key = 'shamanShield', class = 'SHAMAN', label = L["Shield"], icon = 192106, choices = true, ordered = true, cast = { 52127, 192106, 974 },
		spells = { 52127, 192106, 974, 383648 },
	},

	-- Warlock, a Grimoire of Sacrifice buff counts as having the pet
	{
		key = 'warlockPet', class = 'WARLOCK', label = L["Pet"], icon = 688, pet = true, choices = true,
		known = { 30146, 688, 691, 697, 366222 },
		spells = { 196099 },
	},
	{
		key = 'healthstone', class = 'WARLOCK', label = L["Healthstone"], icon = 6201, load = 'INSTANCE',
		known = { 6201 },
		items = { 5512, 224464 },
	},
	-- Duration is how long a cast counts in Mythic+, where the buff itself stays secret
	-- HEALER as the target only turns Only for Healers on by default
	{
		key = 'soulstone', class = 'WARLOCK', name = 20707, icon = 20707, load = 'INSTANCE_GROUP', target = 'HEALER', cooldown = 20707, duration = 900,
		spells = { 20707 },
	},

	-- Warrior
	{
		key = 'battleShout', class = 'WARRIOR', name = 6673, text = L["Shout"], icon = 6673, group = 'ALL',
		spells = { 6673 },
	},
	{
		key = 'stance', class = 'WARRIOR', label = L["Stance"], icon = 386164, disabled = true, choices = true,
		spells = { 386164, 386196, 386208 },
	},

	-- Consumables, Well Fed and Hearty Well Fed since The War Within
	{
		key = 'food', label = L["Food"], icon = 19705, load = 'RAID', choices = true, use = foods,
		spells = {
			442522, 451916, 451917, 451918, 451920, 451921, 454137, 454177, 454178, 454179, 454180, 454188,
			455369, 456406, 456410, 457049, 457284, 461845, 461853, 461854, 461855, 461856, 461857, 461858,
			461859, 461860, 461861, 461922, 461924, 461925, 461927, 461937, 461938, 461939, 461940, 461942,
			461943, 461944, 461945, 461946, 461947, 461948, 461949, 461957, 461958, 461959, 461960, 462180,
			462181, 462182, 462183, 462184, 462185, 462186, 462187, 462188, 462189, 462190, 462191, 462192,
			462193, 462194, 462195, 462196, 462197, 462198, 462199, 462200, 462201, 462202, 462203, 462204,
			462205, 462206, 462207, 462208, 462209, 462210, 465481, 1219182, 1219183, 1219184, 1219185, 1232076,
			1232078, 1232080, 1232082, 1232086, 1232087, 1232089, 1232091, 1232313, 1232316, 1232317, 1232318, 1232320,
			1232321, 1232324, 1232325, 1232490, 1232491, 1232492, 1232493, 1232496, 1232498, 1232500, 1232501, 1232582,
			1232584, 1232585, 1233400, 1233401, 1233402, 1233403, 1233404, 1233405, 1233406, 1233407, 1233408, 1233703,
			1233704, 1233705, 1233706, 1233707, 1233708, 1233709, 1233710, 1233711, 1233712, 1233713, 1233714, 1233715,
			1233716, 1233717, 1233718, 1233719, 1233720, 1233721, 1233722, 1233723, 1233724, 1233725, 1233726, 1233727,
			1233728, 1233729, 1233730, 1233731, 1233732, 1233733, 1254815, 1283372, 1284616, 1284617, 1284618, 1284619,
			1284641, 1284642, 1284643, 1284644, 1284647, 1284648, 1284649, 1284650, 1285644, 1294727, 1305150, 1305151,
			1305152, 1305153, 1305154, 1305155, 1305156, 1305157,
		},
	},
	-- Midnight and The War Within flasks, profession phials do not count
	{
		key = 'flask', label = L["Flask"], icon = 1235110, load = 'RAID', choices = true,
		spells = {
			1235057, 1235108, 1235110, 1235111, 1239355,
			431971, 431972, 431973, 431974, 432021, 432473, 432403, 432430, 432452, 432497,
		},
		use = {
			241320, 241321, 241322, 241323, 241324, 241325, 241326, 241327, 241334,
			245926, 245927, 245928, 245929, 245930, 245931, 245932, 245933,
		},
	},
	{
		key = 'augmentRune', label = L["Augment Rune"], icon = 1264426, load = 'RAID', disabled = true, choices = true,
		spells = { 1264426, 1242347, 1234969, 453250 }, use = { 259085 },
	},
	-- Shaman imbues and paladin rites are weapon enchants, everyone else needs an oil or a stone
	-- Ordered lists cast the first known spell, Windfury before Flametongue on the main hand
	{
		key = 'mainHand', label = L["Main Hand"], enchant = 'MainHand', load = 'RAID', choices = true, ordered = true, use = enchantItems,
		classLoad = { PALADIN = 'INSTANCE', SHAMAN = 'ALWAYS' }, classCast = { PALADIN = { 433568, 433583 } },
		classKnown = { SHAMAN = { 33757, 382021, 318038 } },
	},
	{
		key = 'offHand', label = L["Off Hand"], enchant = 'OffHand', load = 'RAID', choices = true, ordered = true, use = enchantItems,
		classLoad = { SHAMAN = 'ALWAYS' }, classKnown = { SHAMAN = { 318038 } }, classShield = { SHAMAN = { 462757, 457481 } },
	},

	-- Gathering tracking shows once the spell is in the minimap tracking list
	{
		key = 'findHerbs', name = 2383, text = L["Herbs"], icon = 2383,
		tracking = { 2383 },
	},
	{
		key = 'findMinerals', name = 2580, text = L["Minerals"], icon = 2580,
		tracking = { 2580 },
	},
}
