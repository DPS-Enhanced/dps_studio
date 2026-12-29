-- SHARED (pure). Where a piece sits so it touches what it stands on, hangs from or leans against.
-- No game calls: the caller hands in `cast`, so the tests can stand a room up out of plain walls.
--
-- cast(from, to) -> hit position, surface direction ({x,y,z} each), or nil when nothing is in the way.
-- mn, mx = the model's own box. A spot = { x, y, z, h, on = 'floor' | 'wall' | 'ceiling' | 'stand' }.
-- 'stand' is a piece on the floor (or a table) with its back to a wall.

Snap = {}

local NEAR = 0.12    -- a wall or another piece closer than this (about 5 inches) pulls the piece flush
local GAP = 0.002    -- a hair of air, so two flat faces never flicker

local function axes(h)
    local r = math.rad(h)
    return { x = math.cos(r), y = math.sin(r) }, { x = -math.sin(r), y = math.cos(r) }
end

---How far the turned box reaches from its own origin in a flat direction.
function Snap.Reach(h, mn, mx, dx, dy)
    local right, fwd = axes(h)
    local a, b = dx * right.x + dy * right.y, dx * fwd.x + dy * fwd.y
    return math.max(mn.x * a, mx.x * a) + math.max(mn.y * b, mx.y * b)
end

---The origin that puts the middle of the box over a point.
local function centred(x, y, h, mn, mx)
    local right, fwd = axes(h)
    local cx, cy = (mn.x + mx.x) / 2, (mn.y + mx.y) / 2
    return x - (right.x * cx + fwd.x * cy), y - (right.y * cx + fwd.y * cy)
end

---The heading that turns a piece's back to a wall. Furniture in this game faces its own -Y.
function Snap.WallHeading(n)
    return math.deg(math.atan(n.x, -n.y)) % 360.0
end

---Which kind of surface was hit.
function Snap.Surface(n)
    if n.z > 0.7 then return 'floor' end
    if n.z < -0.7 then return 'ceiling' end
    return 'wall'
end

---Moves a standing piece out of walls and other pieces it pokes into, and flush to one it almost touches.
local function tidy(s, h, mn, mx, cast)
    local tall = mx.z - mn.z
    if tall < 0.10 then return end   -- a rug goes under things
    local right, fwd = axes(h)
    local z = s.z + mn.z + math.min(tall / 2, 0.30)
    for _, pair in ipairs({ { fwd, { x = -fwd.x, y = -fwd.y } }, { right, { x = -right.x, y = -right.y } } }) do
        for _, d in ipairs(pair) do
            local cx, cy = (mn.x + mx.x) / 2, (mn.y + mx.y) / 2
            local mid = { x = s.x + right.x * cx + fwd.x * cy, y = s.y + right.y * cx + fwd.y * cy, z = z }
            local half = Snap.Reach(h, mn, mx, d.x, d.y) - (d.x * (mid.x - s.x) + d.y * (mid.y - s.y))
            local far = half + NEAR
            local p, n = cast(mid, { x = mid.x + d.x * far, y = mid.y + d.y * far, z = z })
            if p and -(n.x * d.x + n.y * d.y) > 0.9 then
                local free = (p.x - mid.x) * d.x + (p.y - mid.y) * d.y
                local move = free - half - GAP
                s.x, s.y = s.x + d.x * move, s.y + d.y * move
                break   -- the other side of this pair would only pull it back
            end
        end
    end
end

---The spot for a piece aimed at a surface.
---@param p table where the look lands
---@param n table which way that surface faces
function Snap.At(p, n, h, mn, mx, cast)
    local kind, tall = Snap.Surface(n), mx.z - mn.z
    local s = { h = h, on = kind }
    if kind ~= 'wall' then
        s.x, s.y = centred(p.x, p.y, h, mn, mx)
        s.z = kind == 'floor' and p.z - mn.z or p.z - mx.z - GAP
        if kind == 'floor' then tidy(s, h, mn, mx, cast) end
        return s
    end
    local len = math.sqrt(n.x * n.x + n.y * n.y)
    local wx, wy = n.x / len, n.y / len
    s.x, s.y = centred(p.x, p.y, h, mn, mx)
    local out = Snap.Reach(h, mn, mx, -wx, -wy) + GAP - ((s.x - p.x) * wx + (s.y - p.y) * wy)
    s.x, s.y = s.x + wx * out, s.y + wy * out
    -- looked at below its own height: it stands there. Higher up: it hangs there.
    local mid = (Snap.Reach(h, mn, mx, wx, wy) + Snap.Reach(h, mn, mx, -wx, -wy)) / 2
    local fx, fy = p.x + wx * mid, p.y + wy * mid
    local g, gn = cast({ x = fx, y = fy, z = p.z + 0.02 }, { x = fx, y = fy, z = p.z - tall - 0.02 })
    if g and gn.z > 0.7 then
        s.z, s.on = g.z - mn.z, 'stand'
    else
        s.z = p.z - (mn.z + mx.z) / 2
    end
    return s
end

---The spot for another model in the place of a piece: same middle, same floor. A piece that hung
---from a ceiling with nothing under it keeps its top there.
---@param at table where the old piece's origin is, with its heading
function Snap.Swap(at, oldMn, oldMx, mn, mx, cast)
    local right, fwd = axes(at.h)
    local cx, cy = (oldMn.x + oldMx.x) / 2, (oldMn.y + oldMx.y) / 2
    local x, y = at.x + right.x * cx + fwd.x * cy, at.y + right.y * cx + fwd.y * cy
    local top, low = at.z + oldMx.z, at.z + oldMn.z
    local s = { h = at.h, z = low - mn.z }
    s.x, s.y = centred(x, y, at.h, mn, mx)
    if not cast({ x = x, y = y, z = low + 0.05 }, { x = x, y = y, z = low - 0.10 })
        and cast({ x = x, y = y, z = top - 0.05 }, { x = x, y = y, z = top + 0.10 }) then
        s.z = top - mx.z
    end
    return s
end
