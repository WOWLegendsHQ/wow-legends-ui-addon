# WoW Legends — UI Addon

[![Latest release](https://img.shields.io/github/v/release/WOWLegendsHQ/wow-legends-ui-addon?style=flat-square&color=33aa33)](https://github.com/WOWLegendsHQ/wow-legends-ui-addon/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/WOWLegendsHQ/wow-legends-ui-addon/total?style=flat-square)](https://github.com/WOWLegendsHQ/wow-legends-ui-addon/releases)
[![WoW 3.3.5a](https://img.shields.io/badge/WoW-3.3.5a%20WotLK-0070dd?style=flat-square)](https://wow-legends.eu)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg?style=flat-square)](LICENSE)

The in-game window, event bars and map markers for the features that only a **[WoW Legends](https://wow-legends.eu/)** realm has: town raids, capital battles, Most Wanted, your Companion, your Warband Camp and more.

> **Made for the [WoW Legends](https://wow-legends.eu/) repack** — a free, self-hosted Wrath of the Lich King (3.3.5a) world with AI-driven bots. Get the server and client at **[wow-legends.eu](https://wow-legends.eu/)**.

> **Needs WoW Legends v1.9.0.** Most of these features are new in that version of the repack, which you get through the WoW Legends App. The community version gets it later. On an older realm the addon still loads and breaks nothing: a section says *"This realm doesn't support this section yet."*

### ⬇ [Download the latest release](https://github.com/WOWLegendsHQ/wow-legends-ui-addon/releases/latest/download/WoWLegends_UI.zip)

---

## What it looks like

*Taken in game, with the window and the bars scaled up so you can read them.*

### Town raids

![The town raid bar during a siege of the Crossroads](ui_town_raid.jpg)
*The raid bar — time left, who is still standing on each side, and who holds the ground around the war banner.*

![The warning before a town raid](ui_raid_warning.jpg)
*The warning — which town, when they strike, the town's levels and which side you are on. "Show on map" takes you to the spot.*

### The battle for a capital

![The capital battle bar at the gates of Stormwind](ui_capital_battle.jpg)
*King Varian Wrynn against Garrosh Hellscream at the gates of Stormwind: both leaders' health, the clock, and the bots left on each side.*

### The world map

![World map markers on Kalimdor](ui_world_map.jpg)
*Skulls for wanted characters, campfires for Warband camps, and the world events that are on. The WoW Legends menu on the map turns each kind on or off.*

### One window for everything

![The Home section of the window](ui_home.jpg)
*Home — every section on the left, and at a glance what is on and what comes next.*

![The Companion section](ui_companion.jpg)
*Companion — choose the race, class and name of your one permanent companion, then summon it or send it home.*

![The Hardcore section](ui_hardcore.jpg)
*Hardcore — your status, the choice of permanent death at level 1, and Mak'gora duels.*

![The Warband Camp section](ui_camp.jpg)
*Warband Camp — travel to your account's camp and back, furnish it, and visit other camps.*

![The Find a Group section](ui_find_a_group.jpg)
*Find a Group — pick a size and a dungeon, and bots fill the missing tanks, healers and damage dealers.*

![The Nemesis section](ui_nemesis.jpg)
*Nemesis — the bot that hunts you, and the bots that remember you.*

---

## What's inside

| Section | What it shows |
|---|---|
| **Home** | Every section, and at a glance: your wanted level, the next events, World PvP |
| **Most Wanted** | Your wanted level and Bounty Coins, the bounty clerk's shop, and the realm's top 10 |
| **Nemesis** | The bot that hunts you, and the bots that remember you, friend or foe |
| **Events** | When the next Battlefront and town raid come, what they pay, and whether World PvP is on |
| **Hardcore** | Your hardcore status, choosing it at level 1, and Mak'gora duels |
| **Companion** | Create your permanent companion, summon it, send it home, and read the memories you share |
| **Warband Camp** | Claim your account's camp, travel there and back, furnish it, and visit other camps |
| **Find a Group** | Bots fill your group, where you stand or at a dungeon's entrance |
| **Deeds** | What the innkeepers have heard about you |
| **Map** | Choose what the world map shows |

**On your screen** you also get a Battlefront bar, a bar for the bounty hunters on your trail, and an alert when your nemesis comes for you or someone challenges you to a Mak'gora.

A feature that your realm has switched off says so in its section.

---

## Install

1. Download **[`WoWLegends_UI.zip`](https://github.com/WOWLegendsHQ/wow-legends-ui-addon/releases/latest/download/WoWLegends_UI.zip)**.
2. Unzip it into your client's AddOns folder:
   ```
   World of Warcraft\Interface\AddOns\
   ```
   The path `…\Interface\AddOns\WoWLegends_UI\WoWLegends_UI.toc` must exist.
3. Start the game and check that **WoW Legends UI** is ticked under *AddOns* on the character-select screen.
4. Log in and click the new button by the minimap, or type **`/wlui`**.

**Updating:** delete the old `WoWLegends_UI` folder, then unzip the new one. Your settings are kept.

## How to use

| Action | Result |
|---|---|
| **Click** the minimap button | Opens or closes the window |
| **Right-click** the minimap button | Goes straight to a section, or hides the button |
| **Drag** the minimap button | Moves it round the minimap |
| **Shift-drag** a bar or the raid warning | Moves it; it stays where you put it |

## Slash commands

| Command | Does |
|---|---|
| `/wlui` | Opens or closes the window |
| `/wlui <section>` | Opens a section: `home`, `wanted`, `nemesis`, `events`, `hardcore`, `companion`, `camp`, `group`, `deeds`, `map` |
| `/wlui button` | Shows the minimap button again after you hid it |
| `/wlui lang <code>` | Changes the language, e.g. `/wlui lang deDE`; `/wlui lang auto` follows your game client |

## Languages

**English**, **Spanish**, **German** and **Russian** are included. The addon follows your game client (a Latin American client gets the Spanish texts); the button at the top right of the Home section (or `/wlui lang esES`, `deDE`, `ruRU`) picks another one. Russian does not need a Russian client: on any other one the addon draws it with the chat font, which has the letters.

Any other language can be added with one more file: copy [`Locales/enUS.lua`](WoWLegends_UI/Locales/enUS.lua), rename the copy (e.g. `frFR.lua`), translate the right-hand side and restart the game. Nothing else has to be changed, and whatever you leave out stays English. The steps are in [`Locales/README.txt`](WoWLegends_UI/Locales/README.txt). Send us your file and we ship it with your name.

Commands stay English, and so do names and sentences that come from the realm itself and are not in the file.

---

## Good to know

- WoW client **3.3.5a** (interface `30300`), no libraries needed.
- The addon shows what your realm tells it and changes nothing until you click. The realm checks every request, and the addon needs **no special permissions**.
- Nobody needs it to play: for players without the addon the realm works just the same.
- It runs next to the **[Player addon](https://github.com/WOWLegendsHQ/wow-legends-player-addon)** (command your bots) and the **[GM addon](https://github.com/WOWLegendsHQ/wow-legends-gm-addon)**.

## Credits

Built for [WoW Legends](https://wow-legends.eu/), which runs on [AzerothCore](https://www.azerothcore.org/) and [mod-playerbots](https://github.com/liyunfan1223/mod-playerbots).

Thanks to **Cazius**, who designed Most Wanted and the Town Raids, and whose ideas and in-game testing shaped this window, the event bars and the map markers.

## License

[MIT](LICENSE).
