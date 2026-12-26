-- CLIENT (admin). Where to stand in a shell. Shared by the walk (client/panel.lua), the shell check
-- (client/shellcheck.lua) and the shell photos (client/shellbooth.lua).
-- Every floor is found with rays, on every storey. A spot in a room has walls round it; a spot in
-- the gap under a house, or on its roof, mostly has not. Studio.RankFloors puts the rooms first.

StudioC = StudioC or {}

local COLUMNS <const> = 160      -- how many places the shell's box is measured in
local HEAD_MIN <const>, HEAD_MAX <const> = 1.9, 12.0   -- from floor to ceiling
local TIGHT <const> = 0.35       -- a wall nearer than this leaves no room to stand

local AROUND = {}
for a = 0, 315, 45 do AROUND[#AROUND + 1] = vec3(math.cos(math.rad(a)), math.sin(math.rad(a)), 0.0) end

---What stands in the way on a straight line, or nil. Only the world and props count.
function StudioC.Ray(a, b)
    local _, hit, pos = GetShapeTestResult(StartExpensiveSynchronousShapeTestLosProbe(a.x, a.y, a.z, b.x, b.y, b.z, 1 | 16, cache.ped, 7))
    return hit == 1 and pos or nil
end
local ray = StudioC.Ray

---Every floor of the shell standing at `at`, best place to stand first.
---@return table[] spots { x, y, z (1 m over the floor), roof, walls (0 to 8), clear, inside, level }
---@return integer levels how many floors have rooms
function StudioC.FloorSpots(at, mn, mx)
    local w, d = mx.x - mn.x, mx.y - mn.y
    local step = math.max(0.9, math.sqrt(w * d / COLUMNS))
    local top, bottom = at.z + mx.z + 1.0, at.z + mn.z - 1.0
    local reach = math.sqrt(w * w + d * d)
    local spots = {}
    for x = mn.x + 0.5, mx.x - 0.5, step do
        for y = mn.y + 0.5, mx.y - 0.5, step do
            local wx, wy = at.x + x, at.y + y
            local from, over = top, nil
            for _ = 1, 8 do
                local floor = ray(vec3(wx, wy, from), vec3(wx, wy, bottom))
                if not floor then break end
                -- A ceiling is often solid from below only, so it is looked for from the floor up.
                local roof = ray(vec3(wx, wy, floor.z + 0.3), vec3(wx, wy, top)) or over
                local head = roof and roof.z - floor.z or 0.0
                if head >= HEAD_MIN and head <= HEAD_MAX then
                    local eye, walls, clear = vec3(wx, wy, floor.z + 1.0), 0, true
                    for _, way in ipairs(AROUND) do
                        local wall = ray(eye, eye + way * reach)
                        if wall then
                            walls = walls + 1
                            if #(wall - eye) < TIGHT then clear = false end
                        end
                    end
                    spots[#spots + 1] = { x = wx, y = wy, z = floor.z + 1.0, roof = roof.z, walls = walls, clear = clear }
                end
                over, from = floor, floor.z - 0.3
            end
        end
        Wait(0)
    end
    return Studio.RankFloors(spots, at.z + mn.z)
end

---Stands the player on a spot and lets go.
---@return boolean held false when they dropped through
function StudioC.Stands(spot)
    local ped = cache.ped
    SetEntityCollision(ped, true, true)
    SetEntityCoordsNoOffset(ped, spot.x, spot.y, spot.z + 0.05, false, false, false)
    FreezeEntityPosition(ped, false)
    SetEntityVelocity(ped, 0.0, 0.0, -0.1)
    local t, held = GetGameTimer() + 1300, true
    while held and GetGameTimer() < t do
        Wait(50)
        held = GetEntityCoords(ped).z > spot.z - 1.5
    end
    ClearPedTasksImmediately(ped)
    FreezeEntityPosition(ped, true)
    SetEntityCollision(ped, false, false)
    return held
end
