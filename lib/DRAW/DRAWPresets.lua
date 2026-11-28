-- ============================================================
--   DRAWPresets.lua  — file-based presets in DRAWPresets/, for the DRAW panel of sailok's ReaCurve (lib/DRAW/DRAWPanel.lua)
--   One .lua file per preset, stored in a "DRAWPresets/" folder next to the script that was started (ReaNvelopes.lua).
--   What a preset holds: the drawn curve (points with their jumps, the shape and tension of every segment) and the tool settings
--   (snap, grid, cycles). Older presets (the first DRAW of ReaNvelopes: { shape_mode, points }) are read too and turned into the new model.
-- ============================================================
local M = {}
local S      = require("DRAWState")
local Engine = require("DRAWEngine")

local _preset_dir = nil

function M.init()
    local script_path = ""
    if reaper.get_action_context then
        local _, sp = reaper.get_action_context()
        script_path = sp:match("^(.+[/\\])") or ""
    end
    if script_path == "" then
        script_path = reaper.GetResourcePath() .. "/"
    end
    _preset_dir = script_path .. "DRAWPresets/"
    if reaper.RecursiveCreateDirectory then
        reaper.RecursiveCreateDirectory(_preset_dir, 0)
    end
    return _preset_dir
end

function M.getDir() return _preset_dir end

local function presetPath(name)
    return _preset_dir .. name .. ".lua"
end

local function sanitizeName(name)
    local parts = {}
    for seg in (name .. "/"):gmatch("([^/]*)/") do
        seg = seg:gsub('[\\:*?"<>|]', "_"):gsub("^%s+", ""):gsub("%s+$", "")
        if seg ~= "" then parts[#parts+1] = seg end
    end
    return table.concat(parts, "/")
end

local function num(x) return string.format("%.6f", x) end

-- The text of a preset (also what the unsaved-changes check compares, and what ReaSnap carries).
local function serialize()
    local t = { "return {", "  v=2," }
    t[#t+1] = "  pts={"
    for _, p in ipairs(S.pts) do
        if p.v_in then t[#t+1] = ("    { tn=%s, v=%s, v_in=%s },"):format(num(p.tn), num(p.v), num(p.v_in))
        else           t[#t+1] = ("    { tn=%s, v=%s },"):format(num(p.tn), num(p.v)) end
    end
    t[#t+1] = "  },"
    t[#t+1] = "  segs={"
    for _, g in ipairs(S.segs) do
        t[#t+1] = ("    { shape=%d, tension=%s },"):format(g.shape or 0, num(g.tension or 0))
    end
    t[#t+1] = "  },"
    t[#t+1] = ("  snap=%s, grid_x=%d, grid_y=%d, cycles=%d, cycle_mode=%q,"):format(
        tostring(S.snap and true or false), S.grid_x or 8, S.grid_y or 4, S.cycles or 1, S.cycle_mode or "fixed")
    t[#t+1] = "}"
    return table.concat(t, "\n")
end

-- A preset of the first DRAW of ReaNvelopes: points {tn, v} and one shape_mode for the whole curve (linear, step, smooth).
local function fromLegacy(d)
    local mode = d.shape_mode or "linear"
    local shape = (mode == "step") and 1 or (mode == "smooth") and 2 or 0
    local pts, segs = {}, {}
    for _, p in ipairs(d.points) do pts[#pts+1] = { tn = p.tn or 0, v = p.v or 0.5 } end
    table.sort(pts, function(a, b) return a.tn < b.tn end)
    for i = 1, #pts - 1 do segs[i] = { shape = shape, tension = 0.0 } end
    return pts, segs
end

local function copyList(list, fields)
    local out = {}
    for i, e in ipairs(list) do
        local c = {}
        for _, f in ipairs(fields) do c[f] = e[f] end
        out[i] = c
    end
    return out
end

local function applyData(d)
    if type(d) ~= "table" then return false end
    local pts, segs
    if type(d.pts) == "table" and #d.pts >= 2 then
        pts  = copyList(d.pts, { "tn", "v", "v_in" })
        segs = copyList(type(d.segs) == "table" and d.segs or {}, { "shape", "tension" })
        for i = 1, #pts - 1 do
            segs[i] = Engine.copySeg(segs[i])          -- a missing segment is a straight line
        end
        for i = #segs, #pts, -1 do segs[i] = nil end    -- #segs == #pts - 1
    elseif type(d.points) == "table" and #d.points >= 2 then
        pts, segs = fromLegacy(d)
    else
        return false
    end
    for _, p in ipairs(pts) do
        p.tn = math.max(0, math.min(1, tonumber(p.tn) or 0))
        p.v  = math.max(0, math.min(1, tonumber(p.v) or 0.5))
        if p.v_in then p.v_in = math.max(0, math.min(1, tonumber(p.v_in) or p.v)) end
    end
    S.pushUndo()                                        -- loading a preset can be undone
    S.applyPts(pts, segs)
    if d.snap ~= nil then S.snap = d.snap and true or false end
    if tonumber(d.grid_x) then S.grid_x = math.max(1, math.floor(d.grid_x)) end
    if tonumber(d.grid_y) then S.grid_y = math.max(1, math.floor(d.grid_y)) end
    if tonumber(d.cycles) then S.cycles = math.max(1, math.floor(d.cycles)) end
    if d.cycle_mode == "fixed" or d.cycle_mode == "grid" then S.cycle_mode = d.cycle_mode end
    return true
end

-- ReaSnap: the whole state of this generator as a plain table (the preset content), and the way back.
function M.getData()
    local fn = load(serialize())   -- serialize() is this file's own preset writer: its text is never from outside
    return fn and fn() or {}
end
M.applyData = applyData

-- What the unsaved-changes check compares: the curve and its segments (not the tool settings).
function M.fingerprint()
    local parts = {}
    for _, p in ipairs(S.pts) do parts[#parts+1] = string.format("%.3f:%.3f:%s", p.tn, p.v, p.v_in and string.format("%.3f", p.v_in) or "-") end
    for _, g in ipairs(S.segs) do parts[#parts+1] = string.format("s%d:%.2f", g.shape or 0, g.tension or 0) end
    return table.concat(parts, "|")
end

function M.exists(name)
    if not _preset_dir or name == "" then return false end
    local f = io.open(presetPath(name), "r")
    if f then f:close(); return true end
    return false
end

function M.save(name, overwrite)
    if not _preset_dir then return nil, "not initialized" end
    name = sanitizeName(name)
    if name == "" then return nil, "empty name" end
    if not overwrite and M.exists(name) then return nil, "exists" end
    local path = presetPath(name)
    local dir  = path:match("^(.+[/\\])")
    if dir and reaper.RecursiveCreateDirectory then
        reaper.RecursiveCreateDirectory(dir, 0)
    end
    local f = io.open(path, "w")
    if not f then return nil, "cannot write to: " .. path end
    f:write(serialize()); f:close()
    return name
end

function M.load(name)
    if not _preset_dir then return false, "not initialized" end
    local fn, err = loadfile(presetPath(name))
    if not fn then return false, err end
    local ok, data = pcall(fn)
    if not ok then return false, tostring(data) end
    return applyData(data)
end

function M.delete(name)
    if not _preset_dir or name == "" then return false end
    os.remove(presetPath(name))
    return true
end

function M.list()
    if not _preset_dir then return {} end
    local names = {}
    if reaper.EnumerateFiles then
        local function scan(dir, prefix)
            local i = 0
            while true do
                local f = reaper.EnumerateFiles(dir, i)
                if not f then break end
                if f:match("%.lua$") then
                    names[#names+1] = prefix .. f:sub(1, -5)
                end
                i = i + 1
            end
            if reaper.EnumerateSubdirectories then
                local j = 0
                while true do
                    local d = reaper.EnumerateSubdirectories(dir, j)
                    if not d then break end
                    scan(dir .. d .. "/", prefix .. d .. "/")
                    j = j + 1
                end
            end
        end
        scan(_preset_dir, "")
    end
    table.sort(names, function(a, b)
        local af = a:match("^.+/")
        local bf = b:match("^.+/")
        if not af and not bf then return a < b end
        if af and not bf then return true end
        if not af and bf then return false end
        return a < b
    end)
    return names
end

function M.initDefaults()
    S.clear()                        -- the flat default curve; undoable
end

return M
