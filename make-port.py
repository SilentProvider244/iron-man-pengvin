#!/usr/bin/env python3
"""Makes the PengVIn version out of the Iron Man download by kiki & zdix.

    python3 make-port.py ironman.rar [--lang en|de] [--out DIR]

Nothing of the original is in this repository: get it from the authors' page (see README.md).
"""
import argparse, hashlib, locale, os, pathlib, shutil, subprocess, sys, tempfile

SHA256 = "9f42b6fea1b94ca4ffeb2feead85057079e0123bd9b9b354f5047ef47869e4bc"
# First line, last line, the German lines, the English lines (None: the same).
EDITS = [
    (507, 515, ["    { name = \"REPULSOREN\", icon = \"repulsor_hands_r\", wait = 0.42, cost = 2.0 },", "    { name = \"REPULSOREN, BEIDE HÄNDE\", icon = \"repulsor_hands_b\", wait = 0.75, cost = 4.0 },", "    { name = \"PFEILE\", icon = \"hand_dart\", wait = 0.30, cost = 0 },", "    { name = \"MASCHINENGEWEHR\", icon = \"hand_machinegun\", wait = 0.09, cost = 0 },", "    { name = \"ENERGIEKANONEN\", icon = \"energyBlasters_x2\", wait = 1.10, cost = 7.0 },", "    { name = \"RÜCKEN-REPULSOREN\", icon = \"repulsor_back\", wait = 1.20, cost = 9.0 },", "    { name = \"GROSSE KANONEN\", icon = \"repulsor_backEnergy\", wait = 1.60, cost = 14.0 },", "    { name = \"SCHWERTER\", icon = \"melee_swords\", wait = 0.46, cost = 0 },", "    { name = \"RIESENFÄUSTE\", icon = \"melee_desthands\", wait = 0.55, cost = 0 },"], ["    { name = \"REPULSORS\", icon = \"repulsor_hands_r\", wait = 0.42, cost = 2.0 },", "    { name = \"REPULSORS, BOTH HANDS\", icon = \"repulsor_hands_b\", wait = 0.75, cost = 4.0 },", "    { name = \"DARTS\", icon = \"hand_dart\", wait = 0.30, cost = 0 },", "    { name = \"MACHINE GUN\", icon = \"hand_machinegun\", wait = 0.09, cost = 0 },", "    { name = \"ENERGY CANNONS\", icon = \"energyBlasters_x2\", wait = 1.10, cost = 7.0 },", "    { name = \"BACK REPULSORS\", icon = \"repulsor_back\", wait = 1.20, cost = 9.0 },", "    { name = \"BIG CANNONS\", icon = \"repulsor_backEnergy\", wait = 1.60, cost = 14.0 },", "    { name = \"SWORDS\", icon = \"melee_swords\", wait = 0.46, cost = 0 },", "    { name = \"GIANT FISTS\", icon = \"melee_desthands\", wait = 0.55, cost = 0 },"]),
    (694, 694, ["    tell(if #list > 0 then \"RAKETEN: \" .. #list .. \" ZIEL(E)\" else \"RAKETEN\", 1.4)"], ["    tell(if #list > 0 then \"MISSILES: \" .. #list .. \" TARGET(S)\" else \"MISSILES\", 1.4)"]),
    (1952, 1952, ["    elseif vise.input.is_down(\"W\") or vise.input.is_down(\"SPACE\") then"], None),
    (1956, 1957, ["    -- L3 maintenu + croix gauche : armure (L3 + R3 est pris par Homestead)", "    local both = pdown(\"LS\") and pdown(\"DPAD_LEFT\")"], None),
    (1975, 1976, ["    local ahead = math.clamp((if held(\"W\", \"UP\") then 1 else 0) - (if held(\"S\", \"DOWN\") then 1 else 0) + pad.ly, -1, 1)", "    local side = math.clamp((if held(\"D\", \"RIGHT\") then 1 else 0) - (if held(\"A\", \"LEFT\") then 1 else 0) + pad.lx, -1, 1)"], None),
    (2387, 2387, ["                tell(\"ERST THOR AUSZIEHEN\", 2)"], ["                tell(\"TAKE THOR OFF FIRST\", 2)"]),
    (2392, 2392, ["            tell(\"ERST LANDEN (STRG / KREIS)\", 2)"], ["            tell(\"LAND FIRST (CTRL / CIRCLE)\", 2)"]),
    (2395, 2395, ["            tell(\"ANZUG AUS\", 1.5)"], ["            tell(\"SUIT OFF\", 1.5)"]),
    (2625, 2625, ["                tell(\"NIEMAND IN REICHWEITE\", 0.8)"], ["                tell(\"NOBODY IN REACH\", 0.8)"]),
    (2656, 2656, ["    vise.events.emit(\"modswitch:hello\", { id = \"ironman\", name = \"Iron Man\", keys = \"POS1 = Anzug\" })"], ["    vise.events.emit(\"modswitch:hello\", { id = \"ironman\", name = \"Iron Man\", keys = \"HOME = suit\" })"]),
    (2673, 2682, ["    \"LEERTASTE halten (oder 2x): abheben\",", "    \"WASD: fliegen    SHIFT: Turbo\",", "    \"LEERTASTE / STRG: hoch / runter, landen\",", "    \"RECHTE MAUSTASTE: zielen    LINKE: schiessen\",", "    \"LINKE ohne Zielen: zuschlagen\",", "    \"E: jemanden packen, dann LINKE: werfen\",", "    \"B: Waffe wechseln\",", "    \"G oder MAUSRAD: Brustlaser\",", "    \"R: Raketen    J: Jericho\",", "    \"POS1: Anzug ausziehen\","], ["    \"Hold SPACE (or 2x): take off\",", "    \"WASD: fly    SHIFT: turbo\",", "    \"SPACE / CTRL: up / down, land\",", "    \"RIGHT MOUSE: aim    LEFT: shoot\",", "    \"LEFT without aiming: punch\",", "    \"E: grab someone, then LEFT: throw\",", "    \"B: change weapon\",", "    \"G or WHEEL: chest laser\",", "    \"R: missiles    J: Jericho\",", "    \"HOME: take the suit off\","]),
    (2685, 2694, ["    \"QUADRAT halten: abheben\",", "    \"LINKER STICK: fliegen    L1: Turbo\",", "    \"KREUZ: hoch    KREIS: runter, landen\",", "    \"L2: zielen    R2: schiessen\",", "    \"KREIS am Boden: zuschlagen\",", "    \"R2 am Boden: packen, dann KREIS: werfen\",", "    \"L2 + R1: Waffe wechseln (im Flug nur R1)\",", "    \"DREIECK: Brustlaser\",", "    \"L2 + QUADRAT: Raketen\",", "    \"L2 + STEUERKREUZ RUNTER: Jericho\",", "    \"L3 + Steuerkreuz links: Anzug\","], ["    \"Hold SQUARE: take off\",", "    \"LEFT STICK: fly    L1: turbo\",", "    \"CROSS: up    CIRCLE: down, land\",", "    \"L2: aim    R2: shoot\",", "    \"CIRCLE on the ground: punch\",", "    \"R2 on the ground: grab, then CIRCLE: throw\",", "    \"L2 + R1: change weapon (in flight just R1)\",", "    \"TRIANGLE: chest laser\",", "    \"L2 + SQUARE: missiles\",", "    \"L2 + D-PAD DOWN: Jericho\",", "    \"L3 + D-pad left: suit\","]),
    (2819, 2821, ["    ready(w - 250, \"repulsor_chest\", if pad.used then \"DREIECK\" else \"G\", beam_cd)", "    ready(w - 180, \"hand_missile\", if pad.used then \"QUADRAT\" else \"R\", missile_cd)", "    ready(w - 110, \"hand_jericho\", if pad.used then \"RUNTER\" else \"J\", jericho_cd)"], ["    ready(w - 250, \"repulsor_chest\", if pad.used then \"TRIANGLE\" else \"G\", beam_cd)", "    ready(w - 180, \"hand_missile\", if pad.used then \"SQUARE\" else \"R\", missile_cd)", "    ready(w - 110, \"hand_jericho\", if pad.used then \"DOWN\" else \"J\", jericho_cd)"]),
    (2842, 2844, ["        local hx, hy = 140, h * 0.36", "        local lines = if pad.used then HELP_PAD else HELP", "        D.round_rect(hx, hy, 440, #lines * 27 + 24, 8, { 8, 18, 32, 0.72 * a })", "        for i, line in lines do"], None),
]


def unpack(archive, target):
    for tool in (["bsdtar", "-xf", archive, "-C", target], ["unrar", "x", "-idq", archive, target + "/"], ["7z", "x", "-y", "-o" + target, archive]):
        if shutil.which(tool[0]) and subprocess.run(tool, stdout=subprocess.DEVNULL).returncode == 0:
            return
    sys.exit("could not unpack it: install bsdtar (libarchive), unrar or 7z")


def main():
    lang = "de" if (os.environ.get("LC_ALL") or os.environ.get("LANG") or "").startswith("de") else "en"
    p = argparse.ArgumentParser()
    p.add_argument("archive")
    p.add_argument("--lang", choices=("en", "de"), default=lang)
    p.add_argument("--out", default="iron-man")
    a = p.parse_args()
    here = pathlib.Path(__file__).resolve().parent
    out = pathlib.Path(a.out)
    if out.exists():
        sys.exit(f"{out} is already there: move it away first")
    if hashlib.sha256(open(a.archive, "rb").read()).hexdigest() != SHA256:
        sys.exit("this is not the version from 26 December 2026 the port is made for")
    lib = next((f for f in (here / "libiron_man.so", here / "target/release/libiron_man.so") if f.exists()), None)
    if not lib:
        sys.exit("libiron_man.so is missing: take the release zip, or run cargo build --release --locked")
    with tempfile.TemporaryDirectory() as t:
        unpack(os.path.abspath(a.archive), t)
        src = pathlib.Path(t, "Ironman")
        out.mkdir(parents=True)
        for d in ("scripts", "mods"):
            shutil.copytree(src / d, out / d)
    f = out / "scripts/ironman.luau"
    lines = f.read_bytes().decode("utf-8").split("\n")
    for first, last, de, en in reversed(EDITS):
        lines[first - 1:last] = de if a.lang == "de" or en is None else en
    f.write_bytes("\n".join(lines).encode("utf-8"))
    for name in ("mod.toml", "README.md", "LICENSE", "LICENSE-VISE.txt", "icon.svg"):
        shutil.copy(here / name, out / name)
    shutil.copy(lib, out / "libiron_man.so")
    print(f"done: {out} ({a.lang}). Move it into PengVIn's mods folder and switch the mod on.")


if __name__ == "__main__":
    main()
