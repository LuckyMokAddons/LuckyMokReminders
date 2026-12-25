# LuckyMokReminders

Shows an icon when you are missing a class buff, food, a flask, a weapon enchant, your pet or a healthstone. For Retail and WoW: Forever.

A fun project by Luckyone, built with the help of AI (Claude), made for my own use and shared as is.

## Features

- Works in combat
- Only shows what you can use: buffs you have learned, weapon enchants while you hold a weapon, poisons in your bags
- Pick what to use: smaller icons next to a reminder show the food, flasks, oils, stones, poisons or class spells you have for it, click one to use it (out of combat)
- Click the reminder itself to cast the buff or use the item (out of combat, turn on Click to Use for each reminder you want)
- Group count: a second icon shows how many group members are missing your buff
- Custom reminders for any buff by spell ID
- Choose where each reminder shows: world, dungeons, raids or PvP, only in a group or only in combat
- Your own text on every icon, with position, font size, outline and color
- Movable icons with adjustable size, spacing and growth direction
- Can hide in combat, while resting or on flight paths
- One settings window for every class, no matter which one you play, with an ElvUI skin
- Minimap icon to open the settings or unlock the reminders, can be turned off
- English and German

## Reminders

| Class | Retail | WoW: Forever |
| --- | --- | --- |
| Death Knight | Pet | |
| Druid | Mark of the Wild* | Mark of the Wild*, Thorns |
| Evoker | Blessing of the Bronze* | |
| Hunter | Pet | Aspect, Trueshot Aura, Pet |
| Mage | Arcane Intellect*, Pet | Arcane Intellect*, Armor, Dampen or Amplify Magic* |
| Paladin | Aura | Blessing, Aura, Righteous Fury |
| Priest | Power Word: Fortitude*, Shadowform | Power Word: Fortitude*, Divine Spirit*, Shadow Protection*, Inner Fire, Shadowguard |
| Rogue | Lethal Poison, Non-Lethal Poison | |
| Shaman | Skyfury*, Shield | Shield |
| Warlock | Pet, Healthstone, Soulstone | Armor, Soul Link, Pet, Healthstone, Soulstone |
| Warrior | Battle Shout*, Stance | Battle Shout |
| Everyone | Food, Flask, Augment Rune, Main Hand, Off Hand, Find Herbs, Find Minerals | Food, Flask, Main Hand, Off Hand, Magical Awareness, Find Herbs, Find Minerals |

\* Has a group count.

Main Hand and Off Hand cover oils, stones, shaman imbues, paladin rites and, on WoW: Forever, rogue poisons.

- **Off by default on Retail:** Paladin Aura, Stance and Augment Rune.
- **Off by default on WoW: Forever:** Righteous Fury, Shadow Protection, Shadowguard, Main Hand and Off Hand for hunters and the group count for Dampen or Amplify Magic.
- **Only in raids by default:** Food, Flask, Augment Rune, Main Hand and Off Hand. Shaman imbues and rogue poisons show everywhere, paladin rites in dungeons and raids.
- **Only in dungeons and raids by default:** Soulstone (in a group) and Healthstone on Retail.
- **Only in combat by default:** Battle Shout on WoW: Forever.

## Commands

- `/lmr` opens the settings
- `/lmr unlock` shows all reminders so you can drag them, `/lmr lock` locks them again
- `/lmr reset` moves the icons back to the default position

Settings are shared by all characters. General reminders like Food and Flask are the same for every class, Main Hand and Off Hand can be set up per class.

## Good to Know

- Another buff can count as the same one: add its spell ID under Also Counts, for example Camp Benefits (1229741) for Arcane Intellect on WoW: Forever.
- In Mythic+ addons cannot read most buffs. The reminders still show, but only group buffs, rogue poisons and weapon enchants can be clicked there.
- In raids, members who are far away can count as missing.
- On WoW: Forever, group counts are hidden in combat, Healthstone waits for a Soul Shard, and Find Herbs and Find Minerals stay hidden while any tracking spell is active.
