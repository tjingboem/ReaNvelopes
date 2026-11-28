-- lua5.4 tests/test_draw_integration.lua   (from the ReaNvelopes folder)
-- Offline checks of the DRAW integration (sailok's panel inside ReaNvelopes, 28 Nov 2026): presets, the point lists for the OUTPUT section and ReaCat.
local here = arg[0]:match("^(.*)/tests/[^/]*$") or "."
here = (here == "." and "." or here)
for _, p in ipairs({ "lib/?.lua", "lib/DRAW/?.lua", "lib/DRAW/ReaCurve/?.lua", "lib/CommonFunction/?.lua", "lib/CommonFunction/UI/?.lua" }) do
  package.path = here .. "/" .. p .. ";" .. package.path
end
local tmp = os.tmpname()
os.remove(tmp)
local dir = tmp .. "_presets"
os.execute("mkdir -p '" .. dir .. "'")
reaper = {
  get_action_context = function() return 0, dir .. "/ReaNvelopes.lua" end,
  RecursiveCreateDirectory = function(d) os.execute("mkdir -p '" .. d .. "'") return 1 end,
  GetResourcePath = function() return dir end,
}
local fails, total = 0, 0
local function check(name, ok, extra) total = total + 1 if not ok then fails = fails + 1 end print((ok and "ok   " or "FAIL ") .. name .. (extra and ("  " .. tostring(extra)) or "")) end

local S, E, P = require("DRAWState"), require("DRAWEngine"), require("DRAWPresets")
local Tool = dofile(here .. "/ReaNvelopes_DRAW.lua")
check("modules load", S and E and P and Tool)
P.init()
check("preset folder", P.getDir() == dir .. "/DRAWPresets/", P.getDir())

-- a curve with every kind of segment and a jump
S.reset()
S.applyPts({ { tn = 0, v = 0.2 }, { tn = 0.25, v = 0.8 }, { tn = 0.5, v = 0.3, v_in = 0.9 }, { tn = 0.75, v = 0.6 }, { tn = 1, v = 0.4 } },
           { { shape = 0, tension = 0 }, { shape = 5, tension = 0.4 }, { shape = 1, tension = 0 }, { shape = 3, tension = 0 } })
local before = P.fingerprint()
local ok = P.save("test_roundtrip", false)
check("preset saved", ok == "test_roundtrip")
check("saving again without overwrite is refused", P.save("test_roundtrip", false) == nil)
S.reset()
check("state reset", P.fingerprint() ~= before)
check("preset loaded", P.load("test_roundtrip") == true)
check("round trip: same curve, jump and segment shapes", P.fingerprint() == before)
check("round trip: invariant #segs == #pts - 1", #S.segs == #S.pts - 1)
local d = P.getData()                       -- ReaSnap's copy of the loaded curve
check("loading is one undo step", #S.undo_stack >= 1)
S.undo()
check("undo brings back the curve from before the load", P.fingerprint() ~= before)
S.reset()
check("ReaSnap data: apply", P.applyData(d) == true and P.fingerprint() == before)

-- a preset of the first DRAW of ReaNvelopes
local f = io.open(P.getDir() .. "legacy.lua", "w")
f:write("return { shape_mode='step', points={ { tn=0.000000, v=0.100000 }, { tn=0.500000, v=0.900000 }, { tn=1.000000, v=0.300000 } } }")
f:close()
check("old preset loads", P.load("legacy") == true)
check("old preset: 3 points, 2 step segments", #S.pts == 3 and #S.segs == 2 and S.segs[1].shape == 1 and S.segs[2].shape == 1)
f = io.open(P.getDir() .. "legacy2.lua", "w") f:write("return { shape_mode='smooth', points={ { tn=0, v=0.2 }, { tn=1, v=0.8 } } }") f:close()
check("old smooth preset becomes slow-start-and-end segments", P.load("legacy2") and S.segs[1].shape == 2)
check("garbage is refused", P.applyData({ pts = {} }) == false and P.applyData(nil) == false)
local names = P.list()
check("list finds nothing without REAPER's file functions", type(names) == "table")

-- the lists for the OUTPUT section and for ReaCat
P.applyData(d)
local pl = Tool.pointList(S, E)
local sorted, inrange = true, true
for i = 2, #pl do if pl[i].tn < pl[i - 1].tn then sorted = false end end
for _, p in ipairs(pl) do if p.v < 0 or p.v > 1 or p.tn < 0 or p.tn > 1 then inrange = false end end
check("point list: sorted, inside 0..1", sorted and inrange, #pl .. " points")
check("point list: starts at 0 and ends at 1", pl[1].tn == 0 and math.abs(pl[#pl].tn - 1) < 1e-9)
local hasJump = false
for i = 2, #pl do if math.abs(pl[i].tn - 0.5) < 2e-4 and math.abs(pl[i].v - 0.9) < 1e-6 then hasJump = true end end
check("point list: the jump at 0.5 comes out as an arrival at 0.9", hasJump)
local held = false
for _, p in ipairs(pl) do if p.tn > 0.7 and p.tn < 0.75 and math.abs(p.v - 0.3) < 1e-6 then held = true end end
check("point list: the step holds 0.3 until just before 0.75", held)
local cl = Tool.controlList(S, E)
local shapes = {}
for _, c in ipairs(cl) do shapes[#shapes + 1] = c.shape end
check("control list: shapes 0, (jump 0), 5 with samples, 1, 5", table.concat(shapes, ",") == "0,5,0,1,5,0", table.concat(shapes, ","))
local CurveFit = require("CurveFit")
local text, n = CurveFit.encodeControl(cl, "ReaNvelopes: DRAW")
check("CurveFit takes the control list", text and n >= 5, n)
local firstT, lastT
for line in text:gmatch("[^\r\n]+") do local t = tonumber(line:match("^([%d%.]+),")) if t then firstT = firstT or t lastT = t end end
check("encoded curve runs from 0 to 1", firstT == 0 and lastT == 1)
check("OUTPUT curve with fewer than 2 points is empty", (function() S.applyPts({ { tn = 0, v = 0.5 }, { tn = 1, v = 0.5 } }, { { shape = 0, tension = 0 } }) return #Tool.pointList(S, E) == 2 end)())

-- ReaSnap carries the preset data as text on the item / automation item: encode, decode, apply
do
  local Serial = require("ReaNvelopes_Serial")
  P.applyData(d)
  local want = P.fingerprint()
  local text = Serial.encode({ tool = "DRAW", gen = P.getData(), out = { target = 1 } })
  local ok2, back = pcall(Serial.decode, text)
  check("Serial round trip of the DRAW state", ok2 and type(back) == "table" and back.tool == "DRAW")
  S.reset()
  check("state from the decoded text gives the same curve", ok2 and P.applyData(back.gen) and P.fingerprint() == want)
end

-- Flip X / Flip Y (ReaNvelopes' own: reverse in time, turn upside down)
do
  local F = require("DRAWFlip")
  local pts = { { tn = 0, v = 0.2 }, { tn = 0.3, v = 0.9 }, { tn = 0.55, v = 0.4, v_in = 0.7 }, { tn = 1, v = 0.6 } }
  for _, c in ipairs({ { 0, 0 }, { 2, 0 }, { 3, 0 }, { 4, 0 }, { 5, 0.6 }, { 5, -0.5 } }) do
    local segs = { { shape = 0, tension = 0 }, { shape = c[1], tension = c[2] }, { shape = 0, tension = 0 } }
    local fxp, fxs = F.flipX(pts, segs)
    local fyp, fys = F.flipY(pts, segs)
    local ex, ey = 0, 0
    for k = 0, 200 do
      local t = k / 200 + 0.0003
      ex = math.max(ex, math.abs(E.evalAt(pts, segs, t) - E.evalAt(fxp, fxs, 1 - t)))
      ey = math.max(ey, math.abs((1 - E.evalAt(pts, segs, t)) - E.evalAt(fyp, fys, t)))
    end
    check("flip X reverses the curve in time (segment shape " .. c[1] .. ", tension " .. c[2] .. ")", ex < 1e-6, ex)
    check("flip Y turns the curve upside down (segment shape " .. c[1] .. ", tension " .. c[2] .. ")", ey < 1e-6, ey)
  end
  local a, b = F.flipX(pts, { { shape = 0, tension = 0 }, { shape = 3, tension = 0 }, { shape = 0, tension = 0 } })
  check("flip X: fast start becomes fast end", b[2].shape == 4)
  S.applyPts({ { tn = 0, v = 0.1 }, { tn = 1, v = 0.8 } }, { { shape = 0, tension = 0 } })
  local before = P.fingerprint()
  F.apply(S, "x") F.apply(S, "x")
  check("flip X twice gives the curve back", P.fingerprint() == before)
  F.apply(S, "y") F.apply(S, "y")
  check("flip Y twice gives the curve back", P.fingerprint() == before)
  check("a flip is one undo step", #S.undo_stack >= 4)
end

os.execute("rm -rf '" .. dir .. "'")
print(string.format("\n%d checks, %d failed", total, fails))
os.exit(fails == 0 and 0 or 1)
