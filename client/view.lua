-- CLIENT (admin). The eye that decorating looks through: your own, or one that flies.
-- F while decorating leaves your body where it stands and flies the view, for high walls and big rooms.
-- Nothing runs here by itself: place.lua calls View.Tick each frame while it is open.

View = {}

local FAR = 30.0           -- how far from your body the view may fly (about 100 feet)
local cam, at, rx, rz

function View.Flying() return cam ~= nil end

---Where the look starts and which way it goes.
function View.Eye()
    local r = cam and vec3(rx, 0.0, rz) or GetGameplayCamRot(2)
    local x, z = math.rad(r.x), math.rad(r.z)
    return cam and at or GetGameplayCamCoord(), vec3(-math.sin(z) * math.abs(math.cos(x)), math.cos(z) * math.abs(math.cos(x)), math.sin(x)), r.z
end

function View.Land()
    if not cam then return end
    RenderScriptCams(false, false, 0, true, true)
    DestroyCam(cam, false)
    cam = nil
    FreezeEntityPosition(cache.ped, false)
end

function View.Fly()
    if cam then return View.Land() end
    local r = GetGameplayCamRot(2)
    at, rx, rz = GetGameplayCamCoord(), r.x, r.z
    cam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', at.x, at.y, at.z, rx, 0.0, rz, GetGameplayCamFov(), false, 2)
    FreezeEntityPosition(cache.ped, true)
    SetCamActive(cam, true)
    RenderScriptCams(true, false, 0, true, true)
end

---One frame of flying. slow = keep still (the keys are nudging a piece).
function View.Tick(slow)
    if not cam then return end
    DisableAllControlActions(0)
    EnableControlAction(0, 249, true)   -- talking still works
    rz = (rz - GetDisabledControlNormal(0, 1) * 8.0) % 360.0
    rx = math.max(-89.0, math.min(89.0, rx - GetDisabledControlNormal(0, 2) * 8.0))
    local _, fwd = View.Eye()
    local yaw = math.rad(rz)
    local side = vec3(math.cos(yaw), math.sin(yaw), 0.0)
    local go = fwd * (GetDisabledControlNormal(0, 32) - GetDisabledControlNormal(0, 33))
        + side * (GetDisabledControlNormal(0, 35) - GetDisabledControlNormal(0, 34))
    local speed = (not slow and IsDisabledControlPressed(0, 21)) and 9.0 or 3.0
    local to = at + go * speed * GetFrameTime()
    local me = GetEntityCoords(cache.ped)
    if #(to - me) > FAR then to = me + (to - me) * (FAR / #(to - me)) end
    at = to
    SetCamCoord(cam, at.x, at.y, at.z)
    SetCamRot(cam, rx, 0.0, rz, 2)
end

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() then View.Land() end
end)
