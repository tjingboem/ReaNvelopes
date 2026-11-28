-- ============================================================
--   DRAWFlip.lua  — Flip X and Flip Y for the DRAW panel (ReaNvelopes' own; sailok's panel has none, only a negative Amplitude)
--   Flip X reverses the drawn curve in time (retrograde, heights kept), Flip Y turns it upside down (inversion, times kept).
--   Pure functions on the model of DRAWState: pts[i] = {tn, v, v_in}, segs[i] = {shape, tension}.
--   Each returns new (pts, segs); DRAWFlip.apply puts them into the state as one undo step.
-- ============================================================
local M = {}

-- the shape of a segment seen from the other end: fast start <-> fast end; a step stays a step (approximate: a step holds the value of the
-- point on its LEFT, so after reversing it holds the value of what is now the left point)
local MIRROR_SHAPE = { [3] = 4, [4] = 3 }

function M.flipX(pts, segs)
    local n = #pts
    local np, ns = {}, {}
    for k = 1, n do
        local p = pts[n + 1 - k]
        local q = { tn = 1.0 - p.tn, v = p.v_in or p.v }              -- a jump: arrival and departure change places
        if p.v_in then q.v_in = p.v end
        np[k] = q
    end
    for k = 1, n - 1 do
        local g = segs[n - k]                                          -- the segment between old points n-k and n-k+1, walked the other way
        local sh = g.shape or 0
        ns[k] = { shape = MIRROR_SHAPE[sh] or sh, tension = -(g.tension or 0.0) }   -- (checked numerically: reversing a bezier segment negates its tension)
    end
    return np, ns
end

function M.flipY(pts, segs)
    local np, ns = {}, {}
    for i, p in ipairs(pts) do
        np[i] = { tn = p.tn, v = 1.0 - p.v, v_in = p.v_in and (1.0 - p.v_in) or nil }
    end
    for i, g in ipairs(segs) do
        ns[i] = { shape = g.shape or 0, tension = g.tension or 0.0 }      -- (checked numerically: the tension stays when the values are turned over)
    end
    return np, ns
end

function M.apply(S, which)
    local np, ns
    if which == "x" then np, ns = M.flipX(S.pts, S.segs) else np, ns = M.flipY(S.pts, S.segs) end
    S.pushUndo()
    S.applyPts(np, ns)
end

return M
