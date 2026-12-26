-- CLIENT (admin). The shell booth: pictures of the inside of every shell in the Shells tab.
-- A shell is often a sealed box, so the camera goes inside. The floor is mapped with rays, the
-- fewest spots that see all of it are picked (Studio.PickViews), and each gets one picture, so a
-- closed room has its own. One more is taken from above with the roof left out.
-- The server files them as photos/shells/<model>_1.webp and so on. Backspace stops; the next run
-- carries on.

StudioC = StudioC or {}

local MAX_VIEWS <const> = 4
local EYE <const> = 0.6          -- a floor spot is kept 1 m up, so this puts the camera at 1.6 m
local FOV <const> = 65.0
local PITCH <const> = -8.0
local FOV_TOP <const> = 30.0
local POWER <const> = 1.5        -- lamp strength for the first try of a picture
local WANT <const> = 115         -- the brightness aimed for, 0 to 255
local TRIES <const> = 4

local function valid(name) return type(name) == 'string' and #name <= 64 and name:match('^[%w_%-]+$') ~= nil end

---What stands in the way on a straight line, or nil. Only the world and props count.
local function ray(a, b)
    local _, hit, pos = GetShapeTestResult(StartExpensiveSynchronousShapeTestLosProbe(a.x, a.y, a.z, b.x, b.y, b.z, 1 | 16, cache.ped, 7))
    return hit == 1 and pos or nil
end

---Every floor spot inside, on every storey: a floor with a ceiling 2 to 7 m above it.
local function floorSpots(at, mn, mx)
    local step = math.max(0.9, math.sqrt((mx.x - mn.x) * (mx.y - mn.y) / 160))
    local top, bottom = at.z + mx.z + 1.0, at.z + mn.z - 1.0
    local out = {}
    for x = mn.x + 0.5, mx.x - 0.5, step do
        for y = mn.y + 0.5, mx.y - 0.5, step do
            local wx, wy = at.x + x, at.y + y
            local above = ray(vec3(wx, wy, top), vec3(wx, wy, bottom))
            for _ = 1, 8 do
                if not above then break end
                local below = ray(vec3(wx, wy, above.z - 0.3), vec3(wx, wy, bottom))
                if below and above.z - below.z >= 2.0 and above.z - below.z <= 7.0 then
                    out[#out + 1] = { x = wx, y = wy, z = below.z + 1.0, roof = above.z }
                end
                above = below
            end
        end
        Wait(0)
    end
    return out
end

---The spots with room for a camera, and a test of whether two spots see each other.
local function sight(spots)
    local clear, seen, asked = {}, {}, 0
    for i, s in ipairs(spots) do
        local eye = vec3(s.x, s.y, s.z + EYE)
        clear[i] = true
        for a = 0, 315, 45 do
            local r = math.rad(a)
            if ray(eye, eye + vec3(math.cos(r) * 0.35, math.sin(r) * 0.35, 0.0)) then clear[i] = false break end
        end
    end
    return clear, function(i, j)
        if i > j then i, j = j, i end
        local k = i * 10000 + j
        if seen[k] == nil then
            local a, b = spots[i], spots[j]
            seen[k] = ray(vec3(a.x, a.y, a.z + EYE), vec3(b.x, b.y, b.z + EYE)) == nil
            asked = asked + 1
            if asked % 400 == 0 then Wait(0) end
        end
        return seen[k]
    end
end

---Lamps for a view: one over the camera and one under the ceiling in the middle of what it sees.
local function lampsFor(spots, view, power)
    local cam = spots[view.i]
    local x, y, z, roof, far = 0.0, 0.0, 0.0, 0.0, 3.0
    for _, j in ipairs(view.seen) do
        local s = spots[j]
        x, y, z, roof = x + s.x, y + s.y, z + s.z, roof + s.roof
        far = math.max(far, #(vec3(s.x, s.y, s.z) - vec3(cam.x, cam.y, cam.z)))
    end
    local n = #view.seen
    return {
        { x = cam.x, y = cam.y, z = math.min(cam.roof - 0.3, cam.z + 1.1), range = far + 4.0, power = power },
        { x = x / n, y = y / n, z = math.min(roof / n - 0.4, z / n + 1.4), range = far + 4.0, power = power },
    }
end

---One picture, taken again with more or less lamp light until it is neither dark nor blown out.
---The strength that worked is where the next picture of the same shell starts.
---@return string? data, number power
local function take(model, power, light)
    local start, best, bestOff, bestPower = power, nil, nil, power
    for try = 1, TRIES do
        light(power)
        Wait(500)   -- the game's eye takes a moment to get used to the light
        local data, seen = StudioC.Stage.View(model)
        if not data then break end
        if not seen then return data, power end
        if seen.spread < 3 then
            if try > 1 then return nil, start end   -- one flat colour, twice: nothing in view
        else
            local off = math.abs(seen.mean - WANT) + seen.blown * 200
            if not best or off < bestOff then best, bestOff, bestPower = data, off, power end
            if seen.mean >= 80 and seen.mean <= 165 and seen.blown < 0.12 then break end
        end
        power = (seen.mean > 165 or seen.blown >= 0.12) and power / 3 or power * 2.5
    end
    return best, bestPower
end

---@return string? why nil when the shell has its pictures
local function photograph(model, at, hash)
    local Stage = StudioC.Stage
    local mn, mx = GetModelDimensions(hash)
    local mid = at + (mn + mx) / 2
    SetEntityCoordsNoOffset(cache.ped, mid.x, mid.y, mid.z, false, false, false)   -- the walls only answer near the player
    local spots, t = {}, GetGameTimer() + 5000
    repeat
        Wait(250)
        spots = floorSpots(at, mn, mx)
    until #spots > 0 or GetGameTimer() > t
    if #spots == 0 then return 'nofloor' end
    local clear, sees = sight(spots)
    local views = Studio.PickViews(spots, clear, sees, MAX_VIEWS)
    if #views == 0 then return 'nofloor' end
    print(('[dps-studio] shell %s: %d floor spots, %d views'):format(model, #spots, #views))

    local done, power, data = 0, POWER, nil
    local function save(key, data)
        local ok, err = lib.callback.await('dps-studio:shellSave', false, model, key, data)
        if not ok then print(('[dps-studio] shell %s picture %s: %s'):format(model, key, tostring(err))) end
        return ok == true
    end
    for _, v in ipairs(views) do
        local s = spots[v.i]
        Stage.Look(vec3(s.x, s.y, s.z + EYE), v.heading, PITCH, FOV)
        data, power = take(model, power, function(p) Stage.Lamps(lampsFor(spots, v, p)) end)
        if data and save(tostring(done + 1), data) then done = done + 1 end
    end
    if done == 0 then return 'empty' end

    -- From above. The camera leaves out all that is nearer than a cut 2.1 m over the top floor.
    local floor = -math.huge
    for _, s in ipairs(spots) do floor = math.max(floor, s.z - 1.0) end
    local w, d = mx.x - mn.x, mx.y - mn.y
    local turn = d > w and 90.0 or 0.0
    local long, short = math.max(w, d), math.min(w, d)
    local wide = GetAspectRatio(false)
    local dist = math.max(short, long / wide) * 0.55 / math.tan(math.rad(FOV_TOP / 2)) + 3.0
    Stage.Look(vec3(mid.x, mid.y, floor + dist), turn, -90.0, FOV_TOP, dist - 2.1)
    data = take(model, power, function(p)
        local all = {}
        for _, v in ipairs(views) do for _, l in ipairs(lampsFor(spots, v, p)) do all[#all + 1] = l end end
        Stage.Lamps(all)
    end)
    local above = data ~= nil and save('top', data)
    lib.callback.await('dps-studio:shellDone', false, model, done, above)
end

function StudioC.ShellBooth(models)
    local Stage = StudioC.Stage
    if type(models) ~= 'table' or #models == 0 then return end
    if not Stage.Open(true) then return end
    local at = Stage.SPOT
    local done, skipped, total = 0, 0, #models
    local started = GetGameTimer()
    for i, model in ipairs(models) do
        if Stage.Stopped() then break end
        if valid(model) then
            Stage.Progress('Shell photos', i, total, i > 3 and (GetGameTimer() - started) / (i - 1) or nil)
            local hash = joaat(model)
            print(('[dps-studio] shell %s: loading for its pictures'):format(model))
            lib.callback.await('dps-studio:shellStart', false, model)   -- crash skip: the server knows which one is up
            local why = 'failed'
            local obj = 0
            if IsModelInCdimage(hash) and pcall(lib.requestModel, hash, 15000) then
                obj = CreateObjectNoOffset(hash, at.x, at.y, at.z, false, false, false)
            end
            if obj ~= 0 then
                FreezeEntityPosition(obj, true)
                local ok, res = pcall(photograph, model, at, hash)
                if ok then why = res else print(('[dps-studio] shell %s: %s'):format(model, tostring(res))) end
                Stage.Lamps(nil)
                DeleteEntity(obj)
            end
            SetModelAsNoLongerNeeded(hash)
            if why then
                skipped = skipped + 1
                lib.callback.await('dps-studio:shellSkip', false, model, why)
                print(('[dps-studio] shell %s: %s, skipped'):format(model,
                    why == 'nofloor' and 'no floor found inside' or why == 'empty' and 'no picture came out' or 'will not load'))
            else
                done = done + 1
            end
            Wait(100)
        end
    end
    lib.callback.await('dps-studio:shellStart', false, false)   -- run over: no shell is up
    local stopped = Stage.Stopped()
    Stage.Close()
    print(('[dps-studio] shell booth: %d done, %d skipped, %d asked for'):format(done, skipped, total))
    lib.notify({ type = 'success', description = ('Shell photos: %d shells done%s%s'):format(done,
        skipped > 0 and (', ' .. skipped .. ' skipped') or '', stopped and '. Stopped, it carries on next time.' or '.') })
end
