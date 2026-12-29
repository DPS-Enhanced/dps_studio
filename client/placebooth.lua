-- CLIENT (admin). The place booth: pictures of the game's own closed rooms from inside, and of the
-- street door of every place from outside. Both lists come from dps_housing. A room is switched on, the
-- camera goes to its biggest areas and takes the views with the most to see. By day, in the room's own light.
-- The server files them with the shell pictures (server/shellphotos.lua). Backspace stops; the next run
-- carries on.

StudioC = StudioC or {}

local MAX_VIEWS <const> = 2    -- pictures of one room
local FOV <const> = 65.0
local DARK <const> = 95        -- a picture darker than this (0 to 255) is brightened
local PITCH_DARK <const> = 20  -- and one darker than this gets a lamp first
local OUT <const> = 14.0       -- how far the camera stands from a street door, in metres

local ray = StudioC.Ray

local function dirOf(h)
    local r = math.rad(h)
    return vec3(-math.sin(r), math.cos(r), 0.0)
end

local function turned(a, b) return math.abs((a - b + 180.0) % 360.0 - 180.0) end

---How far it is open from `eye` towards heading `h`, up to `max` metres.
local function open(eye, h, max)
    local hit = ray(eye, eye + dirOf(h) * max)
    return hit and #(hit - eye) or max
end

local function roomy(eye)
    for h = 0, 315, 45 do if open(eye, h, 0.4) < 0.4 then return false end end
    return true
end

---A point at eye height over the floor near `c`, with air round it.
---id: the room it has to be in.
local function eyeNear(c, reach, high, id)
    for r = 0.0, math.min(reach, 6.0), 1.5 do
        for h = 0, r == 0.0 and 0 or 315, 45 do
            local p = c + dirOf(h) * r
            -- the size of a room is its box: the floor can be well over the bottom of it, and there can be more than one
            for up = 1.5, math.max(1.5, high - 0.3), 2.0 do
                local floor = ray(p + vec3(0.0, 0.0, up), p + vec3(0.0, 0.0, up - 3.5))
                if floor then
                    local roof = ray(floor + vec3(0.0, 0.0, 0.2), floor + vec3(0.0, 0.0, 2.2))
                    local eye = floor + vec3(0.0, 0.0, roof and math.max(1.0, roof.z - floor.z - 0.4) or 1.7)
                    if GetInteriorAtCoords(eye.x, eye.y, eye.z) == id and roomy(eye) then return eye end
                end
            end
        end
    end
end

---How good a picture from `pos` towards `h` would be: depth and furniture count for it, something right in
---front of the camera and nothing at all to see count against it. Looks along 15 lines over the whole picture.
local function rate(pos, h)
    local sum, near, void, things = 0.0, 0, 0, 0
    for _, tilt in ipairs({ -22.0, -7.0, 8.0 }) do
        local p = math.rad(tilt)
        for side = -28, 28, 14 do
            local hit = ray(pos, pos + (dirOf(h + side) * math.cos(p) + vec3(0.0, 0.0, math.sin(p))) * 30.0)
            local d = hit and #(hit - pos) or 30.0
            if not hit then void = void + 1 end
            if d < 1.5 then near = near + 1 end
            if tilt < 0.0 and d >= 1.8 and pos.z - 1.7 + 0.25 < pos.z + math.sin(p) * d and d < 12.0 then things = things + 1 end
            sum = sum + math.min(d, 12.0)
        end
    end
    return sum / 15 + things * 0.5 - near * 2.0 - void * 1.5
end

---The best view from round `eye` that is not one of `views` again, with its back to the wall.
local function bestView(eye, views, id)
    local far = {}
    for h = 0, 345, 15 do far[h] = open(eye, h, 9.0) end
    local best
    for h = 0, 345, 15 do
        local back = math.min(far[(h + 180) % 360] - 0.6, 8.0)
        local pos = back > 0 and eye - dirOf(h) * back or eye
        local new = GetInteriorAtCoords(pos.x, pos.y, pos.z) == id
        for _, v in ipairs(views) do
            if #(v.pos - pos) < 6.0 and turned(v.h, h) < 80.0 then new = false break end
        end
        if new and roomy(pos) then
            local s = rate(pos, h)
            if not best or s > best.score then best = { pos = pos, h = h + 0.0, ahead = open(pos, h, 25.0), score = s } end
        end
        if h % 60 == 0 then Wait(0) end
    end
    return best
end

---One picture in the light that is there, brightened when it came out dark. Nil for a blank wall.
---@return string? data, boolean? weak true when it is mostly black and soft: another view may be better
local function take(name, view)
    local Stage = StudioC.Stage
    Stage.Lamps(nil)
    Stage.Look(view.pos, view.h, view.pitch or -6.0, view.fov or FOV)
    Stage.Cover(false)
    Wait(500)
    local data, seen = Stage.View(name)
    if not data or not seen then return data end
    if seen.mean < PITCH_DARK then
        local mid = view.pos + dirOf(view.h) * math.min(view.ahead or 6.0, 12.0) * 0.5
        Stage.Lamps({ { x = view.pos.x, y = view.pos.y, z = view.pos.z + 0.4, range = 14.0, power = 1.5 },
            { x = mid.x, y = mid.y, z = mid.z + 0.8, range = 18.0, power = 1.5 } })
    end
    -- Surfaces load soft and sharpen up. Look again until it is no sharper than the look before.
    local looks, best = 1, 0
    repeat
        best = math.max(best, seen.detail or 0)
        Wait(400)
        local d, s = Stage.View(name)
        if not d or not s then break end
        data, seen, looks = d, s, looks + 1
    until (seen.detail or 0) <= best * 1.015 or looks >= 12
    Stage.Lamps(nil)
    print(('[dps-studio] picture %s: sharpness %.2f after %d looks, brightness %d, black %d%%, burnt out %d%%, contrast %d'):format(name, seen.detail or 0, looks, math.floor(seen.mean), math.floor((seen.dark or 0) * 100), math.floor(seen.blown * 100), math.floor(seen.spread)))
    if seen.spread < 3 or seen.spread < 20 and (seen.detail or 0) < 1.0 then
        print(('[dps-studio] picture %s: a blank wall, thrown away'):format(name))
        return nil
    end
    local weak = (seen.dark or 0) > 0.5 and (seen.detail or 0) < 1.8
    return seen.mean < DARK and Stage.Lift(name, data, seen.mean) or data, weak
end

local function save(name, key, data)
    local ok, err = lib.callback.await('dps-studio:shellSave', false, name, tostring(key), data)
    if not ok then print(('[dps-studio] %s picture %s: %s'):format(name, key, tostring(err))) end
    return ok == true
end

local function goTo(at)
    SetEntityCoordsNoOffset(cache.ped, at.x, at.y, at.z, false, false, false)
    RequestCollisionAtCoord(at.x, at.y, at.z)
end

---Puts the admin where the camera will be and waits until the game says which room that is. Nil when it is outside.
local function roomAt(pos, id)
    goTo(pos)
    local t = GetGameTimer() + 2000
    repeat
        Wait(50)
        local key = GetRoomKeyFromEntity(cache.ped)
        if GetInteriorFromEntity(cache.ped) == id and key ~= 0 and key ~= `limbo` then return key end
    until GetGameTimer() > t
    -- the game did not notice: tell it which part of the room this is
    local key = exports.dps_housing:RoomKeyAt(id, pos.x, pos.y, pos.z)
    if not key then return nil end
    ForceRoomForEntity(cache.ped, id, key)
    Wait(100)
    print(('[dps-studio] room %s: told the game it is in part %s, admin now in %s'):format(id, key, GetInteriorFromEntity(cache.ped)))
    return key
end

---Eye height over a floor dps_housing measured, once that floor is there; or nil.
local function eyeOver(f, id, ms)
    local t = GetGameTimer() + ms
    repeat
        local floor = ray(f + vec3(0.0, 0.0, 1.5), f - vec3(0.0, 0.0, 0.5))
        local eye = floor and floor + vec3(0.0, 0.0, 1.7)
        if eye and GetInteriorAtCoords(eye.x, eye.y, eye.z) == id and roomy(eye) then return eye end
        Wait(100)
    until GetGameTimer() > t
end

---Waits until the street round a spot is loaded.
local function streetReady(at)
    local t = GetGameTimer() + 10000
    NewLoadSceneStartSphere(at.x, at.y, at.z, 80.0, 0)
    local loaded
    repeat
        Wait(100)
        loaded = IsNewLoadSceneLoaded()
    until loaded or GetGameTimer() > t
    NewLoadSceneStop()
    return loaded
end

---@return string? why nil when the room has its pictures
local function photoRoom(room)
    local at = vec3(room.x, room.y, room.z)
    if not exports.dps_housing:RoomOn(room.label) then return 'failed' end
    local id = exports.dps_housing:RoomId()
    local ours = id == 0   -- a room of one of our own maps: always on, so the game is asked for its number
    local floors, spots = {}, #room.spots > 0 and room.spots or { { 0.0, 0.0, -1.0, 6.0, 4.0 } }
    for i, f in ipairs(room.floors or {}) do floors[i] = at + vec3(f[1] + 0.0, f[2] + 0.0, f[3] + 0.0) end
    local settledAt
    ---Loads what is round a spot, unless that was done close by. A big room gets a second go.
    local function settle(p)
        if settledAt and #(settledAt - p) < 25.0 then return true end
        settledAt = p
        if ours then return streetReady(p) end
        return exports.dps_housing:RoomSettle(p.x, p.y, p.z) or exports.dps_housing:RoomSettle(p.x, p.y, p.z)
    end
    local first = floors[1] or at + vec3(spots[1][1] + 0.0, spots[1][2] + 0.0, spots[1][3] + 1.0)
    goTo(first + vec3(0.0, 0.0, 1.0))
    if ours then
        local t = GetGameTimer() + 10000
        repeat
            RequestCollisionAtCoord(at.x, at.y, at.z)
            Wait(100)
            id = GetInteriorAtCoords(at.x, at.y, at.z)
        until id ~= 0 and IsInteriorReady(id) and HasCollisionLoadedAroundEntity(cache.ped) or GetGameTimer() > t
        if id == 0 then return 'notready' end
    end
    if not settle(first) then return 'notready' end

    -- Views from the measured floors and the biggest areas; the best of them are taken.
    local views = {}
    local function look(eye)
        for _ = 1, eye and 2 or 0 do
            local v = bestView(eye, views, id)
            if v then views[#views + 1] = v end
        end
    end
    for i, f in ipairs(floors) do look(eyeOver(f, id, i == 1 and 3000 or 500)) end
    for i = 1, math.min(#spots, 3) do
        local s = spots[i]
        -- the boxes of some rooms are nowhere near the room: one with no measured floor at its height is left out
        local real = #floors == 0
        for _, f in ipairs(room.floors or {}) do real = real or f[3] > s[3] - 3.0 and f[3] < s[3] + s[5] + 1.0 end
        if real then look(eyeNear(at + vec3(s[1] + 0.0, s[2] + 0.0, s[3] + 0.0), s[4], s[5], id)) end
    end
    if #views == 0 then print(('[dps-studio] place %s: no floor, %d measured, %d areas, admin in %s, ground loaded %s'):format(room.name, #floors, #spots,
        GetInteriorFromEntity(cache.ped), HasCollisionLoadedAroundEntity(cache.ped))) end
    if #views == 0 then return 'nofloor' end
    -- The first floor is the one people walk in on: a view from up in the beams only when there is no other.
    for _, v in ipairs(views) do
        if floors[1] and v.pos.z - floors[1].z > 5.0 then v.score = v.score - 5.0 end
    end
    table.sort(views, function(a, b) return a.score > b.score end)   -- the best one is the picture people see first
    local done, spare = 0, nil
    for i, v in ipairs(views) do
        if done >= MAX_VIEWS or done > 0 and v.score < views[1].score * 0.5 then break end
        StudioC.Stage.Cover(true)
        local key = roomAt(v.pos, id)
        StudioC.Stage.Room(key and id, key)
        StudioC.Stage.Look(v.pos, v.h, -6.0, FOV)
        local ready = settle(v.pos)
        print(('[dps-studio] place %s: view %d of %d, score %.1f, room %s, admin in %s, camera spot in %s, ready %s, loaded %s'):format(room.name, i, #views, v.score,
            id, GetInteriorFromEntity(cache.ped), GetInteriorAtCoords(v.pos.x, v.pos.y, v.pos.z), IsInteriorReady(id), ready))
        if not key then print(('[dps-studio] place %s: view %d of %d, the game never put it in the room'):format(room.name, i, #views)) end
        local data, weak
        if key then data, weak = take(room.name, v) end
        if weak then
            print(('[dps-studio] place %s: view %d of %d is mostly black, looking for a better one'):format(room.name, i, #views))
            data, spare = nil, spare or data
        end
        if data and save(room.name, done + 1, data) then done = done + 1 end
    end
    if done == 0 and spare and save(room.name, 1, spare) then done = 1 end
    if done == 0 then return 'empty' end
    lib.callback.await('dps-studio:shellDone', false, room.name, done, false)
end

---@return string? why
local function photoFront(front)
    local door = vec3(front.x, front.y, front.z)
    goTo(door + vec3(0.0, 0.0, 1.0))
    local floor
    local t = GetGameTimer() + 10000
    repeat
        Wait(250)
        floor = ray(door + vec3(0.0, 0.0, 1.2), door - vec3(0.0, 0.0, 3.0))
    until floor or GetGameTimer() > t
    if not floor then return 'nofloor' end
    if not streetReady(door) then return 'notready' end
    Wait(1000)

    -- The saved spot can be in the wall: of the spot and four beside it, the one with the most air.
    -- The street is where most of the air is.
    local base, out, most
    for i = 0, 4 do
        local p = vec3(door.x, door.y, floor.z + 1.6)
        if i > 0 then p = p + dirOf(front.h + i * 90.0) * 0.8 end
        local sum, all = vec3(0.0, 0.0, 0.0), 0.0
        for h = 0, 345, 15 do
            local d = open(p, h, OUT)
            sum, all = sum + dirOf(h) * d, all + d
        end
        if not most or all > most then base, out, most = p, sum, all end
    end
    local h = #out > 1.0 and math.deg(math.atan(-out.x, out.y)) or front.h
    local function viewFrom(turn)
        local away = open(base, h + turn, OUT) - 0.5
        if away < 2.0 then return nil end
        local pos = base + dirOf(h + turn) * away
        local up = away * 0.18
        local roof = ray(pos, pos + vec3(0.0, 0.0, up + 0.3))
        if not roof then pos = pos + vec3(0.0, 0.0, up) else up = 0.0 end
        if ray(pos, base) then return nil end   -- something stands between the camera and the door
        return { pos = pos, h = (h + turn + 180.0) % 360.0, pitch = math.deg(math.atan(0.6 - up, away)), fov = 60.0, ahead = away, away = away }
    end
    local views = { viewFrom(0.0) }
    local left, right = viewFrom(42.0), viewFrom(-42.0)
    local side = left and right and (left.away >= right.away and left or right) or left or right
    if side then views[#views + 1] = side end
    if #views == 0 then return 'empty' end
    local done = 0
    for _, v in ipairs(views) do
        local data = take(front.name, v)
        if data and save(front.name, done + 1, data) then done = done + 1 end
    end
    if done == 0 then return 'empty' end
    lib.callback.await('dps-studio:shellDone', false, front.name, done, false)
end

---The rooms and street doors with no pictures yet, and whether any room has been done.
function StudioC.PlaceNeed()
    if GetResourceState('dps_housing') ~= 'started' then return nil end
    local ok, list = pcall(function() return exports.dps_housing:PhotoList() end)
    local r = lib.callback.await('dps-studio:shellPhotos', false)
    if not ok or type(list) ~= 'table' or not r or not r.base then return nil end
    local need = { rooms = {}, fronts = {}, first = true }
    for _, kind in ipairs({ 'rooms', 'fronts' }) do
        for _, p in ipairs(list[kind] or {}) do
            if r.have[p.name] then
                if kind == 'rooms' then need.first = false end
            elseif not r.skip[p.name] then
                p.room = kind == 'rooms'
                local t = need[kind]
                t[#t + 1] = p
            end
        end
    end
    return need
end

function StudioC.PlaceBooth(list)
    local Stage = StudioC.Stage
    if type(list) ~= 'table' or #list == 0 then return end
    if not Stage.Open(false, true) then return end
    Stage.OwnLight()
    local done, skipped, total = 0, 0, #list
    local started = GetGameTimer()
    for i, p in ipairs(list) do
        if Stage.Stopped() then break end
        Stage.Progress(p.room and 'Interior photos' or 'Street door photos', i, total, i > 3 and (GetGameTimer() - started) / (i - 1) or nil)
        print(('[dps-studio] place %s: loading for its pictures'):format(p.name))
        Stage.Room()
        Stage.Cover(true)
        lib.callback.await('dps-studio:shellStart', false, p.name)   -- crash skip: the server knows which one is up
        local ok, why = pcall(p.room and photoRoom or photoFront, p)
        if not ok then print(('[dps-studio] place %s: %s'):format(p.name, tostring(why))) why = 'failed' end
        Stage.Lamps(nil)
        SetEntityCoordsNoOffset(cache.ped, Stage.SPOT.x, Stage.SPOT.y, Stage.SPOT.z - 40.0, false, false, false)
        if p.room then exports.dps_housing:RoomOff() end
        if why then
            skipped = skipped + 1
            lib.callback.await('dps-studio:shellSkip', false, p.name, why)
            print(('[dps-studio] place %s: %s, skipped'):format(p.name, why))
        else
            done = done + 1
        end
        Wait(100)
    end
    lib.callback.await('dps-studio:shellStart', false, false)   -- run over: nothing is up
    local stopped = Stage.Stopped()
    Stage.Close()
    print(('[dps-studio] place booth: %d done, %d skipped, %d asked for'):format(done, skipped, total))
    lib.notify({ type = 'success', description = ('Place photos: %d done%s%s'):format(done,
        skipped > 0 and (', ' .. skipped .. ' skipped') or '', stopped and '. Stopped, it carries on next time.' or '.') })
end
