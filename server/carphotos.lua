-- SERVER. Vehicle photos: the vehicle booth (client/carbooth.lua) sends one cut-out webp per
-- vehicle. The server files it in this resource's photos/vehicles folder, which the server's own
-- web server hands out at the address in the convar dps:photo_base, and keeps a row per vehicle.
-- Other scripts ask for the pictures with the getImages export. Studio also answers to the name
-- jg-vehiclestudio (see fxmanifest.lua), so scripts written for that one get ours unchanged.

local ACE = 'dps.entityselector'
local RES = GetCurrentResourceName()
local DIR = 'photos/vehicles/'
local MAX_B64 = 600000

local photos = {}    -- model -> version (unix time the picture was filed)
local skipped = {}   -- model -> 'empty', 'failed' or 'crashed'
local trying = {}    -- player -> the model their booth is on right now
local loaded = false

local function allowed(src) return src and IsPlayerAceAllowed(src, ACE) end
local function base() return (GetConvar('dps:photo_base', '')):gsub('/+$', '') end

local function url(model)
    local v, b = photos[model], base()
    if not v or b == '' then return nil end
    return ('%s/vehicles/%s.webp?v=%d'):format(b, model, v)
end

local B64 = {}
for i = 1, 64 do B64[('ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'):byte(i)] = i - 1 end

local function decode(s)
    local out, n = {}, 0
    for i = 1, #s - 3, 4 do
        local a, b, c, d = s:byte(i, i + 3)
        local x = (B64[a] or 0) * 262144 + (B64[b] or 0) * 4096 + (B64[c] or 0) * 64 + (B64[d] or 0)
        n = n + 1
        if d == 61 then
            out[n] = c == 61 and string.char(x >> 16) or string.char(x >> 16, (x >> 8) & 255)
        else
            out[n] = string.char(x >> 16, (x >> 8) & 255, x & 255)
        end
    end
    return table.concat(out)
end
Studio.DecodeB64 = decode   -- also used by server/pedphotos.lua

local function models()
    local ok, reg = pcall(function() return exports.qbx_core:GetVehiclesByName() end)
    local set = {}
    if ok and type(reg) == 'table' then
        for name in pairs(reg) do
            if type(name) == 'string' and name:match('^[%w_%-]+$') and #name <= 64 then set[name:lower()] = true end
        end
    end
    return set
end

CreateThread(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS dps_studio_carphotos (
        model VARCHAR(64) NOT NULL,
        state VARCHAR(8) NOT NULL DEFAULT 'ok',
        version INT NOT NULL DEFAULT 0,
        at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
        PRIMARY KEY (model))]])
    -- A vehicle still marked as being tried was on screen when the server went down.
    MySQL.query.await("UPDATE dps_studio_carphotos SET state = 'crashed' WHERE state = 'trying'")
    local n, s = 0, 0
    for _, row in ipairs(MySQL.query.await('SELECT model, state, version FROM dps_studio_carphotos') or {}) do
        if row.state == 'ok' then photos[row.model] = row.version; n = n + 1 else skipped[row.model] = row.state; s = s + 1 end
    end
    loaded = true
    lib.print.info(('vehicle photos: %d on file, %d skipped%s'):format(n, s, base() == '' and ', no address set (dps:photo_base)' or ''))
end)

local function valid(model) return type(model) == 'string' and #model <= 64 and model:match('^[%w_%-]+$') ~= nil and model == model:lower() end

-- What the panel needs for its button. The server knows the framework's vehicle list and which
-- vehicles are done; the admin's game knows every vehicle model that is really loaded (add-on
-- packs included), so the game adds those and drops the ones whose pack is not running.
lib.callback.register('dps-studio:carList', function(src)
    if not allowed(src) or not loaded then return nil end
    local names, done, have = {}, {}, 0
    for name in pairs(models()) do names[#names + 1] = name end
    for name in pairs(photos) do done[name] = true; have = have + 1 end
    for name in pairs(skipped) do done[name] = true end
    return { names = names, done = done, have = have, address = base() ~= '' }
end)

lib.callback.register('dps-studio:carSkip', function(src, model, why)
    if not allowed(src) or not valid(model) then return false end
    why = why == 'empty' and 'empty' or 'failed'
    skipped[model] = why
    MySQL.query.await('INSERT INTO dps_studio_carphotos (model, state, version) VALUES (?, ?, 0) ON DUPLICATE KEY UPDATE state = VALUES(state), version = 0', { model, why })
    return true
end)

-- Crash skip. The booth names each vehicle before it loads it, and names nothing (false) when
-- its run ends. A player who leaves the server while a vehicle is named was most likely taken
-- out by that vehicle's model, so it is marked 'crashed' and later runs leave it alone.
local function settle(src)
    local was = trying[src]
    trying[src] = nil
    if was and not photos[was] and not skipped[was] then
        MySQL.query.await("DELETE FROM dps_studio_carphotos WHERE model = ? AND state = 'trying'", { was })
    end
end

lib.callback.register('dps-studio:carStart', function(src, model)
    if not allowed(src) then return false end
    settle(src)
    if not valid(model) or photos[model] then return true end
    trying[src] = model
    MySQL.query.await("INSERT INTO dps_studio_carphotos (model, state, version) VALUES (?, 'trying', 0) ON DUPLICATE KEY UPDATE state = 'trying', version = 0", { model })
    return true
end)

AddEventHandler('playerDropped', function(reason)
    local src = source
    local model = trying[src]
    if not model then return end
    trying[src] = nil
    if photos[model] or skipped[model] then return end
    skipped[model] = 'crashed'
    MySQL.query.await("INSERT INTO dps_studio_carphotos (model, state, version) VALUES (?, 'crashed', 0) ON DUPLICATE KEY UPDATE state = 'crashed', version = 0", { model })
    lib.print.warn(('vehicle photo %s: the admin left the server while it was on screen (%s). Marked crashed and skipped.'):format(model, tostring(reason)))
end)

---Vehicles a run left out, by reason, for the report at the end of a run.
lib.callback.register('dps-studio:carSkipped', function(src)
    if not allowed(src) then return nil end
    local out = {}
    for model, why in pairs(skipped) do out[#out + 1] = { model = model, why = why } end
    table.sort(out, function(a, b) return a.model < b.model end)
    return out
end)

-- Skipped vehicles get another try on the next run.
lib.callback.register('dps-studio:carRetry', function(src)
    if not allowed(src) then return false end
    skipped = {}
    MySQL.query.await("DELETE FROM dps_studio_carphotos WHERE state <> 'ok'")
    return true
end)

RegisterNetEvent('dps-studio:carSave', function(model, b64)
    local src = source
    local function answer(ok, err) TriggerClientEvent('dps-studio:carSaved', src, model, ok, err) end
    if not allowed(src) then return answer(false, 'Studio is for admins') end
    if not valid(model) then return answer(false, 'Not a vehicle name') end
    if type(b64) ~= 'string' or #b64 < 400 or #b64 > MAX_B64 or #b64 % 4 ~= 0 or b64:find('[^%w%+/=]') then return answer(false, 'Bad picture') end
    if base() == '' then return answer(false, 'No picture address set on the server (dps:photo_base)') end
    local bytes = decode(b64)
    if bytes:sub(1, 4) ~= 'RIFF' or bytes:sub(9, 12) ~= 'WEBP' then return answer(false, 'Not a webp picture') end
    if not SaveResourceFile(RES, DIR .. model .. '.webp', bytes, #bytes) then
        lib.print.warn(('vehicle photo %s could not be written to %s'):format(model, DIR))
        return answer(false, 'The server could not write the picture file')
    end
    local version = os.time()
    photos[model], skipped[model] = version, nil
    MySQL.query.await("INSERT INTO dps_studio_carphotos (model, state, version) VALUES (?, 'ok', ?) ON DUPLICATE KEY UPDATE state = 'ok', version = VALUES(version)", { model, version })
    answer(true)
end)

-- With the log on (setr dps:log 1), the plain first shot of a vehicle the cut found nothing in
-- is kept in photos/debug, so the reason can be seen.
RegisterNetEvent('dps-studio:carRaw', function(model, dataUri)
    local src = source
    if GetConvarInt('dps:log', 0) ~= 1 or not allowed(src) then return end
    if not valid(model) or type(dataUri) ~= 'string' or #dataUri > MAX_B64 then return end
    local b64 = dataUri:match('^data:image/webp;base64,([%w%+/=]+)$')
    if not b64 or #b64 % 4 ~= 0 then return end
    local bytes = decode(b64)
    SaveResourceFile(RES, 'photos/debug/' .. model .. '.webp', bytes, #bytes)
end)

---Picture addresses for a list of vehicle spawn names. Vehicles without a picture are left out.
---@param codes string[]
---@return table<string, string>
local function getImages(codes)
    local out = {}
    if type(codes) ~= 'table' then return out end
    for _, code in pairs(codes) do
        local key = tostring(code)
        local u = url(key:lower())
        if u then out[key] = u end
    end
    return out
end

exports('getImages', getImages)
-- `provide 'jg-vehiclestudio'` makes that name count as started, but it does not carry exports.
-- An export is looked up by this event name, so answering it here is what makes
-- exports['jg-vehiclestudio']:getImages(...) reach Studio.
AddEventHandler('__cfx_export_jg-vehiclestudio_getImages', function(setCB) setCB(getImages) end)

-- The same list for a script that asks from the game side (client/carbooth.lua).
lib.callback.register('dps-studio:carImages', function(_, codes)
    if type(codes) ~= 'table' then return {} end
    return getImages(codes)
end)

---One vehicle's picture address, or nil.
---@param model string
---@return string|nil
exports('VehiclePhoto', function(model)
    return type(model) == 'string' and url(model:lower()) or nil
end)
