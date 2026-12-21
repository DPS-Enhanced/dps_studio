-- CLIENT (admin). The vehicle photo booth: one picture of every vehicle the server knows.
-- Each vehicle is set up alone high over the sea at midday, painted one of the showroom colours
-- below (picked from its name, so a vehicle keeps its colour from run to run), framed from the
-- front at the usual sales angle, and taken twice by screencapture: once with the vehicle, once
-- without it. The Studio page keeps only what changed between the two shots and the server files
-- the picture on our own image address. Backspace stops; the next run carries on from the
-- vehicles that still have no picture.

StudioC = StudioC or {}

local SPOT = vec3(-2650.0, -4650.0, 1250.0)   -- clear sky over the sea, the same spot the furniture booth uses
local FOV = 22.0
local HEADING = 0.0

-- Showroom paints. No blues and no pale greys: the cut works on the difference from the sky.
local PAINTS = {
    { 13, 17, 22 },     -- black
    { 172, 20, 24 },    -- red
    { 255, 140, 60 },   -- orange
    { 236, 190, 40 },   -- yellow
    { 34, 96, 52 },     -- green
    { 96, 22, 40 },     -- wine
    { 240, 236, 226 },  -- cream white
    { 70, 46, 28 },     -- brown
    { 150, 152, 150 },  -- silver
    { 60, 62, 66 },     -- graphite
    { 24, 58, 128 },    -- blue (not purple: it is the backdrop sheet's hue and would be cleaned off)
    { 196, 128, 76 },   -- bronze
}

local running, stopAsked = false, false
local backSpot
local cropWait, saveWait

RegisterNUICallback('carCropDone', function(d, cb)
    if cropWait and d and d.model == cropWait.model then
        if d.empty == true and d.why then print(('[dps-studio] vehicle %s: cut found %s'):format(d.model, tostring(d.why))) end
        cropWait.settle(d.empty == true and 'empty' or type(d.b64) == 'string' and d.b64 or false)
    end
    cb({ ok = true })
end)

RegisterNetEvent('dps-studio:carSaved', function(model, ok, err)
    if saveWait and saveWait.model == model then saveWait.settle({ ok = ok == true, err = err }) end
end)

-- screencapture hands back the picture it grabbed on the request before this one (seen on
-- GTAV Enhanced, December 2026: each shot showed the scene as it was at the earlier shot). So
-- every picture is asked for twice with the scene held still, and the second answer is used.
local function shoot()
    SendNUIMessage({ action = 'keys' })   -- nothing of ours on screen while the picture is taken
    Wait(0)
    lib.callback.await('dps-studio:shoot', false, true)
    Wait(50)
    return lib.callback.await('dps-studio:shoot', false, true)
end

local function crop(model, dataUri, bareUri)
    local p, settled = promise.new(), false
    local function settle(v) if not settled then settled = true; p:resolve(v) end end
    cropWait = { model = model, settle = settle }
    SendNUIMessage({ action = 'carCrop', model = model, data = dataUri, bare = bareUri })
    SetTimeout(12000, function() settle(false) end)
    local b64 = Citizen.Await(p)
    cropWait = nil
    return b64
end

-- A full picture is too big for an ordinary event, so it goes as a latent one and the server
-- answers when it has filed it.
local function save(model, b64)
    local p, settled = promise.new(), false
    local function settle(v) if not settled then settled = true; p:resolve(v) end end
    saveWait = { model = model, settle = settle }
    TriggerLatentServerEvent('dps-studio:carSave', 400000, model, b64)
    SetTimeout(30000, function() settle({ ok = false, err = 'no answer from the server in 30 s' }) end)
    local r = Citizen.Await(p)
    saveWait = nil
    return r.ok, r.err
end

local function paintFor(model)
    return PAINTS[(joaat(model) % #PAINTS) + 1]
end

local function dress(veh, model)
    local c = paintFor(model)
    SetVehicleModKit(veh, 0)
    SetVehicleCustomPrimaryColour(veh, c[1], c[2], c[3])
    SetVehicleCustomSecondaryColour(veh, c[1], c[2], c[3])
    SetVehicleExtraColours(veh, 0, 156)
    SetVehicleDirtLevel(veh, 0.0)
    SetVehicleNumberPlateText(veh, 'DPS')
    SetVehicleEngineOn(veh, false, true, true)
    SetVehicleLights(veh, 1)
    SetVehicleDoorsLocked(veh, 2)
end

local pinned    -- the vehicle on the stand: held at SPOT every frame, so it cannot sink while it waits
local backdrop  -- four corners of a flat sheet behind the vehicle, drawn every frame

local function cross(a, b) return vec3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x) end

local function frame(cam, veh, hash)
    local mn, mx = GetModelDimensions(hash)
    local centre = GetOffsetFromEntityInWorldCoords(veh, (mn.x + mx.x) / 2, (mn.y + mx.y) / 2, (mn.z + mx.z) / 2)
    local size = math.max(1.0, #(mx - mn))
    local dist = (size / 2) / math.tan(math.rad(FOV / 2)) / 1.1   -- room to spare: the page crops the shot to the vehicle
    -- a vehicle's nose faces +Y: the camera sits ahead of it, off to one side and a little above
    local dir = vec3(-math.sin(math.rad(38.0)), math.cos(math.rad(38.0)), 0.20)
    dir = dir / #dir
    local pos = centre + dir * dist
    SetCamCoord(cam, pos.x, pos.y, pos.z)
    PointCamAtCoord(cam, centre.x, centre.y, centre.z)
    SetCamFov(cam, FOV)
    -- The sheet: behind the vehicle as the camera sees it, square to the camera and wider than
    -- the widest screen. Sky, cloud and sea move between the two shots; the sheet does not.
    local fwd = -dir
    local right = cross(fwd, vec3(0.0, 0.0, 1.0)); right = right / #right
    local up = cross(right, fwd)
    local far = dist + size * 0.75 + 2.0
    local halfH = math.tan(math.rad(FOV / 2)) * far * 1.4
    local halfW = halfH * 3.8
    local mid = pos + fwd * far
    backdrop = { mid - right * halfW + up * halfH, mid + right * halfW + up * halfH, mid + right * halfW - up * halfH, mid - right * halfW - up * halfH }
end

local function drawBackdrop()
    local b = backdrop
    if not b then return end
    local r, g, bl = 255, 0, 255
    DrawPoly(b[1].x, b[1].y, b[1].z, b[2].x, b[2].y, b[2].z, b[3].x, b[3].y, b[3].z, r, g, bl, 255)
    DrawPoly(b[1].x, b[1].y, b[1].z, b[3].x, b[3].y, b[3].z, b[4].x, b[4].y, b[4].z, r, g, bl, 255)
    DrawPoly(b[3].x, b[3].y, b[3].z, b[2].x, b[2].y, b[2].z, b[1].x, b[1].y, b[1].z, r, g, bl, 255)
    DrawPoly(b[4].x, b[4].y, b[4].z, b[3].x, b[3].y, b[3].z, b[1].x, b[1].y, b[1].z, r, g, bl, 255)
end

---models: list of vehicle model names still without a picture.
function StudioC.CarBooth(models)
    if running or type(models) ~= 'table' or #models == 0 then return end
    if GetResourceState('screencapture') ~= 'started' then
        return lib.notify({ type = 'error', description = 'The vehicle booth needs screencapture running' })
    end
    running, stopAsked = true, false
    StudioC.SetBusy(true)
    local ped = cache.ped
    local back = GetEntityCoords(ped)
    local backH = GetEntityHeading(ped)
    backSpot = back
    local wasGod = GetPlayerInvincible(cache.playerId) or not GetEntityCanBeDamaged(ped)
    SetEntityInvincible(ped, true)
    FreezeEntityPosition(ped, true)
    SetEntityVisible(ped, false, false)
    SetEntityCollision(ped, false, false)
    SetEntityCoords(ped, SPOT.x, SPOT.y, SPOT.z - 40.0, false, false, false, false)
    TriggerEvent('qb-weathersync:client:DisableSync', 12)
    NetworkOverrideClockTime(12, 0, 0)
    SetWeatherTypeNowPersist('EXTRASUNNY')
    SetRainLevel(0.0)
    DisplayHud(false)
    DisplayRadar(false)
    local cam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', SPOT.x, SPOT.y + 8.0, SPOT.z, 0.0, 0.0, 0.0, FOV, false, 0)
    SetCamActive(cam, true)
    RenderScriptCams(true, false, 0, true, true)

    CreateThread(function()   -- every frame while running: no HUD, Backspace stops
        while running do
            HideHudAndRadarThisFrame()
            -- Midday, set again every frame. Set once, a long run drifted into night as the
            -- server's clock moved on (seen December 2026: pictures taken in the dark).
            NetworkOverrideClockTime(12, 0, 0)
            -- The same for the sky: clear, and no rain, every frame.
            SetWeatherTypeNowPersist('EXTRASUNNY')
            SetRainLevel(0.0)
            drawBackdrop()
            if pinned and DoesEntityExist(pinned) then
                SetEntityCoordsNoOffset(pinned, SPOT.x, SPOT.y, SPOT.z, false, false, false)
                SetEntityVelocity(pinned, 0.0, 0.0, 0.0)
            end
            DisableControlAction(0, 194, true); DisableControlAction(0, 177, true); DisableControlAction(0, 200, true)
            DisableControlAction(0, 199, true); DisableControlAction(0, 322, true)
            if IsDisabledControlJustPressed(0, 194) or IsDisabledControlJustPressed(0, 177) or IsDisabledControlJustPressed(0, 200) then stopAsked = true end
            Wait(0)
        end
    end)

    local done, failed, skipped, total = 0, 0, 0, #models
    local started = GetGameTimer()
    for i, model in ipairs(models) do
        if stopAsked then break end
        local left = ''
        if done > 3 then
            local per = (GetGameTimer() - started) / (done + failed + skipped)
            left = (' · about %d min left'):format(math.ceil(per * (total - i) / 60000))
        end
        SendNUIMessage({ action = 'keys', title = ('Vehicle booth · %d of %d%s'):format(i, total, left),
            keys = { { 'Backspace', 'stop (it carries on next time)' } } })
        local hash = joaat(model)
        lib.callback.await('dps-studio:carStart', false, model)   -- crash skip: the server knows which one is up
        local ok = IsModelInCdimage(hash) and IsModelAVehicle(hash) and pcall(lib.requestModel, hash, 15000)
        if ok then
            local veh = CreateVehicle(hash, SPOT.x, SPOT.y, SPOT.z, HEADING, false, false)
            if veh and veh ~= 0 then
                SetEntityAsMissionEntity(veh, true, true)   -- or the game clears it away as a stray parked vehicle
                SetEntityCollision(veh, false, false)
                SetEntityHasGravity(veh, false)
                FreezeEntityPosition(veh, true)
                SetEntityCoordsNoOffset(veh, SPOT.x, SPOT.y, SPOT.z, false, false, false)
                SetEntityHeading(veh, HEADING)
                pinned = veh
                dress(veh, model)
                frame(cam, veh, hash)
                RequestVehicleHighDetailModel(veh)
                -- A vehicle can take a moment to be drawn after it is made. When the cut finds
                -- nothing, the same vehicle is shown and shot once more after a longer wait.
                local b64, data
                for try = 1, 2 do
                    SetEntityVisible(veh, true, false)
                    Wait(try == 1 and 1400 or 3000)
                    frame(cam, veh, hash)
                    Wait(0)
                    data = shoot()
                    SetEntityVisible(veh, false, false)   -- the same view without the vehicle, for the cut
                    Wait(300)
                    local bare = shoot()
                    b64 = type(data) == 'string' and data:find('^data:image') and type(bare) == 'string' and bare:find('^data:image') and crop(model, data, bare)
                    if b64 ~= 'empty' then break end
                    if try == 1 and type(data) == 'string' then
                        local there = DoesEntityExist(veh)
                        print(('[dps-studio] vehicle %s: first try empty. Still there: %s, moved %.1f m, alpha %s, shot %d chars'):format(model,
                            tostring(there), there and #(GetEntityCoords(veh) - SPOT) or -1.0, tostring(there and GetEntityAlpha(veh)), #data))
                        TriggerLatentServerEvent('dps-studio:carRaw', 400000, model .. '-try1', data)
                    end
                end
                if b64 == 'empty' then
                    local there = DoesEntityExist(veh)
                    local at = there and GetEntityCoords(veh) or SPOT
                    print(('[dps-studio] vehicle %s: nothing in the cut. Still there: %s, shown: %s, moved %.1f m, alpha %s'):format(model,
                        tostring(there), tostring(there and IsEntityVisible(veh)), #(at - SPOT), tostring(there and GetEntityAlpha(veh))))
                    if type(data) == 'string' then TriggerLatentServerEvent('dps-studio:carRaw', 400000, model, data) end
                end
                if b64 == 'empty' then
                    lib.callback.await('dps-studio:carSkip', false, model, 'empty')
                    skipped = skipped + 1
                    print(('[dps-studio] vehicle %s: nothing in the frame, skipped'):format(model))
                elseif b64 then
                    local saved, err = save(model, b64)
                    if saved then done = done + 1 else failed = failed + 1; print(('[dps-studio] vehicle %s: %s'):format(model, tostring(err))) end
                else
                    failed = failed + 1
                    print(('[dps-studio] vehicle %s: no picture (the shot or the cut did not come back)'):format(model))
                end
                pinned = nil
                DeleteEntity(veh)
            else
                lib.callback.await('dps-studio:carSkip', false, model, 'failed')
                skipped = skipped + 1
                print(('[dps-studio] vehicle %s: could not be created, skipped'):format(model))
            end
            SetModelAsNoLongerNeeded(hash)
        else
            lib.callback.await('dps-studio:carSkip', false, model, 'failed')
            skipped = skipped + 1
            print(('[dps-studio] vehicle %s: will not load, skipped'):format(model))
        end
    end

    running = false
    pinned, backdrop = nil, nil
    lib.callback.await('dps-studio:carStart', false, false)   -- run over: no vehicle is up
    local left = lib.callback.await('dps-studio:carSkipped', false)
    if type(left) == 'table' and #left > 0 then
        print(('[dps-studio] vehicles left out so far: %d'):format(#left))
        for _, s in ipairs(left) do print(('[dps-studio]   %s (%s)'):format(s.model, s.why)) end
    end
    SendNUIMessage({ action = 'keys' })
    RenderScriptCams(false, false, 0, true, true)
    DestroyCam(cam, false)
    DisplayHud(true)
    DisplayRadar(true)
    NetworkClearClockTimeOverride()
    ClearWeatherTypePersist()
    SetRainLevel(-1.0)   -- rain follows the weather again
    TriggerEvent('qb-weathersync:client:EnableSync', 12)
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
    lib.notify({ type = 'success', description = ('Vehicle booth: %d pictures saved%s%s%s'):format(done,
        skipped > 0 and (', ' .. skipped .. ' would not load or showed nothing') or '',
        failed > 0 and (', ' .. failed .. ' not saved') or '', stopAsked and '. Stopped, it carries on next time.' or '.') })
end

-- Picture addresses for scripts that ask from the game side, under Studio's own name and under
-- jg-vehiclestudio (see server/carphotos.lua for why the event is needed).
local function getImages(codes)
    if type(codes) ~= 'table' then return {} end
    return lib.callback.await('dps-studio:carImages', false, codes) or {}
end
exports('getImages', getImages)
AddEventHandler('__cfx_export_jg-vehiclestudio_getImages', function(setCB) setCB(getImages) end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() or not running then return end
    running = false
    RenderScriptCams(false, false, 0, true, true)
    DisplayHud(true)
    DisplayRadar(true)
    NetworkClearClockTimeOverride()
    ClearWeatherTypePersist()
    SetRainLevel(-1.0)
    if pinned and DoesEntityExist(pinned) then DeleteEntity(pinned) end
    if backSpot then SetEntityCoords(cache.ped, backSpot.x, backSpot.y, backSpot.z, false, false, false, false) end
    FreezeEntityPosition(cache.ped, false)
    SetEntityVisible(cache.ped, true, false)
    SetEntityCollision(cache.ped, true, true)
end)
