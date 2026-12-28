-- CLIENT. Writes to the game log who falls near this player, from where, and which script made them:
-- somebody put on a floor that is not there screams on the way down and is gone before you see them.
-- It only looks; nobody is moved or taken away.

local NEAR <const> = 150.0      -- metres
local FAST <const> = -7.0       -- metres a second: a step off a kerb or a jump is slower
local LINES <const> = 60        -- at most, each time the game is started

-- GetEntityPopulationType: who put them there
local KINDS <const> = { [0] = 'unknown', 'permanent', 'random parked', 'the game, patrol', 'the game, scenario', 'the game, walking about', 'permanent', 'a script' }

local first = {}        -- [ped] = where they were when first seen
local told = {}
local lines = 0

CreateThread(function()
    while lines < LINES do
        local me, here = GetEntityCoords(PlayerPedId()), {}
        for _, ped in ipairs(GetGamePool('CPed')) do
            local at = GetEntityCoords(ped)
            if not IsPedAPlayer(ped) and #(at - me) < NEAR then
                here[ped] = first[ped] or at
                if not told[ped] and GetEntityVelocity(ped).z < FAST and not IsPedInAnyVehicle(ped, true) then
                    told[ped] = true
                    lines = lines + 1
                    local from = here[ped]
                    print(('[dps-studio] falling: model %d at %.1f, %.1f, %.1f, first seen at %.1f, %.1f, %.1f | made by %s (%s) | shared %s | interior there %d | you at %.1f, %.1f, %.1f'):format(
                        GetEntityModel(ped), at.x, at.y, at.z, from.x, from.y, from.z, tostring(GetEntityScript(ped)),
                        KINDS[GetEntityPopulationType(ped)] or '?', tostring(NetworkGetEntityIsNetworked(ped)),
                        GetInteriorAtCoords(from.x, from.y, from.z), me.x, me.y, me.z))
                end
            end
        end
        first = here
        for ped in pairs(told) do if not here[ped] then told[ped] = nil end end
        Wait(400)
    end
end)
