-- SERVER (admin). The Voices tab: the voice library of dps-voice. Everything goes through its
-- exports; this file only checks who asks.

local ACE = 'dps.entityselector'
local VOICE = 'dps-voice'

local function register(name, fn)
    lib.callback.register('dps-studio:' .. name, function(src, ...)
        if not (src and IsPlayerAceAllowed(src, ACE)) then return false, 'Studio is for admins' end
        if GetResourceState(VOICE) ~= 'started' then return false, 'The voice script is not running' end
        return fn(src, ...)
    end)
end

local function id(v) return type(v) == 'string' and #v <= 32 and v or '' end

register('voices', function() return exports[VOICE]:LibraryList() end)
register('voicePlay', function(src, line) return exports[VOICE]:LibraryPlay(id(line), src) end)
register('voiceKeep', function(_, line) return exports[VOICE]:LibraryKeep(id(line)) end)
register('voiceLabels', function(_, line, labels)
    return exports[VOICE]:LibraryLabels(id(line), type(labels) == 'table' and labels or {})
end)
register('voiceRemove', function(_, line) return exports[VOICE]:LibraryRemove(id(line)) end)
register('voicePlace', function(_, line, at) return exports[VOICE]:LibraryPlace(id(line), at) end)
register('voiceUnplace', function(_, pid) return exports[VOICE]:LibraryUnplace(tonumber(pid) or 0) end)
