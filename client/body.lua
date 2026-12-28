-- CLIENT (admin). The admin's own body while a Studio screen has it. One way to hold it and one way
-- to let go, so nobody is left limp, frozen or in the air. Every hold and every let go is in the log.

StudioC = StudioC or {}

local DOWN <const> = 100.0      -- how far under the spot the ground is looked for
local WATCH <const> = 1500      -- ms after letting go, the body is looked at once more
local hold = 0                  -- counts holds: an older let go must not touch a newer hold

local function yes(v) return v and 'yes' or 'no' end

local function state(ped)
    local c = GetEntityCoords(ped)
    return ('limp %s, falling %s, frozen %s, health %d, at %.1f %.1f %.1f'):format(yes(IsPedRagdoll(ped)), yes(IsPedFalling(ped)),
        yes(IsEntityPositionFrozen(ped)), GetEntityHealth(ped), c.x, c.y, c.z)
end

local function log(text)
    if GetResourceState('dps_core') == 'started' then exports.dps_core:Log(text) else print('[dps-studio] ' .. text) end
end

---A limp or falling body stands up. Frozen like that it stays limp.
function StudioC.Upright()
    local ped = cache.ped
    if IsPedRagdoll(ped) or IsPedFalling(ped) then ClearPedTasksImmediately(ped) end
end

---Call before the body is frozen.
---@param who string which screen, for the log
function StudioC.Hold(who)
    hold = hold + 1
    log(('body held by %s: %s'):format(who, state(cache.ped)))
    StudioC.Upright()
end

---The body's middle for somebody standing at `at`, or nil when there is no ground under it.
local function standing(at)
    local floor = StudioC.Ray(vec3(at.x, at.y, at.z + 0.3), vec3(at.x, at.y, at.z - DOWN))
    if not floor then return nil end
    local wet, water = GetWaterHeight(at.x, at.y, at.z + 1.0)
    if wet and water > floor.z + 1.0 then return at.z end   -- in the water: where they swam
    return floor.z + 1.0
end

---Stands the body on the ground at `at` (its middle) and lets go of it.
---@param at vector3|table
---@param heading number
---@param who string which screen, for the log
function StudioC.LetGo(at, heading, who)
    local mine, ped = hold, cache.ped
    FreezeEntityPosition(ped, true)
    ClearPedTasksImmediately(ped)
    SetEntityCollision(ped, true, true)
    SetEntityCoordsNoOffset(ped, at.x, at.y, at.z, false, false, false)
    SetEntityHeading(ped, heading + 0.0)
    SetEntityVisible(ped, true, false)
    local z
    local t = GetGameTimer() + 6000
    repeat
        RequestCollisionAtCoord(at.x, at.y, at.z)
        Wait(50)
        if hold ~= mine then return end
        if #(GetEntityCoords(ped) - vec3(at.x, at.y, at.z)) > 5.0 then   -- another screen has moved them on
            return FreezeEntityPosition(ped, false)
        end
        if HasCollisionLoadedAroundEntity(ped) then z = standing(at) end
    until z or GetGameTimer() > t
    if z then SetEntityCoordsNoOffset(ped, at.x, at.y, z, false, false, false) end
    SetEntityVelocity(ped, 0.0, 0.0, 0.0)
    FreezeEntityPosition(ped, false)
    log(('body let go by %s%s: %s'):format(who, z and '' or ', no ground found', state(ped)))
    CreateThread(function()
        Wait(WATCH)
        if hold ~= mine then return end
        ped = cache.ped
        local stuck = IsPedRagdoll(ped) or IsEntityPositionFrozen(ped)
        log(('body after %s%s: %s'):format(who, stuck and ', still stuck, freed again' or '', state(ped)))
        if not stuck then return end
        FreezeEntityPosition(ped, false)
        ClearPedTasksImmediately(ped)
    end)
end
