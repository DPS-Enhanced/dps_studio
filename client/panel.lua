-- CLIENT (admin). /studio opens DPS Studio: one panel, tabs for Rooms, Place, Shells,
-- Inspect, Spots, Doors and History. The page (html/) renders; this file owns the game
-- side: focus, the shell preview camera, walking in, marking the way out, teleports.
-- Nothing here polls: the only per-frame loops run while previewing or walking a shell.

StudioC = StudioC or {}
StudioC.isAdmin = false

local BASE = vec3(-2200.0, -4200.0, 1100.0)   -- sky over the sea south of LSIA, for previews
local open, tab = false, 'rooms'
local boot                                     -- cached boot data (shells, furniture)

-- preview state
local pv = { on = false, obj = nil, hash = nil, cam = nil, back = nil, wasGod = false, token = 0,
             center = BASE, minZ = BASE.z, radius = 20.0, heading = 45.0, tilt = 0.35, model = nil, walking = false }
local pick   -- { name, label, entrance = {x,y,z,h} } while making or redoing a room

local function nui(msg) SendNUIMessage(msg) end
local function notify(ok, text) lib.notify({ type = ok and 'success' or 'error', description = text }) end

---One line in the server log, so a step that goes wrong can be read back later.
---@param level? 'warn' | 'error'
local function log(text, level)
    if GetResourceState('dps_core') == 'started' then exports.dps_core:Log(text, level) else print('[dps-studio] ' .. text) end
end

local function logSave(d, ok, err)
    if ok then log(('room %s saved: %s'):format(d.name, d.shell or d.ipl))
    else log(('room %s not saved: %s'):format(d.name, err or 'no reason given'), 'warn') end
end

RegisterNUICallback('log', function(d, cb)
    cb({ ok = true })
    if type(d.text) == 'string' then log('panel: ' .. d.text, (d.level == 'warn' or d.level == 'error') and d.level or nil) end
end)

-- ---------------------------------------------------------------- admin flag
RegisterNetEvent('dps-studio:admin', function(v) StudioC.isAdmin = v and true or false end)
CreateThread(function() StudioC.isAdmin = lib.callback.await('dps-studio:isAdmin', false) and true or false end)

-- ---------------------------------------------------------------- open / close
local function focus(on) SetNuiFocus(on, on) end

local function show(t)
    open = true
    tab = t or tab
    focus(true)
    nui({ action = 'open', tab = tab, here = StudioC.RoomHere(), pick = pick and { name = pick.name, label = pick.label, step = pick.step, redo = pick.redo } or false,
          previewing = pv.on and pv.model or false })
end

local function hide()
    if StudioC.Unlight then StudioC.Unlight() end
    open = false
    focus(false)
    nui({ action = 'hide' })
end

-- DPS 2026-10-20 (Damon): one room flow, so the same key guide for shells, game interiors and
-- walk-to places. G = people arrive here, Enter = back to the panel, Backspace = one step back.
local function flowKeys(title, extra, step)
    local list = {}
    if pick and step ~= 4 then list[#list + 1] = { 'G', 'people arrive here' } end
    for _, k in ipairs(extra or {}) do list[#list + 1] = k end
    if step ~= 4 then list[#list + 1] = { 'Enter', 'back to the panel' } end
    list[#list + 1] = { 'Backspace', step == 4 and 'done with doors' or (pick and 'back one step' or 'back to the panel') }
    nui({ action = 'keys', title = pick and (('%s · step %d of 4'):format(pick.label, step or 3)) or title, keys = list })
end

-- ---------------------------------------------------------------- shell preview
local function placeCam()
    local r = math.rad(pv.heading)
    local pos = pv.center + vec3(math.cos(r) * pv.radius, math.sin(r) * pv.radius, pv.radius * pv.tilt)
    SetCamCoord(pv.cam, pos.x, pos.y, pos.z)
    -- aim a little to the left of the shell, so it sits in the open right side of the
    -- screen and not under the panel, which docks on the left
    local toCam = pos - pv.center
    local right = vec3(-toCam.y, toCam.x, 0.0)
    local len = #right
    local look = pv.center
    if len > 0.01 then look = pv.center - right / len * (pv.radius * 0.35) end
    PointCamAtCoord(pv.cam, look.x, look.y, look.z)
end

local function hidePed()
    local ped = cache.ped
    StudioC.Upright()
    FreezeEntityPosition(ped, true)
    SetEntityVisible(ped, false, false)
    SetEntityCollision(ped, false, false)
    SetEntityCoords(ped, pv.center.x, pv.center.y, pv.center.z, false, false, false, false)
end

local function clearShell()
    if pv.obj and DoesEntityExist(pv.obj) then DeleteEntity(pv.obj) end
    if pv.hash then SetModelAsNoLongerNeeded(pv.hash) end
    pv.obj, pv.hash = nil, nil
end

-- DPS 2026-12-20 (Damon): a shell is a prop, so the game lights it like outdoors. From the first
-- look at one until the preview ends, dps_core keeps the sun, the daylight and the rain out for
-- this player only.
local sealed = false
local function seal(on)
    if sealed == on then return end
    sealed = on
    TriggerEvent(on and 'qb-weathersync:client:DisableSync' or 'qb-weathersync:client:EnableSync')
end

local function previewStart()
    if pv.on then return end
    local ped = cache.ped
    local p = GetEntityCoords(ped)
    pv.back = { x = p.x, y = p.y, z = p.z, h = GetEntityHeading(ped) }
    pv.wasGod = GetPlayerInvincible(cache.playerId) or not GetEntityCanBeDamaged(ped)   -- either kind of god mode
    StudioC.Hold('the preview')
    SetEntityInvincible(ped, true)
    pv.cam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', BASE.x, BASE.y, BASE.z + 20.0, 0.0, 0.0, 0.0, 60.0, false, 0)
    SetCamActive(pv.cam, true)
    RenderScriptCams(true, false, 0, true, true)
    pv.on, pv.walking = true, false
    seal(true)
end

---Ends the preview and puts the player back where they stood (or at `to`).
local function previewStop(to)
    if not pv.on then return end
    pv.token = pv.token + 1
    seal(false)
    clearShell()
    RenderScriptCams(false, false, 0, true, true)
    if pv.cam then DestroyCam(pv.cam, false) end
    pv.cam, pv.on, pv.walking, pv.model = nil, false, false, nil
    local ped = cache.ped
    local b = to or pv.back
    -- land safely: held still until StudioC.LetGo has the ground at the return spot
    FreezeEntityPosition(ped, true)
    SetEntityCollision(ped, true, true)
    RequestCollisionAtCoord(b.x, b.y, b.z)
    SetEntityCoordsNoOffset(ped, b.x, b.y, b.z, false, false, false)
    SetEntityHeading(ped, b.h + 0.0)
    SetEntityVisible(ped, true, false)
    if not pv.wasGod then SetEntityInvincible(ped, false) end   -- frozen while landing, so no god mode needed
    nui({ action = 'keys' })
    if StudioC.stopping then FreezeEntityPosition(ped, false) return end   -- no threads run while stopping
    CreateThread(function() StudioC.LetGo(b, b.h, 'the preview') end)
end

---Leaves the panel for another screen: a preview that is still showing ends first.
local function leave()
    if pv.on and not pv.walking then previewStop() end
    if StudioC.IplVisiting and StudioC.IplVisiting() then StudioC.IplLeave(nil, true) end   -- the next move places the player
    pick = nil
    hide()
end

-- ---------------------------------------------------------------- walking an interior (IPL)
local iplWalking = false
local function iplWalk()
    if iplWalking then return end
    iplWalking = true
    hide()
    StudioC.SetBusy(true)
    if pick then pick.step = 3 end
    flowKeys('Interior', { { 'Walk', 'look around, Enter to try styles' } })
    CreateThread(function()
        local calm = GetGameTimer() + 300
        while iplWalking do
            DisableControlAction(0, 191, true); DisableControlAction(0, 194, true); DisableControlAction(0, 177, true)
            DisableControlAction(0, 47, true); DisableControlAction(0, 199, true); DisableControlAction(0, 200, true)
            if not StudioC.IplVisiting() then
                iplWalking = false
            elseif GetGameTimer() < calm then
                -- wait out the key that started this
            elseif IsDisabledControlJustPressed(0, 191) then
                iplWalking = false
                nui({ action = 'keys' })
                StudioC.SetBusy(false)
                show('shells')
            elseif pick and IsDisabledControlJustPressed(0, 47) then
                local ped = cache.ped
                local p = GetEntityCoords(ped)
                local export = StudioC.IplVisiting()
                local d = { kind = 'ipl', ipl = export, style = StudioC.IplVisitStyle and StudioC.IplVisitStyle() or nil,
                            name = pick.name, label = pick.label, entrance = pick.entrance, redo = pick.redo == true, access = pick.access,
                            exit = { x = p.x, y = p.y, z = p.z, h = GetEntityHeading(ped) } }
                local ok, err = lib.callback.await('dps-studio:roomCreate', false, d)
                logSave(d, ok, err)
                if ok then
                    iplWalking = false
                    nui({ action = 'keys' })
                    local made = pick
                    local e = made.entrance
                    pick = nil
                    -- step 4: any doors inside the interior, same as walk-to places (Backspace when done)
                    local n = 0
                    while true do
                        local shape = StudioC.PickDoor(('%s · step 4 of 4: pick a door, Backspace when done'):format(made.label))
                        if not shape then break end
                        n = n + 1
                        local okD, errD = StudioC.CreateDoor(shape, ('%s door %d'):format(made.label, n), made.access,
                            { locked = not (made.access and made.access.open) }, made.name)
                        if not okD then notify(false, errD or 'Door not saved') end
                    end
                    StudioC.IplLeave(vec4(e.x, e.y, e.z, e.h))
                    StudioC.SetBusy(false)
                    notify(true, ('%s is ready%s. Press E at the door to try it.'):format(d.label, n > 0 and (' with %d door%s'):format(n, n == 1 and '' or 's') or ''))
                else
                    notify(false, err or 'Not saved')
                end
            elseif IsDisabledControlJustPressed(0, 194) or IsDisabledControlJustPressed(0, 177) or IsDisabledControlJustPressed(0, 200) then
                iplWalking = false
                nui({ action = 'keys' })
                StudioC.IplLeave()
                StudioC.SetBusy(false)
                show('shells')
            end
            Wait(0)
        end
    end)
end

local function previewShell(model)
    if type(model) ~= 'string' then return false, 'No shell' end
    previewStart()
    pv.token = pv.token + 1
    local my = pv.token
    clearShell()
    pv.model = model
    local h = joaat(model)
    pv.center, pv.minZ = BASE, BASE.z
    if not IsModelInCdimage(h) then return false, model .. ' is in the housing list but its file is not streamed' end
    log(('loading shell %s'):format(model))
    if not pcall(lib.requestModel, h, 15000) then return false, model .. ' did not load in time' end
    -- the preview may have ended, or another shell been picked, while this one loaded
    if not pv.on or pv.token ~= my then SetModelAsNoLongerNeeded(h); return false end
    clearShell()
    pv.hash = h
    print(('[dps-studio] building shell %s'):format(model))
    pv.obj = CreateObjectNoOffset(h, BASE.x, BASE.y, BASE.z, false, false, false)
    FreezeEntityPosition(pv.obj, true)
    local mn, mx = GetModelDimensions(h)
    pv.center = BASE + (mn + mx) / 2
    pv.minZ = BASE.z + mn.z
    pv.radius = math.min(400.0, math.max(8.0, #(mx - mn) * 0.9))
    if not pv.walking then hidePed() end
    RequestCollisionAtCoord(pv.center.x, pv.center.y, pv.center.z)
    placeCam()
    return true
end

local function floorPoint()
    local c = pv.center
    local ray = StartExpensiveSynchronousShapeTestLosProbe(c.x, c.y, c.z, c.x, c.y, pv.minZ - 5.0, 1 | 16, cache.ped, 7)
    local _, hit, pos = GetShapeTestResult(ray)
    if hit == 1 then return pos + vec3(0.0, 0.0, 1.0) end
    return vec3(c.x, c.y, pv.minZ + 1.0)
end

-- The middle of the shell's box can be outside its rooms (L-shapes, porches, a box that is too
-- big), so the floors are measured (client/floor.lua). A shell that was just built can need a
-- moment before it is solid.
local function insideSpots()
    local mn, mx = GetModelDimensions(pv.hash)
    local t = GetGameTimer() + 1500
    local spots, levels
    repeat
        spots, levels = StudioC.FloorSpots(BASE, mn, mx)
        if #spots == 0 then Wait(200) end
    until #spots > 0 or GetGameTimer() > t
    return spots, levels
end

---The ped's own middle is 1 m over its feet, so it goes exactly on the spot. SetEntityCoords would
---put it 1 m higher, with its head in a low ceiling.
local function standAt(p)
    SetEntityCoordsNoOffset(cache.ped, p.x, p.y, p.z + 0.05, false, false, false)
end

local walkKeys
local function walk()
    if not pv.obj then return notify(false, 'Pick a shell that loads first') end
    hide()
    if pick then pick.step = 3 end
    pv.walking = true
    StudioC.SetBusy(true)
    local ped = cache.ped
    local spots, levels = insideSpots()
    if not pv.on or not pv.obj then pv.walking = false StudioC.SetBusy(false) return end   -- the preview ended meanwhile
    pv.spots, pv.spotN = spots, 1
    RenderScriptCams(false, false, 0, true, true)
    local p = spots[1] or floorPoint()
    do
        local mn, mx = GetModelDimensions(pv.hash)
        log(('walk in %s: %d spots, %d floors with rooms, put at %.1f %.1f %.1f, %s of 8 walls, shell floor %.1f top %.1f, size %.1f x %.1f x %.1f')
            :format(tostring(pv.model), #spots, levels, p.x, p.y, p.z, tostring(spots[1] and spots[1].walls), pv.minZ, BASE.z + mx.z,
                mx.x - mn.x, mx.y - mn.y, mx.z - mn.z))
    end
    SetEntityCollision(ped, true, true)
    standAt(p)
    SetEntityVisible(ped, true, false)
    FreezeEntityPosition(ped, false)
    walkKeys()
    CreateThread(function()
        local nextFall = 0
        local falls = 0
        local calm = GetGameTimer() + 300   -- ignore the Enter that opened this
        while pv.walking do
            DisableControlAction(0, 191, true); DisableControlAction(0, 194, true); DisableControlAction(0, 177, true); DisableControlAction(0, 47, true)
            DisableControlAction(0, 199, true); DisableControlAction(0, 200, true)   -- Esc leaves too, never the pause menu
            DisableControlAction(0, 74, true)   -- H: next inside spot
            if GetGameTimer() < calm then
                -- wait out the key press that started walking
            elseif IsDisabledControlJustPressed(0, 74) then          -- H: try the next spot inside the shell
                local n = #(pv.spots or {})
                if n == 0 then
                    notify(false, 'No other spot found inside this shell')
                else
                    pv.spotN = pv.spotN % n + 1
                    standAt(pv.spots[pv.spotN])
                    notify(true, ('Spot %d of %d'):format(pv.spotN, n))
                end
            elseif IsDisabledControlJustPressed(0, 191) then          -- Enter: back to the panel view
                pv.walking = false
                hidePed()
                RenderScriptCams(true, false, 0, true, true)
                placeCam()
                nui({ action = 'keys' })
                StudioC.SetBusy(false)
                show('shells')
            elseif pick and IsDisabledControlJustPressed(0, 47) then -- G: the way out is here
                local ped2 = cache.ped
                local off = GetEntityCoords(ped2) - BASE
                local d = { name = pick.name, label = pick.label, shell = pv.model, entrance = pick.entrance, redo = pick.redo == true, access = pick.access,
                            exit = { x = off.x, y = off.y, z = off.z, h = GetEntityHeading(ped2) } }
                local ok, err = lib.callback.await('dps-studio:roomCreate', false, d)
                logSave(d, ok, err)
                if ok then
                    pv.walking = false
                    StudioC.SetBusy(false)
                    local e = pick.entrance
                    pick = nil
                    previewStop({ x = e.x, y = e.y, z = e.z, h = e.h })
                    notify(true, ('%s is ready. Press E at the door to try it.'):format(d.label))
                    -- DPS 2026-11-12 (Damon): a new room goes straight to "place the shell", so you see where
                    -- it sits against the building and can move it before anyone walks in
                    if d.redo ~= true and StudioC.PlaceShell then
                        local made = d.name
                        CreateThread(function()
                            local t = GetGameTimer() + 5000
                            while not StudioC.rooms[made] and GetGameTimer() < t do Wait(100) end
                            Wait(800)
                            if StudioC.rooms[made] then StudioC.PlaceShell(made) end
                        end)
                    end
                else
                    notify(false, err or 'Not saved')
                end
            elseif IsDisabledControlJustPressed(0, 194) or IsDisabledControlJustPressed(0, 177) or IsDisabledControlJustPressed(0, 200) then
                -- Backspace / Esc: one step back = back to the panel with the shell still showing
                -- (DPS 2026-10-20: it used to end the preview and drop a half-made room on Rooms)
                pv.walking = false
                hidePed()
                RenderScriptCams(true, false, 0, true, true)
                placeCam()
                nui({ action = 'keys' })
                StudioC.SetBusy(false)
                show('shells')
            else
                local now = GetGameTimer()
                if now > nextFall then
                    nextFall = now + 500
                    if GetEntityCoords(cache.ped).z < pv.minZ - 20.0 then
                        falls = falls + 1
                        if falls >= 3 then
                            -- Three falls: this shell has nothing to stand on. Back to the panel,
                            -- so nobody is put back and dropped again for ever.
                            print(('[dps-studio] walk in %s: fell through %d times, back to the panel'):format(tostring(pv.model), falls))
                            notify(false, 'This shell has no floor to stand on. It cannot be walked in.')
                            pv.walking = false
                            hidePed()
                            RenderScriptCams(true, false, 0, true, true)
                            placeCam()
                            nui({ action = 'keys' })
                            StudioC.SetBusy(false)
                            show('shells')
                        else
                            -- That place did not hold, so the next one is tried.
                            if #pv.spots > 0 then pv.spotN = pv.spotN % #pv.spots + 1 end
                            local f = pv.spots[pv.spotN] or floorPoint()
                            print(('[dps-studio] walk in %s: fell through, put back at %.1f %.1f %.1f'):format(tostring(pv.model), f.x, f.y, f.z))
                            standAt(f)
                        end
                    end
                end
            end
            Wait(0)
        end
    end)
end

walkKeys = function()
    flowKeys(pv.model or 'Shell', { { 'Walk', 'look around inside' }, { 'H', 'next spot, if you landed outside' } })
end

-- ---------------------------------------------------------------- /studio
-- DPS 2026-11-12 (Damon: "instead of /admin it should be /studio, cut down on confusion"). /admin is no longer ours.
RegisterCommand('studio', function()
    if not StudioC.isAdmin then
        local r = lib.callback.await('dps-studio:isAdmin', false)
        print(('[dps-studio] /studio permission check answered: %s'):format(tostring(r)))
        StudioC.isAdmin = r and true or false
        if not StudioC.isAdmin then
            return lib.notify({ type = 'error', description = 'Studio needs the admin permission (dps.entityselector).' })
        end
    end
    if StudioC.busy then
        return lib.notify({ type = 'inform', description = 'Finish placing or walking first (Backspace leaves).' })
    end
    print(('[dps-studio] /studio %s'):format(open and 'closing' or 'opening'))
    if open then
        -- DPS 2026-10-18: closing with /studio ends a preview too, so the next /studio opens fresh where you stand
        if pv.on then previewStop() end
        if StudioC.IplVisiting() then CreateThread(function() StudioC.IplLeave() end) end
        pick, tab = nil, 'rooms'
        hide()
    else
        show()
    end
end, false)

TriggerEvent('chat:addSuggestion', '/studio', 'DPS Studio: rooms, furniture, shells, spots and doors (admin)')

-- ---------------------------------------------------------------- NUI: general
local function tpTo(x, y, z, h, roomName)
    CreateThread(function() StudioC.Move(vec3(x, y, z), h, roomName) end)
end

-- Checks every library model once per session and tells the page which ones this game cannot
-- spawn, so the list never offers a dead entry. Runs in small steps so it never stutters.
local libChecked = false
local function checkLibrary()
    if libChecked then return end
    libChecked = true
    CreateThread(function()
        local ok, data = pcall(json.decode, LoadResourceFile(GetCurrentResourceName(), 'html/library.json') or '')
        if not ok or type(data) ~= 'table' then return end
        local bad, n, game = {}, 0, 0
        for _, g in ipairs(data.groups or {}) do
            for _, it in ipairs(g.items or {}) do
                n = n + 1
                if not IsModelInCdimage(joaat(it[1])) then
                    bad[#bad + 1] = it[1]
                    if it[2] == 'Game' then game = game + 1 end
                end
                if n % 600 == 0 then Wait(0) end
            end
        end
        print(('[dps-studio] library: %d models, %d left out (%d the game has not loaded, %d from packs that are not running)'):format(n, #bad, game, #bad - game))
        for _, f in ipairs(StudioPropFiles) do
            print(('[dps-studio] prop file %s: %s'):format(f.file, IsModelInCdimage(joaat(f.prop)) and 'loaded' or 'NOT loaded'))
        end
        nui({ action = 'libBad', names = bad })
    end)
end

RegisterNUICallback('boot', function(_, cb)
    checkLibrary()
    local b = boot or lib.callback.await('dps-studio:boot', false)
    if not b then return cb({ ok = false }) end
    local shells = type(b.shells) == 'table' and b.shells or {}
    local furniture = type(b.furniture) == 'table' and b.furniture or {}
    if #shells > 0 and #furniture > 0 then boot = b end   -- keep it only when both lists loaded
    cb({ ok = true, shells = shells, meta = ShellMeta, furniture = furniture, max = b.maxPieces,
         missing = (#shells == 0 and 'shells ' or '') .. (#furniture == 0 and 'furniture' or '') })
end)

RegisterNUICallback('close', function(_, cb)
    if pv.on then previewStop() end
    if StudioC.IplVisiting() then CreateThread(function() StudioC.IplLeave() end) end
    pick, tab = nil, 'rooms'   -- DPS 2026-10-18: reopen on Rooms, no old preview
    hide()
    cb({ ok = true })
end)

-- Leave game: Studio holds Esc, so the pause menu is not there to leave with. The player is put
-- back first, and the server is given a moment to see it, so they are not saved up in a shell.
RegisterNUICallback('quit', function(_, cb)
    cb({ ok = true })
    CreateThread(function()
        if pv.on then previewStop() end
        if StudioC.IplVisiting() then StudioC.IplLeave() end
        pick, tab = nil, 'rooms'
        hide()
        Wait(2000)
        TriggerServerEvent('dps-studio:leaveGame')
    end)
end)

RegisterNUICallback('tab', function(d, cb)
    if StudioC.Unlight then StudioC.Unlight() end
    tab = d.tab or tab
    if tab ~= 'shells' and pv.on then previewStop() end
    cb({ ok = true, here = StudioC.RoomHere() })
end)

RegisterNUICallback('rooms', function(_, cb) cb(lib.callback.await('dps-studio:roomList', false) or {}) end)
RegisterNUICallback('spots', function(_, cb) cb(lib.callback.await('dps-studio:spots', false) or {}) end)
RegisterNUICallback('history', function(_, cb) cb(lib.callback.await('dps-studio:history', false) or {}) end)
RegisterNUICallback('scans', function(_, cb) cb(StudioC.scans) end)

local function call(name, ...)
    local ok, err = lib.callback.await(name, false, ...)
    return { ok = ok == true, err = err }
end

local function mySpot()
    local p = GetEntityCoords(cache.ped)
    return { x = p.x, y = p.y, z = p.z, h = GetEntityHeading(cache.ped) }
end

-- ---------------------------------------------------------------- NUI: rooms
RegisterNUICallback('roomGo', function(d, cb)
    local r = StudioC.rooms[d.name]
    if not r then return cb({ ok = false, err = 'That room is gone' }) end
    leave()
    if d.inside then tpTo(r.out.x, r.out.y, r.out.z, r.outH or r.data.exit.h, d.name)
    else tpTo(r.door.x, r.door.y, r.door.z, (r.data.entrance.h + 180.0) % 360.0) end
    cb({ ok = true })
end)

RegisterNUICallback('roomNew', function(d, cb)
    -- d.name, d.label; d.keepDoor = redo an existing room's shell / way out
    local okName, errName = lib.callback.await('dps-studio:nameCheck', false, d.name, d.label, d.keepDoor == true)
    if not okName then return cb({ ok = false, err = errName }) end
    local entrance
    if d.keepDoor then
        local r = StudioC.rooms[d.name]
        if not r then return cb({ ok = false, err = 'That room is gone' }) end
        entrance = r.data.entrance
    else
        if cache.vehicle then return cb({ ok = false, err = 'Get out of the vehicle first' }) end
        entrance = mySpot()
    end
    -- the name as it is saved ("My Room" is my_room), so the later steps find the room by it
    local name = d.keepDoor and d.name or Studio.CleanName(d.name)
    pick = { name = name, label = d.label, entrance = entrance, redo = d.keepDoor == true,
             access = Studio.CleanAccess(d.access or (d.keepDoor and StudioC.rooms[d.name] and StudioC.rooms[d.name].data.access) or nil) }
    log(('making room %s, door at %.1f, %.1f, %.1f'):format(name, entrance.x, entrance.y, entrance.z))
    cb({ ok = true, name = name })
end)

-- one step back from "where does it lead?": another name, the door stays where it was marked
RegisterNUICallback('roomName', function(d, cb)
    if not pick or pick.redo then return cb({ ok = false, err = 'Start a new room first' }) end
    local okName, errName = lib.callback.await('dps-studio:nameCheck', false, d.name, d.label, false)
    if not okName then return cb({ ok = false, err = errName }) end
    if not pick then return cb({ ok = false, err = 'Start a new room first' }) end
    pick.name, pick.label = Studio.CleanName(d.name), d.label
    log(('room being made is now %s'):format(pick.name))
    cb({ ok = true, name = pick.name })
end)

RegisterNUICallback('pickCancel', function(_, cb) pick = nil; cb({ ok = true }) end)
RegisterNUICallback('roomDoor', function(d, cb) cb(call('dps-studio:roomDoor', d.name, mySpot())) end)
RegisterNUICallback('roomLabel', function(d, cb) cb(call('dps-studio:roomLabel', d.name, d.label)) end)
RegisterNUICallback('roomCopy', function(d, cb) cb(call('dps-studio:roomCopy', d.name, d.newName, d.label, mySpot())) end)
RegisterNUICallback('roomDelete', function(d, cb) cb(call('dps-studio:roomDelete', d.name)) end)
RegisterNUICallback('lookNew', function(d, cb) cb(call('dps-studio:lookNew', d.name, d.look, d.copy == true)) end)
RegisterNUICallback('lookSwitch', function(d, cb) cb(call('dps-studio:lookSwitch', d.name, tonumber(d.id))) end)
RegisterNUICallback('lookRename', function(d, cb) cb(call('dps-studio:lookRename', d.name, tonumber(d.id), d.look)) end)
RegisterNUICallback('lookDelete', function(d, cb) cb(call('dps-studio:lookDelete', d.name, tonumber(d.id))) end)
RegisterNUICallback('restore', function(d, cb) cb(call('dps-studio:restore', tonumber(d.id))) end)

-- ---------------------------------------------------------------- NUI: place
RegisterNUICallback('decorate', function(d, cb)
    -- go into the room first if we are not in it, then show the Place tab
    local r = StudioC.rooms[d.name]
    if not r then return cb({ ok = false, err = 'That room is gone' }) end
    if StudioC.RoomHere() ~= d.name then
        leave()
        CreateThread(function()
            StudioC.Move(r.out, r.outH or r.data.exit.h, d.name)
            show('place')
        end)
    end
    cb({ ok = true })
end)

RegisterNUICallback('place', function(d, cb)
    local name = StudioC.RoomHere()
    if not name then return cb({ ok = false, err = 'Go into a room first' }) end
    leave()
    cb({ ok = true })
    CreateThread(function()
        StudioC.Place(name, d.model)
        show('place')
    end)
end)

-- ---------------------------------------------------------------- NUI: the piece selector
local lit   -- the entity outlined for the selected row

local function pieceEnt(room, id)
    for ent, info in pairs(StudioC.pieceByEntity) do
        if info.name == room and info.id == id and DoesEntityExist(ent) then return ent, info end
    end
end

local function unlight()
    if lit and DoesEntityExist(lit) then SetEntityDrawOutline(lit, false) end
    lit = nil
end
StudioC.Unlight = unlight

-- DPS 2026-10-20: the total too, so the panel can say how many are not in our game version
RegisterNUICallback('ipls', function(_, cb) cb({ list = StudioC.IplCatalogue(), total = #(StudioIpls or {}) }) end)

-- ---------------------------------------------------------------- NUI: doors
RegisterNUICallback('doorPickers', function(_, cb) cb(lib.callback.await('dps-studio:doorPickers', false) or {}) end)
RegisterNUICallback('doorsList', function(_, cb) cb(lib.callback.await('dps-studio:doors', false) or {}) end)
RegisterNUICallback('doorSave', function(d, cb) cb(call('dps-studio:doorSave', tonumber(d.id), d.f)) end)
RegisterNUICallback('roomAccess', function(d, cb) cb(call('dps-studio:roomAccess', d.name, d.access)) end)

RegisterNUICallback('doorNew', function(d, cb)
    local name = Studio.CleanLabel(d.name, 40)
    if not name then return cb({ ok = false, err = 'Door name: 1 to 40 letters' }) end
    leave()
    cb({ ok = true })
    CreateThread(function()
        local shape = StudioC.PickDoor('New door: ' .. name)
        if shape then
            local ok, res = StudioC.CreateDoor(shape, name, d.access, { locked = d.locked ~= false })
            notify(ok == true, ok and (res .. ' is saved in the door system') or (res or 'Door not saved'))
        end
        show('doors')
    end)
end)

RegisterNUICallback('doorRemove', function(d, cb)
    local ok, err = StudioC.RemoveDoor(tonumber(d.id))
    cb({ ok = ok, err = err })
end)

RegisterNUICallback('doorGo', function(d, cb)
    local x, y, z = tonumber(d.x), tonumber(d.y), tonumber(d.z)
    if not (x and y and z) then return cb({ ok = false }) end
    leave()
    tpTo(x, y, z, 0.0)
    cb({ ok = true })
end)

RegisterNUICallback('doorRestore', function(d, cb)
    local ok, err = StudioC.RestoreDoor(tonumber(d.id))
    cb({ ok = ok, err = err })
end)

-- "Use a place I go to": the panel closes, the admin gets to any interior or map by any means,
-- stands where people should arrive and presses G. The room is then that place in the world.
local placeWalking = false
RegisterNUICallback('placeWalk', function(_, cb)
    if not pick then return cb({ ok = false, err = 'Start a new room first' }) end
    if pv.on then previewStop() end
    cb({ ok = true })
    hide()
    placeWalking = true
    pick.step = 3
    flowKeys('Go to the place', { { 'Walk, drive or /tp', 'get there first' } })
    CreateThread(function()
        local calm = GetGameTimer() + 300
        while placeWalking do
            DisableControlAction(0, 47, true); DisableControlAction(0, 194, true); DisableControlAction(0, 177, true)
            DisableControlAction(0, 199, true); DisableControlAction(0, 200, true)   -- DPS 2026-10-18: Esc goes back to the panel, never the pause menu
            DisableControlAction(0, 191, true)   -- DPS 2026-10-20: Enter = back to the panel, like every other step
            if GetGameTimer() < calm then
                -- wait out the click that started this
            elseif IsDisabledControlJustPressed(0, 47) and pick and not cache.vehicle then
                local ped = cache.ped
                local p = GetEntityCoords(ped)
                local d = { kind = 'ipl', ipl = Studio.PlaceKey(p), style = { preset = 'default' }, access = pick.access,
                            name = pick.name, label = pick.label, entrance = pick.entrance, redo = pick.redo == true,
                            exit = { x = p.x, y = p.y, z = p.z, h = GetEntityHeading(ped) } }
                local ok, err = lib.callback.await('dps-studio:roomCreate', false, d)
                logSave(d, ok, err)
                if ok then
                    placeWalking = false
                    local made = pick
                    pick = nil
                    nui({ action = 'keys' })
                    -- the doors of the place: each one goes into ox_doorlock with the same access
                    local n = 0
                    while true do
                        local shape = StudioC.PickDoor(('%s · step 4 of 4: pick a door, Backspace when done'):format(made.label))
                        if not shape then break end
                        n = n + 1
                        local okD, errD = StudioC.CreateDoor(shape, ('%s door %d'):format(made.label, n), made.access,
                            { locked = not (made.access and made.access.open) }, made.name)
                        if not okD then notify(false, errD or 'Door not saved') end
                    end
                    notify(true, ('%s is ready with %d door%s.'):format(d.label, n, n == 1 and '' or 's'))
                else
                    notify(false, err or 'Not saved')
                end
            elseif IsDisabledControlJustPressed(0, 194) or IsDisabledControlJustPressed(0, 177) or IsDisabledControlJustPressed(0, 200)
                or IsDisabledControlJustPressed(0, 191) then
                -- Backspace / Esc / Enter: back to the panel at step 2 (where does it lead?)
                placeWalking = false
                nui({ action = 'keys' })
                if pick then pick.step = 2 end
                show('rooms')
            end
            Wait(0)
        end
    end)
end)

RegisterNUICallback('iplVisit', function(d, cb)
    if type(d.export) ~= 'string' then return cb({ ok = false }) end
    if pv.on then previewStop() end
    cb({ ok = true })
    CreateThread(function()
        hide()
        local ok, err = StudioC.IplVisit(d.export, d.style)
        if not ok then notify(false, err); return show('shells') end
        iplWalk()
    end)
end)

RegisterNUICallback('iplStyle', function(d, cb)
    if type(d.export) == 'string' then StudioC.IplRestyle(d.export, d.style) end
    cb({ ok = true })
end)

RegisterNUICallback('roomStyle', function(d, cb) cb(call('dps-studio:lookStyle', d.name, d.style)) end)

RegisterNUICallback('thumbs', function(_, cb) cb(lib.callback.await('dps-studio:thumbs', false) or {}) end)

RegisterNUICallback('hide', function(d, cb) cb(call('dps-studio:hide', d.model, d.on == true)) end)

-- A booth that breaks half way must not leave the admin hanging in the sky with no HUD.
local function runBooth(booth, list)
    local ok, err = pcall(booth, list)
    if ok then return end
    print(('[dps-studio] the booth stopped on an error: %s'):format(tostring(err)))
    StudioC.Stage.Close()
    lib.notify({ type = 'error', description = 'The booth stopped on an error. What it took so far is saved. Press the button again to carry on.' })
end

RegisterNUICallback('booth', function(d, cb)
    local list = type(d.models) == 'table' and d.models or {}
    if #list == 0 then return cb({ ok = false, err = 'Every piece here already has a picture' }) end
    if GetResourceState('screencapture') ~= 'started' then return cb({ ok = false, err = 'The photo booth needs screencapture running' }) end
    leave()
    cb({ ok = true })
    CreateThread(function()
        runBooth(StudioC.Booth, list)
        show('place')
    end)
end)

-- Vehicles that still need a picture: the framework's list and every vehicle model this game
-- has loaded, less the ones that are done and the ones whose pack is not running.
RegisterNUICallback('carList', function(_, cb)
    local r = lib.callback.await('dps-studio:carList', false)
    if type(r) ~= 'table' then return cb({}) end
    local seen, need, done = {}, {}, type(r.done) == 'table' and r.done or {}
    local function add(name)
        if type(name) ~= 'string' then return end
        name = name:lower()
        if seen[name] or not name:match('^[%w_%-]+$') or #name > 64 then return end
        seen[name] = true
        local hash = joaat(name)
        if not done[name] and IsModelInCdimage(hash) and IsModelAVehicle(hash) then need[#need + 1] = name end
    end
    for _, name in ipairs(r.names or {}) do add(name) end
    local ok, all = pcall(GetAllVehicleModels)
    if ok and type(all) == 'table' then for _, name in ipairs(all) do add(name) end end
    table.sort(need)
    cb({ need = need, have = r.have or 0, address = r.address == true })
end)

RegisterNUICallback('carRetry', function(_, cb) cb({ ok = lib.callback.await('dps-studio:carRetry', false) == true }) end)

RegisterNUICallback('pedList', function(_, cb) cb(StudioC.PedList() or {}) end)

RegisterNUICallback('pedBooth', function(d, cb)
    local list = type(d.models) == 'table' and d.models or {}
    if #list == 0 then return cb({ ok = false, err = 'Every ped already has a picture' }) end
    if GetResourceState('screencapture') ~= 'started' then return cb({ ok = false, err = 'The ped booth needs screencapture running' }) end
    leave()
    cb({ ok = true })
    CreateThread(function()
        runBooth(StudioC.PedBooth, list)
        show('place')
    end)
end)

RegisterNUICallback('shellPhotos', function(_, cb)
    local r = lib.callback.await('dps-studio:shellPhotos', false) or {}
    r.check = lib.callback.await('dps-studio:checkList', false)
    r.doors = {}
    for i, s in ipairs(StudioC.DoorNeed() or {}) do r.doors[i] = s.model end
    local need = StudioC.PlaceNeed()
    r.places = need and { rooms = #need.rooms + #need.homes, fronts = #need.fronts, first = need.first } or nil
    cb(r)
end)

RegisterNUICallback('shellCheck', function(d, cb)
    local list = type(d.models) == 'table' and d.models or {}
    if #list == 0 then return cb({ ok = false, err = 'Every shell is checked' }) end
    leave()
    cb({ ok = true })
    CreateThread(function()
        runBooth(StudioC.ShellCheck, list)
        show('shells')
    end)
end)

RegisterNUICallback('doorFind', function(d, cb)
    local list = type(d.models) == 'table' and d.models or {}
    if #list == 0 then return cb({ ok = false, err = 'Every shell has its front door' }) end
    leave()
    cb({ ok = true })
    CreateThread(function()
        runBooth(StudioC.DoorFind, list)
        show('shells')
    end)
end)

RegisterNUICallback('shellBooth', function(d, cb)
    local list = type(d.models) == 'table' and d.models or {}
    if #list == 0 then return cb({ ok = false, err = 'Every shell already has pictures' }) end
    if GetResourceState('screencapture') ~= 'started' then return cb({ ok = false, err = 'The shell booth needs screencapture running' }) end
    leave()
    cb({ ok = true })
    CreateThread(function()
        runBooth(StudioC.ShellBooth, list)
        show('shells')
    end)
end)

-- The first run is a test: ten interiors from all over the list, and every street door.
RegisterNUICallback('placeBooth', function(_, cb)
    if GetResourceState('screencapture') ~= 'started' then return cb({ ok = false, err = 'The place booth needs screencapture running' }) end
    local need = StudioC.PlaceNeed()
    local list = need and need.fronts or {}
    for _, h in ipairs(need and need.homes or {}) do list[#list + 1] = h end
    local rooms = need and need.rooms or {}
    local step = need and need.first and math.max(1, #rooms // 10) or 1
    for i = 1, #rooms, step do
        list[#list + 1] = rooms[i]
        if step > 1 and i >= step * 9 + 1 then break end
    end
    if #list == 0 then return cb({ ok = false, err = 'Every place already has pictures' }) end
    leave()
    cb({ ok = true })
    CreateThread(function()
        runBooth(StudioC.PlaceBooth, list)
        show('shells')
    end)
end)

RegisterNUICallback('carBooth', function(d, cb)
    local list = type(d.models) == 'table' and d.models or {}
    if #list == 0 then return cb({ ok = false, err = 'Every vehicle already has a picture' }) end
    if GetResourceState('screencapture') ~= 'started' then return cb({ ok = false, err = 'The vehicle booth needs screencapture running' }) end
    leave()
    cb({ ok = true })
    CreateThread(function()
        StudioC.CarBooth(list)
        show('place')
    end)
end)

RegisterNUICallback('pieces', function(_, cb)
    local room = StudioC.RoomHere()
    if not room then return cb({ ok = false, err = 'Go into a room first' }) end
    local me = GetEntityCoords(cache.ped)
    local out = {}
    for ent, info in pairs(StudioC.pieceByEntity) do
        if info.name == room and DoesEntityExist(ent) then
            out[#out + 1] = { id = info.id, model = info.model, dist = math.floor(#(GetEntityCoords(ent) - me) * 10 + 0.5) / 10 }
        end
    end
    table.sort(out, function(a, b) return a.dist < b.dist end)
    cb({ ok = true, room = room, pieces = out })
end)

RegisterNUICallback('highlight', function(d, cb)
    unlight()
    local room = StudioC.RoomHere()
    local ent = room and pieceEnt(room, tonumber(d.id))
    if ent then
        SetEntityDrawOutlineColor(255, 122, 69, 255)
        SetEntityDrawOutline(ent, true)
        lit = ent
    end
    cb({ ok = ent ~= nil })
end)

RegisterNUICallback('pieceMove', function(d, cb)
    local room = StudioC.RoomHere()
    local ent, info = room and pieceEnt(room, tonumber(d.id))
    if not ent then return cb({ ok = false, err = 'That piece is gone' }) end
    unlight()
    leave()
    cb({ ok = true })
    CreateThread(function()
        StudioC.Place(room, info.model, info.id, GetEntityHeading(ent), ent)
        show('place')
    end)
end)

RegisterNUICallback('pieceRemove', function(d, cb)
    local room = StudioC.RoomHere()
    local r = room and StudioC.rooms[room]
    if not r then return cb({ ok = false, err = 'Go into a room first' }) end
    unlight()
    cb(call('dps-studio:pieceRemove', room, tonumber(d.id), r.data.look))
end)

---Point and click in the room, then the panel again. A piece to swap brings the panel up to pick the new one.
local function edit(swap, cb)
    local name = StudioC.RoomHere()
    if not name then return cb({ ok = false, err = 'Go into a room first' }) end
    unlight()
    leave()
    cb({ ok = true })
    CreateThread(function()
        local asked = StudioC.Edit(name, swap)
        show('place')
        if asked then nui({ action = 'swap', id = asked.id, model = asked.model }) end
    end)
end

RegisterNUICallback('edit', function(_, cb) edit(nil, cb) end)

RegisterNUICallback('swapWith', function(d, cb)
    local id = tonumber(d.id)
    if not id or type(d.model) ~= 'string' then return cb({ ok = false, err = 'Pick a piece first' }) end
    edit({ id = id, model = d.model }, cb)
end)

RegisterNUICallback('pieceUndo', function(_, cb)
    local name = StudioC.RoomHere()
    if not name then return cb({ ok = false, err = 'Go into a room first' }) end
    local ok, what = lib.callback.await('dps-studio:pieceUndo', false, name)
    cb({ ok = ok and true or false, err = not ok and what or nil, what = ok and what or nil })
end)

-- ---------------------------------------------------------------- NUI: shells
RegisterNUICallback('shell', function(d, cb)
    if tab ~= 'shells' or not open then return cb({ ok = false }) end   -- a late click after leaving the tab
    local ok, err = previewShell(d.model)
    cb({ ok = ok, err = err, model = pv.model })   -- err is nil when a newer pick replaced this one
end)

RegisterNUICallback('cam', function(d, cb)
    if pv.on and pv.cam then
        pv.heading = pv.heading - (tonumber(d.turn) or 0)
        pv.tilt = math.max(-0.4, math.min(1.6, pv.tilt + (tonumber(d.tilt) or 0)))
        local z = tonumber(d.zoom) or 0
        if z ~= 0 then pv.radius = math.max(3.0, math.min(400.0, pv.radius * (z > 0 and 1.1 or 0.9))) end
        placeCam()
    end
    cb({ ok = true })
end)

RegisterNUICallback('walk', function(_, cb) cb({ ok = true }); walk() end)
RegisterNUICallback('previewStop', function(_, cb) previewStop(); cb({ ok = true }) end)

-- ---------------------------------------------------------------- NUI: spots, doors, fleet
RegisterNUICallback('spotGo', function(d, cb)
    local x, y, z = tonumber(d.x), tonumber(d.y), tonumber(d.z)
    if not (x and y and z) then return cb({ ok = false }) end
    leave()
    tpTo(x, y, z, tonumber(d.h) or 0.0)
    cb({ ok = true })
end)

-- ---------------------------------------------------------------- voices (dps-voice library)
RegisterNUICallback('voices', function(_, cb)
    local r, err = lib.callback.await('dps-studio:voices', false)
    cb(type(r) == 'table' and r or { err = err or 'No answer from the voice script' })
end)
for name, args in pairs({ voicePlay = { 'id' }, voiceKeep = { 'id' }, voiceLabels = { 'id', 'labels' }, voiceRemove = { 'id' }, voiceUnplace = { 'id' } }) do
    RegisterNUICallback(name, function(d, cb) cb(call('dps-studio:' .. name, d[args[1]], args[2] and d[args[2]])) end)
end

RegisterNUICallback('voicePlace', function(d, cb)
    leave()
    cb({ ok = true })
    CreateThread(function()
        local at = StudioC.PickPed('Who says this line?')
        if at then
            local r = call('dps-studio:voicePlace', d.id, at)
            notify(r.ok, r.ok and 'Done. They say it when someone walks up' or (r.err or 'Not saved'))
        end
        show('voices')
    end)
end)

RegisterNUICallback('spotMark', function(d, cb)
    StudioC.MarkSpot('spot', type(d.label) == 'string' and d.label or '')
    cb({ ok = true })
end)

RegisterNUICallback('doors', function(_, cb)
    leave()
    cb({ ok = true })
    ExecuteCommand('doorlock')
end)

RegisterNUICallback('fleet', function(_, cb)
    leave()
    cb({ ok = true })
    ExecuteCommand('fleet')
end)

-- DPS 2026-11-12: the door button on the panel opens the portals list (client/portals.lua)
RegisterNUICallback('portals', function(_, cb)
    leave()
    cb({ ok = true })
    ExecuteCommand('portals')
end)

RegisterNetEvent('dps-studio:changed', function()
    if open then nui({ action = 'changed', here = StudioC.RoomHere() }) end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    StudioC.stopping = true
    if pv.on then previewStop() end
    FreezeEntityPosition(cache.ped, false)
    SetNuiFocus(false, false)
end)

-- ---------------------------------------------------------------- NUI: portals tab and room tools
-- DPS 2026-11-12 (Damon: "can't we put buttons in studio to do this, not just commands, make it easy").
-- The Portals tab and the room buttons do with a click what /portal, /portals, /roomowner, /roommanage,
-- /roomshell and /roomexit do when typed. The commands stay as a second way in.
RegisterNUICallback('portalList', function(_, cb)
    local info = lib.callback.await('dps-studio:portalList', false)
    cb(info and info.list or {})
end)

RegisterNUICallback('portalNew', function(d, cb)
    local ok, res = lib.callback.await('dps-studio:portalCreate', false, d.label, mySpot())
    cb({ ok = ok and true or false, err = not ok and (res or 'Not saved') or nil })
end)

RegisterNUICallback('portalSet', function(d, cb)
    local value = d.value
    if d.here then value = mySpot() end
    local ok, words = lib.callback.await('dps-studio:portalSet', false, d.id, d.what, value)
    cb({ ok = ok and true or false, err = not ok and (words or 'Not saved') or nil })
end)

RegisterNUICallback('portalGo', function(d, cb)
    local x, y, z = tonumber(d.x), tonumber(d.y), tonumber(d.z)
    if not (x and y and z) then return cb({ ok = false }) end
    leave()
    tpTo(x, y, z, tonumber(d.h) or 0.0)
    cb({ ok = true })
end)

RegisterNUICallback('portalWho', function(d, cb)
    leave()
    cb({ ok = true })
    StudioC.OpenManage('portal:' .. tostring(d.id))
end)

RegisterNUICallback('portalOwner', function(d, cb)
    leave()
    cb({ ok = true })
    CreateThread(function() StudioC.SetOwner('portal:' .. tostring(d.id)) end)
end)

RegisterNUICallback('roomTool', function(d, cb)
    local name, tool = d.name, d.tool
    cb({ ok = true })
    if type(name) ~= 'string' or not StudioC.rooms[name] then return end
    leave()
    CreateThread(function()
        if tool == 'roomOwner' then StudioC.SetOwner(name)
        elseif tool == 'roomManage' then StudioC.OpenManage(name)
        elseif tool == 'roomShell' then StudioC.PlaceShell(name)
        elseif tool == 'roomExitAdd' then StudioC.RoomExit(name)
        elseif tool == 'roomExitRemove' then StudioC.RoomExit(name, 'remove') end
    end)
end)

-- ---------------------------------------------------------------- Esc never opens the pause menu in Studio
-- DPS 2026-11-12 (Damon: "have the esc key disabled for the menu while I'm using /studio, it keeps
-- interrupting what I'm doing"). Esc closes a Studio screen or menu; the same key press then reached
-- the game the moment that screen let go, and the pause menu opened on top of the work.
-- While Studio is in use the pause menu keys are held off: while the panel or one of its menus is up,
-- while placing or walking, and for a moment after any of them closes. Nothing changes for players,
-- or for staff who have not touched Studio in the last two minutes.
function StudioC.Touch() StudioC.activeUntil = GetGameTimer() + 120000 end

-- The DPS HUD is away while Studio is in use: the panel, and every tool that places, edits or walks.
-- It is done here and not in each tool, so no way out can forget to bring it back. It waits a moment
-- before it comes back, so it does not blink between the panel and a tool.
local hudAway, usedAt = false, 0
local function hud(inUse, now)
    if inUse then usedAt = now end
    local away = inUse or (hudAway and now - usedAt < 500)
    if away == hudAway then return end
    hudAway = away
    if GetResourceState('dps_hud') == 'started' then exports.dps_hud:Away('studio', away) end
end

-- Writes to the game log what an Esc press met: who held it, and whether the pause menu opened.
-- "held by studio no" with "pause menu no" means something other than Studio stopped it.
local function escPressed(focused, isOpen, sinceFocus)
    local busy, off = StudioC.busy or false, not IsControlEnabled(0, 200)
    local held = focused or isOpen or busy or sinceFocus < 800
    SetTimeout(600, function()
        local function yes(v) return v and 'yes' or 'no' end
        print(('[dps-studio] esc: held by studio %s (panel %s, tool %s, a screen %s) | already off %s | pause menu %s'):format(
            yes(held), yes(isOpen), yes(busy), yes(focused), yes(off), yes(IsPauseMenuActive())))
    end)
end

CreateThread(function()
    local wasFocused, focusLost = false, 0
    while true do
        local now = GetGameTimer()
        local inUse = open or StudioC.busy or false
        hud(inUse, now)
        if inUse then StudioC.activeUntil = now + 120000 end
        if (StudioC.activeUntil or 0) <= now then
            wasFocused = false
            Wait(250)
        else
            local focused = IsNuiFocused()
            if focused then wasFocused = true
            elseif wasFocused then wasFocused, focusLost = false, now end
            if IsControlJustPressed(0, 200) or IsDisabledControlJustPressed(0, 200) then escPressed(focused, open, now - focusLost) end
            if focused or open or StudioC.busy or now - focusLost < 800 then
                DisableControlAction(0, 199, true)   -- P, pause
                DisableControlAction(0, 200, true)   -- Esc, pause
                DisableControlAction(0, 322, true)   -- Esc
                if IsPauseMenuActive() then SetPauseMenuActive(false) end
            end
            Wait(0)
        end
    end
end)
