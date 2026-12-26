-- SERVER. The shell check (client/shellcheck.lua): one row per shell with what the check found.
--   ok       the floor holds where Studio puts you, inside a room
--   open     the floor holds, but there are few walls round it: it may not be in a room
--   spot     the first place dropped the player, another one held
--   falls    no place held
--   nofloor  nothing solid to stand on was found
--   failed   the game would not load it
--   crashed  the admin's game went down while it was up

local ACE = 'dps.entityselector'
local STATES = { ok = true, open = true, spot = true, falls = true, nofloor = true, failed = true }

local results = {}   -- model -> { state, note }
local trying = {}    -- player -> the shell their check is on right now
local loaded = false

local function allowed(src) return src and IsPlayerAceAllowed(src, ACE) end
local function valid(model) return type(model) == 'string' and #model <= 64 and model:match('^[%w_%-]+$') ~= nil end

local function put(model, state, note)
    results[model] = { state = state, note = note }
    MySQL.query.await([[INSERT INTO dps_studio_shellcheck (model, state, note) VALUES (?, ?, ?)
        ON DUPLICATE KEY UPDATE state = VALUES(state), note = VALUES(note)]], { model, state, note })
end

CreateThread(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS dps_studio_shellcheck (
        model VARCHAR(64) NOT NULL,
        state VARCHAR(8) NOT NULL,
        note VARCHAR(200) NOT NULL DEFAULT '',
        at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
        PRIMARY KEY (model))]])
    local n, bad = 0, 0
    for _, row in ipairs(MySQL.query.await('SELECT model, state, note FROM dps_studio_shellcheck') or {}) do
        results[row.model] = { state = row.state, note = row.note }
        n = n + 1
        if row.state ~= 'ok' then bad = bad + 1 end
    end
    loaded = true
    lib.print.info(('shell check: %d checked, %d to look at'):format(n, bad))
end)

---@return table? model -> state
lib.callback.register('dps-studio:checkList', function(src)
    if not allowed(src) or not loaded then return nil end
    local out = {}
    for model, r in pairs(results) do out[model] = r.state end
    return out
end)

lib.callback.register('dps-studio:checkStart', function(src, model)
    if not allowed(src) then return false end
    trying[src] = valid(model) and model or nil
    return true
end)

lib.callback.register('dps-studio:checkDone', function(src, model, state, note)
    if not allowed(src) or not valid(model) or trying[src] ~= model or not STATES[state] then return false end
    trying[src] = nil
    put(model, state, type(note) == 'string' and note:sub(1, 200) or '')
    return true
end)

-- Only a game that went down counts against the shell. Leaving on purpose does not.
AddEventHandler('playerDropped', function(reason)
    local model = trying[source]
    trying[source] = nil
    local why = tostring(reason):lower()
    if not model or not (why:find('crash', 1, true) or why:find('timed out', 1, true)) then return end
    put(model, 'crashed', '')
    lib.print.warn(('shell check %s: the game went down while it was on screen. Marked crashed and skipped.'):format(model))
end)
