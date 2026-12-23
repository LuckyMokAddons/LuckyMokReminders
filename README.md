# LuckyMokReminders

Shows an icon when you are missing a class buff, food, a flask, a weapon enchant, your pet or a healthstone. For WoW: Forever only.

A fun project by Luckyone and Permok, made for our own use and shared as is.

## Features

- Works in combat
- Only shows what you can use: buffs you have learned, poisons in your bags, a healthstone while you have a Soul Shard
- Click a reminder to cast the buff or use the item (out of combat, turn on Click for each reminder you want)
- Group count: a second icon shows how many group members are missing your buff
- Custom reminders for any buff by spell ID
- Choose when each reminder shows: always, in a group, in dungeons and raids, only in raids or in combat
- Your own text on every icon, with position, font size, outline and color
- Movable icons with adjustable size, spacing and growth direction
- Can hide in combat, while resting or on flight paths
- English and German

## Reminders

| Class | Reminders |
| --- | --- |
| Druid | Mark of the Wild*, Thorns |
| Hunter | Aspect, Trueshot Aura, Pet |
| Mage | Arcane Intellect*, Armor, Dampen or Amplify Magic* |
| Paladin | Blessing, Aura, Righteous Fury |
| Priest | Power Word: Fortitude*, Divine Spirit*, Shadow Protection*, Inner Fire, Shadowguard |
| Rogue | Poisons |
| Shaman | Shield, Weapon Imbues |
| Warlock | Armor, Soul Link, Pet, Healthstone |
| Warrior | Battle Shout |
| Everyone | Food, Flask, Weapon Enchants, Find Herbs, Find Minerals, Magical Awareness |

\* Has a group count.

- **Off by default:** Righteous Fury, Shadow Protection, Shadowguard, weapon enchants for hunters and the group count for Dampen or Amplify Magic.
- **Only in raids by default:** Food, Flask and Weapon Enchants (rogue poisons and shaman imbues show everywhere).
- **Only in combat by default:** Battle Shout.

## Commands

- `/lmr` opens the options
- `/lmr unlock` shows all reminders so you can drag them, `/lmr lock` locks them again
- `/lmr reset` moves the icons back to the default position

Position, size and text settings are shared by all characters. Reminders are saved per class.

## Good to Know

- Another buff can count as the same one: add its spell ID under Also Counts, for example Camp Benefits (1229741) for Arcane Intellect.
- Find Herbs and Find Minerals stay hidden while any tracking spell is active.
- Group counts are hidden in combat. In raids, members who are far away can count as missing.
