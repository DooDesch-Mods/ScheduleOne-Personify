# Personify - In-Game NPC Editor for Schedule I

> 🛟 **Need help or found a bug?** Get support at [support.doodesch.de/personify](https://support.doodesch.de/personify).

> ⚠️ **A required mod is missing on Thunderstore?** Thunderstore sometimes takes one of my library mods off its listing, and then r2modman and Gale can't install it. Get it from Nexus Mods or GitHub instead and put the DLL into the `Mods` folder of your profile. Stuck? Ask in the [Discord](https://mods.doodesch.de).
>
> - **SideHustle:** [Nexus Mods](https://www.nexusmods.com/schedule1/mods/2232) · [GitHub](https://github.com/DooDesch-Mods/ScheduleOne-SideHustle/releases/latest)
> - **Sideload:** [Nexus Mods](https://www.nexusmods.com/schedule1/mods/2360) · [GitHub](https://github.com/DooDesch-Mods/ScheduleOne-Sideload/releases/latest)
> - **Personnel:** [Nexus Mods](https://www.nexusmods.com/schedule1/mods/2275) · [GitHub](https://github.com/DooDesch-Mods/ScheduleOne-Personnel/releases/latest)
> - **WhatsDab:** [Nexus Mods](https://www.nexusmods.com/schedule1/mods/2361) · [GitHub](https://github.com/DooDesch-Mods/ScheduleOne-WhatsDab/releases/latest)

> 🕕 **Updates on Thunderstore:** To avoid flooding Thunderstore with small releases, I upload there at most once a day, so it can be a bit behind. If you want the newest version right away, get it from [Nexus Mods](https://www.nexusmods.com/schedule1/mods/2276) or [GitHub](https://github.com/DooDesch-Mods/ScheduleOne-Personify/releases/latest).

> **Build your own NPCs inside the game** - look, role, daily routine and contacts - with a live 3D
> preview, test them next to you in your save, and publish a ready-to-upload **Personnel** NPC pack.
> Opens from the **Side Hustle** hub on the main menu.

![Version](https://img.shields.io/badge/version-2.6.3-blue)
![Game](https://img.shields.io/badge/game-Schedule%20I-purple)
![MelonLoader](https://img.shields.io/badge/MelonLoader-0.7.3+-green)
![S1API](https://img.shields.io/badge/S1API-required-orange)
![Sideload](https://img.shields.io/badge/Sideload-1.38.5+-yellow)
![Personnel](https://img.shields.io/badge/Personnel-2.9.11+-yellow)
[![Discord](https://mods.doodesch.de/img/badge.svg)](https://mods.doodesch.de) [![Polyfill](https://polyfill.doomods.com/badge/personify.svg)](https://polyfill.doomods.com/mod/personify)

[![MLVScan Personify.dll](https://mlvscan.com/attestations/att_NOEpmSMCbj-p9SjKiKr4uiK_/badge.svg)](https://mlvscan.com/attestations/att_NOEpmSMCbj-p9SjKiKr4uiK_)

![The new editor next to an NPC from it in town](https://raw.githubusercontent.com/DooDesch-Mods/ScheduleOne-Personify/main/docs/img/header.jpg)

## What it does

- **Town NPCs as templates:** copy a town NPC as a new one, or edit a town NPC directly. Your
  version replaces them in every save and keeps their name, routine and contacts. Story NPCs stay.
- **Cards:** when you add a card, choose whether it joins as a new NPC or replaces a town NPC.
- **Look, Role, Routine, Relations** in one editor, with a live 3D preview, random look, undo and redo,
  and edits on several NPCs at once.
- **Roles:** civilian, customer, dealer, supplier or police, each with its own settings.
- **Routine:** click the town map to set the start point and plan the day, including drives to a car
  park in the NPC's own car.
- **Test:** pick a save; the game restarts into it and puts you right next to your NPC.
- **Phone app:** in a loaded save, set an NPC's start point or a route stop where you stand.
- **Projects** save as you go, with a history to step back to. Import any installed Personnel pack.
- **Installed packs** can be switched on or off, or removed, from the start page.
- **Publish** builds a Thunderstore-ready zip under `UserData/Personify/Exports/`.
- **Inkorporated tattoos** appear in the tattoo picker if Inkorporated is installed.

## Screenshots

![From template: the town's NPCs](https://raw.githubusercontent.com/DooDesch-Mods/ScheduleOne-Personify/main/docs/img/templates.jpg)

![The Look area with the live 3D preview](https://raw.githubusercontent.com/DooDesch-Mods/ScheduleOne-Personify/main/docs/img/editor-look.jpg)

![The Routine area with the day on the town map](https://raw.githubusercontent.com/DooDesch-Mods/ScheduleOne-Personify/main/docs/img/editor-routine.jpg)

## Requirements

- **Schedule I** (IL2CPP) with **MelonLoader 0.7.3+**.
- **S1API** 3.3.0+, **Side Hustle** 3.5.0+, **Sideload** 1.38.5+ and **Personnel** 2.9.11+ (pulled in as dependencies).
- Optional: **Inkorporated** (tattoo packs in the editor).

## Usage

Main menu -> **Side Hustle** -> **Personify**. Create a project, add NPCs with **+ New NPC** and work
through Look, Role, Routine and Relations. **Add to my game** installs the pack, **Test** starts a save
next to the NPC, **Publish** writes the zip. Add a 256x256 `icon.png` before you upload it.

Escape or right-click steps back one level. Ctrl+Z and Ctrl+Y undo and redo.

Full guide on [GitHub](https://github.com/DooDesch-Mods/ScheduleOne-Personify).

## Community

[![DooDesch Mods on Discord](https://mods.doodesch.de/img/card.svg)](https://mods.doodesch.de)

Join the DooDesch Mods Discord: update pings, polls on what comes next, and playtests of new mods.

## License

MIT. See the included LICENSE.md.

This mod is written with help from generative AI tools (Anthropic Claude, OpenAI Codex).

If you have fun with it, a like on the [Thunderstore page](https://thunderstore.io/c/schedule-i/p/DooDesch/Personify/) really helps other people find it (thumbs up next to Download, you need to be logged in) - ty either way, and lemme know if anything breaks or you've got ideas
