-- CLIENT (admin). The shell check: builds every shell in the Shells tab, one by one, stands the
-- admin where Studio would put them and sees whether the floor holds. The server keeps the result
-- of each (server/shellcheck.lua). Backspace stops; the next run carries on.

StudioC = StudioC or {}

local FEET <const> = 3.28084
local TRIES <const> = 3          -- places tried before a floor is called bad

local function valid(name) return type(name) == 'string' and #name <= 64 and name:match('^[%w_%-]+$') ~= nil end

---@return string state 'ok', 'open', 'spot', 'falls' or 'nofloor' (see server/shellcheck.lua)
---@return string note the numbers behind it
local function check(at, hash)
    local mn, mx = GetModelDimensions(hash)
    local mid = at + (mn + mx) / 2
    SetEntityCoordsNoOffset(cache.ped, mid.x, mid.y, mid.z, false, false, false)   -- the walls only answer near the player
    local spots, levels, t = {}, 0, GetGameTimer() + 5000
    repeat
        Wait(250)
        spots, levels = StudioC.FloorSpots(at, mn, mx)
    until #spots > 0 or GetGameTimer() > t
    local size = ('box %.0f x %.0f x %.0f ft'):format((mx.x - mn.x) * FEET, (mx.y - mn.y) * FEET, (mx.z - mn.z) * FEET)
    if #spots == 0 then return 'nofloor', size end
    local first, held = spots[1], 0
    for i = 1, math.min(TRIES, #spots) do
        local s = spots[i]
        StudioC.Stage.Look(vec3(s.x, s.y, s.z + 0.6), 0.0, -8.0, 65.0)
        if StudioC.Stands(s) then held = i break end
    end
    local note = ('%d spots, %d floors with rooms, start %.1f ft over the bottom, %d of 8 walls, %s'):format(#spots, levels,
        (first.z - 1.0 - at.z - mn.z) * FEET, first.walls, size)
    if held == 0 then return 'falls', note end
    if held > 1 then return 'spot', note end
    return first.inside and 'ok' or 'open', note
end

function StudioC.ShellCheck(models)
    local Stage = StudioC.Stage
    if type(models) ~= 'table' or #models == 0 then return end
    if not Stage.Open(true) then return end
    local at = Stage.SPOT
    local good, bad, total = 0, 0, #models
    local started = GetGameTimer()
    for i, model in ipairs(models) do
        if Stage.Stopped() then break end
        if valid(model) then
            Stage.Progress('Shell check', i, total, i > 3 and (GetGameTimer() - started) / (i - 1) or nil)
            local hash = joaat(model)
            print(('[dps-studio] shell check %s: loading'):format(model))
            lib.callback.await('dps-studio:checkStart', false, model)   -- crash skip: the server knows which one is up
            local state, note, obj = 'failed', '', 0
            if IsModelInCdimage(hash) and pcall(lib.requestModel, hash, 15000) then
                obj = CreateObjectNoOffset(hash, at.x, at.y, at.z, false, false, false)
            end
            if obj ~= 0 then
                FreezeEntityPosition(obj, true)
                local ok, a, b = pcall(check, at, hash)
                if ok then state, note = a, b else note = tostring(a) end
                DeleteEntity(obj)
            end
            SetModelAsNoLongerNeeded(hash)
            lib.callback.await('dps-studio:checkDone', false, model, state, note)
            print(('[dps-studio] shell check %s: %s, %s'):format(model, state, note))
            if state == 'ok' then good = good + 1 else bad = bad + 1 end
            Wait(100)
        end
    end
    lib.callback.await('dps-studio:checkStart', false, false)   -- run over: no shell is up
    local stopped = Stage.Stopped()
    Stage.Close()
    print(('[dps-studio] shell check: %d good, %d to look at, %d asked for'):format(good, bad, total))
    lib.notify({ type = 'success', description = ('Shell check: %d good, %d to look at%s'):format(good, bad,
        stopped and '. Stopped, it carries on next time.' or '.') })
end
