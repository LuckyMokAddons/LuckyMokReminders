LuckyMokReminders is a fun project by Luckyone and Permok, made for our own use and shared as is.

# LuckyMokReminders

Reminder icons for WoW: Forever that show when you are missing a class buff, buff food, a flask, a weapon enchant, your pet or a healthstone. Every icon can carry a text label, and the text is fully configurable.

## Features

- Class buffs your character can cast, only shown once you know the spell (any rank counts, group versions count too)
- Buff food, flasks and temporary weapon enchants (stones, oils, poisons, shaman imbues) for main hand and off hand, rogues only get them while a poison is in their bags and shamans once they know an imbue
- Missing pet reminder for hunters and warlocks, a Demonic Sacrifice buff counts as having the pet and the Lone Wolf talent turns the hunter reminder off
- Missing healthstone reminder for warlocks, any healthstone in your bags counts and the reminder only shows while you have a Soul Shard
- Find Herbs and Find Minerals reminders once you know the spell, hidden while any tracking spell is active (Track Humanoids, Sense Undead and the like count too)
- Optional group count on group buffs: a second icon shows how many group members are missing your buff
- Custom reminders: enter any spell IDs and get a reminder while none of them is on you
- Reminders keep working in combat
- Per reminder load condition: Always, In Group, In Dungeon or Raid, In Raid Instance or In Combat
- Per reminder custom text
- Per reminder extra spell IDs that count as the buff too, for example Camp Benefits (1229741) for Arcane Intellect
- Movable icon row with six growth directions (left, right, up, down, centered horizontal, centered vertical), icon size and spacing
- Text options: show or hide, position (below, above, left, right, center), font size, outline, width and color
- Hide in combat, while resting or on flight paths, always hidden while dead
- English and German

## Reminders per Class

| Class | Reminders |
| --- | --- |
| Druid | Mark of the Wild (group count), Thorns |
| Hunter | Aspect, Trueshot Aura, Pet |
| Mage | Arcane Intellect (group count), Armor, Magic (Dampen Magic or Amplify Magic, group count off by default) |
| Paladin | Blessing, Aura, Righteous Fury (off by default) |
| Priest | Power Word: Fortitude (group count), Divine Spirit (group count), Shadow Protection (off by default), Inner Fire, Shadowguard (off by default) |
| Shaman | Shield (Lightning Shield or Water Shield) |
| Warlock | Armor, Soul Link, Pet, Healthstone |
| Warrior | Battle Shout (in combat by default) |
| Everyone | Food, Flask, Main Hand and Off Hand weapon enchants, Magical Awareness (while an Elemental Attractor is in your bags), Find Herbs, Find Minerals |

Spell IDs come from the Forever game data, including every rank and the Forever only spells and foods.

## Usage

- `/lmr` or `/luckymok` opens the options (Game Menu, Options, AddOns, LuckyMokReminders)
- `/lmr unlock` shows a preview of all reminders that you can drag, run it again to lock
- `/lmr reset` moves the icons back to the default position

Settings for the icon row and text are shared by all characters. Reminder settings and custom reminders are saved per class.

## How It Works

Buff checks use Blizzard's aura containers, so the game itself decides whether a buff is on you. That is why the reminders keep working in combat and other restricted states, where addons cannot read aura data directly.

## Limitations

- Group counts are hidden in combat and other restricted states.
- In a raid, members on another map or out of range can count as missing.
- The addon only loads on WoW: Forever.