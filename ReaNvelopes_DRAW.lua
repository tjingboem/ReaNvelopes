-- ============================================================
--   ReaNvelopes_DRAW.lua
--   Direct shape drawing. Since 28 November 2026 the DRAW panel is sailok's, from his ReaCurve (https://github.com/sailok-audio/ReaCurve), used
--   here with his permission: free-hand drawing, points and segments, Select / Draw / Pattern tools, five waveforms, copy and paste, transform
--   (amplitude, offset, phase), six segment shapes and Random, undo and redo, and "load from REAPER".
--   Around it ReaNvelopes keeps its own PRESETS bar and its OUTPUT section (envelope, MIDI CC, note values, ReaCat), as in RAND and OSC.
--   (The first DRAW of ReaNvelopes, from ReaComposeM, is in the git history before that date.)
-- ============================================================

local DRAW_Tool = {}

local _script_path = ({reaper.get_action_context()})[2]:match('^.+[/\\\\]'):gsub('\\\\','/')

local paths = {
    "lib/?.lua",
    "lib/DRAW/?.lua",
    "lib/DRAW/ReaCurve/?.lua",       -- sailok's shared modules under the names RC_*
    "lib/UI/?.lua",
    "lib/CommonFunction/?.lua",
    "lib/CommonFunction/UI/?.lua"
}
for _, p in ipairs(paths) do
    local full_p = _script_path .. p .. ";"
    if not package.path:find(full_p, 1, true) then
        package.path = full_p .. package.path
    end
end

local function getModules()
    local M = {
        DRAWState   = package.loaded["DRAWState"]   or require("DRAWState"),
        DRAWEngine  = package.loaded["DRAWEngine"]  or require("DRAWEngine"),
        DRAWPanel   = package.loaded["DRAWPanel"]   or require("DRAWPanel"),
        DRAWPresets = package.loaded["DRAWPresets"] or require("DRAWPresets"),
        PresetBar   = package.loaded["DRAWPresetBar"] or require("DRAWPresetBar"),
        DRAWFlip    = package.loaded["DRAWFlip"]    or require("DRAWFlip"),
        Widgets     = package.loaded["Widgets"]     or require("Widgets"),
        OutputPanel = package.loaded["OutputPanel"] or require("OutputPanel"),
    }
    if not M.DRAWPresets.getDir() then M.DRAWPresets.init() end
    return M
end

-- ── What the OUTPUT section takes from the drawn curve ────────────────────────
local SUB = 24   -- samples inside a segment that is not a straight line or a step

-- The curve as a plain list of points {tn, v} read as straight lines between them (the OUTPUT section thins it to the Resolution):
-- exact points, steps as a held value up to just before the next point, curved segments (slow, fast, bezier) sampled, a jump as two points close
-- together.
function DRAW_Tool.pointList(S, Engine)
    local pts, segs = S.pts, S.segs
    local out = {}
    local eps = Engine.EPS_TN
    local function add(tn, v)
        local last = out[#out]
        if last and tn <= last.tn then tn = last.tn + 1e-9 end
        out[#out + 1] = { tn = math.min(1, tn), v = math.max(0, math.min(1, v)) }
    end
    for i, p in ipairs(pts) do
        if Engine.hasJump(pts, segs, i) then add(math.max(0, p.tn - eps), p.v_in) end
        add(p.tn, p.v)
        local g, nxt = segs[i], pts[i + 1]
        if g and nxt then
            if g.shape == 1 then
                add(nxt.tn - eps, p.v)                           -- a step: the value is held up to the next point
            elseif g.shape ~= 0 then
                for k = 1, SUB - 1 do
                    add(p.tn + (nxt.tn - p.tn) * k / SUB, Engine.evalSeg(pts, segs, i, k / SUB))
                end
            end
        end
    end
    return out
end

-- The same curve for ReaCat ("Send to ReaCat and the world"): points with the shape of the segment that leaves them; straight lines and steps as
-- they are, the other shapes as samples that CurveFit turns into a few cubic pieces.
function DRAW_Tool.controlList(S, Engine)
    local pts, segs = S.pts, S.segs
    local out = {}
    local eps = Engine.EPS_TN
    for i, p in ipairs(pts) do
        if Engine.hasJump(pts, segs, i) then out[#out + 1] = { tn = math.max(0, p.tn - eps), v = p.v_in, shape = 0 } end
        local g, nxt = segs[i], pts[i + 1]
        if g and nxt and g.shape ~= 0 and g.shape ~= 1 then
            local samples = {}
            for k = 0, SUB do
                samples[#samples + 1] = { t = p.tn + (nxt.tn - p.tn) * k / SUB, v = Engine.evalSeg(pts, segs, i, k / SUB) }
            end
            out[#out + 1] = { tn = p.tn, v = p.v, shape = 5, samples = samples }
        else
            out[#out + 1] = { tn = p.tn, v = p.v, shape = g and g.shape or 0 }
        end
    end
    return out
end

local _output_h = 0     -- the height of the OUTPUT section, measured in the last frame: the canvas leaves room for it

function DRAW_Tool.drawUI(ctx)
    local ok, mods = pcall(getModules)
    if not ok then
        reaper.ImGui_TextColored(ctx, 0xFF0000FF, "DRAW Load Error:")
        reaper.ImGui_TextWrapped(ctx, tostring(mods))
        return
    end

    local dl = reaper.ImGui_GetWindowDrawList(ctx)
    local W  = mods.Widgets
    local S  = mods.DRAWState
    local E  = mods.DRAWEngine

    if SLK_HUB_IN_USE then reaper.ImGui_Dummy(ctx, 1, 4) end

    -- ── Presets ───────────────────────────────────────────────
    W.drawSectionSep(ctx, dl, "PRESETS")
    mods.PresetBar.draw(ctx)

    -- ── Flip X / Flip Y (ReaNvelopes' own: the panel of sailok has none): one-shot, they turn the drawn curve (clicking twice undoes it) ──
    W.drawSectionSep(ctx, dl, "FLIP")
    do
        local avw = select(1, reaper.ImGui_GetContentRegionAvail(ctx))
        local fx, fy = W.drawFlipPair(ctx, avw, nil, nil,
            "Flip X: reverse the curve in time \n(retrograde, heights kept)",
            "Flip Y: turn the curve upside down \n(inversion, times kept)")
        if fx then mods.DRAWFlip.apply(S, "x") end
        if fy then mods.DRAWFlip.apply(S, "y") end
    end

    -- ── The panel ─────────────────────────────────────────────
    W.drawSectionSep(ctx, dl, "DRAW")
    mods.DRAWPanel.drawUI(ctx, { no_apply = true, extra_below = _output_h })

    -- ── OUTPUT ─────────────────────────────────────────────
    local _, y0 = reaper.ImGui_GetCursorScreenPos(ctx)
    W.drawSectionSep(ctx, dl, "OUTPUT")
    mods.OutputPanel.draw(ctx, "ReaNvelopes: DRAW",
        function()
            if #S.pts < 2 then return {} end
            return DRAW_Tool.pointList(S, E), false
        end,
        nil,
        function() return DRAW_Tool.controlList(S, E) end,       -- SEND CURVE: the drawn points with the shapes of their segments
        function() return mods.DRAWPresets.getData() end)

    reaper.ImGui_Dummy(ctx, 1, 2)
    local _, y1 = reaper.ImGui_GetCursorScreenPos(ctx)
    _output_h = math.max(0, y1 - y0)
end

return DRAW_Tool
