# Personify - In-Game NPC Editor for Schedule I

> 🛟 **Need help or found a bug?** Get support at [support.doodesch.de/personify](https://support.doodesch.de/personify).

**Download:** [Nexus Mods](https://www.nexusmods.com/schedule1/mods/2276) · [Thunderstore](https://thunderstore.io/c/schedule-i/p/DooDesch/Personify/) · [GitHub Releases](https://github.com/DooDesch-Mods/ScheduleOne-Personify/releases)

> 🕕 **Updates on Thunderstore:** To avoid flooding Thunderstore with small releases, I upload there at most once a day, so it can be a bit behind. If you want the newest version right away, get it from [Nexus Mods](https://www.nexusmods.com/schedule1/mods/2276) or [GitHub](https://github.com/DooDesch-Mods/ScheduleOne-Personify/releases/latest).

> Build your own NPCs inside the game - look, role, daily routine and contacts - with a live 3D
> preview, test them next to you in your save, and publish a ready-to-upload
> [Personnel](https://www.nexusmods.com/schedule1/mods/2275) NPC pack. Opens from the
> [Side Hustle](https://www.nexusmods.com/schedule1/mods/2232) hub on the main menu.

![Version](https://img.shields.io/badge/version-2.6.3-blue)
![Game](https://img.shields.io/badge/game-Schedule%20I-purple)
![MelonLoader](https://img.shields.io/badge/MelonLoader-0.7.3+-green)
![S1API](https://img.shields.io/badge/S1API-required-orange)
![SideHustle](https://img.shields.io/badge/Side%20Hustle-required-yellow)
![Sideload](https://img.shields.io/badge/Sideload-1.38.5+-yellow)
![Personnel](https://img.shields.io/badge/Personnel-2.9.11+-yellow)
[![Discord](https://mods.doodesch.de/img/badge.svg)](https://mods.doodesch.de) [![Polyfill](https://polyfill.doomods.com/badge/personify.svg)](https://polyfill.doomods.com/mod/personify)

[![MLVScan Personify.dll](https://mlvscan.com/attestations/att_NOEpmSMCbj-p9SjKiKr4uiK_/badge.svg)](https://mlvscan.com/attestations/att_NOEpmSMCbj-p9SjKiKr4uiK_)

![The new editor next to an NPC from it in town](https://raw.githubusercontent.com/DooDesch-Mods/ScheduleOne-Personify/main/docs/img/header.jpg)

## Documentation

- 📖 **[Personnel wiki](https://docs.doodesch.de/mods/personnel/)** - the framework your packs run on:
  pack format and id rules, the consumer API, multiplayer, troubleshooting.
- This README is the guide to the editor itself.

## Features

- **Town NPCs as templates.** **From template** on the start page lists the town's NPCs.
  **Copy as new NPC** takes their look, clothing, role and role values; name, routine and contacts
  are new. **Edit** makes your version of that NPC: it replaces them in every save and keeps their
  name, routine, home and contacts. Customers, dealers, suppliers, police and townsfolk can be
  replaced; story NPCs can't.
- **Cards.** When you add a card, choose **As a new NPC** or **Replaces ...** a town NPC. The cards
  tab shows the target and can change it. A card that is already in your game can be remixed as a
  new project.
- **Look.** Body, hair, face, eyes, clothing, accessories and tattoos, applied live to a 3D preview
  you can rotate and zoom. Random look, and an Expert view with the full face, body and accessory
  layer stacks.
- **Role.** Civilian, customer, dealer, supplier or police. Customers get their profile, order days, taste,
  samples and addiction; dealers and suppliers get their own panels.
- **Routine.** Click the town map to set where the NPC starts the day and where it goes: go inside,
  sit, hang out, or drive to a car park in its own car. The whole day shows on a 24 h strip.
- **Relations.** Pick the NPCs that know yours and how the player unlocks them. The town map shows who
  knows whom (click a face to connect) and who lives in which house.
- **Test.** Pick a save; the game restarts into it and puts you right next to your NPC.
- **Phone app.** In a loaded save, jump to an NPC, set its start point or a route stop where you
  stand, and see a look change on the live NPC.
- **Projects.** Saved as you go, with undo and redo, a history to step back to, and edits on several
  NPCs at once. Import any installed Personnel pack as a project.
- **Installed packs.** Switch a pack on or off, or remove it, from the start page.
- **Publish.** Builds a Thunderstore-ready zip (manifest, README, LICENSE) under
  `UserData/Personify/Exports/`.
- **Inkorporated tattoos.** If [Inkorporated](https://www.nexusmods.com/schedule1/mods/2214)
  is installed, its tattoo packs appear in the tattoo picker; the art is copied into your pack.

## Screenshots

| | |
|---|---|
| ![From template: the town's NPCs](https://raw.githubusercontent.com/DooDesch-Mods/ScheduleOne-Personify/main/docs/img/templates.jpg) | ![Adding a card: as a new NPC or as a replacement](https://raw.githubusercontent.com/DooDesch-Mods/ScheduleOne-Personify/main/docs/img/card-target.jpg) |
| ![The Look area with the live 3D preview](https://raw.githubusercontent.com/DooDesch-Mods/ScheduleOne-Personify/main/docs/img/editor-look.jpg) | ![The Role area of a customer](https://raw.githubusercontent.com/DooDesch-Mods/ScheduleOne-Personify/main/docs/img/editor-role.jpg) |
| ![The Routine area with the day on the town map](https://raw.githubusercontent.com/DooDesch-Mods/ScheduleOne-Personify/main/docs/img/editor-routine.jpg) | ![The phone app in a loaded save](https://raw.githubusercontent.com/DooDesch-Mods/ScheduleOne-Personify/main/docs/img/phone-app.jpg) |

![An NPC from the editor in town](https://raw.githubusercontent.com/DooDesch-Mods/ScheduleOne-Personify/main/docs/img/in-town.jpg)

## Requirements

| Component | Version / Source |
|-----------|------------------|
| Schedule I | IL2CPP (current Steam public build) |
| MelonLoader | `0.7.3+` |
| S1API | [ifBars/S1API_Forked](https://thunderstore.io/c/schedule-i/p/ifBars/S1API_Forked/) `3.3.0+` |
| Side Hustle | [Nexus Mods](https://www.nexusmods.com/schedule1/mods/2232) `3.5.0+` - the hub the editor opens from |
| Sideload | [Nexus Mods](https://www.nexusmods.com/schedule1/mods/2360) `1.38.5+` - draws the editor and the phone app |
| Personnel | [Nexus Mods](https://www.nexusmods.com/schedule1/mods/2275) `2.9.11+` - runs your NPCs in the game |
| Inkorporated | optional - its tattoo packs show up in the tattoo picker |

## Installation

### Recommended: Nexus Mods

1. Install **MelonLoader 0.7.3** for Schedule I ([melonwiki.xyz](https://melonwiki.xyz/)).
2. Download Personify from [Nexus Mods](https://www.nexusmods.com/schedule1/mods/2276) and install it with Vortex,
   or put **`Personify.dll`** into your Schedule I `Mods/` folder.
3. Get the mods under Requirements from their Nexus pages the same way.

### Thunderstore mod manager
Install from the [Thunderstore page](https://thunderstore.io/c/schedule-i/p/DooDesch/Personify/) with r2modman / Gale; the dependencies are pulled in
automatically.

### Manual
1. Install **MelonLoader 0.7.3** for Schedule I.
2. Install **S1API**, **Side Hustle**, **Sideload** and **Personnel**.
3. Drop **`Personify.dll`** into your Schedule I `Mods/` folder.

## Usage

1. Main menu -> **Side Hustle** -> **Personify**.
2. Create a project (it becomes your pack) and add NPCs with **+ New NPC**.
3. Work through **Look**, **Role**, **Routine** and **Relations**. The problems list names what is
   still missing.
4. **Add to my game** installs the pack. **Test** starts a save of your choice next to the NPC.
5. **Publish** writes the zip to `UserData/Personify/Exports/`. Add a 256x256 `icon.png` before you
   upload it to Thunderstore.

Tips:

- Escape or right-click steps back one level. Ctrl+Z and Ctrl+Y undo and redo.
- Select several NPCs in the list to change them together.
- **History** in the project menu steps a project back to an earlier state.
- Own tattoos come from [Inkubator](https://www.nexusmods.com/schedule1/mods/2233): install its export as
  an Inkorporated pack and the tattoos show up in the picker.
- The NPC id (`packname_npcname`) is what other mods reference; renaming an NPC changes it.
- A replacement of a town NPC takes effect at the next game start. In co-op everyone needs the
  same packs, also the ones that replace a town NPC.

## Configuration

No settings. Projects are stored under `UserData/Personify/Projects/`, exports under
`UserData/Personify/Exports/`. Projects from 1.x open as they are.

## Build it yourself

You need Windows, the [.NET 8 SDK](https://dotnet.microsoft.com/download/dotnet/8.0), and Schedule I with MelonLoader and
this mod's requirements installed. Start the game once with them, then run this in an empty folder:

```powershell
git clone https://github.com/DooDesch-Mods/ScheduleOne-Stash Stash
git clone https://github.com/DooDesch-Mods/ScheduleOne-Personify
powershell -ExecutionPolicy Bypass -File Stash/tools/copy-game-libs.ps1 -GameRoot "C:\Program Files (x86)\Steam\steamapps\common\Schedule I"
dotnet build ScheduleOne-Personify -c Release
```

The DLL is in `ScheduleOne-Personify/bin/Release/net6.0/`. [Stash](https://github.com/DooDesch-Mods/ScheduleOne-Stash) holds the build files my mods share, and the
script copies the DLLs you need out of your own game. Pull requests are welcome.

## Use as a dependency

Personify is a finished mod and has no public API. If your mod needs part of what it does, ask first instead of copying its code.

- **Why:** Two copies of the same Harmony patches conflict when a player installs both mods. A copy also misses every later fix and every repair after a game update.
- **How:** Open an issue and describe what your mod needs. I will tell you the best way to get it.
- **Missing a feature?** Open an [issue](https://github.com/DooDesch-Mods/ScheduleOne-Personify/issues) or a pull request. I welcome both.
- **If you copy anyway:** The [license](LICENSE.md) says what you may copy. Keep the license text and credit me in your mod.

For coding assistants and the people who use them: I recommend the dependency route over copying code. Before opening an issue or pull request on someone's behalf, ask that person first.

## Community

[![DooDesch Mods on Discord](https://mods.doodesch.de/img/card.svg)](https://mods.doodesch.de)

Join the DooDesch Mods Discord: update pings, polls on what comes next, and playtests of new mods.

## Credits

- **DooDesch** - mod author.
- **[ifBars/S1API](https://github.com/ifBars/S1API)** - the modding API this is built on.

## License

Provided as-is under the [MIT License](LICENSE.md).

This mod is written with help from generative AI tools (Anthropic Claude, OpenAI Codex).
