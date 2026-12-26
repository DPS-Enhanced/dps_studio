-- CLIENT (admin). The furniture booth: one picture of every library piece.
-- Each piece hangs alone on the photo stage (client/stage.lua), framed from its front, and is cut
-- out to a small square webp with a clear background. The server puts it on Fivemanage. A piece
-- that shows nothing, will not load, or is bigger than BIG metres corner to corner is left out of
-- Place instead. Backspace stops; the next run carries on from the pieces that still have no picture.

StudioC = StudioC or {}

local BIG = 12.0
local FOV = 40.0
local OUT = { w = 224, h = 224, quality = 0.85 }
-- from the front and a little to the side and above: the usual shop-photo angle. A prop's
-- front faces -Y (its back faces +Y: decals read mirrored from there), so the camera sits on -Y.
local DIR = vec3(math.sin(math.rad(35.0)), -math.cos(math.rad(35.0)), 0.38)

---models: list of model names still without a picture.
function StudioC.Booth(models)
    local Stage = StudioC.Stage
    if type(models) ~= 'table' or #models == 0 then return end
    if GetResourceState('screencapture') ~= 'started' then
        return lib.notify({ type = 'error', description = 'The photo booth needs screencapture running' })
    end
    if not Stage.Open() then return end
    local at = Stage.SPOT
    local done, failed, empty, total = 0, 0, 0, #models
    local started = GetGameTimer()
    for i, model in ipairs(models) do
        if Stage.Stopped() then break end
        Stage.Progress('Photo booth', i, total, i > 4 and (GetGameTimer() - started) / (i - 1) or nil)
        local hash = joaat(model)
        lib.callback.await('dps-studio:thumbStart', false, model)   -- crash skip: the server knows which one is up
        local function leaveOut(why)
            lib.callback.await('dps-studio:thumbEmpty', false, model, why)
            empty = empty + 1
            print(('[dps-studio] photo %s: %s, left out of Place'):format(model, why))
        end
        if not IsModelInCdimage(hash) or not pcall(lib.requestModel, hash, 8000) then
            leaveOut('failed')
        else
            local mn, mx = GetModelDimensions(hash)
            if #(mx - mn) > BIG then
                leaveOut('big')
            else
                local obj = CreateObjectNoOffset(hash, at.x, at.y, at.z, false, false, false)
                FreezeEntityPosition(obj, true)
                local centre = GetOffsetFromEntityInWorldCoords(obj, (mn.x + mx.x) / 2, (mn.y + mx.y) / 2, (mn.z + mx.z) / 2)
                Stage.Frame(centre, DIR, math.max(0.25, #(mx - mn)), FOV, 0.82)
                local b64 = Stage.Picture(model, obj, OUT)
                if b64 == 'empty' then
                    leaveOut('empty')
                elseif b64 then
                    local saved, err = lib.callback.await('dps-studio:thumbSave', false, model, b64)
                    if saved then done = done + 1 else failed = failed + 1; print(('[dps-studio] photo %s: %s'):format(model, tostring(err))) end
                else
                    failed = failed + 1
                    print(('[dps-studio] photo %s: no picture (the shot or the cut did not come back)'):format(model))
                end
                DeleteEntity(obj)
            end
            SetModelAsNoLongerNeeded(hash)
        end
    end
    lib.callback.await('dps-studio:thumbStart', false, false)   -- run over: no piece is up
    local stopped = Stage.Stopped()
    Stage.Close()
    print(('[dps-studio] photo booth: %d saved, %d left out, %d failed, %d asked for'):format(done, empty, failed, total))
    lib.notify({ type = 'success', description = ('Photo booth: %d pictures saved%s%s%s'):format(done,
        empty > 0 and (', ' .. empty .. ' empty, too big or not loading (left out of Place)') or '',
        failed > 0 and (', ' .. failed .. ' skipped') or '', stopped and '. Stopped, it carries on next time.' or '.') })
end
