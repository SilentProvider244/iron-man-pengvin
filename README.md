# Iron Man for PengVIn (a port)

**This is a port, not our own mod.** The mod is **[Iron Man and His Abilities](https://www.gtavimods.com/iron-man-and-his-abilities-for-gta-6/) by kiki & zdix**. By their own notes, the suit is based on the Mark 85 by nsh3t and the sounds and pictures on IronmanV by JulioNIB, both made for GTA V. All credit goes to them.

The original has no licence, so **none of its files are in this repository or in the release**. You download it from the authors' page, and `make-port.py` turns it into a mod for PengVIn on Linux.

## Install

1. Download `ironman.rar` (version of 26 December 2026) from the [authors' page](https://www.gtavimods.com/iron-man-and-his-abilities-for-gta-6/).
2. Download and unpack the zip from [Releases](https://github.com/SilentProvider244/iron-man-pengvin/releases).
3. In the unpacked folder:

       python3 make-port.py /path/to/ironman.rar

   Texts are German on a German system, else English; `--lang en` or `--lang de` sets it. You need Python 3 and one of `bsdtar`, `unrar` or `7z`.
4. Move the new `iron-man` folder into PengVIn's `mods` folder and switch the mod on. [VISE](https://git.gtahub.st/pengvin-community/pengvin-community-mods) has to be installed too.

## Known problem

The suit can turn black after a few seconds: its colours are not shown then. Flying and the weapons still work. This is being looked into.

## Controls

| | Keyboard | Controller |
|---|---|---|
| Suit on / off | Home | L3 + D-pad left |
| Take off | hold Space, or twice | hold Square / X |
| Fly, turbo | WASD, Shift | left stick, L1 / LB |
| Up, down and land | Space, Ctrl | Cross / A, Circle / B |
| Aim, shoot | right, left mouse button | L2, R2 |
| Punch on the ground | left mouse button without aiming | Circle / B |
| Grab, then throw | E, left mouse button | R2, Circle / B |
| Change weapon | B | L2 + R1, in flight R1 |
| Chest laser | G or mouse wheel | Triangle / Y |
| Missiles, Jericho | R, J | L2 + Square, L2 + D-pad down |

> **This mod is designed to work on a NON-OFFICIAL port of GTA VI on PC.**
> It may be unstable or not work properly.
>
> This mod contains no files belonging to Rockstar Games, no port or files required for a port, and no bypassing of anti-piracy protections.

## What the port changes

- Packed for PengVIn, with VISE loading the scripts, models and textures.
- English and German texts instead of French, WASD instead of ZQSD.
- The suit is on L3 + D-pad left instead of L3 + R3.
- The help panel is moved so it is not covered.

## Licence

The files here are GPL-3.0-or-later, see [LICENSE](LICENSE); `crates/vise-bridge` belongs to VISE ([MIT](LICENSE-VISE.txt)). This does not cover the original mod, which belongs to its authors. If you are one of them and want something changed or taken down, please open an issue. Not affiliated with or endorsed by Marvel, Rockstar Games or Take-Two Interactive.
