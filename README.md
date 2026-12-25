# LuckyMokReminders

**Forgot a buff? An icon tells you. Nothing missing? Your screen stays empty.**

Reminders for class buffs, food, flasks, weapon enchants, pets and healthstones. For Retail and WoW: Forever, in English and German.

## Features

- **Only what you can use.** No reminders for spells you have not learned or poisons you do not carry.
- **Fix it with a click.** Small icons next to a reminder show the food, flasks, oils, poisons or spells you have for it. Click one to use it (out of combat).
- **See who is missing your buff.** An optional second icon counts the group members in range without it.
- **Right place, right time.** Pick world, dungeons, raids or PvP for each reminder, only in a group or only in combat.
- **Add your own.** Custom reminders for any buff by spell ID.
- **Make it fit your UI.** Change position, size, spacing, growth direction and text. The settings window has an ElvUI skin.
- **Profiles.** Create, copy and reset them, or share one as a string. Switching needs no reload.

## Quick Start

1. Log in. Most reminders are already on.
2. Type `/lmr unlock`, drag the icons where you want them, then `/lmr lock`.
3. Type `/lmr` or click the minimap icon to change anything else. Food and Flask only show in raids until you pick more places.

Lost the icons? `/lmr reset` moves them back to the default position.

## Reminders

Every class gets Food, Flask, weapon enchants, Find Herbs and Find Minerals, plus Augment Rune on Retail and Magical Awareness on WoW: Forever. On top of that:

| Class | Retail | WoW: Forever |
| --- | --- | --- |
| **Death Knight** | Pet | |
| **Druid** | Mark of the Wild* | Mark of the Wild*, Thorns |
| **Evoker** | Blessing of the Bronze* | |
| **Hunter** | Pet | Aspect, Trueshot Aura, Pet |
| **Mage** | Arcane Intellect*, Pet | Arcane Intellect*, Armor, Dampen or Amplify Magic* |
| **Paladin** | Aura, Rites | Blessing, Aura, Righteous Fury |
| **Priest** | Power Word: Fortitude*, Shadowform | Power Word: Fortitude*, Divine Spirit*, Shadow Protection*, Inner Fire, Shadowguard |
| **Rogue** | Lethal Poison, Non-Lethal Poison | Poisons |
| **Shaman** | Skyfury*, Shield, Imbues | Shield, Imbues |
| **Warlock** | Pet, Healthstone, Soulstone | Armor, Soul Link, Pet, Healthstone, Soulstone |
| **Warrior** | Battle Shout*, Stance | Battle Shout |

\* Has a group count, off by default.

## Defaults

You can change all of these in the settings.

| Default | Reminders |
| --- | --- |
| **Raids only** | Food, Flask, Augment Rune, weapon oils and stones |
| **Dungeons and raids** | Soulstone (in a group, on Retail only for healers), Paladin Rites, Healthstone on Retail |
| **In combat only** | Battle Shout on WoW: Forever |
| **Off on Retail** | Paladin Aura, Stance, Augment Rune |
| **Off on WoW: Forever** | Righteous Fury, Shadow Protection, Shadowguard, weapon enchants for hunters |

Everything else shows everywhere.

## Good to Know

- **Click the reminder itself:** turn on Click to Use for a reminder and its own icon casts the buff or uses the item (out of combat).
- **Weapon enchants:** oils, stones, imbues, rites and WoW: Forever poisons are set up per class under Main Hand and Off Hand. Uncheck the ones you never want to use.
- **Alts:** all your characters share the Default profile until you pick another one, and you can set up every class from any of them.
- **Short names:** long spell names show a short text under the icon, like Stamina for Power Word: Fortitude. Change it under Custom Text.
- **Similar buffs:** if another buff should count too, add its spell ID under Additional IDs for this reminder, for example Camp Benefits (1229741) for Arcane Intellect on WoW: Forever.
- **Quiet moments:** the icons can hide in combat, while resting or on flight paths.
- **Mythic+:** addons cannot read most buffs there. The reminders still show, but only group buffs, rogue poisons and weapon enchants can be clicked.
- **Group count:** only members in casting range count. Battle Shout has no casting range, it counts everyone within 100 yards, or everyone on the same map in instances.
- **WoW: Forever:** group counts are hidden in combat, Healthstone waits for a Soul Shard, and Find Herbs and Find Minerals stay hidden while any tracking spell is active.

## About

A fun project by Luckyone, built with the help of AI (Claude), made for my own use and shared as is.
