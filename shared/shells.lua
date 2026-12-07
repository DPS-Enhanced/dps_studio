-- SHARED. The shell packs on this server. A shell shows in Studio when its pack is listed here
-- and the shell is in ShellMeta (shared/shellmeta.lua). Add a pack's name when its resource is
-- ensured in server.cfg.
StudioPacks = {
    ['K4MB1 Empty'] = true,
}

---The shell models of every listed pack, sorted by name.
---@return string[]
function Studio_ShellList()
    local out = {}
    for model, meta in pairs(ShellMeta or {}) do
        if StudioPacks[meta.pack] then out[#out + 1] = model end
    end
    table.sort(out)
    return out
end
