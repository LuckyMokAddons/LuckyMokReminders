local _, Private = ...
local L = Private.L

-- Every rogue poison by rank, Instant, Deadly, Crippling, Mind-numbing, Wound and the rune poisons (Forever 1.60.1 DB2)
local poisons = {
	6947, 6949, 6950, 8926, 8927, 8928, 2892, 2893, 8984, 8985, 20844, 3775, 3776,
	5237, 6951, 9186, 10918, 10920, 10921, 10922, 217345, 217346, 217347, 226374, 234444,
}

-- Poison families highest rank first, by the temporary enchant each rank applies (Forever 1.60.1 DB2)
local instant = { 8928, 8927, 8926, 6950, 6949, 6947 }
local deadly = { 20844, 8985, 8984, 2893, 2892 }
local crippling = { 3776, 3775 }
local mindNumbing = { 9186, 6951, 5237 }
local wound = { 10922, 10921, 10920, 10918 }
local occult = { 234444, 226374 }

Private.PoisonEnchants = {
	[323] = instant, [324] = instant, [325] = instant, [623] = instant, [624] = instant, [625] = instant,
	[7] = deadly, [8] = deadly, [626] = deadly, [627] = deadly, [2630] = deadly,
	[22] = crippling, [603] = crippling,
	[35] = mindNumbing, [23] = mindNumbing, [643] = mindNumbing,
	[703] = wound, [704] = wound, [705] = wound, [706] = wound,
	[7254] = { 217345 }, [7255] = { 217346 }, [7256] = { 217347 },
	[7542] = occult, [7651] = occult,
}

-- Every food that gives one of the food reminder's auras (Forever 1.60.1 DB2)
local foods = {
	724, 733, 787, 1017, 1082, 2680, 2681, 2682, 2683, 2684, 2685, 2687,
	2888, 3220, 3662, 3663, 3664, 3665, 3666, 3726, 3727, 3728, 3729, 4457,
	4592, 4593, 4594, 5095, 5472, 5474, 5476, 5477, 5479, 5480, 5525, 5526,
	5527, 6038, 6290, 6316, 6887, 6888, 6890, 7806, 7807, 7808, 8364, 8957,
	10841, 11584, 11950, 12209, 12210, 12212, 12213, 12214, 12215, 12216, 12218, 12224,
	13810, 13813, 13851, 13927, 13928, 13929, 13930, 13931, 13932, 13933, 13934, 13935,
	16766, 16971, 17197, 17198, 17222, 18045, 18254, 20074, 20452, 21023, 21072, 21217,
	206177, 238637, 238638, 238639, 249865, 249866, 249867, 249868, 249869, 249870, 249871, 249872,
	249873, 249874, 249875, 249876, 250065, 250066, 250067, 250068, 250069, 250070, 250071, 250072,
	250073, 250074, 250075, 250076, 250077, 250078, 250079, 250080, 250081, 263509, 263512, 267341,
	268912, 268913, 274971, 274976, 286152, 287973, 287974,
}

-- Every shaman weapon imbue by rank, Rockbiter, Flametongue, Frostbrand and Windfury (Forever 1.60.1 DB2)
local imbues = {
	8017, 8018, 8019, 10399, 16314, 16315, 16316, 8024, 8027, 8030, 16339, 16341, 16342,
	8033, 8038, 10456, 16355, 16356, 8232, 8235, 10486, 16362,
}

-- Forever has one spell ID per rank: lists carry every rank plus the group version (Forever 1.60.1 DB2)
-- Name and icon are spell IDs for label and icon, group counts members missing it (ALL or MANA classes)
Private.Reminders = {
	-- Druid
	{
		key = 'markOfTheWild', class = 'DRUID', name = 1126, icon = 1126, group = 'ALL', cast = { 1126, 5232, 6756, 5234, 8907, 9884, 9885 },
		spells = { 1126, 5232, 6756, 5234, 8907, 9884, 9885, 21849, 21850 },
	},
	{
		key = 'thorns', class = 'DRUID', name = 467, icon = 467,
		spells = { 467, 782, 1075, 8914, 9756, 9910 },
	},

	-- Hunter
	{
		key = 'aspect', class = 'HUNTER', label = L["Aspect"], icon = 13165,
		spells = { 13165, 14318, 14319, 14320, 14321, 14322, 25296, 13163, 5118, 13159, 20043, 20190, 13161, 1299445, 1299446, 1299447, 469145, 415423 },
	},
	{
		key = 'trueshotAura', class = 'HUNTER', name = 19506, icon = 19506,
		spells = { 19506, 20905, 20906, 1299346, 1299348 },
	},
	-- The Lone Wolf talent replaces the pet, Revive Pet follows when Call Pet fails on a dead one
	{
		key = 'hunterPet', class = 'HUNTER', label = L["Pet"], icon = 883, pet = true,
		known = { 883 }, notKnown = { 415370 }, macro = { 883, 982 },
	},

	-- Mage
	{
		key = 'arcaneIntellect', class = 'MAGE', name = 1459, icon = 1459, group = 'MANA', cast = { 1459, 1460, 1461, 10156, 10157 },
		spells = { 1459, 1460, 1461, 10156, 10157, 23028 },
	},
	{
		key = 'mageArmor', class = 'MAGE', label = L["Armor"], icon = 7302,
		spells = { 168, 7300, 7301, 7302, 7320, 10219, 10220, 6117, 22782, 22783 },
	},
	-- Dampen Magic and Amplify Magic replace each other on a unit
	{
		key = 'dampenAmplify', class = 'MAGE', label = L["Magic"], icon = 604, group = 'ALL', groupDisabled = true,
		spells = { 604, 8450, 8451, 10173, 10174, 1008, 8455, 10169, 10170 },
	},

	-- Paladin
	{
		key = 'blessing', class = 'PALADIN', label = L["Blessing"], icon = 19740,
		spells = { 19740, 19834, 19835, 19836, 19837, 19838, 25291, 19742, 19850, 19852, 19853, 19854, 25290, 20217, 25782, 25916, 25894, 25918, 25898 },
	},
	{
		key = 'paladinAura', class = 'PALADIN', label = L["Aura"], icon = 465,
		spells = { 465, 643, 1032, 10290, 10291, 10292, 10293, 7294, 10298, 10299, 10300, 10301, 19746, 19876, 19895, 19896, 19888, 19897, 19898, 19891, 19899, 19900 },
	},
	{
		key = 'righteousFury', class = 'PALADIN', name = 25780, icon = 25780, disabled = true,
		spells = { 25780, 407627 },
	},

	-- Priest
	{
		key = 'fortitude', class = 'PRIEST', name = 1243, icon = 1243, group = 'ALL', cast = { 1243, 1244, 1245, 2791, 10937, 10938 },
		spells = { 1243, 1244, 1245, 2791, 10937, 10938, 21562, 21564 },
	},
	{
		key = 'divineSpirit', class = 'PRIEST', name = 14752, icon = 14752, group = 'MANA', cast = { 14752, 14818, 14819, 27841 },
		spells = { 14752, 14818, 14819, 27841, 27681 },
	},
	{
		key = 'shadowProtection', class = 'PRIEST', name = 976, icon = 976, group = 'ALL', disabled = true, cast = { 976, 10957, 10958 },
		spells = { 976, 10957, 10958, 27683 },
	},
	{
		key = 'innerFire', class = 'PRIEST', name = 588, icon = 588,
		spells = { 588, 7128, 602, 1006, 10951, 10952 },
	},
	{
		key = 'shadowguard', class = 'PRIEST', name = 18137, icon = 18137, disabled = true,
		spells = { 18137, 19308, 19309, 19310, 19311, 19312 },
	},

	-- Shaman
	{
		key = 'shamanShield', class = 'SHAMAN', label = L["Shield"], icon = 324,
		spells = { 324, 325, 905, 945, 8134, 10431, 10432, 408510 },
	},

	-- Warlock
	{
		key = 'demonArmor', class = 'WARLOCK', label = L["Armor"], icon = 706,
		spells = { 687, 696, 706, 1086, 11733, 11734, 11735, 403619 },
	},
	-- The talent spell triggers a separate aura on the warlock
	{
		key = 'soulLink', class = 'WARLOCK', name = 19028, icon = 19028,
		known = { 19028 },
		spells = { 25228 },
	},
	-- A Demonic Sacrifice buff counts as having the pet
	{
		key = 'warlockPet', class = 'WARLOCK', label = L["Pet"], icon = 688, pet = true,
		known = { 688, 697, 712, 691 },
		spells = { 18789, 18790, 18791, 18792 },
	},
	-- Any healthstone in the bags counts, Improved Healthstone creates its own versions
	-- Every rank costs a Soul Shard, the reminder waits for one
	{
		key = 'healthstone', class = 'WARLOCK', label = L["Healthstone"], icon = 6201, reagents = { 6265 },
		known = { 6201, 6202, 5699, 11729, 11730 },
		items = { 5512, 19004, 19005, 5511, 19006, 19007, 5509, 19008, 19009, 5510, 19010, 19011, 9421, 19012, 19013 },
	},

	-- Warrior
	{
		key = 'battleShout', class = 'WARRIOR', name = 6673, icon = 6673, load = 'COMBAT',
		spells = { 6673, 5242, 6192, 11549, 11550, 11551, 25289 },
	},

	-- Consumables, every Well Fed aura plus the stat foods that use other names
	{
		key = 'food', label = L["Food"], icon = 19705, load = 'RAID', use = foods,
		spells = {
			19705, 19706, 19708, 19709, 19710, 19711, 24799, 24870, 25694, 25941,
			1225778, 1225779, 1225780, 1225782, 1248406, 1248420, 1248421, 1248422, 1248688, 1249519,
			1249520, 1249521, 1249523, 1249907, 1249926, 1249927, 1283082, 1294007, 1302064, 1319310,
			25661, 18125, 18141, 18191,
		},
	},
	{
		key = 'flask', label = L["Flask"], icon = 17626, load = 'RAID',
		spells = { 17626, 17627, 17628, 17629, 1293740, 1293741, 1293742, 1293743 },
		use = { 13510, 13511, 13512, 13513, 274273, 274274, 274275, 274276 },
	},
	-- Rogue weapon reminders wait for a poison in the bags, shaman ones for a known imbue
	-- A click applies the poison family last seen on the slot or casts the last cast imbue, other classes get no click
	{
		key = 'mainHand', label = L["Main Hand"], enchant = 'MainHand', load = 'RAID',
		classLoad = { ROGUE = 'ALWAYS', SHAMAN = 'ALWAYS' }, classDisabled = { HUNTER = true }, classReagents = { ROGUE = poisons }, classKnown = { SHAMAN = imbues },
	},
	{
		key = 'offHand', label = L["Off Hand"], enchant = 'OffHand', load = 'RAID',
		classLoad = { ROGUE = 'ALWAYS', SHAMAN = 'ALWAYS' }, classDisabled = { HUNTER = true }, classReagents = { ROGUE = poisons }, classKnown = { SHAMAN = imbues },
	},
	-- The Elemental Attractor casts the buff and is not used up, the reminder waits for one in the bags
	{
		key = 'magicalAwareness', name = 1297774, icon = 1297774, reagents = { 281371 }, use = { 281371 },
		spells = { 1297774 },
	},

	-- Gathering tracking shows once the spell is in the minimap tracking list (Forever 1.60.1 DB2)
	-- One tracking spell is active at a time, any active one (Track Humanoids, Sense Undead) hides these
	{
		key = 'findHerbs', name = 2383, icon = 2383,
		tracking = { 2383, 8387 },
	},
	{
		key = 'findMinerals', name = 2580, icon = 2580,
		tracking = { 2580, 8388 },
	},
}

Private.ManaClasses = {
	DRUID = true,
	HUNTER = true,
	MAGE = true,
	PALADIN = true,
	PRIEST = true,
	SHAMAN = true,
	WARLOCK = true,
}

Private.LoadOptions = {
	{ value = 'ALWAYS', text = L["Always"] },
	{ value = 'GROUP', text = L["In Group"] },
	{ value = 'INSTANCE', text = L["In Dungeon or Raid"] },
	{ value = 'RAID', text = L["In Raid Instance"] },
	{ value = 'COMBAT', text = L["In Combat"] },
}
