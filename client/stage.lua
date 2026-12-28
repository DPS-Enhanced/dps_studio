-- CLIENT (admin). The photo stage shared by the furniture booth (client/booth.lua) and the ped
-- booth (client/pedbooth.lua): a spot high over the sea at midday, a camera, a flat pink sheet
-- behind the subject, and the two-shot cut.
--
-- Two things were learned from the vehicle booth (December 2026, GTAV Enhanced) and are built in:
--   * screencapture answers with the frame of the request before. Every picture is asked for
--     twice with the scene held still, and the second answer is used.
--   * sky, cloud and sea move between two shots. The sheet does not, so the cut stays clean.

StudioC = StudioC or {}

local SPOT = vec3(-2650.0, -4650.0, 1250.0)   -- clear sky over the sea, away from the shell preview
local HUD_CLEAR = 900                         -- ms for the HUD and the panel to be gone before the first picture

local Stage = { SPOT = SPOT }
StudioC.Stage = Stage

local on, stopAsked = false, false
local cam, back, backH, wasGod, sheet, lamps, fov, near
local cutWait, lookWait, liftWait
local cover, inRoom = false, nil   -- the screen black while a place loads; the room the camera is in: { interior, room key }
local hour, slips, slipHour = 12, 0, 0   -- the hour the stage holds (nil: none), how often the game was on another one, and which

RegisterNUICallback('stageLookDone', function(d, cb)
    if lookWait and d and d.model == lookWait.model then lookWait.settle(type(d.mean) == 'number' and d or false) end
    cb({ ok = true })
end)

RegisterNUICallback('stageLiftDone', function(d, cb)
    if liftWait and d and d.model == liftWait.model then liftWait.settle(type(d.b64) == 'string' and d.b64 or false) end
    cb({ ok = true })
end)

RegisterNUICallback('stageCutDone', function(d, cb)
    if cutWait and d and d.model == cutWait.model then
        if d.empty == true and d.why then print(('[dps-studio] photo %s: cut found %s'):format(d.model, tostring(d.why))) end
        cutWait.settle(d.empty == true and 'empty' or type(d.b64) == 'string' and d.b64 or false)
    end
    cb({ ok = true })
end)

local function cross(a, b) return vec3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x) end

local function drawSheet()
    local s = sheet
    if not s then return end
    for _, t in ipairs({ { 1, 2, 3 }, { 1, 3, 4 }, { 3, 2, 1 }, { 4, 3, 1 } }) do
        local a, b, c = s[t[1]], s[t[2]], s[t[3]]
        DrawPoly(a.x, a.y, a.z, b.x, b.y, b.z, c.x, c.y, c.z, 255, 0, 255, 255)
    end
end

-- Light from every side, so no side of the subject is left in shadow by the midday sun. Each row
-- is a direction as the camera sees it (right, up, towards the camera) and its share of LIGHT.
local LIGHT = 7.0
local LAMPS = {
    { -0.8, 0.3, 0.9, 1.0 }, { 0.8, 0.3, 0.9, 1.0 },     -- front left, front right
    { -1.0, 0.0, -0.1, 0.7 }, { 1.0, 0.0, -0.1, 0.7 },   -- left, right
    { 0.0, 1.0, 0.1, 0.5 }, { 0.0, -1.0, 0.5, 0.8 },     -- above (the sun does most of it), below
    { -0.6, 0.4, -0.9, 0.7 }, { 0.6, 0.4, -0.9, 0.7 },   -- behind left, behind right
}

local function drawLamps()
    if not lamps then return end
    for _, l in ipairs(lamps) do DrawLightWithRange(l.x, l.y, l.z, 255, 255, 255, l.range, l.power) end
end

-- The weather script sets the clock as well, and a shell flashes between the two hours. It is stopped on
-- the server while shell pictures are taken, and started again after (server/shellphotos.lua).
local WEATHER <const> = 'night_natural_disasters'
local weatherOff = false

local function stopWeather()
    weatherOff = lib.callback.await('dps-studio:weatherOff', false, true) == true
    local t = GetGameTimer() + 5000
    while weatherOff and GetResourceState(WEATHER) == 'started' and GetGameTimer() < t do Wait(50) end
    return weatherOff and GetResourceState(WEATHER) ~= 'started'
end

local function startWeather()
    if not weatherOff then return end
    weatherOff = false
    lib.callback.await('dps-studio:weatherOff', false, false)
end

-- No glow, and the game's eye does not adjust: looking at something dark it opens up, and a lit shell
-- burns out to white (data/timecycle_studio.xml).
local PHOTO_LIGHT <const> = 'dps_photo'
local lightOn = false

local function photoLight(want)
    if want == lightOn then return end
    lightOn = want
    if want then
        SetTimecycleModifier(PHOTO_LIGHT)
        SetTimecycleModifierStrength(1.0)
        print(('[dps-studio] photo light %s is number %d, in use %d'):format(PHOTO_LIGHT, GetTimecycleModifierIndexByName(PHOTO_LIGHT), GetTimecycleModifierIndex()))
    else
        ClearTimecycleModifier()
    end
end

local function restore()
    photoLight(false)
    RenderScriptCams(false, false, 0, true, true)
    if cam then DestroyCam(cam, false); cam = nil end
    DisplayHud(true)
    DisplayRadar(true)
    if hour then NetworkClearClockTimeOverride() end
    ClearWeatherTypePersist()
    SetRainLevel(-1.0)   -- rain follows the weather again
    print(('[dps-studio] photo stage closed: %s, the clock was elsewhere %d times%s'):format(hour and ('held %02d:00'):format(hour) or 'clock left alone', slips,
        slips > 0 and (', last at %02d:00'):format(slipHour) or ''))
    TriggerEvent('qb-weathersync:client:EnableSync', 12)
    startWeather()
end

---The light the place has by itself, in place of the flat photo light.
function Stage.OwnLight() photoLight(false) end

function Stage.Running() return on end
function Stage.Stopped() return stopAsked end

---Sets the stage up: the admin hidden and safe, midday, clear sky, no HUD. False when it is in use.
---`sealed` is for inside a shell: no sun (dps_core) and the clock is left alone. `photos` stops the
---weather script and holds midnight too: the midday sun shines through the walls even with that seal on.
function Stage.Open(sealed, photos)
    if on then return false end
    on, stopAsked, sheet, lamps, cover, inRoom = true, false, nil, nil, false, nil
    if photos and not stopWeather() then
        on = false
        startWeather()
        lib.notify({ type = 'error', description = 'The weather script did not stop, so no shell photos. The game log says more.' })
        print(('[dps-studio] photo: %s is %s, it had to be stopped'):format(WEATHER, GetResourceState(WEATHER)))
        return false
    end
    hour, slips, slipHour = not sealed and 12 or photos and 0 or nil, 0, 0
    StudioC.SetBusy(true)   -- also puts the DPS HUD away (client/panel.lua)
    local ped = cache.ped
    back, backH = GetEntityCoords(ped), GetEntityHeading(ped)
    wasGod = GetPlayerInvincible(cache.playerId) or not GetEntityCanBeDamaged(ped)
    SetEntityInvincible(ped, true)
    FreezeEntityPosition(ped, true)
    SetEntityVisible(ped, false, false)
    SetEntityCollision(ped, false, false)
    SetEntityCoords(ped, SPOT.x, SPOT.y, SPOT.z - 40.0, false, false, false, false)
    if sealed then TriggerEvent('qb-weathersync:client:DisableSync') else TriggerEvent('qb-weathersync:client:DisableSync', 12) end
    photoLight(photos == true)
    DisplayHud(false)
    DisplayRadar(false)
    cam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', SPOT.x, SPOT.y - 5.0, SPOT.z, 0.0, 0.0, 0.0, 40.0, false, 0)
    near = GetCamNearClip(cam)
    SetCamActive(cam, true)
    RenderScriptCams(true, false, 0, true, true)
    CreateThread(function()
        while on do
            HideHudAndRadarThisFrame()
            -- The hour and a clear sky, set again every frame: set once, both drift back mid run.
            local now = GetClockHours()
            if hour and now ~= hour then slips, slipHour = slips + 1, now end
            if hour then NetworkOverrideClockTime(hour, 0, 0) end
            SetWeatherTypeNowPersist(sealed and 'CLEAR' or 'EXTRASUNNY')
            SetRainLevel(0.0)
            if inRoom then ForceRoomForGameViewport(inRoom[1], inRoom[2]) end
            if cover then DrawRect(0.5, 0.5, 1.0, 1.0, 0, 0, 0, 255) end
            drawSheet()
            drawLamps()
            for _, c in ipairs({ 177, 194, 199, 200, 322 }) do DisableControlAction(0, c, true) end   -- Esc never opens the pause menu
            if IsDisabledControlJustPressed(0, 194) or IsDisabledControlJustPressed(0, 177) or IsDisabledControlJustPressed(0, 200) then stopAsked = true end
            Wait(0)
        end
    end)
    Wait(HUD_CLEAR)
    return true
end

---Points the camera at `centre` from `dir`, far enough for `size` metres to fill the height,
---and hangs the sheet behind it, square to the camera and wider than the widest screen.
function Stage.Frame(centre, dir, size, angle, fill)
    fov = angle
    dir = dir / #dir
    local dist = (size / 2) / math.tan(math.rad(fov / 2)) / fill
    local pos = centre + dir * dist
    SetCamCoord(cam, pos.x, pos.y, pos.z)
    PointCamAtCoord(cam, centre.x, centre.y, centre.z)
    SetCamFov(cam, fov)
    local fwd = -dir
    local right = cross(fwd, vec3(0.0, 0.0, 1.0)); right = right / #right
    local up = cross(right, fwd)
    local far = dist + size * 0.75 + 2.0
    local halfH = math.tan(math.rad(fov / 2)) * far * 1.4
    local halfW = halfH * 3.8
    local mid = pos + fwd * far
    sheet = { mid - right * halfW + up * halfH, mid + right * halfW + up * halfH, mid + right * halfW - up * halfH, mid - right * halfW - up * halfH }
    local away = math.max(1.0, size) * 1.1
    lamps = {}
    for i, l in ipairs(LAMPS) do
        local p = centre + (right * l[1] + up * l[2] - fwd * l[3]) * away
        lamps[i] = { x = p.x, y = p.y, z = p.z, range = away * 3.0, power = LIGHT * l[4] }
    end
end

function Stage.Progress(title, i, total, perMs)
    local left = perMs and (' · about %d min left'):format(math.ceil(perMs * (total - i + 1) / 60000)) or ''
    SendNUIMessage({ action = 'keys', title = ('%s · %d of %d%s'):format(title, i, total, left),
        keys = { { 'Backspace', 'stop (it carries on next time)' } } })
end

local function shoot()
    SendNUIMessage({ action = 'keys' })   -- nothing of ours on screen while the picture is taken
    Wait(60)
    local data
    for try = 1, 4 do
        local before = slips
        lib.callback.await('dps-studio:shoot', false)
        Wait(50)
        data = lib.callback.await('dps-studio:shoot', false)
        if hour ~= 0 or slips == before then break end   -- inside a shell a slipped clock lets the sun in: again
        print(('[dps-studio] photo: the clock slipped %d times, try %d'):format(slips - before, try))
        Wait(100)
    end
    return data
end

local function isShot(v) return type(v) == 'string' and v:find('^data:image') ~= nil end

---Takes the subject with and without itself in view and cuts it out.
---`out` is { w, h, quality, whole }: the size of the finished picture. `whole` says the subject is
---one piece, so anything small beside it (a message on screen) is thrown away.
---Returns the picture (base64), 'empty' when the frame held nothing, or false.
function Stage.Picture(model, ent, out)
    local b64 = false
    for try = 1, 2 do   -- a subject can take a moment to be drawn: one more go after a longer wait
        SetEntityVisible(ent, true, false)
        Wait(try == 1 and 600 or 2500)
        local data = shoot()
        SetEntityVisible(ent, false, false)
        Wait(150)
        local bare = shoot()
        if not isShot(data) or not isShot(bare) then return false end
        local p, settled = promise.new(), false
        local function settle(v) if not settled then settled = true; p:resolve(v) end end
        cutWait = { model = model, settle = settle }
        SendNUIMessage({ action = 'stageCut', model = model, data = data, bare = bare, out = out })
        SetTimeout(10000, function() settle(false) end)
        b64 = Citizen.Await(p)
        cutWait = nil
        if b64 ~= 'empty' then break end
    end
    return b64
end

---Puts the camera at `pos`, turned to `heading` and `pitch`, with no sheet behind. `skip` leaves
---out everything nearer than that many metres, which takes a roof off when looking down.
function Stage.Look(pos, heading, pitch, angle, skip)
    sheet = nil
    SetCamCoord(cam, pos.x, pos.y, pos.z)
    SetCamRot(cam, pitch, 0.0, heading, 2)
    SetCamFov(cam, angle)
    SetCamNearClip(cam, skip or near)
end

---Black screen while a place loads. Off again before a picture.
function Stage.Cover(want) cover = want == true end

---Tells the game which room the camera is in: a camera that jumps into a room draws the world outside, or
---half the room, until it knows. No arguments: outside.
function Stage.Room(interior, key) inRoom = interior and key and { interior, key } or nil end

---The lamps for the next picture: { x, y, z, range, power }, or nil for none.
function Stage.Lamps(list) lamps = list end

---The view as it is, not cut out: the picture, and how bright it came out. `around` leaves the
---empty space round the shell out of the count.
---@return string? data the picture (data URI), table? { mean 0-255, spread, blown 0-1 }
function Stage.View(model, around)
    local data = shoot()
    if not isShot(data) then return nil end
    local p, settled = promise.new(), false
    local function settle(v) if not settled then settled = true; p:resolve(v) end end
    lookWait = { model = model, settle = settle }
    SendNUIMessage({ action = 'stageLook', model = model, data = data, around = around == true })
    SetTimeout(6000, function() settle(false) end)
    local seen = Citizen.Await(p)
    lookWait = nil
    return data, seen or nil
end

---A dark picture brightened. mean: how bright it is now (Stage.View). The same picture when that did not work.
function Stage.Lift(model, data, mean)
    local p, settled = promise.new(), false
    local function settle(v) if not settled then settled = true; p:resolve(v) end end
    liftWait = { model = model, settle = settle }
    SendNUIMessage({ action = 'stageLift', model = model, data = data, mean = mean })
    SetTimeout(6000, function() settle(false) end)
    local lit = Citizen.Await(p)
    liftWait = nil
    return isShot(lit) and lit or data
end

---Lets the admin walk about in what stands on the stage, or puts them away again.
function Stage.Walk(walk)
    local ped = cache.ped
    SetEntityCollision(ped, walk, walk)
    FreezeEntityPosition(ped, not walk)
    SetEntityVisible(ped, walk, false)
    RenderScriptCams(not walk, false, 0, true, true)
end

---Puts everything back and the admin where they stood.
function Stage.Close()
    if not on then return end
    on, sheet = false, nil
    SendNUIMessage({ action = 'keys' })
    restore()
    local ped = cache.ped
    SetEntityCollision(ped, true, true)
    RequestCollisionAtCoord(back.x, back.y, back.z)
    SetEntityCoords(ped, back.x, back.y, back.z, false, false, false, false)
    SetEntityHeading(ped, backH)
    SetEntityVisible(ped, true, false)
    local t = GetGameTimer() + 4000
    while not HasCollisionLoadedAroundEntity(ped) and GetGameTimer() < t do Wait(50) end
    FreezeEntityPosition(ped, false)
    if not wasGod then SetEntityInvincible(ped, false) end
    StudioC.SetBusy(false)
end

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() or not on then return end
    on = false
    restore()
    local ped = cache.ped
    SetEntityCoords(ped, back.x, back.y, back.z, false, false, false, false)
    FreezeEntityPosition(ped, false)
    SetEntityVisible(ped, true, false)
    SetEntityCollision(ped, true, true)
    if not wasGod then SetEntityInvincible(ped, false) end
end)
