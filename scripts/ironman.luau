-- IRON MAN MARK 85 pour GTA VI (VISE)
-- Costume, sons et images : MK85 de nsh3t et script IronmanV de JulioNIB (GTA 5), fichiers fournis par le joueur.
-- Vol, poses et armes : reecrits pour GTA VI.
--
--   DEBUT (HOME)          mettre / enlever l'armure
--   ESPACE maintenu, x2   decoller          MAJ  turbo
--   ZQSD (ou WASD)        voler             ESPACE / CTRL  monter / descendre
--   CLIC DROIT            viser             CLIC GAUCHE    tirer avec l'arme choisie
--   CLIC GAUCHE sans viser coups de poing (manette : B / ROND)
--   B                     changer d'arme (repulseurs, 2 mains, flechettes, mitrailleuse, canons, dos, grands canons, epees, poings geants)
--   G ou CLIC MOLETTE     rayon de poitrine
--   R                     missiles          J    missile Jericho
--
-- Rien n'est modifie dans le jeu : supprimer ironman.luau et ironman_armure.luau enleve le mod.

local Pose = require("ironman_pose")

local KEY = "HOME"
local EXP_GRENADE = 0
local ROT_ORDER = 2
local TWO_PI = math.pi * 2
local HAND_R, HAND_L, CHEST = 342, 117, 111
local FEET = { 4, 40, 3, 39 }

local SPEED, TURBO, LIFT = 32.0, 111.0, 20.0
local RAY_RANGE = 260.0
local CHARGE_TIME, BEAM_TIME, BEAM_WAIT = 0.75, 2.6, 6.0
local MISSILES, MISSILE_WAIT, MISSILE_SPEED = 6, 4.0, 62.0

type V3 = { number }

local on = false
local owner: string? = nil
local thor_on = false
local mod_on = true
local flying = false
local pos: V3 = { 0, 0, 0 }
local vel: V3 = { 0, 0, 0 }
local yaw, pitch, roll = 0.0, 0.0, 0.0
local fly_age = 0.0
local clock = 0.0
local last_space = -10.0
local space_held = 0.0
local guard_t = 0.0
local missile_cd, jericho_cd, beam_cd = 0.0, 0.0, 0.0
local probe_broken = false
local message, message_left = "", 0.0
local help_left = 0.0

type Ray = { a: V3, b: V3, left: number, life: number, w: number, c: V3, chest: boolean? }
type Missile = { p: V3, d: V3, target: string?, goal: V3, age: number, wait: number, trail: { V3 }, big: boolean?, power: number }
local rays: { Ray } = {}
local missiles: { Missile } = {}
local hud: any = { rays = {}, trails = {}, glows = {}, speed = 0, height = 0 }
-- ------------------------------------------------------------ outils
local function call(name: string, sig: string, ...): (boolean, ...any)
    return pcall(vise.native.call, name, sig, ...)
end

-- English or German, following the language of the title (2 is German).
local DE = false
local lang_at = -10.0
local function T(en: string, de: string): string
    return if DE then de else en
end
local function L(p: { string }): string
    return if DE then p[2] else p[1]
end

local function add(a: V3, b: V3, k: number): V3
    return { a[1] + b[1] * k, a[2] + b[2] * k, a[3] + b[3] * k }
end

local function length(a: V3): number
    return math.sqrt(a[1] * a[1] + a[2] * a[2] + a[3] * a[3])
end

local function unit(a: V3): V3
    local l = length(a)
    if l < 0.00001 then
        return { 0, 0, 1 }
    end
    return { a[1] / l, a[2] / l, a[3] / l }
end

local function tell(text: string, seconds: number)
    message, message_left = text, seconds
end

local function player(): string?
    local ok, ped = call("PLAYER::PLAYER_PED_ID", "->h")
    if ok and vise.native.handle_valid(ped) then
        return ped
    end
    return nil
end

local function place(ent: string): V3?
    local ok, x, y, z = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", ent, true)
    if ok and type(x) == "number" and type(y) == "number" and type(z) == "number" and math.abs(x) + math.abs(y) > 0.5 then
        return { x, y, z }
    end
    return nil
end

-- direction de la camera (angles en radians) + son cap
local function look(): (V3, number)
    local ok, rx, _, rz = call("CAMERA::GET_GAMEPLAY_CAM_ROT", "i32->v3", ROT_ORDER)
    if not ok or type(rx) ~= "number" or type(rz) ~= "number" then
        return { 0, 1, 0 }, 0
    end
    local c = math.cos(rx)
    return { -math.sin(rz) * c, math.cos(rz) * c, math.sin(rx) }, rz
end

local function bone(ped: string, tag: number, near: V3): V3
    local ok, x, y, z = call("ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE", "h,i32->v3", ped, tag)
    if ok and type(x) == "number" then
        local p = { x, y, z }
        if length(add(p, near, -1)) < 3 then
            return p
        end
    end
    return { near[1], near[2], near[3] + 0.4 }
end

-- port: with the setting "police" on, a blast carries your name, so the game can hold it against you
local police = true
vise.events.on("ironman:config", function(p: any)
    if type(p) == "table" and type(p.police) == "boolean" then
        police = p.police
    end
end)
local function blast(p: V3, scale: number, heard: boolean, hidden: boolean, shake: number)
    if police and owner ~= nil and vise.native.handle_valid(owner) then
        call("FIRE::ADD_OWNED_EXPLOSION", "h,v3,i32,f32,b,b,f32->", owner, p[1], p[2], p[3], EXP_GRENADE, scale, heard, hidden, shake)
    else
        call("FIRE::ADD_EXPLOSION", "v3,i32,f32,b,b,f32->", p[1], p[2], p[3], EXP_GRENADE, scale, heard, hidden, shake)
    end
end
local function explode(p: V3, scale: number, shake: number)
    blast(p, scale, true, false, shake)
end

local function read_skeleton(ped: string)
    local function gap(a: number, b: number): number
        local ok, x, y, z = call("ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE", "h,i32->v3", ped, a)
        local ok2, u, v, w = call("ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE", "h,i32->v3", ped, b)
        return if ok and ok2 and type(x) == "number" and type(u) == "number" then length({ x - u, y - v, z - w }) else 0
    end
    local thigh, shin = gap(38, 39), gap(39, 40)
    if thigh > 0.3 and thigh < 0.5 and shin > 0.3 and shin < 0.5 then
        HAND_R, HAND_L, CHEST, FEET = 342, 117, 111, { 4, 40, 3, 39 }
        Pose.who = "lucia"
    else
        HAND_R, HAND_L, CHEST, FEET = 327, 119, 112, { 4, 41, 3, 40 }
        Pose.who = "jason"
    end
end

local function light(p: V3, range: number, power: number, warm: boolean?)
    call("GRAPHICS::DRAW_LIGHT_WITH_RANGE", "v3,i32,i32,i32,f32,f32->", p[1], p[2], p[3], if warm then 255 else 130, if warm then 190 else 215, if warm then 120 else 255, range, power)
end

local function to_screen(p: V3): V3?
    local bx, by = buffer.create(8), buffer.create(8)
    local ok, seen = call("GRAPHICS::GET_SCREEN_COORD_FROM_WORLD_COORD", "v3,buf,buf->b", p[1], p[2], p[3], bx, by)
    if ok and seen == true then
        return { buffer.readf32(bx, 0), buffer.readf32(by, 0) }
    end
    return nil
end

local function joaat(s: string): number
    local h = 0
    s = string.lower(s)
    for i = 1, #s do
        h = bit32.band(h + string.byte(s, i), 0xFFFFFFFF)
        h = bit32.band(h + bit32.lshift(h, 10), 0xFFFFFFFF)
        h = bit32.bxor(h, bit32.rshift(h, 6))
    end
    h = bit32.band(h + bit32.lshift(h, 3), 0xFFFFFFFF)
    h = bit32.bxor(h, bit32.rshift(h, 11))
    return bit32.band(h + bit32.lshift(h, 15), 0xFFFFFFFF)
end

local DUCK: { number } = { 0xDB096B85, joaat("INPUT_DUCK"), joaat("INPUT_CROUCH"), joaat("INPUT_DIVE"), joaat("INPUT_COVER"), joaat("INPUT_JUMP") }
-- en vol, le jeu ne doit plus recevoir la marche ni les actions a pied (sinon les jambes marchent dans le vide)
local AIR: { number } = {}
for w in string.gmatch("MOVE_LR MOVE_UD MOVE_UP_ONLY MOVE_DOWN_ONLY MOVE_LEFT_ONLY MOVE_RIGHT_ONLY SPRINT JUMP DUCK CROUCH DIVE COVER ENTER CONTEXT CONTEXT_SECONDARY SELECT_WEAPON OPEN_WHEEL_MENU TOGGLE_HOLSTER WEAPON_WHEEL CHARACTER_WHEEL PHONE PHONE_UP PHONE_DOWN SPECIAL_ABILITY MELEE_BLOCK RELOAD ATTACK ATTACK2", "%S+") do
    table.insert(AIR, joaat("INPUT_" .. w))
end
local no_duck = 0.0
local wheel_left = 0.0 -- roue des armes a l'ecran
local LAND_SHAKE = joaat("LARGE_EXPLOSION_SHAKE")
if LAND_SHAKE >= 0x80000000 then
    LAND_SHAKE -= 0x100000000
end

-- commandes du jeu mises de cote pendant qu'on utilise l'armure
local BLOCKED: { number } = { 0x07CE1E61 }
for _, name in { "ATTACK", "ATTACK2", "MELEE_ATTACK", "MELEE_ATTACK_LIGHT", "MELEE_ATTACK_HEAVY", "RELOAD" } do
    table.insert(BLOCKED, joaat("INPUT_" .. name))
end

-- premier obstacle entre a et b (b si la voie est libre)
local function probe(ped: string, a: V3, b: V3): (V3, boolean)
    if probe_broken or length(add(b, a, -1)) < 0.01 then
        return b, false
    end
    local ok, id = call(
        "SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE",
        "v3,v3,i32,h,i32->i32",
        a[1], a[2], a[3], b[1], b[2], b[3], 255, ped, 7
    )
    if not ok or type(id) ~= "number" then
        probe_broken = true
        vise.log("ironman: detection d'obstacle indisponible (" .. tostring(id) .. ")")
        return b, false
    end
    local hit, point, normal, ent = buffer.create(16), buffer.create(32), buffer.create(32), buffer.create(32)
    local ok2, why = call("SHAPETEST::GET_SHAPE_TEST_RESULT", "i32,buf,buf,buf,buf,b->u32", id, hit, point, normal, ent, false)
    if not ok2 then
        probe_broken = true
        vise.log("ironman: lecture d'obstacle impossible (" .. tostring(why) .. ")")
        return b, false
    end
    if buffer.readu32(hit, 0) == 0 then
        return b, false
    end
    -- le point est range soit serre (0/4/8), soit espace (0/8/16) : on garde celui qui est sur le trajet
    local dir = unit(add(b, a, -1))
    local reach = length(add(b, a, -1))
    local best: V3? = nil
    local best_off = 2.0
    for _, step in { 4, 8 } do
        local p = { buffer.readf32(point, 0), buffer.readf32(point, step), buffer.readf32(point, step * 2) }
        local rel = add(p, a, -1)
        local t = rel[1] * dir[1] + rel[2] * dir[2] + rel[3] * dir[3]
        local off = length(add(p, add(a, dir, t), -1))
        if t > -0.2 and t < reach + 0.2 and off < best_off then
            best, best_off = p, off
        end
    end
    if best ~= nil then
        return best, true
    end
    return b, false
end

-- personnes et vehicules proches, d'apres les listes du jeu
local function around(native: string, sig: string, ped: string, ...): { string }
    local list: { string } = {}
    local out = buffer.create(16)
    if not call(native, sig, ped, out, ...) then
        return list
    end
    local addr = buffer.readu32(out, 4) * 4294967296 + buffer.readu32(out, 0)
    if addr == 0 then
        return list
    end
    local head = vise.memory.read(addr, 0x28)
    if head == nil then
        return list
    end
    local count = math.min(buffer.readu32(head, 8), 64)
    if count == 0 then
        return list
    end
    local data = vise.memory.read(addr + 0x28, count * 16)
    if data == nil then
        return list
    end
    for i = 0, count - 1 do
        local h = buffer.readstring(data, i * 16, 16)
        if h ~= ped and vise.native.handle_valid(h) then
            table.insert(list, h)
        end
    end
    return list
end

local function targets(ped: string, from: V3, dir: V3): { string }
    local found: { { h: string, score: number } } = {}
    local function scan(list: { string }, peds: boolean)
        for _, h in list do
            local p = place(h)
            if p ~= nil then
                local rel = add(p, from, -1)
                local d = length(rel)
                local facing = if d > 0.1 then (rel[1] * dir[1] + rel[2] * dir[2] + rel[3] * dir[3]) / d else 0
                local dead = false
                if peds then
                    local ok, yes = call("ENTITY::IS_ENTITY_DEAD", "h,b->b", h, false)
                    dead = ok and yes == true
                end
                if d > 5 and d < 160 and facing > 0.8 and not dead then
                    table.insert(found, { h = h, score = d * (2 - facing) })
                end
            end
        end
    end
    scan(around("PED::GET_PED_NEARBY_PEDS", "h,buf,i32->", ped, -1), true)
    scan(around("PED::GET_PED_NEARBY_VEHICLES", "h,buf->", ped), false)
    table.sort(found, function(a, b)
        return a.score < b.score
    end)
    local out: { string } = {}
    for i = 1, math.min(MISSILES, #found) do
        out[i] = found[i].h
    end
    return out
end

-- ------------------------------------------------------------ sons d'origine du mod
local function sound(name: string, volume: number?): number?
    local ok, id = pcall(vise.audio.play_at, "sounds/ironman/" .. name .. ".wav", pos[1], pos[2], pos[3], { volume = volume or 0.6, near = 30, far = 200 })
    return if ok and type(id) == "number" then id else nil
end
local function hush(id: number?)
    if id ~= nil then
        pcall(vise.audio.stop, id)
    end
end
local engine: any = { name = nil, id = nil }
local function engine_set(name: string?, volume: number)
    if engine.name ~= name then
        hush(engine.id)
        engine.name, engine.id = name, nil
        if name ~= nil then
            engine.id = sound(name, volume)
        end
    elseif name ~= nil then
        local ok, yes = pcall(vise.audio.playing, engine.id or -1)
        if not ok or not yes then
            engine.id = sound(name, volume)
        end
    end
end

-- ------------------------------------------------------------ particules du jeu
local CORE = joaat("core")
if CORE >= 0x80000000 then
    CORE -= 0x100000000
end
local sparks: { { id: number, left: number } } = {}
local function burst(name: string, p: V3, scale: number, seconds: number)
    if #sparks > 14 then
        return
    end
    local h = joaat(name)
    if h >= 0x80000000 then
        h -= 0x100000000
    end
    call("STREAMING::REQUEST_NAMED_PTFX_ASSET", "i32->", CORE)
    call("GRAPHICS::USE_PARTICLE_FX_ASSET", "i32->", CORE)
    local ok, id = call("GRAPHICS::_START_PTFX_LOOPED_AT_COORD", "i32,v3,v3,f32,b,b,b,b,i32->i32", h, p[1], p[2], p[3], 0.0, 0.0, 0.0, scale, false, false, false, false, 0)
    if ok and type(id) == "number" and id > 0 then
        table.insert(sparks, { id = id, left = seconds })
    end
end
local function sparks_tick(dt: number, all: boolean?)
    for i = #sparks, 1, -1 do
        local s = sparks[i]
        s.left -= dt
        if s.left <= 0 or all then
            call("GRAPHICS::STOP_PARTICLE_FX_LOOPED", "i32,b->", s.id, false)
            table.remove(sparks, i)
        end
    end
end

-- vraies flammes du jeu : le jet de postcombustion d'un avion et les flammes d'un feu, accroches aux mains et aux jambes
local function small(name: string): number
    local h = joaat(name)
    return if h >= 0x80000000 then h - 0x100000000 else h
end
local FULL: { number } = {}
for _, e in { "throttle", "speed", "strength", "power", "intensity", "size", "boost", "heat" } do
    table.insert(FULL, small(e))
end
local JET, FIRE, THROTTLE = small("veh_plane_afterburner"), small("fire_ped_limb"), small("throttle")
type Flame = { id: number, size: number, jet: boolean, far: number }
local flames: { [string]: { Flame } } = {}
local plate: any = nil -- la plaque de poitrine elle-meme : son triangle lumineux est l'origine du rayon
local parts: any = {} -- les autres pieces de l'armure, par nom
vise.events.on("ironman:plate", function(p: any)
    parts = if type(p) == "table" and type(p.parts) == "table" then p.parts else {}
    plate = parts.chest
end)
local flames_ped: string? = nil
local function flame_stop(key: string)
    for _, f in flames[key] or {} do
        call("GRAPHICS::STOP_PARTICLE_FX_LOOPED", "i32,b->", f.id, false)
    end
    flames[key] = nil
end
-- at : sortie du jet dans le repere de l'os ; along : sens du jet ; fires : { distance, taille } de chaque foyer
local function flame(piece: any, key: string, want: boolean, at: V3, along: V3, rot: V3, jet: number, fires: { { number } }, force: number, throttle: number)
    if not want or piece == nil or not vise.native.handle_valid(piece) then
        if flames[key] ~= nil then
            flame_stop(key)
        end
        return
    end
    if flames[key] == nil then
        local list: { Flame } = {}
        flames[key] = list
        call("STREAMING::REQUEST_NAMED_PTFX_ASSET", "i32->", CORE)
        for _, f in fires do
            call("GRAPHICS::USE_PARTICLE_FX_ASSET", "i32->", CORE)
            local good, fid = call("GRAPHICS::_START_PTFX_LOOPED_ON_ENTITY", "i32,h,v3,v3,f32,b,b,b,b,i32->i32", FIRE, piece, at[1] + along[1] * f[1], at[2] + along[2] * f[1], at[3] + along[3] * f[1], rot[1], rot[2], rot[3], f[2], false, false, false, false, 0)
            if good and type(fid) == "number" and fid > 0 then
                table.insert(list, { id = fid, size = f[2], jet = false, far = f[1] })
                for _, e in FULL do
                    call("GRAPHICS::SET_PARTICLE_FX_LOOPED_EVOLUTION", "i32,i32,f32->", fid, e, 1.0)
                end
            end
        end
    end
    local list = flames[key]
    for _, f in list do
        call("GRAPHICS::SET_PARTICLE_FX_LOOPED_SCALE", "i32,f32->", f.id, f.size * force)
        if f.jet then
            call("GRAPHICS::SET_PARTICLE_FX_LOOPED_EVOLUTION", "i32,i32,f32->", f.id, THROTTLE, throttle)
        end
    end
end
local function flames_off()
    for _, k in { "hl", "hr", "fl", "fr", "xl", "xr" } do
        flame_stop(k)
    end
end

-- ------------------------------------------------------------ poses
-- { droite, devant, haut } ; mains : { doigts, paume }
local HOVER = Pose.sym({
    arch = 0.05,
    upper_l = { -0.62, -0.12, -0.78 }, fore_l = { -0.42, 0.30, -0.86 }, hand_l = { { -0.55, 0.80, -0.10 }, { -0.10, 0.05, -1 } },
    thigh_l = { -0.12, 0.10, -1 }, calf_l = { -0.10, -0.16, -1 }, foot_l = { -0.10, 0.55, -0.85 },
    thigh_r = { 0.13, 0.34, -1 }, calf_r = { 0.09, -0.42, -1 }, foot_r = { 0.10, 0.35, -0.95 },
    nod = 0.05,
})
local CRUISE = Pose.sym({
    arch = 0.12,
    upper_l = { -0.50, -0.40, -0.80 }, fore_l = { -0.38, -0.18, -0.92 }, hand_l = { { -0.72, 0.55, -0.42 }, { -0.35, -0.25, -0.9 } },
    thigh_l = { -0.09, 0.06, -1 }, calf_l = { -0.07, -0.14, -1 }, foot_l = { -0.06, 0.32, -0.95 },
    thigh_r = { 0.10, 0.20, -1 }, calf_r = { 0.07, -0.34, -1 }, foot_r = { 0.06, 0.20, -0.98 },
    nod = 0.55,
})
local FAST = Pose.sym({
    arch = 0.15,
    upper_l = { -0.20, -0.16, -0.96 }, fore_l = { -0.10, -0.02, -0.99 }, hand_l = { { -0.62, 0.42, -0.66 }, { -0.62, -0.1, -0.78 } },
    thigh_l = { -0.05, 0.02, -1 }, calf_l = { -0.04, -0.06, -1 }, foot_l = { -0.03, 0.42, -0.90 },
    nod = 1.0,
})
-- rayon de poitrine : bras rejetes en arriere, poitrine offerte
local BEAM = Pose.sym({
    arch = 0.22,
    upper_l = { -0.42, -0.78, -0.52 }, fore_l = { -0.40, -0.45, -0.80 }, hand_l = { { -0.60, -0.10, -0.80 }, { -0.1, -0.95, 0.1 } },
    nod = 0.02,
})
local BEAM_LAND = Pose.sym({
    arch = 0.45,
    upper_l = { -0.42, -0.78, -0.52 }, fore_l = { -0.40, -0.45, -0.80 }, hand_l = { { -0.60, -0.10, -0.80 }, { -0.1, -0.95, 0.1 } },
    nod = 0.22,
})
local TAP = { upper_r = { 0.42, 0.30, -0.86 }, fore_r = { -0.72, 0.62, 0.30 }, hand_r = { { -0.95, 0.20, 0.25 }, { 0, -1, 0 } }, nod = -0.10 }
local MISSILE = Pose.sym({ upper_l = { -0.62, 0.45, -0.60 }, fore_l = { -0.28, 0.95, 0.18 }, hand_l = { -0.10, 1, 0.05 } })
local WINGS = Pose.sym({ upper_l = { -0.66, 0.10, -0.74 }, fore_l = { -0.55, 0.48, -0.68 }, hand_l = { { -0.5, 0.85, 0.1 }, { 0, 0.2, -1 } }, nod = -0.05 })
-- atterrissage : un genou et un poing au sol (directions par rapport au sol)
local KNEEL = {
    arch = -0.45,
    thigh_l = { -0.28, 1.0, 0.20 }, calf_l = { -0.10, 0.10, -1 }, foot_l = { -0.10, 1, -0.05 },
    thigh_r = { 0.20, 0.50, -0.85 }, calf_r = { 0.05, -1, -0.12 }, foot_r = { 0.05, -0.35, -1 },
    upper_r = { 0.16, 0.30, -0.95 }, fore_r = { 0.02, 0.12, -1 }, hand_r = { 0, 0.05, -1 },
    upper_l = { -0.72, -0.72, 0.10 }, fore_l = { -0.62, -0.80, 0.22 }, hand_l = { { -0.55, -0.70, 0.45 }, { 0, -0.5, -0.8 } },
}
local SOFT = { thigh_l = { -0.12, 0.55, -0.85 }, calf_l = { -0.10, -0.42, -0.9 }, foot_l = { -0.1, 1, -0.05 }, thigh_r = { 0.12, 0.45, -0.9 }, calf_r = { 0.1, -0.38, -0.92 }, foot_r = { 0.1, 1, -0.05 },
    upper_l = { -0.6, -0.2, -0.75 }, fore_l = { -0.45, 0.35, -0.8 }, upper_r = { 0.6, -0.2, -0.75 }, fore_r = { 0.45, 0.35, -0.8 } }
-- epees : trois coups, chacun du debut a la fin
local SLASH = {
    { { upper_r = { 0.75, -0.25, 0.60 }, fore_r = { 0.45, 0.10, 0.90 }, hand_r = { 0.4, 0.2, 0.9 }, upper_l = { -0.6, 0.2, -0.75 }, fore_l = { -0.35, 0.8, -0.3 }, hand_l = { -0.3, 0.9, 0 } },
        { upper_r = { -0.25, 0.80, -0.55 }, fore_r = { -0.70, 0.62, -0.40 }, hand_r = { -0.75, 0.6, -0.4 }, upper_l = { -0.7, -0.4, -0.6 }, fore_l = { -0.6, 0, -0.8 }, hand_l = { -0.6, 0.2, -0.75 } } },
    { { upper_l = { -0.85, -0.30, 0.10 }, fore_l = { -0.90, 0.35, 0.25 }, hand_l = { -0.9, 0.4, 0.2 }, upper_r = { 0.4, 0.5, -0.75 }, fore_r = { -0.2, 0.9, -0.3 }, hand_r = { -0.2, 1, -0.1 } },
        { upper_l = { 0.30, 0.90, -0.15 }, fore_l = { 0.80, 0.55, -0.05 }, hand_l = { 0.85, 0.5, 0 }, upper_r = { 0.7, -0.4, -0.6 }, fore_r = { 0.6, 0, -0.8 }, hand_r = { 0.6, 0.2, -0.75 } } },
    { { upper_l = { -0.55, 0.25, 0.85 }, fore_l = { -0.25, -0.1, 1 }, hand_l = { -0.2, -0.1, 1 }, upper_r = { 0.55, 0.25, 0.85 }, fore_r = { 0.25, -0.1, 1 }, hand_r = { 0.2, -0.1, 1 } },
        { upper_l = { -0.15, 0.80, -0.60 }, fore_l = { 0.25, 0.75, -0.65 }, hand_l = { 0.3, 0.75, -0.6 }, upper_r = { 0.15, 0.80, -0.60 }, fore_r = { -0.25, 0.75, -0.65 }, hand_r = { -0.3, 0.75, -0.6 } } },
}

-- coups de poing : { elan, frappe } ; twist > 0 : l'epaule droite part en avant
local PUNCH = {
    { { twist = -0.55, lean = 0.05, upper_r = { 0.55, -0.55, -0.55 }, fore_r = { 0.10, 0.80, 0.35 }, hand_r = { 0.05, 0.9, 0.3 }, upper_l = { -0.30, 0.60, -0.65 }, fore_l = { 0.20, 0.55, 0.80 }, hand_l = { 0.2, 0.5, 0.85 }, nod = 0 },
        { twist = 0.85, lean = -0.28, upper_r = { 0.02, 1, 0.02 }, fore_r = { -0.06, 1, 0.05 }, hand_r = { -0.06, 1, 0.03 }, upper_l = { -0.55, -0.55, -0.60 }, fore_l = { 0.05, 0.75, 0.40 }, hand_l = { 0.1, 0.8, 0.4 }, nod = 0.1 } },
    { { twist = 0.60, lean = 0, upper_l = { -0.85, -0.35, -0.25 }, fore_l = { -0.45, 0.85, 0.10 }, hand_l = { -0.4, 0.9, 0.1 }, upper_r = { 0.30, 0.60, -0.65 }, fore_r = { -0.20, 0.55, 0.80 }, hand_r = { -0.2, 0.5, 0.85 }, nod = 0 },
        { twist = -0.95, lean = -0.18, upper_l = { -0.25, 0.95, 0.10 }, fore_l = { 0.62, 0.78, 0.02 }, hand_l = { 0.7, 0.7, 0 }, upper_r = { 0.55, -0.45, -0.65 }, fore_r = { -0.05, 0.75, 0.45 }, hand_r = { -0.1, 0.8, 0.4 }, nod = 0.05 } },
    { { twist = -0.45, lean = -0.40, upper_r = { 0.35, -0.60, -0.80 }, fore_r = { 0.10, 0.65, -0.70 }, hand_r = { 0.05, 0.75, -0.6 }, upper_l = { -0.30, 0.60, -0.65 }, fore_l = { 0.20, 0.55, 0.80 }, hand_l = { 0.2, 0.5, 0.85 }, nod = 0 },
        { twist = 0.65, lean = 0.22, upper_r = { 0.08, 0.85, 0.40 }, fore_r = { -0.10, 0.38, 1 }, hand_r = { -0.1, 0.25, 1 }, upper_l = { -0.60, -0.45, -0.65 }, fore_l = { -0.10, 0.75, 0.30 }, hand_l = { 0, 0.8, 0.3 }, nod = 0.25 } },
    { { twist = 0, lean = 0.35, upper_r = { 0.35, 0.15, 0.95 }, fore_r = { 0.05, -0.30, 1 }, hand_r = { 0, -0.3, 1 }, upper_l = { -0.35, 0.15, 0.95 }, fore_l = { -0.05, -0.30, 1 }, hand_l = { 0, -0.3, 1 }, nod = 0.2 },
        { twist = 0, lean = -0.85, upper_r = { 0.22, 0.80, -0.60 }, fore_r = { -0.05, 0.55, -0.85 }, hand_r = { -0.05, 0.4, -0.95 }, upper_l = { -0.22, 0.80, -0.60 }, fore_l = { 0.05, 0.55, -0.85 }, hand_l = { 0.05, 0.4, -0.95 }, nod = 0.2 } },
}
-- il arrete une voiture : epaule en avant, bras tendu
local BRACE = { twist = 0.55, lean = -0.30, upper_r = { 0.10, 1, -0.10 }, fore_r = { -0.05, 1, 0.05 }, hand_r = { { 0, 0.1, 1 }, { 0, 1, 0 } }, upper_l = { -0.60, -0.40, -0.70 }, fore_l = { -0.25, 0.70, -0.30 }, hand_l = { -0.2, 0.8, -0.2 }, nod = 0.1 }

local function body_rot(): any
    return Pose.mul(Pose.axis({ 0, 0, 1 }, yaw), Pose.mul(Pose.axis({ 1, 0, 0 }, pitch), Pose.axis({ 0, 1, 0 }, roll)))
end
local function to_body(d: V3): V3
    return Pose.turn(Pose.conj(body_rot()), d)
end
local function at_body(p: V3, off: V3): V3
    return add(p, Pose.turn(body_rot(), off), 1)
end
local function level(p: any, tilt: number): any
    local q = Pose.axis({ 1, 0, 0 }, -tilt)
    local out = {}
    for k, v in p do
        if type(v) == "number" then
            out[k] = v
        elseif type(v[1]) == "table" then
            out[k] = { Pose.turn(q, v[1]), Pose.turn(q, v[2]) }
        else
            out[k] = Pose.turn(q, v)
        end
    end
    return out
end

-- ------------------------------------------------------------ armes
local WEAPONS = {
    { name = { "REPULSORS", "REPULSOREN" }, icon = "repulsor_hands_r", wait = 0.42, cost = 2.0 },
    { name = { "REPULSORS, BOTH HANDS", "REPULSOREN, BEIDE HÄNDE" }, icon = "repulsor_hands_b", wait = 0.75, cost = 4.0 },
    { name = { "DARTS", "PFEILE" }, icon = "hand_dart", wait = 0.30, cost = 0 },
    { name = { "MACHINE GUN", "MASCHINENGEWEHR" }, icon = "hand_machinegun", wait = 0.09, cost = 0 },
    { name = { "ENERGY CANNONS", "ENERGIEKANONEN" }, icon = "energyBlasters_x2", wait = 1.10, cost = 7.0 },
    { name = { "BACK REPULSORS", "RÜCKEN-REPULSOREN" }, icon = "repulsor_back", wait = 1.20, cost = 9.0 },
    { name = { "BIG CANNONS", "GROSSE KANONEN" }, icon = "repulsor_backEnergy", wait = 1.60, cost = 14.0 },
    { name = { "SWORDS", "SCHWERTER" }, icon = "melee_swords", wait = 0.46, cost = 0 },
    { name = { "GIANT FISTS", "RIESENFÄUSTE" }, icon = "melee_desthands", wait = 0.55, cost = 0 },
}
local weapon, energy, low_told = 1, 100.0, -100.0
local fire_cd = 0.0
local arm = { l = 0.0, r = 0.0, l_up = 0.0, r_up = 0.0, left = false, goal = { 0, 0, 0 } :: V3 }
local pending: any = nil
local TWIST = 0.85 -- pendant le rayon, le buste se tourne : on voit la lumiere sortir de la poitrine
local beam: any = { state = "off", t = 0.0, step = 0.0, id = nil }
local tap_left, missile_pose = 0.0, 0.0
local slash: any = { n = 0, t = 9.0, hit = true }
local punch: any = { n = 0, t = 9.0, hit = true, big = false, goal = nil, live = false }
local Fight: any = { grip = nil, run = 0.0, rush = 0.0, dash = false, far = 0.0, ease = nil } -- combat au corps a corps
local brace: any = { left = 0.0, still = 0.0, goal = nil } -- une voiture vient de s'ecraser contre lui
local aiming = false
local landing: any = nil
local look_sent = ""

local function say_look()
    local w = WEAPONS[weapon].icon
    local fist = (landing ~= nil and landing.hard) or missile_pose > 0 or w == "melee_swords" or w == "hand_machinegun" or w == "hand_dart" or w == "energyBlasters_x2" or w == "repulsor_backEnergy" or w == "melee_desthands" or punch.t < 4.0 or Fight.grip ~= nil
    local back = w == "repulsor_back"
    local fins = flying and hud.speed > 130 and not back -- ailes sorties a grande vitesse
    local huge = w == "repulsor_backEnergy" and (aiming or arm.l > 0 or arm.r > 0)
    local key = tostring(fins) .. tostring(huge) .. tostring(on) .. tostring(flying) .. tostring(fist) .. w .. tostring(arm.l > 0) .. tostring(arm.r > 0) .. tostring(beam.state)
    if key ~= look_sent then
        look_sent = key
        vise.events.emit("ironman:look", {
            fist = fist,
            swords = w == "melee_swords",
            wings = fins,
            back = back,
            blasters = w == "energyBlasters_x2",
            cannons = huge,
            giant = w == "melee_desthands",
            jet_feet = false,
            jet_l = false,
            jet_r = false,
        })
    end
end

local function aim(ped: string, body: V3): V3
    local dir = look()
    local eye = { body[1], body[2], body[3] + 0.6 }
    local ok, x, y, z = call("CAMERA::GET_GAMEPLAY_CAM_COORD", "->v3")
    if ok and type(x) == "number" then
        eye = { x, y, z }
    end
    local start = add(eye, dir, length(add(body, eye, -1)) + 1.0)
    return (probe(ped, start, add(start, dir, RAY_RANGE)))
end

local WHITE: V3 = { 0.55, 0.85, 1.0 }
local GOLD: V3 = { 1.0, 0.75, 0.35 }

-- un point d'une piece de l'armure, dans le monde
local function on_part(name: string, x: number, y: number, z: number, body: V3): V3?
    local h = parts[name]
    if h == nil or not vise.native.handle_valid(h) then
        return nil
    end
    local ok, u, v, w = call("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", h, x, y, z)
    if ok and type(u) == "number" and length(add({ u, v, w }, body, -1)) < 4 then
        return { u, v, w }
    end
    return nil
end
-- les six foyers du canon dorsal, au bout de ses bras (Lucia ; Jason plus bas)
local BACK_L = { { 0.55, -0.034, -0.286 }, { 0.55, -0.034, 0.297 }, { 0.281, -0.152, -0.333 }, { 0.291, -0.147, 0.329 }, { -0.06, -0.164, -0.207 }, { -0.063, -0.165, 0.217 } }
local BACK_J = { { 0.681, -0.037, -0.351 }, { 0.676, -0.036, 0.362 }, { 0.366, -0.162, -0.393 }, { 0.377, -0.157, 0.387 }, { -0.096, -0.193, -0.254 }, { -0.096, -0.194, 0.261 } }
local function back_points(body: V3): { V3 }
    local out = {}
    for _, p in (if HAND_R == 342 then BACK_L else BACK_J) do
        local q = on_part("br", p[1], p[2] + 0.02, p[3], body)
        if q ~= nil then
            table.insert(out, q)
        end
    end
    return out
end
-- la bouche d'un canon d'avant-bras
local function muzzle(name: string, left: boolean, body: V3): V3?
    local k = if HAND_R == 342 then 1.0 else 1.07
    if name == "eb" then
        return on_part(if left then "eb_l" else "eb_r", 0.60 * k, -0.02, if left then -0.02 else 0.02, body)
    end
    return on_part(if left then "be_l" else "be_r", 1.27 * k, 0.0, if left then -0.08 else 0.07, body)
end

local function hit(from: V3, goal: V3, power: number, width: number, life: number, color: V3)
    local reach = length(add(goal, from, -1))
    if power > 0 and reach > 3 and reach < RAY_RANGE then
        explode(goal, power, 0.01)
        if power > 0.3 then
            burst("ent_amb_electric_crackle", goal, 0.9, 0.35)
        end
    end
    light(goal, 7, 60 + 60 * power, color == GOLD)
    light(from, 3, 40, color == GOLD)
    table.insert(rays, { a = from, b = goal, left = life, life = life, w = width, c = color, chest = width == 11 })
end

local function palm(ped: string, left: boolean, body: V3): V3
    local p = bone(ped, if left then HAND_L else HAND_R, body)
    local d = unit(add(arm.goal, p, -1))
    return add(p, d, 0.10)
end

local function fire(ped: string, body: V3)
    local w = WEAPONS[weapon]
    arm.goal = aim(ped, body)
    if w.icon == "repulsor_hands_r" then
        local left = pending.left
        hit(palm(ped, left, body), arm.goal, 0.5, 5, 0.17, WHITE)
        sound("repulsor_shoot_" .. math.random(1, 3), 0.7)
    elseif w.icon == "repulsor_hands_b" then
        hit(palm(ped, true, body), arm.goal, 0.8, 7, 0.22, WHITE)
        hit(palm(ped, false, body), arm.goal, 0.4, 7, 0.22, WHITE)
        sound("repulsor_h" .. math.random(1, 2), 0.8)
    elseif w.icon == "hand_dart" then
        hit(palm(ped, false, body), arm.goal, 0.25, 4, 0.18, WHITE)
        sound("shoot_dart", 0.6)
    elseif w.icon == "hand_machinegun" then
        local s = length(add(arm.goal, body, -1)) * 0.008
        local g = { arm.goal[1] + (math.random() - 0.5) * s, arm.goal[2] + (math.random() - 0.5) * s, arm.goal[3] + (math.random() - 0.5) * s }
        hit(palm(ped, pending.left, body), g, 0.12, 3.4, 0.12, GOLD)
        if clock - (arm :: any).gun_at > 0.12 then
            (arm :: any).gun_at = clock
            sound("bullet_hit_" .. math.random(1, 5), 0.35)
        end
    elseif w.icon == "energyBlasters_x2" then
        for _, left in { true, false } do
            hit(muzzle("eb", left, body) or palm(ped, left, body), arm.goal, if left then 0.9 else 0.5, 8, 0.26, WHITE)
        end
        sound("bb_shoot", 0.8)
    elseif w.icon == "repulsor_back" then
        local list = back_points(body)
        if #list == 0 then
            list = { at_body(bone(ped, CHEST, body), { 0, -0.2, 0.3 }) }
        end
        for i, p in list do
            hit(p, arm.goal, if i == 1 then 1.1 elseif i == 4 then 0.5 else 0, 6, 0.38, WHITE)
        end
        sound("bb_shoot", 0.9)
        sound("repulsor_h3", 0.6)
    elseif w.icon == "repulsor_backEnergy" then
        for _, left in { true, false } do
            hit(muzzle("be", left, body) or palm(ped, left, body), arm.goal, if left then 1.5 else 0.8, 13, 0.55, WHITE)
        end
        sound("repulsor chest_" .. math.random(1, 3), 0.9)
        sound("bb_shoot", 0.7)
        call("CAMERA::SHAKE_GAMEPLAY_CAM", "i32,f32->", LAND_SHAKE, 0.06)
    end
    energy = math.max(0, energy - w.cost)
end

local function salvo(ped: string, body: V3, jericho: boolean)
    local dir, cam = look()
    local goal = aim(ped, body)
    local list = targets(ped, body, dir)
    local side = { math.cos(cam), math.sin(cam), 0 }
    missile_pose = 0.8
    if jericho then
        table.insert(missiles, { p = add(add(body, side, 0.3), dir, 0.9), d = unit({ dir[1], dir[2], dir[3] + 0.25 }), target = nil, goal = goal, age = 0.0, wait = 0.0, trail = {}, big = true, power = 1.2 })
        sound("shoot_missile", 0.9)
        tell("JERICHO", 1.4)
        return
    end
    for i = 1, MISSILES do
        local s = (i - (MISSILES + 1) / 2)
        table.insert(missiles, {
            p = add({ body[1], body[2], body[3] + 0.45 }, side, s * 0.16),
            d = unit({ dir[1] + side[1] * s * 0.30, dir[2] + side[2] * s * 0.30, dir[3] + 0.40 }),
            target = if #list > 0 then list[(i - 1) % #list + 1] else nil,
            goal = goal, age = 0.0, wait = (i - 1) * 0.09, trail = {}, power = 1.0,
        })
    end
    sound(if #list > 0 then "setTargets" else "shoot_missile", 0.7)
    sound("shoot_missile", 0.8)
    tell(if #list > 0 then T("MISSILES: ", "RAKETEN: ") .. #list .. T(" TARGET(S)", " ZIEL(E)") else T("MISSILES", "RAKETEN"), 1.4)
end

local function missiles_tick(ped: string, dt: number)
    for i = #missiles, 1, -1 do
        local m = missiles[i]
        if m.wait > 0 then
            m.wait -= dt
            continue
        end
        m.age += dt
        if m.target ~= nil then
            local t = if vise.native.handle_valid(m.target) then place(m.target) else nil
            if t ~= nil then
                m.goal = t
            else
                m.target = nil
            end
        end
        local rel = add(m.goal, m.p, -1)
        local left = length(rel)
        local step = MISSILE_SPEED * dt
        -- le Jericho s'ouvre en dix petits missiles avant l'arrivee
        if m.big and (m.age > 0.7 or left < 30) then
            sound("jericho_splits", 0.9)
            burst("ent_amb_electric_crackle", m.p, 1.2, 0.3)
            local list = targets(ped, m.p, m.d)
            for n = 1, 10 do
                local a = n / 10 * TWO_PI
                local r = if n % 2 == 0 then 3.5 else 7
                local g = add(m.goal, { math.cos(a) * r, math.sin(a) * r, 0 }, 1)
                table.insert(missiles, { p = m.p, d = unit(add(m.d, { math.cos(a) * 0.5, math.sin(a) * 0.5, 0.35 }, 1)), target = list[n], goal = g, age = 0.0, wait = n * 0.03, trail = {}, power = 0.8 })
            end
            table.remove(missiles, i)
            continue
        end
        m.d = unit(add(m.d, unit(rel), math.min(1, dt * (3 + m.age * 9))))
        local nxt = add(m.p, m.d, step)
        local point, touch = probe(ped, m.p, nxt)
        if touch or left < step + 1.2 or m.age > 6 then
            local boom = if touch then point else m.p
            local me = place(ped)
            if me == nil or length(add(boom, me, -1)) > 3 then
                explode(boom, m.power, 0.03)
            end
            table.remove(missiles, i)
        else
            table.insert(m.trail, 1, m.p)
            if #m.trail > 9 then
                table.remove(m.trail)
            end
            m.p = nxt
            light(nxt, 4, 45, true)
        end
    end
end

-- ------------------------------------------------------------ force : projeter, frapper, encaisser
local RELAX = 0x4349E22B
type Thrown = { h: string, v: V3, left: number, person: boolean, wait: number, limp: boolean, tries: number, damage: number, spin: number, w: V3? }
local thrown: { Thrown } = {}
local function go_limp(h: string): boolean
    call("PED::SET_PED_CAN_RAGDOLL", "h,b->", h, true)
    call("PED::CLEAR_RAGDOLL_BLOCKING_FLAGS", "h,u32->", h, 0x1FFFFF)
    for _, kind in { RELAX, 0xE7A8CDF1, 0xDD91088F } do
        local req = buffer.create(128)
        buffer.writeu32(req, 0x00, kind)
        buffer.writei32(req, 0x04, 4000)
        buffer.writei32(req, 0x08, 7000)
        local ok, yes = call("PED::_REQUEST_RAGDOLL_FOR_PED", "h,buf->b", h, req)
        if ok and yes == true then
            return true
        end
    end
    return false
end
local function throw(h: string, person: boolean, v: V3, damage: number, wait: number?)
    local limp = true
    if person then
        limp = go_limp(h)
    else
        call("VEHICLE::_SET_VEHICLE_DEFORMATION_SCALE", "h,f32->", h, 8.0)
    end
    if wait == nil then
        call("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", h, v[1], v[2], v[3])
    end
    table.insert(thrown, { h = h, v = v, left = if person then 0.22 else 0.06, person = person, wait = wait or 0, limp = limp, tries = 0, damage = damage, spin = (math.random() - 0.5) * 6 })
end
local function thrown_tick(dt: number)
    for i = #thrown, 1, -1 do
        local t = thrown[i]
        if not t.limp and vise.native.handle_valid(t.h) then
            -- le corps n'est pas encore mou : on insiste, puis on force
            t.limp = go_limp(t.h)
            t.tries += 1
            if t.tries == 8 then
                vise.log("ironman: corps raide, on force")
                call("PED::APPLY_DAMAGE_TO_PED", "h,i32,i32,h,b,u32->", t.h, t.damage, 0, owner or t.h, true, 0)
            end
            if t.tries < 12 and not t.limp then
                continue
            end
            t.limp = true
        end
        if t.wait > 0 then
            t.wait -= dt -- l'instant du choc : le corps s'affaisse sur le poing avant de partir
            continue
        end
        t.left -= dt
        if t.left <= 0 or not vise.native.handle_valid(t.h) then
            table.remove(thrown, i)
            if t.person and vise.native.handle_valid(t.h) then
                -- le corps tournoie : pousse en haut, retenu en bas
                local x, y, side = t.v[1] * 0.35, t.v[2] * 0.35, (math.random() - 0.5) * 6
                call("ENTITY::APPLY_FORCE_TO_ENTITY", "h,i32,v3,v3,i32,b,b,b,b,b->", t.h, 1, -x + side, -y - side, 2.0, 0.0, 0.0, 0.75, 0, false, true, true, false, true)
                call("ENTITY::APPLY_FORCE_TO_ENTITY", "h,i32,v3,v3,i32,b,b,b,b,b->", t.h, 1, x - side, y + side, 2.0, 0.0, 0.0, -0.75, 0, false, true, true, false, true)
            end
        else
            call("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", t.h, t.v[1], t.v[2], t.v[3])
            if t.person then
                -- le haut du corps part d'abord : il bascule en arriere
                local l = math.max(1, math.sqrt(t.v[1] ^ 2 + t.v[2] ^ 2))
                call("ENTITY::SET_ENTITY_ANGULAR_VELOCITY", "h,v3->", t.h, -t.v[2] / l * 7, t.v[1] / l * 7, t.spin)
            else
                local w = t.w or { 0, 0, 0.6 }
                call("ENTITY::SET_ENTITY_ANGULAR_VELOCITY", "h,v3->", t.h, w[1], w[2], w[3])
            end
        end
    end
end
local function wreck(h: string, at: V3, force: number)
    explode(at, force, 0.0)
    call("VEHICLE::SET_VEHICLE_ENGINE_HEALTH", "h,f32->", h, 160.0)
    call("VEHICLE::SET_VEHICLE_BODY_HEALTH", "h,f32->", h, 60.0)
    burst("ent_amb_electric_sparks_lrg", at, 1.0, 0.35)
end
local function crowd(ped: string): { { any } }
    local out = {}
    for _, h in around("PED::GET_PED_NEARBY_PEDS", "h,buf,i32->", ped, -1) do
        table.insert(out, { h, true })
    end
    for _, h in around("PED::GET_PED_NEARBY_VEHICLES", "h,buf->", ped) do
        table.insert(out, { h, false })
    end
    return out
end

-- ------------------------------------------------------------ corps a corps
local crashed: { [string]: number } = {}
Fight.ENTER = { joaat("INPUT_ENTER"), joaat("INPUT_VEH_ENTER") }
Fight.MOVE = {}
for name in string.gmatch("MOVE_LR MOVE_UD MOVE_UP_ONLY MOVE_DOWN_ONLY MOVE_LEFT_ONLY MOVE_RIGHT_ONLY SPRINT JUMP", "%S+") do
    table.insert(Fight.MOVE, joaat("INPUT_" .. name))
end
local GRIP_SIG = "h,h,i32,v3,v3,b,b,b,b,i32->"
local STRIDE = { thigh_l = { -0.06, 0.55, -0.84 }, calf_l = { -0.04, -0.10, -1 }, thigh_r = { 0.08, -0.40, -0.92 }, calf_r = { 0.08, -0.62, -0.78 } }
local PLANT = { thigh_l = { -0.10, 0.42, -0.90 }, calf_l = { -0.06, -0.12, -1 }, thigh_r = { 0.12, -0.32, -0.94 }, calf_r = { 0.10, -0.42, -0.90 } }

-- position d'un os d'une autre personne ; up = hauteur de secours au-dessus du bassin
function Fight.spot(h: string, name: string, up: number): V3?
    local p = place(h)
    if p == nil then
        return nil
    end
    local ok, x, y, z = call("PED::GET_PED_BONE_COORDS", "h,i32,v3->v3", h, small(name), 0.0, 0.0, 0.0)
    if ok and type(x) == "number" then
        local q = { x, y, z }
        if length(add(q, p, -1)) < 1.6 and length(add(q, p, -1)) > 0.05 then
            return q
        end
    end
    return { p[1], p[2], p[3] + up }
end
function Fight.joint(ped: string, name: string): V3?
    local ok, x, y, z = call("ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE", "h,i32->v3", ped, Pose.INDEX[Pose.who][name])
    return if ok and type(x) == "number" then { x, y, z } else nil
end
-- le bras va chercher un point du monde : epaule, coude, poignet
function Fight.arm(q: any, ped: string, side: string, goal: V3, pole: V3): number
    local s, e, w = Fight.joint(ped, "upper_" .. side), Fight.joint(ped, "fore_" .. side), Fight.joint(ped, "hand_" .. side)
    if s == nil or e == nil or w == nil then
        return 9
    end
    local a, b = length(add(e, s, -1)), length(add(w, e, -1))
    if a < 0.1 or a > 0.6 or b < 0.1 or b > 0.6 then
        return 9
    end
    local v = to_body(add(goal, s, -1))
    local d = math.clamp(length(v), math.abs(a - b) + 0.05, a + b - 0.004)
    local dir = unit(v)
    local c = math.clamp((a * a + d * d - b * b) / (2 * a * d), -1, 1)
    local side_dir = unit(add(pole, dir, -(pole[1] * dir[1] + pole[2] * dir[2] + pole[3] * dir[3])))
    local up = add({ dir[1] * c, dir[2] * c, dir[3] * c }, side_dir, math.sqrt(1 - c * c))
    q["upper_" .. side] = up
    q["fore_" .. side] = unit({ dir[1] * d - up[1] * a, dir[2] * d - up[2] * a, dir[3] * d - up[3] * a })
    q["hand_" .. side] = q["fore_" .. side]
    return length(add(goal, w, -1))
end

-- le point de carrosserie le plus proche, a hauteur de poitrine
function Fight.panel(ped: string, h: string, body: V3): V3?
    local ok, x, y, z = call("ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS", "h,v3->v3", h, body[1], body[2], body[3])
    if not ok or type(x) ~= "number" then
        return nil
    end
    local z3 = Fight.size(h)
    local long, wide = math.max(0.3, z3[1] / 2 - 0.6), math.max(0.2, z3[2] / 2 - 0.6)
    local ok2, u, v, w = call("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", h, math.clamp(x, -wide, wide), math.clamp(y, -long, long), 0.15)
    if not ok2 or type(u) ~= "number" then
        return nil
    end
    local from = { body[1], body[2], body[3] + 0.12 }
    local point = probe(ped, from, { u, v, math.clamp(w, body[3] - 0.35, body[3] + 0.35) })
    return point
end

-- une vraie personne, avec un squelette : le jeu garde aussi des silhouettes qu'il remplace a l'approche
function Fight.solid(h: string): boolean
    local ok, i = call("PED::GET_PED_BONE_INDEX", "h,i32->i32", h, small("SKEL_Head"))
    local ok2, j = call("PED::GET_PED_BONE_INDEX", "h,i32->i32", h, small("SKEL_R_Thigh"))
    return ok and ok2 and type(i) == "number" and type(j) == "number" and i > 0 and j > 0
end
-- tant qu'il s'en occupe, le jeu n'a pas le droit d'effacer cette personne
Fight.kept = {}
function Fight.keep(h: string)
    if Fight.kept[h] ~= nil then
        Fight.kept[h] = clock
        return
    end
    local ok, own = call("ENTITY::IS_ENTITY_A_MISSION_ENTITY", "h->b", h)
    if ok and own ~= true then
        call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", h, true, true)
        Fight.kept[h] = clock
    end
end
function Fight.let_go(all: boolean?)
    for h, at in Fight.kept do
        if all or clock - at > 25 then
            Fight.kept[h] = nil
            if vise.native.handle_valid(h) then
                local b = buffer.create(16)
                buffer.writestring(b, 0, h)
                call("ENTITY::SET_PED_AS_NO_LONGER_NEEDED", "buf->", b)
            end
        end
    end
end
-- la personne a ete remplacee par le jeu : on retrouve celle qui est au meme endroit
function Fight.again(ped: string, at: V3?): string?
    if at == nil then
        return nil
    end
    local best, near = nil, 1.8
    for _, h in around("PED::GET_PED_NEARBY_PEDS", "h,buf,i32->", ped, -1) do
        local p = place(h)
        if p ~= nil and length(add(p, at, -1)) < near and Fight.solid(h) then
            best, near = h, length(add(p, at, -1))
        end
    end
    vise.log("ironman: cible remplacee par le jeu, " .. (if best ~= nil then "retrouvee" else "perdue"))
    return best
end

function Fight.pick(ped: string, body: V3, cars_too: boolean, reach: number): any
    local _, cam = look()
    local best, score = nil, 99.0
    for _, one in crowd(ped) do
        local h, who = one[1], one[2]
        if not who and not cars_too then
            continue
        end
        local p = place(h)
        if p == nil or math.abs(p[3] - body[3]) > 2.0 or length(add(p, body, -1)) > reach + (if who then 3 else 9) then
            continue
        end
        if who then
            local ok, foot = call("PED::IS_PED_ON_FOOT", "h->b", h)
            local ok2, dead = call("ENTITY::IS_ENTITY_DEAD", "h,b->b", h, false)
            if (ok and foot ~= true) or (ok2 and dead == true) or not Fight.solid(h) then
                continue
            end
        else
            p = Fight.panel(ped, h, body)
            if p == nil then
                continue
            end
        end
        local dx, dy = p[1] - body[1], p[2] - body[2]
        local d = math.sqrt(dx * dx + dy * dy)
        local front = if d > 0.3 then (-math.sin(cam) * dx + math.cos(cam) * dy) / d else 1
        local sc = d + (1 - front) * 2.0 + (if who then 0 else 1.0)
        if who and d > 1.0 then
            -- derriere une vitre ou un mur : il prefere quelqu'un qu'il peut vraiment atteindre
            local eye = add(body, { 0, 0, 1 }, 0.45)
            local _, shut = probe(ped, eye, add(eye, { dx / d, dy / d, 0 }, d - 0.45))
            if shut then
                sc += 4.0
            end
        end
        if d < reach and (front > -0.2 or d < 3.6) and sc < score then
            best, score = { h = h, person = who }, sc
        end
    end
    return best
end

-- il court jusqu'a bonne distance ; renvoie la distance qui reste
function Fight.close_in(ped: string, body: V3, p: V3, room: number, dt: number): number
    local dx, dy = p[1] - body[1], p[2] - body[2]
    local d = math.sqrt(dx * dx + dy * dy)
    if d > 0.15 then
        local turn = (math.atan2(-dx, dy) - yaw + math.pi) % TWO_PI - math.pi
        yaw += turn * (1 - math.exp(-dt * 20))
        call("ENTITY::SET_ENTITY_HEADING", "h,f32->", ped, yaw % TWO_PI)
    end
    local gap = d - room
    if gap > 0.02 then
        Fight.run = math.min(13, Fight.run + 55 * dt, 2.5 + gap * 11)
        local step = math.min(gap, Fight.run * dt)
        local way = { dx / d, dy / d, 0 }
        local chest = add(body, { 0, 0, 1 }, 0.1)
        local _, wall = probe(ped, chest, add(chest, way, step + 0.3))
        if wall and gap > 0.5 then
            -- un arbre, un poteau : il passe a cote, du cote le plus libre
            local first = if Fight.around == -1 then -1 else 1
            for _, turn in { 0.6 * first, -0.6 * first, 1.15 * first, -1.15 * first, 1.6 * first, -1.6 * first } do
                local c, s = math.cos(turn), math.sin(turn)
                local side = { way[1] * c - way[2] * s, way[1] * s + way[2] * c, 0 }
                local _, shut = probe(ped, chest, add(chest, side, step + 0.7))
                if not shut then
                    Fight.around = if turn > 0 then 1 else -1
                    way, wall = side, nil
                    break
                end
            end
        end
        if not wall or gap < 0.5 then
            local n = add(body, way, step)
            call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", ped, n[1], n[2], n[3], true, true, true, 0.0)
            local to = add(p, n, -1)
            gap = math.sqrt(to[1] * to[1] + to[2] * to[2]) - room
        end
    end
    return gap
end

local function punch_start(ped: string, body: V3, big: boolean)
    punch.n = if big and punch.n >= 3 then 4 else punch.n % 3 + 1
    punch.t, punch.s, punch.hit, punch.big, punch.live, punch.after = 0.0, -1.0, false, big, true, 0.0
    punch.queue, punch.again = false, false
    punch.goal = Fight.pick(ped, body, true, 5.0)
    punch.point, Fight.run, Fight.far = nil, 3.0, 0.0
    if punch.goal ~= nil then
        local p = place(punch.goal.h) or body
        Fight.far = length(add(p, body, -1))
        if punch.goal.person then
            Fight.keep(punch.goal.h)
        end
    end
    sound(if Fight.far > 2.4 then "boost_move_start" else "armor_move_" .. math.random(1, 2), 0.6)
end
-- le point que le poing doit toucher
function Fight.mark(ped: string, body: V3, g: any): (V3?, V3?)
    if not vise.native.handle_valid(g.h) then
        return nil, nil
    end
    if not g.person then
        local p = Fight.panel(ped, g.h, body)
        return p, p
    end
    local p = place(g.h)
    if p == nil then
        return nil, nil
    end
    return p, if punch.n == 1 then Fight.spot(g.h, "SKEL_Spine3", 0.32) else Fight.spot(g.h, "SKEL_Head", 0.62)
end
-- taille d'un vehicule : longueur, largeur, hauteur
Fight.sizes = {}
function Fight.size(h: string): V3
    local ok, model = call("ENTITY::GET_ENTITY_MODEL", "h->u64", h)
    if not ok then
        return { 4.6, 1.9, 1.5 }
    end
    local key = tostring(model)
    if Fight.sizes[key] == nil then
        local lo, hi = buffer.create(48), buffer.create(48)
        local out: V3 = { 4.6, 1.9, 1.5 }
        if call("MISC::GET_MODEL_DIMENSIONS", "u64,buf,buf->", model, lo, hi) then
            for _, step in { 8, 4 } do
                local x = buffer.readf32(hi, 0) - buffer.readf32(lo, 0)
                local y = buffer.readf32(hi, step) - buffer.readf32(lo, step)
                local z = buffer.readf32(hi, step * 2) - buffer.readf32(lo, step * 2)
                if x > 0.5 and x < 8 and y > 1 and y < 30 and z > 0.4 and z < 8 then
                    out = { y, x, z }
                    break
                end
            end
        end
        Fight.sizes[key] = out
        vise.log(string.format("ironman: vehicule %.1f x %.1f x %.1f m", out[1], out[2], out[3]))
    end
    return Fight.sizes[key]
end
-- le vehicule recoit le coup la ou le poing touche : il part et pivote selon sa taille et ce point
function Fight.smash(h: string, at: V3, dir: V3, force: number)
    local c = place(h)
    if c == nil then
        return
    end
    local z = Fight.size(h)
    local heavy = math.clamp(z[1] * z[2] * z[3] / 13, 0.5, 9)
    local speed = 18 * force / heavy ^ 0.22
    local push = unit({ dir[1], dir[2], 0.30 })
    -- il bascule dans le sens du coup, et pivote si le poing touche l'avant ou l'arriere
    local r = add(at, c, -1)
    local roll = 2.3 / heavy ^ 0.35
    local turn = math.clamp((r[1] * dir[2] - r[2] * dir[1]) / (z[1] * 0.5), -1, 1) * 2.4 / heavy ^ 0.35
    local w = { -dir[2] * roll, dir[1] * roll, turn }
    crashed[h] = clock
    local v = { push[1] * speed, push[2] * speed, push[3] * speed }
    throw(h, false, v, 0)
    thrown[#thrown].w = w
    call("ENTITY::SET_ENTITY_ANGULAR_VELOCITY", "h,v3->", h, w[1], w[2], w[3])
    -- la tole s'enfonce sous le poing (souffle invisible, sans feu)
    -- un coup de poing ne met pas le feu : reservoir et moteur proteges
    call("VEHICLE::SET_DISABLE_VEHICLE_PETROL_TANK_DAMAGE", "h,b->", h, true)
    call("VEHICLE::SET_DISABLE_EXPLODE_FROM_BODY_DAMAGE_ON_COLLISION", "h,b->", h, true)
    local deep = add(at, dir, 0.35)
    call("VEHICLE::SET_VEHICLE_EXPLODES_ON_HIGH_EXPLOSION_DAMAGE", "h,b->", h, false)
    if heavy < 2.5 then
        blast(deep, 0.25, false, true, 0.0)
    end
    vise.log(string.format("ironman: vehicule projete a %.1f m/s, rotation %.1f, poids x%.1f", speed, length(w), heavy))
end

local function punch_tick(ped: string, dt: number, body: V3)
    punch.t += dt
    local g = punch.goal
    local rush = 0.0
    if punch.live and g ~= nil and not punch.hit then
        local p, mark = Fight.mark(ped, body, g)
        if (p == nil or length(add(p, body, -1)) > 12) and g.person and not punch.again then
            punch.again = true
            local new = Fight.again(ped, punch.last)
            if new ~= nil then
                g.h = new
                Fight.keep(new)
                p, mark = Fight.mark(ped, body, g)
            end
        end
        if p == nil or mark == nil or length(add(p, body, -1)) > 12 then
            punch.goal, punch.point, g = nil, nil, nil
        else
            punch.last = p
            -- le poing suit la cible sans sauter
            punch.point = if punch.point == nil then mark else add(punch.point, add(mark, punch.point, -1), 1 - math.exp(-dt * 30))
            if flying then
                punch.gap = length(add(p, body, -1)) - 1.6
            else
                punch.gap = Fight.close_in(ped, body, p, if g.person then 0.76 else 0.46, dt)
            end
            rush = math.clamp((punch.gap - 0.2) / 1.0, 0, 1)
        end
    end
    if Fight.grip == nil then
        Fight.rush += (rush - Fight.rush) * (1 - math.exp(-dt * 16))
    end
    if not punch.live then
        return
    end
    local gap = if g ~= nil then punch.gap or 0 else 0
    if punch.s < 0 then
        if g == nil and not flying then
            local _, cam = look()
            yaw += ((cam - yaw + math.pi) % TWO_PI - math.pi) * (1 - math.exp(-dt * 16))
            call("ENTITY::SET_ENTITY_HEADING", "h,f32->", ped, yaw % TWO_PI)
        end
        -- elan : le coup part juste avant d'arriver, pour toucher en fin de course
        if punch.t > 0.13 and (gap < 0.55 or punch.t > 0.9) then
            punch.s = 0.0
            if gap > 0.9 then
                punch.goal, punch.point = nil, nil
            end
        end
        return
    end
    punch.s += dt
    local slam = punch.big and punch.n == 4
    if punch.hit then
        punch.after += dt
        -- le choc ne le fait pas reculer : il est plante sur ses jambes
        if punch.stand ~= nil and not flying and punch.after < 0.30 then
            local back = add(punch.stand, body, -1)
            back[3] = 0
            if length(back) > 0.03 and length(back) < 2 then
                local n = add(body, back, 1)
                call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", ped, n[1], n[2], n[3], true, true, true, 0.0)
            end
        end
        if punch.after > 0.46 then
            punch.live = false
        end
        return
    end
    local hand = Fight.joint(ped, if punch.n == 2 then "hand_l" else "hand_r")
    local off = if hand ~= nil and punch.point ~= nil then length(add(punch.point, hand, -1)) else 9
    local touch = g ~= nil and gap < 0.35 and (off < (if punch.big then 0.42 else 0.22) or (punch.s > 0.21 and gap < 0.12) or punch.s > 0.27)
    if not ((slam and punch.s > 0.13) or touch or punch.s > 0.30) then
        return
    end
    punch.hit, punch.after, punch.stand = true, 0.0, body
    local dir = if flying then (look()) else { -math.sin(yaw), math.cos(yaw), 0 }
    local f = if punch.big then 1.35 else 1.0
    if slam then
        for _, one in crowd(ped) do
            local p = place(one[1])
            if p ~= nil and length(add(p, body, -1)) < 8 then
                local way = unit({ p[1] - body[1], p[2] - body[2], 0 })
                if one[2] then
                    throw(one[1], true, { way[1] * 34, way[2] * 34, 12 }, 200)
                else
                    Fight.smash(one[1], add(p, way, -1.2), way, 1.1)
                end
            end
        end
        burst("veh_air_downwash_dirt", { body[1], body[2], body[3] - 0.95 }, 1.8, 0.7)
        sound("landing stone crack", 0.9)
        call("CAMERA::SHAKE_GAMEPLAY_CAM", "i32,f32->", LAND_SHAKE, 0.22)
    elseif touch and g ~= nil and punch.point ~= nil then
        local at = punch.point
        if g.person then
            Fight.keep(g.h)
            throw(g.h, true, { dir[1] * 34 * f, dir[2] * 34 * f, (if punch.n == 3 then 17 else 8) * f }, 200)
            burst("ent_amb_electric_sparks_lrg", at, 0.35, 0.12)
            sound("melee_hit_" .. math.random(1, 2), 0.95)
        else
            Fight.smash(g.h, at, dir, f)
            burst("ent_amb_electric_sparks_lrg", at, 0.8, 0.22)
            sound("metal_hit_" .. math.random(1, 2), 0.95)
        end
        call("CAMERA::SHAKE_GAMEPLAY_CAM", "i32,f32->", LAND_SHAKE, if g.person then 0.04 else 0.07)
        vise.log(string.format("ironman: coup %d %s, poing a %.2f m, corps a %.2f m, delai %.2f s", punch.n, if g.person then "personne" else "vehicule", off, gap, punch.t))
    elseif punch.goal ~= nil then
        vise.log(string.format("ironman: coup %d manque, poing a %.2f m, corps a %.2f m", punch.n, off, gap))
    end
end

-- jambes : appui, elan au ras du sol, debout
local STAND = { thigh_l = { -0.09, 0.04, -1 }, calf_l = { -0.04, -0.07, -1 }, thigh_r = { 0.09, 0.0, -1 }, calf_r = { 0.05, -0.09, -1 } }
local PLANT_B = { thigh_r = { 0.10, 0.42, -0.90 }, calf_r = { 0.06, -0.12, -1 }, thigh_l = { -0.12, -0.32, -0.94 }, calf_l = { -0.10, -0.42, -0.90 } }
local GLIDE = { thigh_l = { -0.08, 0.75, -0.62 }, calf_l = { -0.05, -0.45, -0.88 }, thigh_r = { 0.10, -0.50, -0.86 }, calf_r = { 0.10, -0.85, -0.52 } }
local GUARD = { twist = -0.18, lean = -0.08, upper_r = { 0.38, 0.20, -0.90 }, fore_r = { -0.12, 0.70, 0.45 }, hand_r = { -0.1, 0.7, 0.5 }, upper_l = { -0.38, 0.35, -0.85 }, fore_l = { 0.12, 0.75, 0.45 }, hand_l = { 0.1, 0.75, 0.5 }, nod = 0.05 }
local REST_ARMS = { twist = 0, lean = 0, upper_r = { 0.28, -0.06, -0.95 }, fore_r = { 0.12, 0.28, -0.95 }, hand_r = { 0.1, 0.3, -0.95 }, upper_l = { -0.28, -0.06, -0.95 }, fore_l = { -0.12, 0.28, -0.95 }, hand_l = { -0.1, 0.3, -0.95 }, nod = 0 }
local function smooth(k: number): number
    k = math.clamp(k, 0, 1)
    return k * k * (3 - 2 * k)
end
function Fight.punch_pose(ped: string, body: V3): (any, number)
    local wind, blow = PUNCH[punch.n][1], PUNCH[punch.n][2]
    local side = if punch.n == 2 then "l" else "r"
    local feet = if punch.n == 2 then PLANT_B else PLANT
    local arms: any
    local legs: any = feet
    if punch.s < 0 then
        arms = Pose.mix(GUARD, wind, smooth(punch.t / 0.16))
        legs = Pose.mix(feet, GLIDE, smooth(Fight.rush))
        if Fight.rush > 0.05 then
            arms = Pose.mix(arms, arms, 0)
            local out = {}
            for k, v in arms do
                out[k] = v
            end
            out.lean = (arms.lean or 0) - 0.35 * Fight.rush -- il plonge vers sa cible
            arms = out
        end
    elseif not punch.hit then
        arms = Pose.mix(wind, blow, smooth(punch.s / 0.13 + 0.15))
        legs = Pose.mix(feet, GLIDE, smooth(Fight.rush) * 0.6)
    else
        -- le bras va au bout de son geste, puis revient en garde, puis le long du corps
        local u = punch.after
        arms = Pose.mix(blow, GUARD, smooth((u - 0.13) / 0.20))
        arms = Pose.mix(arms, REST_ARMS, smooth((u - 0.32) / 0.14))
        legs = Pose.mix(feet, STAND, smooth((u - 0.20) / 0.24))
        if u < 0.13 then
            local out = {}
            for k, v in arms do
                out[k] = v
            end
            out.twist = blow.twist * (1 + 0.22 * smooth(u / 0.10))
            arms = out
        end
    end
    local q: any = {}
    for k, v in arms do
        q[k] = v
    end
    if not flying then
        for k, v in legs do
            q[k] = v
        end
    end
    if punch.point ~= nil and punch.n ~= 4 and punch.s >= 0 and punch.after < 0.04 then
        -- vise la tete, la poitrine ou la tole
        local s = if side == "l" then -1 else 1
        local pole = if punch.n == 1 then { 0.5 * s, 0, -1 } elseif punch.n == 2 then { s, 0, 0.15 } else { 0.3 * s, -0.2, -1 }
        local from = Fight.joint(ped, "upper_" .. side) or body
        local at = add(punch.point, unit(add(from, punch.point, -1)), if punch.goal ~= nil and punch.goal.person then 0.12 else 0.06)
        local ik: any = {}
        if Fight.arm(ik, ped, side, at, pole) < 9 then
            local k = smooth(punch.s / 0.12 + 0.1)
            for key, v in ik do
                if type(q[key]) == "table" and type(q[key][1]) == "number" then
                    q[key] = unit(add({ q[key][1] * (1 - k), q[key][2] * (1 - k), q[key][3] * (1 - k) }, v, k))
                else
                    q[key] = v
                end
            end
        end
    end
    return q, if punch.s < 0 then 24 elseif punch.after < 0.13 then 38 else 20
end

-- ------------------------------------------------------------ saisir et jeter
-- main droite, dans le repere du corps
local HOLD, WIND, LET = { 0.10, 0.45, 0.72 }, { 0.52, -0.06, 0.78 }, { 0.00, 0.60, 0.84 }
function Fight.bones_of(h: string): { [string]: number }
    local ids = {}
    for _, side in { "l", "r" } do
        for key, name in { upper = "UpperArm", fore = "Forearm", hand = "Hand", thigh = "Thigh", calf = "Calf", foot = "Foot" } do
            local ok, i = call("PED::GET_PED_BONE_INDEX", "h,i32->i32", h, small("SKEL_" .. string.upper(side) .. "_" .. name))
            if ok and type(i) == "number" and i > 0 then
                ids[key .. "_" .. side] = i
            end
        end
    end
    return ids
end
function Fight.seize(ped: string, body: V3)
    local g = Fight.pick(ped, body, false, 5.0)
    if g == nil then
        -- le jeu remplace parfois une silhouette par une vraie personne juste a ce moment : on reessaie un court instant
        if Fight.want == nil then
            Fight.want = 0.7
        end
        return
    end
    Fight.want = nil
    Fight.run = 3.0
    Fight.keep(g.h)
    Fight.far = length(add(place(g.h) or body, body, -1))
    Fight.grip = { h = g.h, s = "reach", t = 0.0, neck = 0.5, hand = HOLD, near = false }
    sound("armor_move_1", 0.6)
end
function Fight.drop()
    local g = Fight.grip
    Fight.grip = nil
    if g == nil or not vise.native.handle_valid(g.h) then
        return
    end
    pcall(vise.anim.pose.clear, g.h)
    if g.s ~= "reach" then
        call("ENTITY::DETACH_ENTITY", "h,b,b->", g.h, true, true)
        call("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", g.h, true, true, true)
        call("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", g.h, false)
        vise.log("ironman: relache")
    end
end
function Fight.hurl(ped: string)
    local _, cam = look()
    yaw = cam
    call("ENTITY::SET_ENTITY_HEADING", "h,f32->", ped, cam % TWO_PI)
    Fight.grip.s, Fight.grip.t = "throw", 0.0
    sound("armor_move_2", 0.8)
end
local function mix3(a: V3, b: V3, k: number): V3
    k = math.clamp(k, 0, 1)
    k = k * k * (3 - 2 * k)
    return { a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k }
end
function Fight.grip_tick(ped: string, dt: number, body: V3)
    local g = Fight.grip
    if g == nil then
        return
    end
    g.t += dt
    local p = if vise.native.handle_valid(g.h) then place(g.h) else nil
    if p == nil or length(add(p, body, -1)) > 9 then
        local new = if (g.swaps or 0) < 3 then Fight.again(ped, g.last) else nil
        if new == nil then
            Fight.drop()
            return
        end
        g.h, g.swaps = new, (g.swaps or 0) + 1
        Fight.keep(new)
        g.ids = Fight.bones_of(new)
        if g.s ~= "reach" then
            call("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", new, true)
            call("TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", new, false, false)
            call("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", new, false, true, false)
        end
        p = place(new)
        if p == nil then
            Fight.drop()
            return
        end
    end
    g.last = p
    if g.s == "reach" then
        g.goal = Fight.spot(g.h, "SKEL_Neck_1", 0.50)
        local gap = Fight.close_in(ped, body, p, 0.74, dt)
        Fight.rush += (math.clamp((gap - 0.2) / 1.0, 0, 1) - Fight.rush) * (1 - math.exp(-dt * 16))
        g.near = gap < 0.35
        local hand = Fight.joint(ped, "hand_r")
        local off = if hand ~= nil and g.goal ~= nil then length(add(g.goal, hand, -1)) else 9
                g.close = if gap < 0.2 then (g.close or 0) + dt else 0
        if gap < 0.2 and (off < 0.26 or g.close > 0.16) then
            g.s, g.t = "hold", 0.0
            Fight.rush = 0.0
            g.from = to_body(add(p, body, -1))
            local ok_t, their = call("ENTITY::GET_ENTITY_HEADING", "h->f32", g.h)
            g.turn = if ok_t and type(their) == "number" then (their - yaw) % TWO_PI else math.pi
            g.neck = to_body(add(g.goal, p, -1))
            g.ids = Fight.bones_of(g.h)
            call("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", g.h, true)
            call("TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", g.h, false, false)
            call("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", g.h, false, true, false)
            sound("melee_hit_1", 0.6)
            local n = 0
            for _ in g.ids do
                n += 1
            end
            vise.log(string.format("ironman: saisi, main a %.2f m du cou, %d os trouves", off, n))
        elseif g.t > 1.1 then
            Fight.drop()
        end
        return
    end
    if g.s == "hold" then
        -- il le souleve
        g.hand = mix3({ HOLD[1], HOLD[2], math.clamp(g.from[3] + g.neck[3], 0.0, 0.7) }, HOLD, g.t / 0.40)
    else
        g.hand = if g.t < 0.26 then mix3(HOLD, WIND, g.t / 0.26) else mix3(WIND, LET, (g.t - 0.26) / 0.14)
        if g.t >= 0.39 then
            local dir = look()
            local flat = unit({ dir[1], dir[2], 0 })
            local rise = math.clamp(dir[3] + 0.32, 0.22, 0.9)
            local h = g.h
            Fight.drop()
            Fight.keep(h)
            throw(h, true, { flat[1] * 40, flat[2] * 40, 40 * rise }, 200)
            punch.t = 0.5 -- la main reste fermee un instant
            Fight.ease = { t = 0.0 } -- le bras accompagne le lancer
            sound("melee_hit_2", 0.7)
            call("CAMERA::SHAKE_GAMEPLAY_CAM", "i32,f32->", LAND_SHAKE, 0.05)
            vise.log("ironman: jete")
            return
        end
    end
    -- le cou de la victime reste dans la main
    local sway = 0.02 * math.sin(clock * 5)
    -- de l'endroit ou elle etait jusqu'a la main, sans saut
    local k = if g.s == "hold" then math.clamp(g.t / 0.22, 0, 1) else 1
    k = k * k * (3 - 2 * k)
    -- le vrai cou, meme si la personne etait accroupie, reste dans la main
    local seen = Fight.spot(g.h, "SKEL_Neck_1", 0.50)
    if seen ~= nil and g.last ~= nil then
        g.neck = add(g.neck, add(to_body(add(seen, g.last, -1)), g.neck, -1), 1 - math.exp(-dt * 14))
    end
    local at = add(g.from, add({ g.hand[1] + 0.05 + sway - g.neck[1], g.hand[2] + 0.09 - g.neck[2], g.hand[3] + 0.13 - g.neck[3] }, g.from, -1), k)
    call("ENTITY::ATTACH_ENTITY_TO_ENTITY", GRIP_SIG, g.h, ped, -1, at[1], at[2], at[3], 0.10 * k, 0.0, g.turn + (math.pi - g.turn) * k, false, false, false, false, 2)
    -- elle s'accroche au poignet et se debat
    local a, b = math.sin(clock * 7.0), math.sin(clock * 7.0 + 2.4)
    local ok, good, why = Pose.other(g.h, g.ids, {
        upper_l = { -0.42, 0.62, -0.62 + 0.08 * a }, fore_l = { 0.55, 0.50, 0.62 }, hand_l = { 0.8, 0.4, 0.4 },
        upper_r = { 0.42, 0.62, -0.62 + 0.08 * b }, fore_r = { -0.55, 0.50, 0.62 }, hand_r = { -0.8, 0.4, 0.4 },
        thigh_l = { -0.10, 0.25 + 0.45 * a, -1 }, calf_l = { -0.05, -0.55 - 0.40 * a, -1 }, foot_l = { -0.05, 0.5, -0.85 },
        thigh_r = { 0.10, 0.25 + 0.45 * b, -1 }, calf_r = { 0.05, -0.55 - 0.40 * b, -1 }, foot_r = { 0.05, 0.5, -0.85 },
    }, math.clamp(g.t / 0.25 + (if g.s == "throw" then 1 else 0), 0, 1))
    if (not ok or not good) and not Fight.told then
        Fight.told = true
        vise.log("ironman: pose de la victime refusee: " .. tostring(good) .. " " .. tostring(why))
    end
end
function Fight.ease_pose(dt: number): any
    local e = Fight.ease
    e.t += dt
    local k = smooth((e.t - 0.10) / 0.32)
    local blow = { twist = 0.95, lean = -0.32, upper_r = { -0.10, 0.92, 0.10 }, fore_r = { -0.25, 0.95, -0.15 }, hand_r = { -0.25, 0.95, -0.2 }, upper_l = { -0.60, -0.50, -0.55 }, fore_l = { -0.30, 0.10, -0.90 }, hand_l = { -0.3, 0.2, -0.9 }, nod = 0.1 }
    local q = {}
    for key, v in Pose.mix(blow, REST_ARMS, k) do
        q[key] = v
    end
    for key, v in Pose.mix(PLANT, STAND, k) do
        q[key] = v
    end
    if e.t > 0.46 then
        Fight.ease = nil
    end
    return q
end
function Fight.grip_pose(ped: string, body: V3): any
    local g = Fight.grip
    local hold = { twist = 0.30, lean = 0.02, upper_l = { -0.42, -0.15, -0.88 }, fore_l = { -0.12, 0.62, -0.65 }, hand_l = { -0.05, 0.8, -0.5 }, nod = 0.15 }
    local q: any = {}
    for k, v in hold do
        q[k] = v
    end
    local goal: V3 = body
    if g.s == "reach" then
        -- il se penche si la personne est accroupie
        local low = if g.goal ~= nil then math.clamp((0.35 - (g.goal[3] - body[3])) / 0.6, 0, 1) else 0
        q.lean = -0.12 - 0.35 * math.max(Fight.rush, 2.0 * low)
        for k, v in Pose.mix(PLANT, GLIDE, smooth(Fight.rush)) do
            q[k] = v
        end
        goal = g.goal or add(body, { 0, 0, 0.5 }, 1)
        if not g.near then
            q.upper_r, q.fore_r, q.hand_r = { 0.30, 0.60, -0.55 }, { 0.0, 0.95, 0.30 }, { 0, 1, 0.3 }
            return q
        end
    else
        if g.s == "throw" then
            -- armer, puis lancer : tout le buste suit, sans a-coup
            local w = smooth(g.t / 0.26)
            local l = smooth((g.t - 0.24) / 0.14)
            local back = { twist = -0.75, lean = 0.16, upper_l = { -0.45, 0.80, -0.10 }, fore_l = { 0.10, 0.90, 0.10 }, hand_l = { 0.1, 0.9, 0.1 }, nod = 0.05 }
            local forth = { twist = 0.85, lean = -0.30, upper_l = { -0.60, -0.45, -0.55 }, fore_l = { -0.30, 0.20, -0.85 }, hand_l = { -0.3, 0.3, -0.8 }, nod = 0.10 }
            q = {}
            for k, v in Pose.mix(Pose.mix(hold, back, w), forth, l) do
                q[k] = v
            end
            for k, v in Pose.mix(STAND, PLANT, w) do
                q[k] = v
            end
        elseif g.t < 0.22 then
            -- il se redresse avant de rendre les jambes au jeu
            for k, v in Pose.mix(PLANT, STAND, smooth(g.t / 0.18)) do
                q[k] = v
            end
        end
        goal = at_body(body, g.hand)
    end
    Fight.arm(q, ped, "r", goal, { 0.6, -0.1, -0.8 })
    return q
end

-- les voitures s'ecrasent contre lui : il ne bouge pas, elles si
local cars: { string } = {}
local cars_t = 0.0
local crashes: { any } = {}
local function brace_off(ped: string?)
    if brace.still > 0 and ped ~= nil and not flying and landing == nil then
        call("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", ped, false)
    end
    brace.still = 0
end
local function cars_tick(ped: string, dt: number, body: V3)
    brace.left = math.max(0, brace.left - dt)
    -- quelqu'un l'empoigne : il se degage et l'envoie voler
    local ok_g, held_by = call("PED::GET_PED_IS_BEING_GRAPPLED", "h->b", ped)
    if ok_g and held_by == true and clock - (brace.free or -9) > 0.5 then
        brace.free = clock
        local ok_w, who = call("PED::_GET_PED_GRAPPLER", "h->h", ped)
        call("TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", ped, false, false)
        if ok_w and vise.native.handle_valid(who) then
            local p = place(who)
            if p ~= nil then
                local away = unit({ p[1] - body[1], p[2] - body[2], 0 })
                throw(who, true, { away[1] * 18, away[2] * 18, 6 }, 0)
            end
        end
        sound("metal_hit_1", 0.8)
        vise.log("ironman: prise repoussee")
    end
    if brace.still > 0 then
        if brace.still - dt <= 0 then
            brace_off(ped)
        else
            brace.still -= dt
        end
    end
    for i = #crashes, 1, -1 do
        local c = crashes[i]
        c.t += dt
        if c.t > 0.07 then
            table.remove(crashes, i)
            if vise.native.handle_valid(c.h) then
                local v = c.v
                call("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", c.h, -v[1] * 0.14, -v[2] * 0.14, math.min(4.5, c.speed * 0.14))
                wreck(c.h, c.at, math.clamp(c.speed / 45, 0.2, 0.55))
            end
        end
    end
    cars_t -= dt
    if cars_t <= 0 then
        cars_t = 0.2
        cars = around("PED::GET_PED_NEARBY_VEHICLES", "h,buf->", ped)
        for h, at in crashed do
            if clock - at > 2 then
                crashed[h] = nil
            end
        end
    end
    for _, h in cars do
        if crashed[h] ~= nil then
            continue
        end
        local p = place(h)
        if p == nil then
            continue
        end
        local rel = add(body, p, -1)
        if length(rel) > 16 then
            continue
        end
        local ok, vx, vy, vz = call("ENTITY::GET_ENTITY_VELOCITY", "h,i32->v3", h, -1)
        if not ok or type(vx) ~= "number" then
            continue
        end
        local sp = math.sqrt(vx * vx + vy * vy)
        if sp < 3.5 or rel[1] * vx + rel[2] * vy <= 0 then
            continue
        end
        local ok2, ox, oy, oz = call("ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS", "h,v3->v3", h, body[1], body[2], body[3])
        if not ok2 or type(ox) ~= "number" or math.abs(ox) > 1.35 or math.abs(oz) > 2.5 then
            continue
        end
        local room = math.abs(oy) - 2.45
        if room < sp * 0.09 + 0.25 then
            crashed[h] = clock
            call("VEHICLE::_SET_VEHICLE_DEFORMATION_SCALE", "h,f32->", h, 8.0)
            call("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", ped, true)
            local back = unit({ -rel[1], -rel[2], 0 })
            local at = add(add(body, back, 0.9), { 0, 0, 1 }, -0.1)
            brace.still, brace.left, brace.goal = 0.45, 0.8, add(body, back, 4)
            yaw = math.atan2(-back[1], back[2])
            call("ENTITY::SET_ENTITY_HEADING", "h,f32->", ped, yaw % TWO_PI)
            table.insert(crashes, { h = h, t = 0.0 - math.max(0, room) / math.max(sp, 1), v = { vx, vy, vz }, speed = sp, at = at })
            sound("metal_hit_" .. math.random(1, 2), 1.0)
            call("CAMERA::SHAKE_GAMEPLAY_CAM", "i32,f32->", LAND_SHAKE, math.min(0.18, 0.04 + sp / 250))
            vise.log(string.format("ironman: voiture ecrasee contre l'armure a %.0f km/h", sp * 3.6))
        end
    end
end

local function slash_tick(ped: string, dt: number, body: V3)
    slash.t += dt
    if slash.t > 0.20 and not slash.hit then
        slash.hit = true
        local struck = false
        local dir = { -math.sin(yaw), math.cos(yaw), 0 }
        for _, kind in { "P", "V" } do
            local list = if kind == "P" then around("PED::GET_PED_NEARBY_PEDS", "h,buf,i32->", ped, -1) else around("PED::GET_PED_NEARBY_VEHICLES", "h,buf->", ped)
            for _, h in list do
                local p = place(h)
                if p ~= nil then
                    local rel = add(p, body, -1)
                    local d = length(rel)
                    if d < (if kind == "P" then 2.6 else 3.6) and (rel[1] * dir[1] + rel[2] * dir[2]) > -0.2 then
                        struck = true
                        throw(h, kind == "P", { dir[1] * 17, dir[2] * 17, 5.5 }, 200)
                        explode({ p[1], p[2], p[3] + 0.3 }, 0.12, 0.0)
                        burst("ent_amb_electric_sparks_lrg", p, 0.6, 0.25)
                    end
                end
            end
        end
        sound(if struck then "sword_p_hit_" .. math.random(1, 3) else "armor_move_" .. math.random(1, 2), 0.7)
    end
end

-- rayon de poitrine : charge, puis tir continu
local chest_front: V3 = { 0, 1, 0 }
local function reactor(ped: string, body: V3): V3
    if plate ~= nil and vise.native.handle_valid(plate) then
        local k = if HAND_R == 342 then 1.0 else 1.22
        local ok, x, y, z = call("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", plate, 0.095 * k, 0.137 * k, 0.0)
        local ok2, u, v, w = call("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", plate, 0.095 * k, 1.137 * k, 0.0)
        if ok and ok2 and type(x) == "number" and type(u) == "number" and length(add({ x, y, z }, body, -1)) < 3 then
            chest_front = Pose.unit({ u - x, v - y, w - z })
            return { x, y, z }
        end
    end
    -- le haut du torse et la ligne des epaules donnent son orientation exacte
    local c = bone(ped, CHEST, body)
    local lucia = HAND_R == 342
    local top = bone(ped, if lucia then 113 else 115, body)
    local l, r = bone(ped, if lucia then 115 else 117, body), bone(ped, if lucia then 340 else 325, body)
    local up, side = Pose.unit(add(top, c, -1)), Pose.unit(add(r, l, -1))
    chest_front = Pose.unit(Pose.cross(up, side))
    local k = if lucia then 1.0 else 1.22
    return add(add(c, up, if lucia then 0.10 else 0.16), chest_front, 0.115 * k)
end

-- camera du rayon : decalee sur le cote, a hauteur du reacteur, pour voir le rayon quitter la poitrine
local side_cam: number? = nil
local function side_cam_off()
    if side_cam ~= nil then
        call("CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->", false, true, 350, true, false, 0)
        call("CAMERA::SET_CAM_ACTIVE", "i32,b->", side_cam, false)
        call("CAMERA::DESTROY_CAM", "i32,b->", side_cam, false)
        side_cam = nil
    end
end
local function side_cam_tick(ped: string, body: V3, goal: V3)
    local c = bone(ped, CHEST, body)
    local dir = look()
    local right = Pose.unit(Pose.cross(dir, { 0, 0, 1 }))
    local want = add(add(c, dir, -2.6), right, 1.05)
    local stop = probe(ped, c, want)
    local room = length(add(stop, c, -1))
    if room < 1.3 then
        side_cam_off() -- trop pres d'un mur : la camera normale
        return
    end
    want = add(c, unit(add(want, c, -1)), math.min(2.8, room - 0.15))
    local to = add(goal, want, -1)
    if length(to) < 12 then
        to = dir
    end
    to = unit(to)
    local rx, rz = math.asin(math.clamp(to[3], -1, 1)), math.atan2(-to[1], to[2])
    if side_cam == nil then
        local ok_f, fov = call("CAMERA::GET_GAMEPLAY_CAM_FOV", "->f32")
        local ok, id = call("CAMERA::CREATE_CAMERA_WITH_PARAMS", "u32,v3,v3,f32,b,i32->i32", vise.joaat("DEFAULT_SCRIPTED_CAMERA"), want[1], want[2], want[3], rx, 0.0, rz, if ok_f and type(fov) == "number" and fov > 10 then fov else 50.0, true, 2)
        if not ok or type(id) ~= "number" or id <= 0 then
            return
        end
        side_cam = id
        call("CAMERA::SET_CAM_ACTIVE", "i32,b->", id, true)
        call("CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->", true, true, 300, true, false, 0)
    end
    call("CAMERA::SET_CAM_COORD", "i32,v3,b->", side_cam, want[1], want[2], want[3], false)
    call("CAMERA::SET_CAM_ROT", "i32,v3,i32,b->", side_cam, rx, 0.0, rz, 2, false)
end

local function beam_off()
    side_cam_off()
    if beam.state ~= "off" then
        hush(beam.id)
        beam.state, beam.id = "off", nil
        beam_cd = BEAM_WAIT
    end
end
local function beam_tick(ped: string, dt: number, body: V3)
    beam.t += dt
    local from = reactor(ped, body)
    if beam.state ~= "off" then
        side_cam_tick(ped, body, aim(ped, body))
    end
    if beam.state == "charge" then
        light(from, 3 + 5 * beam.t, 40 + 160 * beam.t)
        if beam.t > CHARGE_TIME then
            beam.state, beam.t, beam.step = "fire", 0.0, 0.0
            hush(beam.id)
            beam.id = sound("beam loop", 0.7)
            sound("repulsor chest_" .. math.random(1, 3), 0.9)
            call("CAMERA::SHAKE_GAMEPLAY_CAM", "i32,f32->", LAND_SHAKE, 0.04)
        end
    elseif beam.state == "fire" then
        local goal = aim(ped, body)
        arm.goal = goal
        beam.step -= dt
        energy = math.max(0, energy - 14 * dt)
        if beam.step <= 0 then
            beam.step = 0.13
            hit(from, goal, 0.8, 11, 0.20, WHITE)
        else
            table.insert(rays, { a = from, b = goal, left = 0.05, life = 0.05, w = 11, c = WHITE, chest = true })
        end
        light(from, 9, 220)
        light(goal, 9, 160)
        if beam.t > BEAM_TIME or energy <= 0 then
            beam_off()
        end
    end
end

-- ------------------------------------------------------------ protection, tenue
local function protect(ped: string, yes: boolean)
    call("ENTITY::SET_ENTITY_INVINCIBLE", "h,b->", ped, yes)
    call("PED::SET_PED_CAN_RAGDOLL", "h,b->", ped, not yes)
    call("PED::SET_PED_CAN_RAGDOLL_FROM_PLAYER_IMPACT", "h,b->", ped, not yes)
    call("PED::_SET_PED_RAGDOLL_ON_COLLISION", "h,b->", ped, false)
    call("LAW::_SET_CAN_LAW_ARREST_PED", "h,b->", ped, not yes) -- personne ne peut le menotter
    if yes then
        call("PED::SET_RAGDOLL_BLOCKING_FLAGS", "h,i32->", ped, 0x1FFFFF)
    else
        call("PED::CLEAR_RAGDOLL_BLOCKING_FLAGS", "h,u32->", ped, 0x1FFFFF)
    end
end

local function stop_flight(ped: string?)
    if ped ~= nil and (flying or landing ~= nil) then
        call("ENTITY::SET_ENTITY_ROTATION", "h,v3,i32,b->", ped, 0.0, 0.0, yaw % TWO_PI, ROT_ORDER, true)
        call("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", ped, false)
        call("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", ped, 0.0, 0.0, 0.0)
    end
    landing = nil
    flying = false
    vel = { 0, 0, 0 }
    pitch, roll = 0.0, 0.0
    engine_set(nil, 0)
end

local function take_off_suit()
    if on then
        vise.log("ironman: armure retiree")
        sound("nanoDestroy", 0.7)
    end
    local ped = owner
    if ped ~= nil and vise.native.handle_valid(ped) then
        Fight.drop()
        Fight.let_go(true)
        punch.live, Fight.ease, Fight.rush = false, nil, 0.0
        brace_off(ped)
        stop_flight(ped)
        Pose.off(ped)
        protect(ped, false)
    end
    beam_off()
    engine_set(nil, 0)
    sparks_tick(0, true)
    flames_off()
    flying, on, owner = false, false, nil
    help_left, look_sent, pending = 0.0, "", nil
    arm.l, arm.r = 0, 0
    table.clear(rays)
    table.clear(missiles)
    hud = { rays = {}, trails = {}, glows = {}, speed = 0, height = 0 }
    vise.events.emit("ironman:state", { on = false })
end

local function put_on_suit(ped: string)
    on, owner = true, ped
    guard_t, last_space = 0.0, -10.0
    help_left, tap_left, energy = 16.0, 1.0, 100.0;
    (arm :: any).gun_at = 0
    beam_cd = 0
    pos = place(ped) or pos
    tell("MARK LXXXV", 2.5)
    read_skeleton(ped)
    sound("nanoCreate", 0.8)
    vise.events.emit("ironman:state", { on = true })
    vise.log("ironman: armure activee")
end

-- ------------------------------------------------------------ vol
local function start_flight(ped: string)
    local p = place(ped)
    if p == nil then
        return
    end
    pos = p
    Fight.drop()
    punch.live = false
    brace.still, brace.left = 0, 0
    vel = { 0, 0, LIFT }
    local _, cam = look()
    yaw, pitch, roll, fly_age = cam, 0.0, 0.0, 0.0
    flying = true
    sound("flight startup", 0.8)
    burst("veh_air_downwash_dirt", { p[1], p[2], p[3] - 0.95 }, 1.0, 0.8)
    call("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", ped, true)
    vise.log("ironman: decollage")
end

local function land(ped: string, at: V3, impact: number)
    flying = false
    vel = { 0, 0, 0 }
    roll = 0
    engine_set(nil, 0)
    local hard = impact > 13
    landing = { t = 0.0, hard = hard, dur = if hard then 1.75 else 0.5, ground = at[3], x = at[1], y = at[2], z = at[3] + 1.0, tilt = pitch }
    if hard then
        sound("landing1", 0.9)
        sound("landing stone crack", 0.8)
        call("CAMERA::SHAKE_GAMEPLAY_CAM", "i32,f32->", LAND_SHAKE, math.min(0.35, 0.08 + impact / 300))
        burst("veh_air_downwash_dirt", at, 1.6, 0.7)
        if impact > 45 then
            explode(at, 0.35, 0.05)
        end
    else
        sound("land_" .. math.random(1, 4), 0.6)
    end
    vise.log(string.format("ironman: atterrissage a %.0f km/h", impact * 3.6))
end

-- le corps descend ou monte jusqu'a ce que le pied ou le genou le plus bas touche le sol
local function land_tick(ped: string, dt: number)
    local l = landing
    l.t += dt
    if l.t >= l.dur then
        landing = nil
        pitch = 0
        call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", ped, l.x, l.y, l.ground + 1.0, false, false, false, 0.0)
        call("ENTITY::SET_ENTITY_ROTATION", "h,v3,i32,b->", ped, 0.0, 0.0, yaw % TWO_PI, ROT_ORDER, true)
        call("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", ped, false)
        return
    end
    local goal = 0.0
    if l.hard and l.t < 1.15 then
        goal = -1.10
    elseif not l.hard and l.t < 0.25 then
        goal = -0.18
    end
    pitch += (goal - pitch) * (1 - math.exp(-dt * (if l.t < 0.4 then 16 else 6)))
    local low = math.huge
    for i, index in FEET do
        local ok, _, _, z = call("ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE", "h,i32->v3", ped, index)
        if ok and type(z) == "number" and math.abs(z - l.z) < 2.5 then
            low = math.min(low, z - (if i > 2 then 0.07 else 0.09))
        end
    end
    if low < math.huge then
        -- la mesure saute parfois d'une image : on garde la valeur du milieu des 5 dernieres
        l.offs = l.offs or {}
        table.insert(l.offs, low - l.z)
        if #l.offs > 5 then
            table.remove(l.offs, 1)
        end
        local sorted = table.clone(l.offs)
        table.sort(sorted)
        local want = math.clamp(l.ground - sorted[(#sorted + 1) // 2], l.ground + 0.25, l.ground + 1.1)
        l.z += (want - l.z) * (1 - math.exp(-dt * 20))
    end
    pos = { l.x, l.y, l.z }
    call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", ped, l.x, l.y, l.z, true, true, true, 0.0)
    call("ENTITY::SET_ENTITY_ROTATION", "h,v3,i32,b->", ped, pitch, 0.0, yaw % TWO_PI, ROT_ORDER, true)
end

-- ------------------------------------------------------------ manette (noms Xbox)
local pad: any = { on = false, used = false, lx = 0, ly = 0, both = false, hit = {} }
local function pdown(b: string): boolean
    return pad.on and vise.input.pad_is_down(b) == true
end
local function phit(b: string): boolean
    if not pad.on then
        return false
    end
    if pad.hit[b] == nil then
        pad.hit[b] = vise.input.pad_just_pressed(b) == true
    end
    return pad.hit[b]
end
local function pad_read()
    local ok, yes = pcall(vise.input.pad_connected)
    pad.on = ok and yes == true
    pad.hit = {}
    pad.lx, pad.ly, pad.suit, pad.x = 0, 0, false, false
    if not pad.on then
        pad.used = false
        return
    end
    pad.lx, pad.ly = vise.input.pad_axis("LX"), vise.input.pad_axis("LY")
    if math.abs(pad.lx) + math.abs(pad.ly) > 0.3 or pdown("A") or pdown("LT") or pdown("RT") then
        pad.used = true
    elseif vise.input.is_down("W") or vise.input.is_down("SPACE") then
        pad.used = false
    end
    pad.x = phit("X") -- lu une seule fois : sert au decollage et aux missiles
    -- L3 maintenu + croix gauche : armure (L3 + R3 est pris par Homestead)
    local both = pdown("LS") and pdown("DPAD_LEFT")
    pad.suit = both and not pad.both
    pad.both = both
end

local function held(...: string): boolean
    for _, key in { ... } do
        if vise.input.is_down(key) then
            return true
        end
    end
    return false
end

local was_turbo = false
local function fly(ped: string, dt: number)
    fly_age += dt
    local dir, cam = look()
    local ahead = math.clamp((if held("W", "UP") then 1 else 0) - (if held("S", "DOWN") then 1 else 0) + pad.ly, -1, 1)
    local side = math.clamp((if held("D", "RIGHT") then 1 else 0) - (if held("A", "LEFT") then 1 else 0) + pad.lx, -1, 1)
    local rise = (if held("SPACE") or pdown("A") then 1 else 0) - (if held("CTRL") or pdown("B") then 1 else 0)
    local turbo = held("SHIFT") or pdown("LB")

    local want: V3 = { 0, 0, 0 }
    if ahead ~= 0 or side ~= 0 then
        want = add(want, dir, ahead)
        want = add(want, { math.cos(cam), math.sin(cam), 0 }, side)
        local w = unit(want)
        local top = (if turbo and ahead > 0 then TURBO else SPEED) * math.min(1, math.sqrt(ahead * ahead + side * side))
        want = { w[1] * top, w[2] * top, w[3] * top }
    end
    want[3] += rise * LIFT
    if fly_age < 0.5 then
        want[3] = math.max(want[3], LIFT)
    end
    vel = add(vel, add(want, vel, -1), 1 - math.exp(-dt * (if turbo then 2.2 else 3.5)))

    local speed = length(vel)
    if speed > 0.05 then
        local d = unit(vel)
        local nxt = add(pos, vel, dt)
        -- le corps fait environ 1 m autour de son centre
        local point, blocked = probe(ped, pos, add(nxt, d, 1.2))
        if blocked then
            if vel[3] < -1 and d[3] < -0.2 then
                land(ped, point, speed)
                return
            end
            -- contre un mur : on garde seulement les directions encore libres (elle glisse le long)
            nxt = { pos[1], pos[2], pos[3] }
            for axis = 1, 3 do
                local v = vel[axis]
                local way: V3 = { 0, 0, 0 }
                way[axis] = if v >= 0 then 1 else -1
                local _, wall = probe(ped, nxt, add(nxt, way, math.abs(v) * dt + 1.2))
                if wall then
                    vel[axis] = 0
                else
                    nxt[axis] += v * dt
                end
            end
        elseif vel[3] < 0.5 and fly_age > 0.7 then
            -- le sol sous les pieds, meme en volant presque a plat
            local ground, touch = probe(ped, nxt, { nxt[1], nxt[2], nxt[3] - 1.05 })
            if touch then
                if speed < 12 or vel[3] < -8 then
                    land(ped, ground, speed)
                    return
                end
                nxt[3] = ground[3] + 1.1
                vel[3] = 0
            end
        end
        if probe_broken and vel[3] < 0 then
            local ok, h = call("ENTITY::GET_ENTITY_HEIGHT_ABOVE_GROUND", "h,b->f32", ped, false)
            if ok and type(h) == "number" and h < 1.6 then
                land(ped, { pos[1], pos[2], pos[3] - h }, speed)
                return
            end
        end
        pos = nxt
    end

    -- posture : debout sur place, puis de plus en plus penche, a plat en turbo
    local flat = math.sqrt(vel[1] * vel[1] + vel[2] * vel[2])
    local shooting = arm.l > 0 or arm.r > 0 or beam.state ~= "off" or slash.t < 0.45
    local lean = if flat <= SPEED then 0.85 * flat / SPEED else 0.85 + 0.45 * math.min(1, (flat - SPEED) / (TURBO - SPEED) * 1.6)
    if shooting and flat < SPEED * 1.2 then
        lean *= 0.35
    end
    local climb = math.asin(math.clamp(vel[3] / math.max(speed, 0.1), -1, 1)) * math.clamp(flat / 12, 0, 1)
    local goal = if flat > 6 and not shooting then math.atan2(-vel[1], vel[2]) elseif beam.state ~= "off" then cam - TWIST else cam
    local turn = (goal - yaw + math.pi) % TWO_PI - math.pi
    local soft = 1 - math.exp(-dt * 7)
    yaw += turn * soft
    local sway = 0.030 * math.sin(clock * 2.1) + 0.015 * math.sin(clock * 3.7)
    local arch = if beam.state ~= "off" then 0.05 else 0
    pitch += (climb * 0.85 - lean + sway + arch - pitch) * (1 - math.exp(-dt * 4.5))
    pitch = math.clamp(pitch, -1.50, 1.2)
    roll += (math.clamp(-turn * 1.8, -0.9, 0.9) * math.clamp(flat / 15, 0, 1) + sway * 0.8 - roll) * soft

    local bob = 0.09 * math.sin(clock * 2.0) * math.clamp(1 - speed / 6, 0, 1)
    call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", ped, pos[1], pos[2], pos[3] + bob, true, true, true, 0.0)
    call("ENTITY::SET_ENTITY_ROTATION", "h,v3,i32,b->", ped, pitch, roll, yaw % TWO_PI, ROT_ORDER, true)

    if turbo and ahead > 0 and not was_turbo then
        sound("boost_move_start", 0.8)
    end
    was_turbo = turbo and ahead > 0
    engine_set(if speed > 60 then "engine_fast" elseif speed > 24 then "engine_med" elseif speed > 4 then "engine_slow" else "engine_idle", 0.45)

    hud.speed = speed * 3.6
    hud.flat = flat
    local ok, h = call("ENTITY::GET_ENTITY_HEIGHT_ABOVE_GROUND", "h,b->f32", ped, false)
    if ok and type(h) == "number" and h == h and h >= 0 and h < 9000 then
        hud.height = h
    end
    local ok_l, now_l = call("ENTITY::GET_ENTITY_HEALTH", "h->i32", ped)
    local ok_m, max_l = call("ENTITY::GET_ENTITY_MAX_HEALTH", "h,b->i32", ped, false)
    if ok_l and ok_m and type(now_l) == "number" and type(max_l) == "number" and max_l > 0 then
        hud.life = math.clamp(now_l / max_l, 0, 1)
    end
end

-- choisit la pose du corps a cet instant
local function pose_tick(ped: string, dt: number, body: V3)
    local p: any = nil
    local quick = 9
    if landing ~= nil then
        if landing.t < (if landing.hard then 1.15 else 0.25) then
            p = level(if landing.hard then KNEEL else SOFT, pitch)
            p.nod = if landing.hard then (if landing.t < 0.55 then 0.1 else 1.0) else 0
            quick = 18
        end
    elseif flying then
        local flat = hud.flat or 0
        p = Pose.mix(HOVER, CRUISE, math.clamp(flat / SPEED, 0, 1))
        p = Pose.mix(p, FAST, math.clamp((flat - SPEED) / 40, 0, 1))
        -- les jambes et les bras vivent un peu
        local s = 0.05 * math.sin(clock * 2.3)
        p = Pose.mix(p, Pose.mix(p, CRUISE, 1), math.abs(s))
        p.nod = math.clamp(-pitch * 0.8, -0.4, 1.0)
    end
    local function over(q: any)
        local out = {}
        for k, v in (p or {}) do
            out[k] = v
        end
        for k, v in q do
            out[k] = v
        end
        p = out
    end
    if landing == nil then
        if beam.state ~= "off" then
            over((if flying then BEAM else BEAM_LAND))
            if not flying then
                p.arch = nil
            end
            quick = 11
        elseif slash.t < 0.5 and WEAPONS[weapon].icon == "melee_swords" then
            local s = SLASH[slash.n]
            over(if slash.t < 0.14 then s[1] elseif slash.t < 0.40 then s[2] else s[2])
            quick = if slash.t < 0.14 then 22 else 26
        elseif Fight.grip ~= nil then
            over(Fight.grip_pose(ped, body))
            quick = if Fight.grip.s == "throw" then 40 else 22
        elseif Fight.ease ~= nil then
            over(Fight.ease_pose(dt))
            quick = 16
        elseif punch.live then
            local q, k = Fight.punch_pose(ped, body)
            over(q)
            if flying then
                p.lean = 0
            end
            quick = k
        elseif brace.left > 0 and not flying then
            over(BRACE)
            quick = 26
        elseif missile_pose > 0 then
            over(MISSILE)
            quick = 14
        elseif tap_left > 0 then
            over(TAP)
        elseif WEAPONS[weapon].icon == "repulsor_back" and (arm.r > 0 or arm.l > 0) then
            over(WINGS)
        else
            for _, side in { "l", "r" } do
                if arm[side] > 0 then
                    -- le bras se tend vers la cible, paume ouverte face a elle
                    local from = add(body, { 0, 0, 0.38 }, 1)
                    local d = to_body(unit(add(arm.goal, from, -1)))
                    local up = unit(add({ 0, 0, 1 }, d, -d[3]))
                    local recoil = math.clamp(1 - (clock - ((arm :: any)["shot_" .. side] or -9)) / 0.22, 0, 1) * 0.35
                    local out = if side == "l" then -1 else 1
                    local q: any = {}
                    q["upper_" .. side] = add(add(d, { out, 0, 0 }, 0.10 + recoil * 0.5), { 0, 0, -1 }, recoil * 0.7)
                    q["fore_" .. side] = add(add(d, { out, 0, 0 }, -0.06), { 0, 0, 1 }, recoil * 0.8)
                    local gun = WEAPONS[weapon].icon == "hand_machinegun" or WEAPONS[weapon].icon == "hand_dart" or WEAPONS[weapon].icon == "energyBlasters_x2" or WEAPONS[weapon].icon == "repulsor_backEnergy"
                    q["hand_" .. side] = if gun then d else { up, d }
                    over(q)
                    quick = 20
                end
            end
        end
    end
    Pose.apply(ped, p, dt, quick)
end

-- lumieres et halos : reacteur, paumes, bottes
local HAND_FIRE = { { 0.03, 0.40 }, { 0.14, 0.34 }, { 0.26, 0.24 } }
local TRAIL_FIRE = { { -0.02, 0.55 }, { 0.15, 0.70 }, { 0.33, 0.80 }, { 0.75, 0.80 }, { 1.05, 0.70 } }
local FOOT_FIRE = { { 0.06, 0.62 }, { 0.24, 0.52 }, { 0.42, 0.38 }, { 0.60, 0.26 } }
local function glow_tick(ped: string, body: V3)
    local list = {}
    local ok, cx, cy, cz = call("CAMERA::GET_FINAL_RENDERED_CAM_COORD", "->v3")
    if not ok or type(cx) ~= "number" then
        hud.glows = list
        return
    end
    local eye = { cx, cy, cz }
    local middle = bone(ped, CHEST, body)
    local trunk, trunk_far = to_screen(middle), length(add(eye, middle, -1))
    local function glow(p: V3, size: number, a: number, kind: string, c: V3, back: V3?)
        local d = add(eye, p, -1)
        local far = length(d)
        if back ~= nil then
            local f = Pose.dot(unit(d), back)
            if f < 0.05 then
                return
            end
            a *= math.clamp(f * 1.6, 0, 1)
        end
        local s = to_screen(p)
        if back == nil and s ~= nil and trunk ~= nil and far > trunk_far + 0.02 then
            local dx = math.abs(s[1] - trunk[1]) * 1.78 * far
            local dy = (s[2] - trunk[2]) * far
            if dx < 0.17 and dy > -0.45 and dy < 0.75 then
                return
            end
        end
        if s ~= nil and far < 80 then
            table.insert(list, { s[1], s[2], size / math.max(far, 0.6), a, kind, c })
        end
    end
    local r = reactor(ped, body)
    local front = chest_front
    local boost = if beam.state == "charge" then 1 + beam.t * 5 elseif beam.state == "fire" then 6 + math.random() else 1
    glow(r, 0.17 * boost, if beam.state == "off" then 0.45 else 1, "glow", WHITE, front)
    if beam.state ~= "off" then
        glow(r, 0.55 * boost, 0.7, "star", WHITE, front)
    end
    if boost > 1 then
        light(add(r, front, 0.10), 1.2, 3 * boost)
    end
    local icon = WEAPONS[weapon].icon
    -- foyers des canons : ils se chargent avant de tirer
    local hot = if pending ~= nil then math.clamp(pending.t / pending.need, 0, 1) elseif clock - ((arm :: any).shot_l or -9) < 0.4 then 1 else 0
    if icon == "repulsor_back" then
        for _, p in back_points(body) do
            glow(p, 0.05 + 0.37 * hot, 0.40 + 0.60 * hot, "glow", WHITE, front)
            if hot > 0 then
                light(p, 1.6, 8 * hot)
            end
        end
    end
    local cannon = if icon == "energyBlasters_x2" then "eb" elseif icon == "repulsor_backEnergy" then "be" else nil
    for _, left in { true, false } do
        local side = if left then "l" else "r"
        local h = bone(ped, if left then HAND_L else HAND_R, body)
        if cannon ~= nil then
            local p = if hot > 0 then muzzle(cannon, left, body) else nil
            if p ~= nil then
                local k = if cannon == "be" then 1.5 else 1.0
                glow(p, 0.55 * k * hot, 1, "glow", WHITE)
                glow(p, 0.20 * k * hot, 1, "core", { 1, 1, 1 })
                light(p, 3, 60 * k * hot)
            end
        elseif icon == "repulsor_back" then
            -- les mains restent eteintes
        elseif arm[side] > 0 and pending ~= nil or clock - ((arm :: any)["shot_" .. side] or -9) < 0.25 then
            local p = palm(ped, left, body)
            local k = if pending ~= nil then math.clamp(pending.t / 0.16, 0, 1) else 1
            local gun = WEAPONS[weapon].icon == "hand_machinegun"
            if gun then
                -- flamme de bouche : petite, doree, qui tremble
                local f = 0.6 + 0.6 * math.random()
                glow(p, 0.20 * f, 0.9, "glow", GOLD)
                light(p, 2, 14 * f, true)
            else
                glow(p, 0.55 * k, 1, "glow", WHITE)
                glow(p, 0.22 * k, 1, "core", { 1, 1, 1 })
                light(p, 3, 60 * k)
            end
        elseif flying and beam.state == "off" then
            local flick = 0.85 + 0.3 * math.random()
            light(h, 1.6, 2.5 * flick, true)
        end
    end
    if flying then
        -- lumiere des flammes des bottes, bien plus forte en turbo
        local fast = math.clamp(length(vel) / TURBO, 0, 1)
        for i = 1, 2 do
            local f, knee = bone(ped, FEET[i], body), bone(ped, FEET[i + 2], body)
            local d = unit(add(f, knee, -1))
            local flick = 0.85 + 0.3 * math.random()
            light(add(f, d, 0.3), 1.9, (4 + 6 * fast) * flick, true)
        end
    end
    if flames_ped ~= ped then
        flames_off()
        flames_ped = ped
    end
    local fast = math.clamp(length(vel) / TURBO, 0, 1)
    local push = 0.9 + 0.2 * math.random()
    for _, left in { true, false } do
        local side = if left then "l" else "r"
        local busy = arm[side] > 0 or beam.state ~= "off"
        local z = if left then 0.03 else -0.045
        local down = if left then 1 else -1
        flame(parts["hand_" .. side], "h" .. side, flying and not busy, { 0.06, -0.013, z }, { 0, 0, down }, { -1.5708 * down, 0, 0 }, 0.06, HAND_FIRE, push * (1 + 0.8 * fast), 0.35)
        flame(parts["shin_" .. side], "f" .. side, flying or Fight.dash == true, { 0.47, 0.0, 0.0 }, { 1, 0, 0 }, { 0, 0, 1.5708 }, 0.11, FOOT_FIRE, push * (1 - 0.3 * fast), 0.4 + 0.2 * fast)
        -- en vitesse le feu reste derriere : une deuxieme trainee le garde plein
        flame(parts["shin_" .. side], "x" .. side, flying and fast > 0.3, { 0.47, 0.0, 0.0 }, { 1, 0, 0 }, { 0, 0, 1.5708 }, 0.11, TRAIL_FIRE, push * 0.6, 0.4)
    end
    hud.glows = list

end

-- ------------------------------------------------------------ dessin prepare ici, trace plus bas
-- distance entre deux segments (le regard et une partie du corps)
local function between(p1: V3, q1: V3, p2: V3, q2: V3): number
    local d1, d2, r = add(q1, p1, -1), add(q2, p2, -1), add(p1, p2, -1)
    local a, e, f = Pose.dot(d1, d1), Pose.dot(d2, d2), Pose.dot(d2, r)
    local c, b = Pose.dot(d1, r), Pose.dot(d1, d2)
    local den = a * e - b * b
    local s = if den > 1e-6 then math.clamp((b * f - c * e) / den, 0, 1) else 0
    local t = (b * s + f) / math.max(e, 1e-6)
    if t < 0 then
        t, s = 0, math.clamp(-c / math.max(a, 1e-6), 0, 1)
    elseif t > 1 then
        t, s = 1, math.clamp((b - c) / math.max(a, 1e-6), 0, 1)
    end
    return length(add(add(p1, d1, s), add(p2, d2, t), -1))
end
-- vu de dos, le corps cache le debut du rayon de poitrine : on ne trace que ce qui depasse
local function clear_start(ped: string, eye: V3, from: V3, goal: V3): V3
    local lucia = HAND_R == 342
    local function b(l: number, j: number): V3
        return bone(ped, if lucia then l else j, pos)
    end
    local body = {
        { b(1, 1), b(111, 112), 0.13 }, { b(111, 112), b(113, 115), 0.13 }, { b(113, 115), b(220, 218), 0.12 },
        { b(115, 117), b(116, 118), 0.09 }, { b(340, 325), b(341, 326), 0.09 },
        { b(116, 118), b(HAND_L, HAND_L), 0.07 }, { b(341, 326), b(HAND_R, HAND_R), 0.07 },
    }
    local dir = unit(add(goal, from, -1))
    local reach = math.min(6, length(add(goal, from, -1)))
    local last = 0.0
    local step = 0.06
    while step < reach do
        local p = add(from, dir, step)
        for _, c in body :: { any } do
            if between(eye, p, c[1], c[2]) < c[3] then
                last = step
                break
            end
        end
        step += math.max(0.06, step * 0.12)
    end
    return if last > 0 then add(from, dir, last) else from
end

local function project(ped: string?)
    local lines, trails = {}, {}
    local _, cx, cy, cz = call("CAMERA::GET_FINAL_RENDERED_CAM_COORD", "->v3")
    local eye = if type(cx) == "number" then { cx, cy, cz } else pos
    for _, r in rays do
        if r.chest and ped ~= nil then
            r.a = clear_start(ped, eye, reactor(ped, pos), r.b)
        end
        local a, b = to_screen(r.a), to_screen(r.b)
        if a ~= nil and b ~= nil then
            local near = math.clamp(4 / math.max(1, length(add(r.a, eye, -1))), 0.25, 1.6)
            table.insert(lines, { a[1], a[2], b[1], b[2], r.left / r.life, r.w * near, r.c, r.chest })
        end
    end
    for _, m in missiles do
        local last = to_screen(m.p)
        if last ~= nil then
            local far = math.max(3, length(add(m.p, eye, -1)))
            table.insert(hud.glows, { last[1], last[2], (if m.big then 1.6 else 0.9) / far, 1, "glow", GOLD })
        end
        for i, p in m.trail do
            local s = to_screen(p)
            if s ~= nil and last ~= nil then
                table.insert(trails, { last[1], last[2], s[1], s[2], 1 - i / 10 })
            end
            last = s
        end
    end
    hud.rays, hud.trails = lines, trails
end

-- ------------------------------------------------------------ boucle
vise.on_tick(function(raw: number)
    local dt = math.clamp(raw, 0.001, 0.1)
    clock += dt
    message_left = math.max(0, message_left - dt)
    help_left = math.max(0, help_left - dt)
    wheel_left = math.max(0, wheel_left - dt)
    if not vise.native.available() then
        return
    end
    if clock - lang_at > 3 then
        lang_at = clock
        local ok, id = call("LOCALIZATION::GET_CURRENT_LANGUAGE", "->i32")
        if ok then
            -- The game gives the hash of the language's short name.
            local lang = (tonumber(id) or 0) % 4294967296
            DE = lang == 2 or lang == vise.joaat("de") % 4294967296 or lang == vise.joaat("de-de") % 4294967296
        end
    end
    pad_read()
    local toggle = mod_on and (vise.input.just_pressed(KEY) or pad.suit)
    if not on and not toggle then
        return
    end
    local ped = player()
    if ped == nil then
        if on then
            take_off_suit()
        end
        return
    end
    if toggle then
        if not on then
            if thor_on then
                tell(T("TAKE THOR OFF FIRST", "ERST THOR AUSZIEHEN"), 2)
            else
                put_on_suit(ped)
            end
        elseif flying then
            tell(T("LAND FIRST (CTRL / CIRCLE)", "ERST LANDEN (STRG / KREIS)"), 2)
        else
            take_off_suit()
            tell(T("SUIT OFF", "ANZUG AUS"), 1.5)
        end
        return
    end
    local ok_dead, dead = call("ENTITY::IS_ENTITY_DEAD", "h,b->b", ped, false)
    if ped ~= owner or thor_on or not mod_on or (ok_dead and dead == true) then
        take_off_suit()
        return
    end

    guard_t -= dt
    if guard_t <= 0 then
        guard_t = 0.5
        Fight.let_go()
        protect(ped, true)
    end
    for _, k in { "l", "r" } do
        arm[k] = math.max(0, arm[k] - dt)
    end
    fire_cd = math.max(0, fire_cd - dt)
    beam_cd = math.max(0, beam_cd - dt)
    missile_cd = math.max(0, missile_cd - dt)
    jericho_cd = math.max(0, jericho_cd - dt)
    tap_left = math.max(0, tap_left - dt)
    missile_pose = math.max(0, missile_pose - dt)
    energy = math.min(100, energy + 5 * dt)
    if energy < 12 and clock - low_told > 12 then
        low_told = clock
        sound("lowEnergy", 0.6)
    end
    sparks_tick(dt)
    for i = #rays, 1, -1 do
        rays[i].left -= dt
        if rays[i].left <= 0 then
            table.remove(rays, i)
        end
    end

    local ok_foot, foot = call("PED::IS_PED_ON_FOOT", "h->b", ped)
    local space_hit = vise.input.just_pressed("SPACE") or pad.x
    space_held = if vise.input.is_down("SPACE") or (pdown("X") and not pdown("LT")) then space_held + dt else 0.0
    if not flying and landing == nil and (not ok_foot or foot ~= true) then
        beam_off()
        flames_off()
        brace_off(ped)
        Fight.drop()
        punch.live = false
        Pose.apply(ped, nil, dt)
        missiles_tick(ped, dt)
        hud.glows = {}
        project(ped)
        return
    end

    glow_tick(ped, if flying then pos else (place(ped) or pos))
    if landing ~= nil then
        land_tick(ped, dt)
    elseif flying then
        fly(ped, dt)
    else
        hud.speed, hud.height, hud.flat = 0, 0, 0
        pos = place(ped) or pos
        local ok_h, h = call("ENTITY::GET_ENTITY_HEADING", "h->f32", ped)
        if ok_h and type(h) == "number" then
            yaw = h
        end
        if space_held > 0.6 then
            start_flight(ped)
        elseif space_hit then
            if clock - last_space < 0.6 then
                last_space = -10
                start_flight(ped)
            else
                last_space = clock
            end
        end
    end

    if flying or landing ~= nil or (no_duck > 0 and (vise.input.is_down("CTRL") or pdown("B"))) then
        no_duck = 1.0
    end
    no_duck -= dt
    if no_duck > 0 then
        for _, control in DUCK do
            call("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, control, false)
        end
    end
    if flying or landing ~= nil then
        for _, control in AIR do
            call("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, control, false)
        end
    end
    local w = WEAPONS[weapon]
    local swords = w.icon == "melee_swords"
    local giant = w.icon == "melee_desthands"
    aiming = vise.input.is_down("RMB") or pdown("LT")
    local armed = landing == nil and (flying or swords or aiming)
    local free = flying or pdown("LT") -- a pied, les boutons d'arme demandent de viser
    -- dans l'armure, les coups du jeu sont remplaces par ceux d'Iron Man
    if pad.used and not flying and landing == nil then
        for i = 1, 5 do
            call("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, DUCK[i], false)
        end
        -- TRIANGLE sert au rayon : il ne fait plus monter en voiture
        for _, control in Fight.ENTER do
            call("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, control, false)
        end
    end
    do
        for _, control in BLOCKED do
            call("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, control, false)
        end
    end
    if vise.input.just_pressed("B") or (phit("RB") and free) then
        weapon = weapon % #WEAPONS + 1
        pending, arm.l, arm.r = nil, 0, 0
        sound("weapon startup", 0.5)
        w = WEAPONS[weapon]
        wheel_left = 1.4
    end
    local body = if flying or landing ~= nil then pos else place(ped)
    if body ~= nil and landing == nil then
        local firing = vise.input.is_down("LMB") or pdown("RT")
        -- au sol, le corps se tourne vers la cible pendant le tir
        if not flying and (beam.state ~= "off" or arm.l > 0 or arm.r > 0) then
            local _, cam = look()
            if beam.state ~= "off" then
                cam -= TWIST
            end
            yaw = cam
            call("ENTITY::SET_ENTITY_HEADING", "h,f32->", ped, cam % TWO_PI)
        end
        local unaimed = not flying and not aiming and beam.state == "off"
        local grab = unaimed and (vise.input.just_pressed("E") or phit("RT"))
        if beam_cd <= 0 and beam.state == "off" and energy > 10 and (vise.input.just_pressed("MMB") or vise.input.just_pressed("G") or phit("Y")) then
            Fight.drop() -- s'il tenait quelqu'un, il le lache et tire
            punch.live, Fight.ease = false, nil
            beam.state, beam.t = "charge", 0.0
            beam.id = sound("energyBeam_chargeStep_4", 0.8)
            arm.l, arm.r, pending = 0, 0, nil
        end
        if beam.state ~= "off" then
            beam_tick(ped, dt, body)
        elseif Fight.grip ~= nil then
            -- il tient quelqu'un : ROND / clic gauche le jette, R2 / E le repose
            pending, arm.l, arm.r = nil, 0, 0
            if Fight.grip.s == "hold" then
                if phit("B") or vise.input.just_pressed("LMB") then
                    Fight.hurl(ped)
                elseif grab and Fight.grip.t > 0.4 then
                    Fight.drop()
                end
            end
        elseif grab and pending == nil and (not punch.live or punch.after > 0.15) then
            punch.live, Fight.ease = false, nil
            Fight.seize(ped, body)
        elseif pending == nil and (giant or not armed or (not flying and phit("B") and not pdown("LT"))) then
            -- coups de poing : clic gauche sans viser, B / ROND a la manette
            local go = vise.input.just_pressed("LMB") or (flying and phit("RT")) or (not flying and phit("B")) or vise.input.is_down("LMB")
            if punch.live and ((punch.t > 0.10 and (phit("B") or vise.input.just_pressed("LMB"))) or (go and punch.after > 0.20)) then
                punch.queue = true -- le coup suivant s'enchaine sans temps mort
            end
            if (go and not punch.live and fire_cd <= 0) or (punch.live and punch.queue and punch.after > 0.24) then
                fire_cd = 0.12
                pending, arm.l, arm.r, Fight.ease = nil, 0, 0, nil
                punch_start(ped, body, giant)
            end
        elseif armed and swords then
            if firing and fire_cd <= 0 then
                fire_cd = w.wait
                slash.n, slash.t, slash.hit = slash.n % #SLASH + 1, 0.0, false
            end
        elseif pending ~= nil then
            arm.goal = aim(ped, body)
            pending.t += dt
            if pending.t >= pending.need then
                fire(ped, body)
                for _, side in { "l", "r" } do
                    if pending.both or (side == "l") == pending.left then
                        (arm :: any)["shot_" .. side] = clock
                    end
                end
                pending = nil
            end
        elseif armed and firing and fire_cd <= 0 and energy >= w.cost then
            fire_cd = w.wait
            local both = w.icon == "repulsor_hands_b" or w.icon == "energyBlasters_x2" or w.icon == "repulsor_back" or w.icon == "repulsor_backEnergy"
            local left = false
            if w.icon == "repulsor_hands_r" or w.icon == "hand_machinegun" then
                arm.left = not arm.left
                left = arm.left
            end
            local up = if both then math.min(arm.l, arm.r) else (if left then arm.l else arm.r)
            pending = { left = left, both = both, t = 0.0, need = if up > 0.1 then 0.05 else 0.20 }
            if w.icon == "energyBlasters_x2" then
                pending.need = 0.45
                sound("energyBeam_chargeStep_2", 0.7)
            elseif w.icon == "repulsor_back" then
                pending.need = 0.50
                sound("bb_charge", 0.8)
            elseif w.icon == "repulsor_backEnergy" then
                pending.need = 0.75
                sound("energyBeam_chargeStep_3", 0.8)
            elseif w.icon ~= "hand_machinegun" and w.icon ~= "hand_dart" then
                sound("repulsor_start_" .. math.random(1, 3), 0.5)
            end
            if both or left then
                arm.l = 1.3
            end
            if both or not left then
                arm.r = 1.3
            end
        end
        if arm.l > 0 or arm.r > 0 then
            arm.goal = aim(ped, body)
        end
        if (armed or flying) and missile_cd <= 0 and (vise.input.just_pressed("R") or (pad.x and (pdown("LT") or (flying and fly_age > 0.5)))) then
            missile_cd = MISSILE_WAIT
            salvo(ped, body, false)
        end
        if jericho_cd <= 0 and (vise.input.just_pressed("J") or (phit("DPAD_DOWN") and free)) then
            jericho_cd = 7.0
            salvo(ped, body, true)
        end
        slash_tick(ped, dt, body)
        punch_tick(ped, dt, body)
        if Fight.want ~= nil then
            Fight.want -= dt
            if Fight.want <= 0 then
                Fight.want = nil
                tell(T("NOBODY IN REACH", "NIEMAND IN REICHWEITE"), 0.8)
            elseif Fight.grip == nil and not flying then
                Fight.seize(ped, body)
            end
        end
        Fight.grip_tick(ped, dt, body)
        Fight.dash = not flying and Fight.rush > 0.35
        -- pendant l'elan, le stick ne tire pas le corps dans un autre sens
        if not flying and ((punch.live and punch.goal ~= nil and punch.after < 0.12) or (Fight.grip ~= nil and Fight.grip.s ~= "hold")) then
            for _, control in Fight.MOVE do
                call("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, control, false)
            end
        end
        if not flying then
            cars_tick(ped, dt, body)
        end
    end
    thrown_tick(dt)
    if body ~= nil then
        pose_tick(ped, dt, body)
    end
    missiles_tick(ped, dt)
    project(ped)
    say_look()
end)

-- ------------------------------------------------------------ autres mods
vise.events.on("thor:state", function(p: any)
    thor_on = type(p) == "table" and p.on == true
end)
local function hello()
    vise.events.emit("modswitch:hello", { id = "ironman", name = "Iron Man", keys = T("HOME = suit", "POS1 = Anzug") })
end
vise.events.on("modswitch:ping", hello)
vise.events.on("modswitch:set", function(p: any)
    if type(p) == "table" and p.id == "ironman" and type(p.on) == "boolean" then
        mod_on = p.on
    end
end)
vise.events.on("ironman:ask", function()
    look_sent = ""
    vise.events.emit("ironman:state", { on = on })
end)
hello()
vise.on_unload(take_off_suit)

-- ------------------------------------------------------------ affichage : les images du HUD d'origine
local HELP = {
    { "Hold SPACE (or 2x): take off", "LEERTASTE halten (oder 2x): abheben" },
    { "WASD: fly    SHIFT: turbo", "WASD: fliegen    SHIFT: Turbo" },
    { "SPACE / CTRL: up / down, land", "LEERTASTE / STRG: hoch / runter, landen" },
    { "RIGHT MOUSE: aim    LEFT: shoot", "RECHTE MAUSTASTE: zielen    LINKE: schiessen" },
    { "LEFT without aiming: punch", "LINKE ohne Zielen: zuschlagen" },
    { "E: grab someone, then LEFT: throw", "E: jemanden packen, dann LINKE: werfen" },
    { "B: change weapon", "B: Waffe wechseln" },
    { "G or WHEEL: chest laser", "G oder MAUSRAD: Brustlaser" },
    { "R: missiles    J: Jericho", "R: Raketen    J: Jericho" },
    { "HOME: take the suit off", "POS1: Anzug ausziehen" },
}
local HELP_PAD = {
    { "Hold SQUARE: take off", "QUADRAT halten: abheben" },
    { "LEFT STICK: fly    L1: turbo", "LINKER STICK: fliegen    L1: Turbo" },
    { "CROSS: up    CIRCLE: down, land", "KREUZ: hoch    KREIS: runter, landen" },
    { "L2: aim    R2: shoot", "L2: zielen    R2: schiessen" },
    { "CIRCLE on the ground: punch", "KREIS am Boden: zuschlagen" },
    { "R2 on the ground: grab, then CIRCLE: throw", "R2 am Boden: packen, dann KREIS: werfen" },
    { "L2 + R1: change weapon (in flight just R1)", "L2 + R1: Waffe wechseln (im Flug nur R1)" },
    { "TRIANGLE: chest laser", "DREIECK: Brustlaser" },
    { "L2 + SQUARE: missiles", "L2 + QUADRAT: Raketen" },
    { "L2 + D-PAD DOWN: Jericho", "L2 + STEUERKREUZ RUNTER: Jericho" },
    { "L3 + D-pad left: suit", "L3 + Steuerkreuz links: Anzug" },
}
local UI: any = require("ui_kit")
local MAP: any = require("ironman_hud3_map")
local D = UI.draw
local sheet: any = nil
local function sprite(name: string, x: number, y: number, w: number, h: number, c: any)
    if sheet == nil then
        sheet = D.picture("lib/ironman_hud3.png") or false
        if not sheet then
            vise.log("ironman: images du HUD absentes")
        end
    end
    if sheet then
        D.image(sheet, x, y, w, h, c, MAP[name].u)
    end
end
local function beam_line(x1: number, y1: number, x2: number, y2: number, thick: number, c: any)
    -- le jeu tourne les traits dans l'autre sens et ecrase l'angle au format de l'ecran : on compense
    local mid, half = (y1 + y2) / 2, (y1 - y2) / 2 * D.width() / D.height()
    D.line(x1, mid - half, x2, mid + half, thick, c)
end
local function text(t: string, x: number, y: number, size: number, a: number, align: string?, face: string?)
    if face == nil and size > 17 then
        D.text(t, x + 2, y + 2, { size = size, face = face or "condensed", align = align or "left", color = { 0, 12, 30, a * 0.75 } })
    end
    D.text(t, x, y, { size = size, face = face or "condensed", align = align or "left", color = { 190, 230, 255, a } })
end

UI.hud(function(_dt: number)
    if not on and message_left <= 0 then
        return
    end
    local w, h = D.width(), D.height()
    if message_left > 0 then
        text(message, w / 2, h * 0.17, 34, math.min(1, message_left * 2), "center")
    end
    if not on then
        return
    end
    for _, r in hud.trails do
        beam_line(r[1] * w, r[2] * h, r[3] * w, r[4] * h, 6 * r[5], { 255, 190, 110, 0.45 * r[5] })
        beam_line(r[1] * w, r[2] * h, r[3] * w, r[4] * h, 2.5 * r[5], { 255, 240, 215, 0.9 * r[5] })
    end
    for _, r in hud.rays do
        local x1, y1, x2, y2, a, t, c = r[1] * w, r[2] * h, r[3] * w, r[4] * h, r[5], r[6], r[7]
        local cr, cg, cb = c[1] * 255, c[2] * 255, c[3] * 255
        for i, k in { 6.0, 4.0, 2.6, 1.6 } do
            beam_line(x1, y1, x2, y2, t * k, { cr, cg, cb, a * (0.07 + 0.10 * (i - 1)) })
        end
        beam_line(x1, y1, x2, y2, t * 0.8, { 255, 255, 255, a })
        local s = t * 9
        sprite("glow", x2 - s, y2 - s, s * 2, s * 2, { cr, cg, cb, a })
        if not r[8] then
            sprite("star", x1 - s * 1.2, y1 - s * 1.2, s * 2.4, s * 2.4, { cr, cg, cb, a })
        end
    end
    for _, g in hud.glows do
        local s = g[3] * h
        sprite(g[5], g[1] * w - s / 2, g[2] * h - s / 2, s, s, { g[6][1] * 255, g[6][2] * 255, g[6][3] * 255, g[4] })
    end

    -- HUD "v3" d'origine, place comme dans GTA 5
    local aiming = vise.input.is_down("RMB") or flying or pdown("LT")
    local blue = { 255, 255, 255, 0.9 }
    if aiming then
        sprite("h3_CrossHair", w / 2 - 34, h / 2 - 34, 68, 68, blue)
    end
    local life = hud.life or 1
    -- cadran de droite
    local function dial(n: string)
        local m = MAP[n]
        local b = MAP.h3_HUDRIGHT
        sprite(n, w - 548 + (m.x - b.x) * 0.8, 240 + (m.y - b.y) * 0.8, m.w * 0.8, m.h * 0.8, blue)
    end
    dial("h3_HUDRIGHT")
    if life < 0.35 then
        dial("h3_HUDRIGHT_Damage")
    end
    if flying then
        dial("h3_HUDRIGHT_flight_mode")
    end
    text(string.format("%d", math.floor(hud.speed)), w - 26, 172, 46, 1, "right")
    text("KM/H", w - 26, 222, 18, 0.8, "right")
    -- barres de gauche : vie, energie, altitude
    local m = MAP.h3_HUDLEFT
    local lx, ly = 14, 180
    sprite("h3_HUDLEFT", lx, ly, m.w, m.h, { 255, 255, 255, 0.28 })
    if sheet then
        local head = 74 / m.h
        local function bar(n: number, v: number, c: any)
            v = math.clamp(v, 0, 1)
            local a, b = (n - 1) * 29 / m.w, math.min(1, n * 29 / m.w)
            local top = head + (1 - head) * (1 - v)
            local u = m.u
            local function part(y0: number, y1: number)
                if y1 > y0 then
                    D.image(sheet, lx + a * m.w, ly + y0 * m.h, (b - a) * m.w, (y1 - y0) * m.h, c, { u[1] + (u[3] - u[1]) * a, u[2] + (u[4] - u[2]) * y0, u[1] + (u[3] - u[1]) * b, u[2] + (u[4] - u[2]) * y1 })
                end
            end
            part(0, head)
            part(top, 1)
        end
        local red = { 255, 90, 80, 1 }
        bar(1, life, if life < 0.35 then red else { 255, 255, 255, 1 })
        bar(2, energy / 100, if energy < 15 then red else { 255, 255, 255, 1 })
        bar(3, hud.height / 300, { 255, 255, 255, 1 })
    end
    text(string.format("%d M", math.floor(hud.height)), lx + 64, ly - 28, 20, 0.9)
    -- cadre d'arme, en bas a gauche
    local wp = WEAPONS[weapon]
    local box = MAP.bottom_left_info
    local bx, by = 330, h - 178
    sprite("bottom_left_info", bx, by, box.w, box.h, blue)
    local m2 = MAP[wp.icon]
    local k = 46 / math.max(m2.w, m2.h)
    sprite(wp.icon, bx + box.w * 0.25 - m2.w * k / 2, by + box.h * 0.27 - m2.h * k / 2, m2.w * k, m2.h * k, { 255, 255, 255, 1 })
    text(L(wp.name), bx + 6, by - 28, 20, 0.95)
    -- pouvoirs prets, en bas a droite
    local function ready(x: number, icon: string, key: string, r: number)
        local i = MAP[icon]
        local z = 44 / math.max(i.w, i.h)
        sprite(icon, x - i.w * z / 2, h - 74 - i.h * z / 2, i.w * z, i.h * z, { 255, 255, 255, if r <= 0 then 1 else 0.3 })
        text(key, x, h - 46, 16, if r <= 0 then 0.95 else 0.4, "center")
    end
    ready(w - 250, "repulsor_chest", if pad.used then T("TRIANGLE", "DREIECK") else "G", beam_cd)
    ready(w - 180, "hand_missile", if pad.used then T("SQUARE", "QUADRAT") else "R", missile_cd)
    ready(w - 110, "hand_jericho", if pad.used then T("DOWN", "RUNTER") else "J", jericho_cd)
    -- roue des armes : le reacteur
    if wheel_left > 0 then
        local a = math.min(1, wheel_left * 3)
        local q = MAP.wheel
        sprite("wheel", w / 2 - q.w / 2, h / 2 - q.h / 2, q.w, q.h, { 255, 255, 255, a })
        for i, one in WEAPONS do
            local t = (i - 1) / #WEAPONS * math.pi * 2
            local x, y = w / 2 + math.sin(t) * 283, h / 2 - math.cos(t) * 283
            local im = MAP[one.icon]
            local z = (if i == weapon then 92 else 58) / math.max(im.w, im.h)
            if i == weapon then
                sprite("glow", x - 85, y - 85, 170, 170, { 90, 220, 255, 0.9 * a })
            end
            sprite(one.icon, x - im.w * z / 2, y - im.h * z / 2, im.w * z, im.h * z, { 255, 255, 255, (if i == weapon then 1 else 0.7) * a })
        end
        D.text(L(wp.name), w / 2, h / 2 - 16, { size = 26, face = "condensed", align = "center", color = { 5, 45, 70, a } })
    end

    if help_left > 0 then
        local a = math.min(1, help_left)
        local hx, hy = 140, h * 0.36
        local lines = if pad.used then HELP_PAD else HELP
        D.round_rect(hx, hy, 440, #lines * 27 + 24, 8, { 8, 18, 32, 0.72 * a })
        for i, line in lines do
            text(L(line), hx + 18, hy + 12 + (i - 1) * 27, 18, a, "left", "plain")
        end
    end
end)
vise.on_tick(UI.tick)
vise.log("ironman: pret (touche HOME)")

