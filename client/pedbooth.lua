-- CLIENT (admin). The ped booth: one full-body picture of every ped the clothing screen offers.
-- The list comes from dps_appearance (its PedModels export), so the pictures always match the
-- cards. Each ped stands on the photo stage (client/stage.lua) and is cut out to a square webp,
-- which the server files as photos/peds/<model>.webp. Backspace stops; the next run carries on.

StudioC = StudioC or {}

local APPEARANCE = 'dps_appearance'
local FOV = 24.0
local OUT = { w = 384, h = 384, quality = 0.85, whole = true }
local IDLE = 'move_m@generic'
-- a ped faces +Y: the camera stands in front, a little to one side, just above the middle
local DIR = vec3(-math.sin(math.rad(18.0)), math.cos(math.rad(18.0)), 0.06)
-- an animal is long, so it is seen more from the side
local DIR_ANIMAL = vec3(-math.sin(math.rad(50.0)), math.cos(math.rad(50.0)), 0.18)

local function valid(name) return type(name) == 'string' and #name <= 64 and name:match('^[%w_%-]+$') ~= nil end

---Ped models still without a picture, and how many have one.
function StudioC.PedList()
    local r = lib.callback.await('dps-studio:pedList', false)
    if type(r) ~= 'table' or GetResourceState(APPEARANCE) ~= 'started' then return nil end
    local ok, all = pcall(function() return exports[APPEARANCE]:PedModels() end)
    if not ok or type(all) ~= 'table' then return nil end
    local need, seen = {}, {}
    for _, name in ipairs(all) do
        name = valid(name) and name:lower() or nil
        if name and not seen[name] then
            seen[name] = true
            local hash = joaat(name)
            if not r.done[name] and IsModelInCdimage(hash) and IsModelAPed(hash) then need[#need + 1] = name end
        end
    end
    -- people first, animals after
    table.sort(need, function(a, b)
        local x, y = a:find('^a_c_') ~= nil, b:find('^a_c_') ~= nil
        if x ~= y then return y end
        return a < b
    end)
    return { need = need, have = r.have or 0, address = r.address == true }
end

local function dress(ped, model)
    SetPedDefaultComponentVariation(ped)
    if model == 'mp_m_freemode_01' or model == 'mp_f_freemode_01' then
        local face = model == 'mp_f_freemode_01' and 21 or 0
        SetPedHeadBlendData(ped, face, face, 0, face, face, 0, 0.5, 0.5, 0.0, false)
    end
end

function StudioC.PedBooth(models)
    local Stage = StudioC.Stage
    if type(models) ~= 'table' or #models == 0 then return end
    if GetResourceState('screencapture') ~= 'started' then
        return lib.notify({ type = 'error', description = 'The ped booth needs screencapture running' })
    end
    if not Stage.Open() then return end
    local idle = pcall(lib.requestAnimDict, IDLE, 5000)
    local at = Stage.SPOT
    local done, failed, skipped, total = 0, 0, 0, #models
    local started = GetGameTimer()
    for i, model in ipairs(models) do
        if Stage.Stopped() then break end
        Stage.Progress('Ped booth', i, total, i > 4 and (GetGameTimer() - started) / (i - 1) or nil)
        local hash = joaat(model)
        lib.callback.await('dps-studio:pedStart', false, model)   -- crash skip: the server knows which one is up
        local function skip(why)
            lib.callback.await('dps-studio:pedSkip', false, model, why)
            skipped = skipped + 1
            print(('[dps-studio] ped %s: %s, skipped'):format(model, why == 'empty' and 'nothing in the frame' or 'will not load'))
        end
        local ped = 0
        if IsModelInCdimage(hash) and IsModelAPed(hash) and pcall(lib.requestModel, hash, 12000) then
            -- a broken ped makes the game throw here (seen: mp_f_boatstaff_01, 26 December 2026)
            local made, made2 = pcall(CreatePed, 4, hash, at.x, at.y, at.z, 0.0, false, false)
            if made then ped = made2 or 0 else print(('[dps-studio] ped %s: %s'):format(model, tostring(made2):sub(1, 160))) end
        end
        if ped == 0 then
            skip('failed')
        else
            SetEntityAsMissionEntity(ped, true, true)   -- or the game clears it away
            SetEntityInvincible(ped, true)
            SetBlockingOfNonTemporaryEvents(ped, true)
            SetPedCanRagdoll(ped, false)
            SetEntityCollision(ped, false, false)
            FreezeEntityPosition(ped, true)
            SetEntityCoordsNoOffset(ped, at.x, at.y, at.z, false, false, false)
            SetEntityHeading(ped, 0.0)
            dress(ped, model)
            local mn, mx = GetModelDimensions(hash)
            local human = IsPedHuman(ped)
            if human then
                if idle then TaskPlayAnim(ped, IDLE, 'idle', 8.0, 8.0, -1, 1, 0.0, false, false, false) end
                Stage.Frame(at, DIR, 2.15, FOV, 0.96)   -- `at` is the hips; 2.15 m takes in the tallest person
            else
                local centre = GetOffsetFromEntityInWorldCoords(ped, (mn.x + mx.x) / 2, (mn.y + mx.y) / 2, (mn.z + mx.z) / 2)
                Stage.Frame(centre, DIR_ANIMAL, math.max(0.4, #(mx - mn)), FOV, 0.8)
            end
            local t = GetGameTimer() + 2500
            repeat Wait(50) until HaveAllStreamingRequestsCompleted(ped) or GetGameTimer() > t   -- clothes and face at full quality
            local b64 = Stage.Picture(model, ped, OUT)
            if b64 == 'empty' then
                skip('empty')
            elseif b64 then
                local saved, err = lib.callback.await('dps-studio:pedSave', false, model, b64)
                if saved then done = done + 1 else failed = failed + 1; print(('[dps-studio] ped %s: %s'):format(model, tostring(err))) end
            else
                failed = failed + 1
                print(('[dps-studio] ped %s: no picture (the shot or the cut did not come back)'):format(model))
            end
            DeleteEntity(ped)
        end
        SetModelAsNoLongerNeeded(hash)
    end
    lib.callback.await('dps-studio:pedStart', false, false)   -- run over: no ped is up
    if idle then RemoveAnimDict(IDLE) end
    local stopped = Stage.Stopped()
    Stage.Close()
    print(('[dps-studio] ped booth: %d saved, %d skipped, %d failed, %d asked for'):format(done, skipped, failed, total))
    lib.notify({ type = 'success', description = ('Ped booth: %d pictures saved%s%s%s'):format(done,
        skipped > 0 and (', ' .. skipped .. ' would not load or showed nothing') or '',
        failed > 0 and (', ' .. failed .. ' not saved') or '', stopped and '. Stopped, it carries on next time.' or '.') })
end

---Where the ped pictures are, for the clothing screen: { base = address, have = { model = version } }.
exports('PedPhotos', function() return lib.callback.await('dps-studio:pedPhotos', false) end)
