-- SERVER. Ped photos: the ped booth (client/pedbooth.lua) sends one cut-out webp per ped. It is
-- filed in photos/peds, handed out from the address in the convar dps:photo_base, with a row per
-- ped. The clothing screen gets the list through the PedPhotos export on the game side.

local ACE = 'dps.entityselector'
local RES = GetCurrentResourceName()
local MAX_B64 = 200000

local photos = {}    -- model -> version (unix time the picture was filed)
local skipped = {}   -- model -> 'empty', 'failed' or 'crashed'
local trying = {}    -- player -> the model their booth is on right now
local loaded = false

local function allowed(src) return src and IsPlayerAceAllowed(src, ACE) end
local function base() return (GetConvar('dps:photo_base', '')):gsub('/+$', '') end
local function valid(model) return type(model) == 'string' and #model <= 64 and model:match('^[%w_%-]+$') ~= nil and model == model:lower() end

local function put(model, state, version)
    MySQL.query.await('INSERT INTO dps_studio_pedphotos (model, state, version) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE state = VALUES(state), version = VALUES(version)', { model, state, version or 0 })
end

CreateThread(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS dps_studio_pedphotos (
        model VARCHAR(64) NOT NULL,
        state VARCHAR(8) NOT NULL DEFAULT 'ok',
        version INT NOT NULL DEFAULT 0,
        at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
        PRIMARY KEY (model))]])
    -- A ped still marked as being tried was on screen when the server went down.
    MySQL.query.await("UPDATE dps_studio_pedphotos SET state = 'crashed' WHERE state = 'trying'")
    local n, s = 0, 0
    for _, row in ipairs(MySQL.query.await('SELECT model, state, version FROM dps_studio_pedphotos') or {}) do
        if row.state == 'ok' then photos[row.model] = row.version; n = n + 1 else skipped[row.model] = row.state; s = s + 1 end
    end
    loaded = true
    lib.print.info(('ped photos: %d on file, %d skipped'):format(n, s))
end)

lib.callback.register('dps-studio:pedList', function(src)
    if not allowed(src) or not loaded then return nil end
    local done, have = {}, 0
    for name in pairs(photos) do done[name] = true; have = have + 1 end
    for name in pairs(skipped) do done[name] = true end
    return { done = done, have = have, address = base() ~= '' }
end)

lib.callback.register('dps-studio:pedPhotos', function()
    if base() == '' then return nil end
    return { base = base() .. '/peds', have = photos }
end)

lib.callback.register('dps-studio:pedSkip', function(src, model, why)
    if not allowed(src) or not valid(model) then return false end
    skipped[model] = why == 'empty' and 'empty' or 'failed'
    put(model, skipped[model])
    return true
end)

-- Crash skip, as in the vehicle booth: a player who leaves while a ped is named was most likely
-- taken out by that ped's model, so it is marked 'crashed' and later runs leave it alone.
lib.callback.register('dps-studio:pedStart', function(src, model)
    if not allowed(src) then return false end
    local was = trying[src]
    trying[src] = nil
    if was and not photos[was] and not skipped[was] then
        MySQL.query.await("DELETE FROM dps_studio_pedphotos WHERE model = ? AND state = 'trying'", { was })
    end
    if not valid(model) or photos[model] then return true end
    trying[src] = model
    put(model, 'trying')
    return true
end)

AddEventHandler('playerDropped', function(reason)
    local src = source
    local model = trying[src]
    if not model then return end
    trying[src] = nil
    if photos[model] or skipped[model] then return end
    skipped[model] = 'crashed'
    put(model, 'crashed')
    lib.print.warn(('ped photo %s: the admin left the server while it was on screen (%s). Marked crashed and skipped.'):format(model, tostring(reason)))
end)

lib.callback.register('dps-studio:pedSave', function(src, model, b64)
    if not allowed(src) then return false, 'Studio is for admins' end
    if not valid(model) then return false, 'Not a ped name' end
    if type(b64) ~= 'string' or #b64 < 400 or #b64 > MAX_B64 or #b64 % 4 ~= 0 or b64:find('[^%w%+/=]') then return false, 'Bad picture' end
    if base() == '' then return false, 'No picture address set on the server (dps:photo_base)' end
    local bytes = Studio.DecodeB64(b64)
    if bytes:sub(1, 4) ~= 'RIFF' or bytes:sub(9, 12) ~= 'WEBP' then return false, 'Not a webp picture' end
    if not SaveResourceFile(RES, 'photos/peds/' .. model .. '.webp', bytes, #bytes) then
        lib.print.warn(('ped photo %s could not be written to photos/peds'):format(model))
        return false, 'The server could not write the picture file'
    end
    photos[model], skipped[model] = os.time(), nil
    put(model, 'ok', photos[model])
    return true
end)
