-- IRON MAN MARK 85 : l'armure visible (forme et couleurs converties du modele MK85 de nsh3t fait pour GTA 5).
-- Chaque piece suit l'os qu'elle couvre ; le corps d'origine est cache tant que l'armure est complete.

local ATTACH_SIG = "h,h,i32,v3,v3,b,b,b,b,i32->"
-- numeros d'os : Lucia, Jason
-- 4e valeur : quand la piece se montre (rien = toujours) ; "hand"/"fist" : main ouverte ou poing
local PARTS: { { any } } = {
    { "chest", 111, 112 }, { "x1", 111, 112 }, { "spine", 110, 111 }, { "belly", 109, 110 }, { "hips", 1, 1 },
    { "arm_l", 115, 117 }, { "arm_r", 340, 325 }, { "fore_l", 116, 118 }, { "fore_r", 341, 326 },
    { "thigh_l", 2, 2 }, { "thigh_r", 38, 39 }, { "hand_l", 117, 119, "hand" }, { "hand_r", 342, 327, "hand" },
    { "shin_l", 3, 3 }, { "shin_r", 39, 40 }, { "foot_l", 4, 4 }, { "foot_r", 40, 41 },
    { "neck", 113, 115 }, { "helmet", 220, 218 },
    { "x2", 117, 119, "fist" }, { "x3", 342, 327, "fist" }, 
    -- accessoires d'origine de la video : ailes, canon dorsal, canons d'avant-bras, grands canons, poings geants, epees
    { "bw", 111, 112, "wings" }, { "br", 111, 112, "back" }, { "bp", 111, 112, "cannons" },
    { "be_l", 116, 118, "cannons" }, { "be_r", 341, 326, "cannons" }, { "eb_l", 116, 118, "blasters" }, { "eb_r", 341, 326, "blasters" },
    { "dh_l", 116, 118, "giant" }, { "dh_r", 341, 326, "giant" }, { "sw_l", 116, 118, "swords" }, { "sw_r", 341, 326, "swords" },
    { "prop_am_camera_action_01a", 111, 112 }, -- cachee dans le torse : garde les couleurs chargees
}
-- torse de Jason : ses vertebres ne sont pas a la meme hauteur que celles du modele (metres, le long de l'os)
local LIFT: { [string]: number } = { belly = -0.045, spine = 0.033, chest = 0.062, x1 = 0.062, bw = 0.062, br = 0.062, bp = 0.062 }
type Piece = { name: string, bones: { number }, when: string?, models: { any }, model: any, h: string?, asked: number, at: { number }, seen: boolean? }
local pieces: { Piece } = {}
local on, lucia = false, true
local clock, next_ask, check, told = 0.0, 0.0, 0.0, false
local worn: string? = nil
local look: any = {}
local show_at = 0.0 -- debut de l'assemblage

local function call(name: string, sig: string, ...): (boolean, ...any)
    return pcall(vise.native.call, name, sig, ...)
end
local function alive(h: any): boolean
    if type(h) ~= "string" or not vise.native.handle_valid(h) then
        return false
    end
    local ok, yes = call("ENTITY::DOES_ENTITY_EXIST", "h->b", h)
    return ok and yes == true
end
for _, d in PARTS do
    local own = string.sub(d[1], 1, 5) ~= "prop_"
    local small = vise.mm3_64(if own then "mk85_" .. d[1] else d[1])
    local big = if own then vise.mm3_64("mk85j_" .. d[1]) else small
    table.insert(pieces, { name = d[1], bones = { d[2], d[3] }, when = d[4], models = { small, big }, model = small, h = nil, asked = -100, at = { 0, 0, 0 } })
end

local hidden: string? = nil
local function hide(ped: string?, yes: boolean)
    if ped ~= nil and alive(ped) then
        if yes then
            call("ENTITY::SET_ENTITY_ALPHA", "h,i32,b->", ped, 0, false)
        else
            call("ENTITY::RESET_ENTITY_ALPHA", "h->", ped)
        end
    end
    hidden = if yes then ped else nil
end

local function strip()
    if hidden ~= nil then
        hide(hidden, false)
    end
    for _, p in pieces do
        local h = p.h
        p.h, p.asked, p.seen = nil, -100, nil
        if h ~= nil and alive(h) then
            call("ENTITY::DETACH_ENTITY", "h,b,b->", h, false, false)
            call("OBJECT::DELETE_OBJECT", "buf->", buffer.fromstring(h))
        end
    end
    worn, told = nil, false
end

local function taken(h: string): boolean
    for _, p in pieces do
        if p.h == h then
            return true
        end
    end
    return false
end

local function find(p: Piece): string?
    for _, mission in { true, false } do
        local ok, h = call("OBJECT::GET_CLOSEST_OBJECT_OF_TYPE", "v3,f32,u64,u64,b->h", p.at[1], p.at[2], p.at[3], 2.5, p.model, 0, mission)
        if ok and alive(h) and not taken(h) then
            local got, is = call("ENTITY::GET_ENTITY_MODEL", "h->u64", h)
            if got and type(is) == "string" and string.upper(is) == string.upper(tostring(p.model)) then
                return h
            end
        end
    end
    return nil
end

local function gap(ped: string, a: number, b: number): number
    local ok, x, y, z = call("ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE", "h,i32->v3", ped, a)
    local ok2, u, v, w = call("ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE", "h,i32->v3", ped, b)
    if ok and ok2 and type(x) == "number" and type(u) == "number" then
        return math.sqrt((x - u) ^ 2 + (y - v) ^ 2 + (z - w) ^ 2)
    end
    return 0
end

vise.events.on("ironman:state", function(p: any)
    if type(p) == "table" and type(p.on) == "boolean" and p.on ~= on then
        on = p.on
        if not on then
            strip()
        end
    end
end)

vise.on_tick(function(dt: number)
    clock += dt
    if not on or not vise.native.available() then
        return
    end
    local ok, ped = call("PLAYER::PLAYER_PED_ID", "->h")
    if not ok or not alive(ped) then
        return
    end
    if worn ~= ped then
        strip()
        worn = ped
        -- la jambe droite de Lucia commence a l'os 38, celle de Jason a l'os 39
        local thigh, shin = gap(ped, 38, 39), gap(ped, 39, 40)
        lucia = thigh > 0.3 and thigh < 0.5 and shin > 0.3 and shin < 0.5
        for _, p in pieces do
            p.model = p.models[if lucia then 1 else 2]
        end
        check = 0
    end
    check -= dt
    local verify = check <= 0
    if verify then
        check = 0.5
    end
    local ok_c, px, py, pz = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, true)
    if not ok_c or type(px) ~= "number" then
        return
    end
    local have = 0
    for i, p in pieces do
        if p.h ~= nil and verify and not alive(p.h) then
            p.h = nil
        end
        if p.h == nil then
            if clock - p.asked < 4 then
                local h = find(p)
                if h ~= nil then
                    p.h = h
                    call("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", h, false, false, false)
                    check = 0
                    call("ENTITY::SET_ENTITY_VISIBLE", "h,b->", h, false)
                    p.seen = false
                end
            elseif clock >= next_ask and not (i > 1 and pieces[i - 1].name == p.name and pieces[i - 1].h == nil) then
                p.at = { px + ((i - 1) % 4 - 1.5) * 1.2, py + math.floor((i - 1) / 4) * 1.2 - 1.8, pz + 7 }
                local good, queued = call("VISE::_CREATE_OBJECT", "u64,v3,b->i32", p.model, p.at[1], p.at[2], p.at[3], false)
                next_ask = clock + (if good and queued == 0 then 0.6 else 0.05)
                if not (good and queued == 0) then
                    p.asked = clock
                end
            end
        else
            have += 1
        end
        if p.h ~= nil and verify then
            local good, held = call("ENTITY::IS_ENTITY_ATTACHED_TO_ENTITY", "h,h->b", p.h, ped)
            if not (good and held == true) then
                call("ENTITY::ATTACH_ENTITY_TO_ENTITY", ATTACH_SIG, p.h, ped, p.bones[if lucia then 1 else 2], (if lucia then 0.0 else LIFT[p.name] or 0.0), 0.0, 0.0, 0.0, 0.0, 0.0, false, false, false, false, 2)
            end
        end
    end
    -- assemblage : les pieces apparaissent une a une, du reacteur vers le casque
    if have < #pieces then
        show_at = clock + 0.05
    end
    local all = have == #pieces
    for i, p in pieces do
        if p.h ~= nil then
            local w = p.when
            local want = all
            if all and w == nil or w == "hand" or w == "fist" then
                want = all and clock > show_at + 0.055 * math.min(i, 19)
            end
            if w == "hand" then
                want = want and look.fist ~= true
            elseif w == "fist" then
                want = want and look.fist == true
            elseif w ~= nil then
                want = want and look[w] == true
            end
            if want ~= p.seen then
                p.seen = want
                call("ENTITY::SET_ENTITY_VISIBLE", "h,b->", p.h, want)
            end
        end
    end
    if verify then
        local parts = {}
        for _, p in pieces do
            parts[p.name] = p.h
        end
        vise.events.emit("ironman:plate", { parts = parts })
    end
    all = all and clock > show_at + 1.15
    if all and (hidden ~= ped or verify) then
        hide(ped, true)
    elseif have < #pieces and hidden ~= nil then
        hide(ped, false)
    end
    if have == #pieces and not told then
        told = true
        vise.log("ironman_armure: les " .. have .. " pieces MK85 sont posees (" .. (if lucia then "Lucia" else "Jason") .. ")")
    end
end)

vise.events.on("ironman:look", function(p: any)
    if type(p) == "table" then
        look = p
    end
end)

vise.on_unload(strip)
vise.events.emit("ironman:ask", {})
vise.log("ironman_armure: prete")
