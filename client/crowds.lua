-- CLIENT. DPS 2026-10-22: club crowds (see shared/crowds.lua). Each venue is a circle; walking into it
-- spawns that venue's crowd on this player's game only (local peds, never networked), walking out
-- removes it. Admins edit venues with /crowd.

local venues = {}
local points = {}     -- key -> lib.points object
local peds = {}       -- key -> { ped, ... }
local gen = {}        -- key -> number; a spawn still loading for an old generation drops its peds
local inside = {}     -- key -> true while this player is in the venue

local function load(hash)
    if not IsModelInCdimage(hash) then return false end
    return pcall(lib.requestModel, hash, 10000)
end

local function despawn(key)
    gen[key] = (gen[key] or 0) + 1
    for _, p in ipairs(peds[key] or {}) do if DoesEntityExist(p) then DeleteEntity(p) end end
    peds[key] = nil
end

local WORLD <const>, THINGS <const> = 1, 16
local TOES <const> = { 2108, 20781 }
local TOE_UP <const> = 0.03      -- metres a toe bone is above the floor when the foot is on it
local LOAD_TIME <const> = 20000  -- ms the room gets to load before a spot is left out

---The real floor at a spot: the closest one to the saved height, never the saved height itself.
local function floorAt(s)
    local best
    for _, what in ipairs({ WORLD, WORLD + THINGS }) do
        local ray = StartExpensiveSynchronousShapeTestLosProbe(s.x, s.y, s.z + 1.2, s.x, s.y, s.z - 3.0, what, 0, 7)
        local _, hit, at = GetShapeTestResult(ray)
        if (hit == true or hit == 1) and (not best or math.abs(at.z - s.z) < math.abs(best - s.z)) then best = at.z end
    end
    return best
end

---Face and clothes from the plan's dice, so every player sees the same person.
local function dress(ped, roll)
    for part = 0, 11 do
        local kinds = GetNumberOfPedDrawableVariations(ped, part)
        if kinds > 0 then
            local kind = roll(0, kinds - 1)
            local colours = GetNumberOfPedTextureVariations(ped, part, kind)
            local colour = colours > 0 and roll(0, colours - 1) or 0
            if colours > 0 and IsPedComponentVariationValid(ped, part, kind, colour) then
                SetPedComponentVariation(ped, part, kind, colour, 0)
            else
                SetPedComponentVariation(ped, part, 0, 0, 0)
            end
        end
    end
    ClearAllPedProps(ped)
end

---One person, on the floor and not to be seen yet.
local function place(hash, s, floor, roll)
    local p = CreatePed(4, hash, s.x, s.y, floor, (s.h or 0.0) + 0.0, false, true)
    SetEntityAlpha(p, 0, false)
    FreezeEntityPosition(p, true)
    SetEntityCoordsNoOffset(p, s.x, s.y, floor + 1.0, false, false, false)
    SetEntityHeading(p, (s.h or 0.0) + 0.0)
    SetEntityInvincible(p, true)
    SetBlockingOfNonTemporaryEvents(p, true)
    SetPedCanRagdoll(p, false)
    dress(p, roll)
    return p
end

---The lowest toe over half a second of the dance, against the floor. Off by more than a finger: put right.
local function settle(people, stale)
    for _ = 1, 10 do
        Wait(50)
        if stale() then return 0.0 end
        for _, one in ipairs(people) do
            if DoesEntityExist(one.ped) then
                ForcePedAiAndAnimationUpdate(one.ped, false, false)
                for _, bone in ipairs(TOES) do
                    local z = GetPedBoneCoords(one.ped, bone, 0.0, 0.0, 0.0).z
                    if not one.low or z < one.low then one.low = z end
                end
            end
        end
    end
    local most = 0.0
    for _, one in ipairs(people) do
        local off = one.low and one.low - one.floor - TOE_UP or 0.0
        if math.abs(off) > 0.03 and math.abs(off) < 1.5 and DoesEntityExist(one.ped) then
            local at = GetEntityCoords(one.ped)
            SetEntityCoordsNoOffset(one.ped, at.x, at.y, at.z - off, false, false, false)
            if math.abs(off) > math.abs(most) then most = off end
        end
    end
    return most
end

local function show(people)
    CreateThread(function()
        for alpha = 51, 204, 51 do
            for _, one in ipairs(people) do if DoesEntityExist(one.ped) then SetEntityAlpha(one.ped, alpha, false) end end
            Wait(60)
        end
        for _, one in ipairs(people) do if DoesEntityExist(one.ped) then ResetEntityAlpha(one.ped) end end
    end)
end

local function spawn(key)
    local v = venues[key]
    if not v then return end
    despawn(key)
    local my = gen[key]
    local list, people = {}, {}
    peds[key] = list
    local function stale() return gen[key] ~= my end

    local plan = StudioCrowd.Plan(key, v, GetCloudTimeAsInt() // 86400)
    if #plan == 0 then return end
    if not pcall(lib.requestAnimDict, StudioCrowd.DANCE_DICT, 10000) then return end

    local untilT, out, saved = GetGameTimer() + LOAD_TIME, 0, 0.0
    for i, one in ipairs(plan) do
        local floor = floorAt(one.spot)
        while not floor and GetGameTimer() < untilT do   -- the room is still loading
            Wait(250)
            if stale() then return end
            floor = floorAt(one.spot)
        end
        local def = one.staff
        local h = joaat(one.model)
        if floor and not load(h) and def and def.fallback then h = joaat(def.fallback); load(h) end
        if stale() then return end
        if floor and HasModelLoaded(h) then
            local p = place(h, one.spot, floor, one.roll)
            list[#list + 1] = p
            people[#people + 1] = { ped = p, floor = floor }
            if math.abs(one.spot.z - floor) > math.abs(saved) then saved = one.spot.z - floor end
            local dict, clip = def and def.dict or StudioCrowd.DANCE_DICT, def and def.clip or one.dance
            if def and not def.dict then
                TaskStartScenarioInPlace(p, def.scenario, 0, true)
            elseif pcall(lib.requestAnimDict, dict, 5000) then
                if stale() then return end
                TaskPlayAnim(p, dict, clip, 8.0, -8.0, -1, 1, one.at, false, false, false)
            end
            SetModelAsNoLongerNeeded(h)
        else
            out = out + 1
        end
        if i % 3 == 0 then Wait(0) end   -- spread the work over a few frames
        if stale() then return end
    end

    Wait(800)   -- the dance blends in first
    if stale() then return end
    local most = settle(people, stale)
    if stale() then return end
    show(people)
    lib.print.info(('crowd %s: %d people, %d left out, saved height was off by %.2f m at most, feet put right by %.2f m at most'):format(key, #people, out, saved, most))
end

local function setVenues(list)
    for key, pt in pairs(points) do pt:remove(); despawn(key) end
    points, venues = {}, type(list) == 'table' and list or {}
    local was = inside
    inside = {}
    for key, v in pairs(venues) do
        points[key] = lib.points.new({
            coords = vec3(v.x, v.y, v.z),
            distance = v.radius,
            onEnter = function() inside[key] = true; CreateThread(function() spawn(key) end) end,
            onExit = function() inside[key] = nil; despawn(key) end,
        })
        if was[key] then inside[key] = true; CreateThread(function() spawn(key) end) end   -- an edit shows at once
    end
end

RegisterNetEvent('dps-studio:crowds', setVenues)
CreateThread(function() setVenues(lib.callback.await('dps-studio:crowds', false)) end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for key in pairs(peds) do despawn(key) end
end)

-- ---------------------------------------------------------------- admin: /crowd
local HELP = '/crowd new <name> [words] · dance · staff dj|bartender|bouncer · level off|light|packed · undo [staff] · size <m> · info · show · delete'

---Draws every spot of the venue you stand in for 30 seconds: dance spots blue, staff orange.
local function show()
    local me = GetEntityCoords(cache.ped)
    local key
    for k, v in pairs(venues) do if #(me - vec3(v.x, v.y, v.z)) <= v.radius + 5.0 then key = k end end
    if not key then return lib.notify({ type = 'error', description = 'You are not inside any venue' }) end
    local v, untilT = venues[key], GetGameTimer() + 30000
    CreateThread(function()
        while GetGameTimer() < untilT do
            for _, s in ipairs(v.dance or {}) do DrawMarker(1, s.x, s.y, s.z, 0, 0, 0, 0, 0, 0, 0.5, 0.5, 0.6, 80, 160, 255, 160, false, false, 2, false, nil, nil, false) end
            for _, s in ipairs(v.staff or {}) do DrawMarker(1, s.x, s.y, s.z, 0, 0, 0, 0, 0, 0, 0.6, 0.6, 0.8, 255, 122, 69, 180, false, false, 2, false, nil, nil, false) end
            Wait(0)
        end
    end)
    lib.notify({ type = 'inform', description = ('%s: %d dance spots (blue), %d staff (orange) for 30 s'):format(v.label, #(v.dance or {}), #(v.staff or {})) })
end

RegisterCommand('crowd', function(_, args)
    local action = (args[1] or ''):lower()
    if action == '' or action == 'help' then return lib.notify({ type = 'inform', description = HELP, duration = 12000 }) end
    if action == 'show' then return show() end
    local c = GetEntityCoords(cache.ped)
    local p = { x = c.x, y = c.y, z = c.z - 1.0, h = GetEntityHeading(cache.ped) }   -- the floor under your feet
    local arg = args[2]
    if action == 'new' then arg = { key = args[2], label = table.concat(args, ' ', 3) }
    elseif action == 'size' then action = 'radius'
    elseif arg then arg = arg:lower() end
    local ok, msg = lib.callback.await('dps-studio:crowdEdit', false, action, arg, p)
    lib.notify({ type = ok and 'success' or 'error', description = msg or (ok and 'Done' or 'Failed') })
end, false)
