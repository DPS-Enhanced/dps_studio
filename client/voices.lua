-- CLIENT (admin). Pick the ped that gets a line from the voice library: aim, a small arrow
-- shows over the head, left click. The Voices tab itself is in panel.lua and html/app.js.

StudioC = StudioC or {}

---@return table? at { model, name, street, x, y, z }
function StudioC.PickPed(title)
    StudioC.SetBusy(true)
    SendNUIMessage({ action = 'keys', title = title, keys = {
        { 'Look', 'at someone who stays put, an arrow shows' }, { 'Left click', 'this one' }, { 'Backspace', 'cancel' } } })
    local calm, result = GetGameTimer() + 300, nil
    while true do
        DisablePlayerFiring(cache.playerId, true)
        for _, c in ipairs({ 24, 25, 177, 194, 199, 200, 322 }) do DisableControlAction(0, c, true) end
        local hit, ped = lib.raycast.cam(1 | 4 | 8 | 16)
        local good = hit and ped and ped > 0 and DoesEntityExist(ped) and GetEntityType(ped) == 1
            and not IsPedAPlayer(ped) and not IsPedDeadOrDying(ped, true)
        if good then
            local p = GetEntityCoords(ped)
            DrawMarker(2, p.x, p.y, p.z + 1.15, 0.0, 0.0, 0.0, 0.0, 180.0, 0.0, 0.18, 0.18, 0.18, 246, 240, 226, 220, true, true, 2, false, nil, nil, false)
        end
        if GetGameTimer() > calm then
            if good and IsDisabledControlJustPressed(0, 24) then
                local p, name = GetEntityCoords(ped), nil
                pcall(function() name = GetEntityArchetypeName(ped) end)
                result = { model = GetEntityModel(ped), name = name, x = p.x, y = p.y, z = p.z,
                           street = GetStreetNameFromHashKey((GetStreetNameAtCoord(p.x, p.y, p.z))) }
                break
            end
            if IsDisabledControlJustPressed(0, 194) or IsDisabledControlJustPressed(0, 177) or IsDisabledControlJustPressed(0, 200) then break end
        end
        Wait(0)
    end
    SendNUIMessage({ action = 'keys' })
    StudioC.SetBusy(false)
    return result
end
