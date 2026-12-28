-- CLIENT (admin). The door finder, in /studio > Shells. dps_housing needs to know where the front
-- door of a shell is before a home can be made in it. This goes along the walls of a shell with rays,
-- looks for what is shaped like a door (Studio.DoorRuns) and shows its best guess. The admin takes
-- it, looks at the next guess, or stands on the right spot. dps_housing saves it.

StudioC = StudioC or {}

local STEP <const> = 0.1                         -- how far apart a wall is measured
local LOW <const>, MID <const>, HIGH <const>, TOP <const> = 0.25, 1.0, 1.8, 2.45   -- heights over the floor
local BACK <const> = 0.5                         -- a wall is measured from this far in front of it
local STAND <const> = 0.8                        -- how far from the door people come in
local MOST <const> = 8                           -- guesses kept
local FEET <const> = 3.28084
local WAYS <const> = { vec3(1.0, 0.0, 0.0), vec3(-1.0, 0.0, 0.0), vec3(0.0, 1.0, 0.0), vec3(0.0, -1.0, 0.0) }

---How far a wall is from `a` along `way`, and what it is made of. Nil when there is none within `far`.
local function feel(a, way, far)
    local b = a + way * far
    local _, hit, pos, _, material = GetShapeTestResultIncludingMaterial(StartExpensiveSynchronousShapeTestLosProbe(a.x, a.y, a.z, b.x, b.y, b.z, 1 | 16, cache.ped, 7))
    if hit ~= 1 then return nil end
    return #(pos - a), material
end

local function floorUnder(p)
    local hit = StudioC.Ray(vec3(p.x, p.y, p.z), vec3(p.x, p.y, p.z - 1.6))
    return hit and hit.z
end

---The straight walls seen from the floor spots, each once: { way, level, floor, wall, from, to, outer }.
---`wall` is where it is along `way`; `from` and `to` are its ends, across.
local function wallsOf(spots, reach)
    local list, byKey = {}, {}
    for n, s in ipairs(spots) do
        if s.inside then
            local eye = vec3(s.x, s.y, s.z)
            for w, way in ipairs(WAYS) do
                local d = feel(eye, way, reach)
                if d then
                    local alongX = way.x ~= 0.0
                    local at = eye + way * d
                    local wall = alongX and at.x or at.y
                    local across = alongX and s.y or s.x
                    local key = ('%d %d %.0f'):format(w, s.level, wall / 0.3)
                    local e = byKey[key]
                    if not e then
                        e = { way = way, alongX = alongX, level = s.level, floor = s.z - 1.0, wall = wall, from = across, to = across, seen = 0, open = 0 }
                        byKey[key], list[#list + 1] = e, e
                    end
                    e.from, e.to, e.seen = math.min(e.from, across), math.max(e.to, across), e.seen + 1
                    -- no floor at this height behind the wall: nothing is there, so it is an outside wall
                    local behind = floorUnder(at + way * 0.9)
                    if not behind or math.abs(behind - (s.z - 1.0)) > 0.4 then e.open = e.open + 1 end
                end
            end
        end
        if n % 40 == 0 then Wait(0) end
    end
    for _, e in ipairs(list) do e.outer = e.open >= e.seen * 0.5 end
    return list
end

---A place to come in, in front of a wall: nil when nobody can stand there.
local function guessAt(e, across, width, score)
    local face = e.alongX and vec3(e.wall, across, e.floor + 1.0) or vec3(across, e.wall, e.floor + 1.0)
    local at = face - e.way * STAND
    local floor = floorUnder(at)
    if not floor or math.abs(floor - e.floor) > 0.4 then return nil end
    -- standing at the door, looking into the room
    return { door = vec3(face.x, face.y, floor), way = e.way, width = width, score = score,
        x = at.x, y = at.y, z = floor + 1.0, h = math.deg(math.atan(e.way.x, -e.way.y)) % 360.0 }
end

---The guesses for the shell standing at `at`, best first.
local function findDoors(at, hash)
    local mn, mx = GetModelDimensions(hash)
    local mid = at + (mn + mx) / 2
    SetEntityCoordsNoOffset(cache.ped, mid.x, mid.y, mid.z, false, false, false)   -- the walls only answer near the player
    local spots, t = {}, GetGameTimer() + 5000
    repeat
        Wait(250)
        spots = StudioC.FloorSpots(at, mn, mx)
    until #spots > 0 or GetGameTimer() > t
    local walls = wallsOf(spots, #(mx - mn))
    local found, plain, rays = {}, {}, 0
    for _, e in ipairs(walls) do
        local bonus = (e.outer and 2.0 or -2.0) + (e.level == 1 and 1.0 or 0.0)
        local columns, from = {}, e.from - 0.9
        for i = 1, math.floor((e.to - e.from + 1.8) / STEP) + 1 do
            local across = from + (i - 1) * STEP
            local col = {}
            for name, up in pairs({ low = LOW, mid = MID, high = HIGH, top = TOP }) do
                local start = (e.alongX and vec3(e.wall, across, e.floor + up) or vec3(across, e.wall, e.floor + up)) - e.way * BACK
                local d, material = feel(start, e.way, BACK + 0.4)
                col[name] = d and { d = d, m = material } or nil
            end
            columns[i] = col
            rays = rays + 4
            if i % 40 == 0 then Wait(0) end
        end
        for _, run in ipairs(Studio.DoorRuns(columns, STEP)) do
            local g = guessAt(e, from + (run.middle - 1) * STEP, run.width, run.score + bonus)
            if g then found[#found + 1] = g end
        end
        if e.outer then plain[#plain + 1] = guessAt(e, (e.from + e.to) / 2, 0.9, bonus - 3.0) end
    end
    local doors = #found
    for _, g in ipairs(plain) do found[#found + 1] = g end   -- the middle of an outside wall, when nothing looks like a door
    table.sort(found, function(a, b) return a.score > b.score end)
    local out = {}
    for _, g in ipairs(found) do
        local new = #out < MOST
        for _, o in ipairs(out) do if #(o.door - g.door) < 0.8 then new = false break end end
        if new then out[#out + 1] = g end
    end
    return out, spots, ('%d spots, %d walls, %d places like a door, %d rays'):format(#spots, #walls, doors, rays)
end

local function drawDoor(g)
    local side = vec3(-g.way.y, g.way.x, 0.0) * (g.width / 2)
    local face = g.door - g.way * 0.06
    local up = vec3(0.0, 0.0, 2.1)
    local a, b = face - side, face + side
    for _, l in ipairs({ { a, b }, { a, a + up }, { b, b + up }, { a + up, b + up } }) do
        DrawLine(l[1].x, l[1].y, l[1].z, l[2].x, l[2].y, l[2].z, 255, 122, 69, 255)
    end
    for _, t in ipairs({ { a, b, b + up }, { a, b + up, a + up }, { b + up, b, a }, { a + up, b + up, a } }) do
        DrawPoly(t[1].x, t[1].y, t[1].z, t[2].x, t[2].y, t[2].z, t[3].x, t[3].y, t[3].z, 255, 122, 69, 70)
    end
end

---Stands the admin back from a guess, looking at it.
local function lookAt(g)
    local ped = cache.ped
    local at = vec3(g.x, g.y, g.z) - g.way * 1.6
    local floor = not StudioC.Ray(vec3(g.x, g.y, g.z), at - g.way * 0.4) and floorUnder(at)
    if not floor or math.abs(floor + 1.0 - g.z) > 0.4 then at, floor = vec3(g.x, g.y, g.z), g.z - 1.0 end
    SetEntityCoordsNoOffset(ped, at.x, at.y, floor + 1.0, false, false, false)
    SetEntityHeading(ped, (g.h + 180.0) % 360.0)
    SetGameplayCamRelativeHeading(0.0)
    SetGameplayCamRelativePitch(0.0, 1.0)
end

---The admin walks in the shell and says where the door is.
---@return table? door { x, y, z, h } in the world, string how
local function ask(title, guesses, spots)
    local Stage, n, shown = StudioC.Stage, 1, nil
    local ped = cache.ped
    if #guesses == 0 and spots[1] then SetEntityCoordsNoOffset(ped, spots[1].x, spots[1].y, spots[1].z, false, false, false) end
    if guesses[1] then lookAt(guesses[1]) end
    Stage.Walk(true)
    local door, how
    while not Stage.Stopped() do
        for _, c in ipairs({ 38, 174, 175, 178, 191 }) do DisableControlAction(0, c, true) end
        local g = guesses[n]
        if shown ~= n then
            shown = n
            local keys = g and { { 'E', 'yes, this is the front door' }, { '← →', ('guess %d of %d'):format(n, #guesses) } } or {}
            keys[#keys + 1] = { 'Enter', 'I stand at the door, facing into the room' }
            keys[#keys + 1] = { 'Delete', 'skip this shell' }
            keys[#keys + 1] = { 'Backspace', 'stop' }
            SendNUIMessage({ action = 'keys', title = title .. (g and '' or ' · no door found'), keys = keys })
        end
        if g then
            drawDoor(g)
            if IsDisabledControlJustPressed(0, 38) then door, how = g, ('guess %d of %d'):format(n, #guesses) break end
            local by = IsDisabledControlJustPressed(0, 175) and 1 or IsDisabledControlJustPressed(0, 174) and -1
            if by and #guesses > 1 then
                n = (n - 1 + by) % #guesses + 1
                lookAt(guesses[n])
            end
        end
        if IsDisabledControlJustPressed(0, 191) then
            local c = GetEntityCoords(ped)
            door = { x = c.x, y = c.y, z = c.z, h = GetEntityHeading(ped) }
            local best
            for i, o in ipairs(guesses) do
                local d = #(vec3(o.x, o.y, o.z) - c)
                if not best or d < best.d then best = { i = i, d = d } end
            end
            how = best and ('own spot, guess %d was nearest, %.1f ft off'):format(best.i, best.d * FEET) or 'own spot, no guesses'
            break
        end
        if IsDisabledControlJustPressed(0, 178) then how = 'skipped' break end
        Wait(0)
    end
    Stage.Walk(false)
    return door, how or 'stopped'
end

---The shells with no front door yet, as dps_housing has them, or nil when it is not there.
function StudioC.DoorNeed()
    if GetResourceState('dps_housing') ~= 'started' then return nil end
    local out = {}
    for _, s in ipairs(lib.callback.await('dps_housing:shellList', false) or {}) do
        if not s.ready then out[#out + 1] = s end
    end
    return out
end

function StudioC.DoorFind(models)
    local Stage, want, list = StudioC.Stage, {}, {}
    for _, m in ipairs(models) do want[m] = true end
    for _, s in ipairs(StudioC.DoorNeed() or {}) do if want[s.model] then list[#list + 1] = s end end
    if #list == 0 or not Stage.Open(true) then return end
    local at, saved = Stage.SPOT, 0
    for i, s in ipairs(list) do
        if Stage.Stopped() then break end
        local title = ('%s · %d of %d'):format(s.label, i, #list)
        SendNUIMessage({ action = 'keys', title = title, keys = { { 'Wait', 'looking for the door' }, { 'Backspace', 'stop' } } })
        local hash, obj = joaat(s.model), 0
        lib.callback.await('dps-studio:checkStart', false, s.model)   -- a shell that takes the game down is left out next time
        if IsModelInCdimage(hash) and pcall(lib.requestModel, hash, 15000) then
            obj = CreateObjectNoOffset(hash, at.x, at.y, at.z, false, false, false)
        end
        if obj ~= 0 then
            FreezeEntityPosition(obj, true)
            StudioC.Stage.Look(at + vec3(0.0, 0.0, 60.0), 0.0, 89.0, 40.0)   -- the sky, while it is measured
            local ok, guesses, spots, note = pcall(findDoors, at, hash)
            if not ok then
                print(('[dps-studio] door finder %s: %s'):format(s.model, guesses))
                guesses, spots, note = {}, {}, 'failed'
            end
            local door, how = nil, 'nothing to stand on'
            if #spots > 0 then door, how = ask(title, guesses, spots) end
            print(('[dps-studio] door finder %s: %s (%s)'):format(s.model, how, note))
            if door then
                local done, why = lib.callback.await('dps_housing:saveShellDoor', false, s.model,
                    { x = door.x - at.x, y = door.y - at.y, z = door.z - at.z, h = door.h + 0.0 },
                    { label = s.label, type = s.type, description = s.description, furnished = s.furnished, rooms = s.rooms, bedrooms = s.bedrooms, bathrooms = s.bathrooms })
                if done then saved = saved + 1 else lib.notify({ type = 'error', description = ('%s not saved: %s'):format(s.label, why) }) end
            end
            DeleteEntity(obj)
        else
            print(('[dps-studio] door finder %s: the game would not load it'):format(s.model))
        end
        SetModelAsNoLongerNeeded(hash)
        Wait(100)
    end
    lib.callback.await('dps-studio:checkStart', false, false)
    Stage.Close()
    print(('[dps-studio] door finder: %d of %d saved'):format(saved, #list))
    lib.notify({ type = 'success', description = ('Front doors: %d of %d saved'):format(saved, #list) })
end
