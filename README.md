# Iron Man v2 for PengVIn (a port of VIronMan)

**This is a port, not our own mod.** The mod is **[VIronMan](https://github.com/ApolloVulpez/VIronMan) by ApolloVulpez**, version 0.3.2. The suit, the flight, the weapons, the helmet display and the sounds are all their work. All credit goes to them, and the port is published with their permission. If you like the mod, support the author: **[ApolloVulpez on Ko-fi](https://ko-fi.com/apollovulpez)**.

This port makes it run on Linux with [PengVIn](https://git.gtahub.st/pengvin-community).

- Original mod: https://github.com/ApolloVulpez/VIronMan
- Original releases: https://github.com/ApolloVulpez/VIronMan/releases

> v2 is based on a different mod than v1. The v1 releases (Iron Man and His Abilities by kiki & zdix) stay available under [Releases](https://github.com/SilentProvider244/iron-man-pengvin/releases).

## Install

**With one click:** in PengVIn open **Mods → Browse → Sources**, paste `github.com/SilentProvider244/iron-man-pengvin`, press **Add**, then **Install** the mod. PengVIn gets VISE too if it is missing. For all our mods at once use `github.com/SilentProvider244/pengvin-mods` instead (one of the two links is enough). If you unpacked the zip by hand before, remove that mod first.

**By hand:**

1. You need PengVIn 0.3.3 or newer. Install VISE from the mod list in PengVIn.
2. Download the zip from [Releases](https://github.com/SilentProvider244/iron-man-pengvin/releases/latest) and unpack it into PengVIn's `mods` folder.
3. Switch **Iron Man v2** on. If you have v1 (folder `iron-man`), switch it off: only one Iron Man at a time.

## Put the suit on

Open the weapon wheel, go to the slot with the binoculars and pick the **arc reactor**. Then press **N**, or **R1 / RB + D-pad down**. The keys are shown on screen once after each game start.

## Controls

| | Keyboard | Controller |
|---|---|---|
| Suit on / off | N | RB + D-pad down |
| Take off, stop flying | Space twice | A twice (classic layout: X twice) |
| Flight on / off | F8 | LB + RB |
| Up / down | Space / Ctrl | A / B (classic: X / B) |
| Boost, overdrive, supersonic | Shift: hold, twice, three times | RT (classic: A), the same way |
| Dodge in flight | A or D twice | left stick twice to the side |
| Aim, fire | right, left mouse button | LT, RT |
| Suit weapon wheel | hold Tab | hold LB |
| Scanner | middle mouse button | R3 |
| Faceplate off, then the helmet, then closed again | B | RB + L3 |
| Helmet display | F7 | not set |

Keys can be changed in the pause menu: PengVIn → Mods → Iron Man v2. Everything else is in `VIronMan.ini` in the mod's folder, which the first start creates. Your settings survive an update.

## Settings of the port

- **Police react to Iron Man** (on by default): what the suit does counts as yours and can bring you a wanted level. Off: no wanted level while the suit is on.
- **Pick the reactor every time** (on by default): the suit needs the reactor picked in the weapon wheel. Off: once is enough, as in the original.
- **Show the keys** (on by default): lists the keys once after each game start.
- **Calm fall with reactor** (on by default): with the arc reactor on your chest you fall calmly instead of flailing, without a parachute.
- **Wider view in flight** (12 degrees by default, 0 to 35): makes the suit look farther away while flying. 0 is the original view.

The port's own texts are in English and German, following the language of the game.

## Language of the helmet display

The display follows the language of the game too. English, German and Simplified Chinese are included. To add another language, copy `VIronMan/lang/en.ini` in the mod's folder (the first start writes it), name the copy for example `fr.ini` and translate what is behind the `=`. `Language` in `VIronMan.ini` picks a file by hand, `Language = en` keeps it in English. Keep a copy of your own file, an update replaces the folder. Scripts that Windows has to shape, such as Arabic, Thai or Hindi, stay empty in this port.

## What the port changes

- Runs the original plugin on Linux and draws the suit and the helmet display through PengVIn's own renderer.
- The suit is on RB + D-pad down instead of L3 + R3, which the game uses for focus mode.
- The suit does not go on inside a vehicle.
- The settings above.

The plugin itself (`VIronMan.asi`) is unchanged. Please report problems with the port [here](https://github.com/SilentProvider244/iron-man-pengvin/issues) and not to the author of the mod.

> **This mod is designed to work on a NON-OFFICIAL port of GTA VI on PC.**
> It may be unstable or not work properly.
>
> This mod contains no files belonging to Rockstar Games, no port or files required for a port, and no bypassing of anti-piracy protections.

## Credits and licence

- **[VIronMan](https://github.com/ApolloVulpez/VIronMan)** by **ApolloVulpez**: the mod itself. Copyright (c) 2026 ApolloVulpez, all rights reserved, [their licence](LICENSE-VIronMan.txt). Included with the author's permission; ask them before you share it anywhere else.
- **Port:** SilentProvider244. The port layer (`src/`) is under the MIT License, see [LICENSE](LICENSE).
- `vise.h` belongs to VISE ([MIT](LICENSE-VISE.txt)), `pengvin_mod.h` to PengVIn (MIT).

Not affiliated with or endorsed by Marvel, Rockstar Games or Take-Two Interactive.
