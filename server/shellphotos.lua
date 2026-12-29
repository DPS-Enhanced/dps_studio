-- SERVER. Shell photos: the shell booth (client/shellbooth.lua) sends up to four pictures of the
-- inside of a shell and one from above. They are filed in photos/shells, handed out from the
-- address in the convar dps:photo_base, with a row per shell. Needs carphotos.lua (DecodeB64).

local ACE = 'dps.entityselector'
local RES = GetCurrentResourceName()
local MAX_B64 = 600000

local photos = {}    -- model -> { v = version, n = pictures inside, top = one from above }
local skipped = {}   -- model -> 'empty', 'nofloor', 'notready', 'failed' or 'crashed'
local trying = {}    -- player -> the shell their booth is on right now
local loaded = false

local function allowed(src) return src and IsPlayerAceAllowed(src, ACE) end
local function base() return (GetConvar('dps:photo_base', '')):gsub('/+$', '') end
local function valid(model) return type(model) == 'string' and #model <= 64 and model:match('^[%w_%-]+$') ~= nil end

local function put(model, state, version, n, top)
    MySQL.query.await([[INSERT INTO dps_studio_shellphotos (model, state, version, inside, above) VALUES (?, ?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE state = VALUES(state), version = VALUES(version), inside = VALUES(inside), above = VALUES(above)]],
        { model, state, version or 0, n or 0, top and 1 or 0 })
end

CreateThread(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS dps_studio_shellphotos (
        model VARCHAR(64) NOT NULL,
        state VARCHAR(8) NOT NULL DEFAULT 'ok',
        version INT NOT NULL DEFAULT 0,
        inside TINYINT NOT NULL DEFAULT 0,
        above TINYINT NOT NULL DEFAULT 0,
        at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
        PRIMARY KEY (model))]])
    -- A shell still marked as being tried was on screen when the server went down.
    MySQL.query.await("UPDATE dps_studio_shellphotos SET state = 'crashed' WHERE state = 'trying'")
    local n, s = 0, 0
    for _, row in ipairs(MySQL.query.await('SELECT model, state, version, inside, above FROM dps_studio_shellphotos') or {}) do
        if row.state == 'ok' then
            photos[row.model] = { v = row.version, n = row.inside, top = tonumber(row.above) == 1 or row.above == true }
            n = n + 1
        else skipped[row.model] = row.state; s = s + 1 end
    end
    loaded = true
    lib.print.info(('shell photos: %d on file, %d skipped'):format(n, s))
end)

---Room counts, kept by dps_housing: counted by a person or taken from the maker's own list.
local function roomCounts()
    local out = {}
    local ok, rows = pcall(function() return MySQL.query.await('SELECT model, rooms, bedrooms, bathrooms FROM dps_housing_shell_facts') end)
    for _, r in ipairs(ok and rows or {}) do out[r.model] = r end
    return out
end

-- Everything the Shells tab shows with a shell: its pictures and its short line.
lib.callback.register('dps-studio:shellPhotos', function(src)
    if not allowed(src) or not loaded then return nil end
    local about, facts = {}, roomCounts()
    for _, m in ipairs(Studio_ShellList()) do about[m] = Studio.ShellAbout(ShellMeta[m], facts[m]) end
    return { base = base() ~= '' and base() .. '/shells' or nil, have = photos, skip = skipped, about = about }
end)

lib.callback.register('dps-studio:shellSkip', function(src, model, why)
    if not allowed(src) or not valid(model) then return false end
    if photos[model] then return true end   -- a new try that failed: the pictures that are there stay
    skipped[model] = (why == 'empty' or why == 'nofloor' or why == 'notready') and why or 'failed'
    put(model, skipped[model])
    return true
end)

-- Crash skip, as in the vehicle booth: a player who leaves while a shell is named was most likely
-- taken out by that shell, so it is marked 'crashed' and later runs leave it alone.
-- again: pictures that are there may be taken once more.
lib.callback.register('dps-studio:shellStart', function(src, model, again)
    if not allowed(src) then return false end
    local was = trying[src]
    trying[src] = nil
    if was and not photos[was] and not skipped[was] then
        MySQL.query.await("DELETE FROM dps_studio_shellphotos WHERE model = ? AND state = 'trying'", { was })
    end
    if not valid(model) or photos[model] and again ~= true then return true end
    trying[src], skipped[model] = model, nil   -- a skipped one gets a fresh go
    if not photos[model] then put(model, 'trying') end
    return true
end)

AddEventHandler('playerDropped', function(reason)
    local model = trying[source]
    if not model then return end
    trying[source] = nil
    if photos[model] or skipped[model] then return end
    skipped[model] = 'crashed'
    put(model, 'crashed')
    lib.print.warn(('shell photo %s: the admin left the server while it was on screen (%s). Marked crashed and skipped.'):format(model, tostring(reason)))
end)

lib.callback.register('dps-studio:shellSave', function(src, model, key, data)
    if not allowed(src) then return false, 'Studio is for admins' end
    if not valid(model) or trying[src] ~= model then return false, 'Not the shell being photographed' end
    if key ~= 'top' and not (type(key) == 'string' and key:match('^[1-4]$')) then return false, 'Not a picture name' end
    if base() == '' then return false, 'No picture address set on the server (dps:photo_base)' end
    local b64 = type(data) == 'string' and data:match('^data:image/webp;base64,(.+)$')
    if not b64 or #b64 < 400 or #b64 > MAX_B64 or #b64 % 4 ~= 0 or b64:find('[^%w%+/=]') then return false, 'Bad picture' end
    local bytes = Studio.DecodeB64(b64)
    if bytes:sub(1, 4) ~= 'RIFF' or bytes:sub(9, 12) ~= 'WEBP' then return false, 'Not a webp picture' end
    if not SaveResourceFile(RES, ('photos/shells/%s_%s.webp'):format(model, key), bytes, #bytes) then
        lib.print.warn(('shell photo %s could not be written to photos/shells'):format(model))
        return false, 'The server could not write the picture file'
    end
    return true
end)

lib.callback.register('dps-studio:shellDone', function(src, model, n, top)
    if not allowed(src) or not valid(model) or trying[src] ~= model then return false end
    n = math.floor(tonumber(n) or 0)
    if n < 1 or n > 4 then return false end
    photos[model], skipped[model] = { v = os.time(), n = n, top = top == true }, nil
    put(model, 'ok', photos[model].v, n, top == true)
    return true
end)

-- The weather script is off for everybody while somebody takes shell pictures, and back on when the
-- last of them is done, leaves the server, or this script stops.
local WEATHER <const> = 'night_natural_disasters'
local holders = {}
local stoppedHere = false     -- it may be off in the config: then it stays off

local function weatherBack(src)
    if not holders[src] then return end
    holders[src] = nil
    if next(holders) or not stoppedHere then return end
    stoppedHere = false
    lib.print.info(('shell photos: %s is back on: %s'):format(WEATHER, tostring(StartResource(WEATHER))))
end

lib.callback.register('dps-studio:weatherOff', function(src, off)
    if not allowed(src) then return false end
    if not off then weatherBack(src) return true end
    if not next(holders) and GetResourceState(WEATHER) == 'started' then
        local done = StopResource(WEATHER)
        lib.print.info(('shell photos: %s is off: %s'):format(WEATHER, tostring(done)))
        if not done then return false end
        stoppedHere = true
    end
    holders[src] = true
    return true
end)

AddEventHandler('playerDropped', function() weatherBack(source) end)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() and stoppedHere then StartResource(WEATHER) end
end)
