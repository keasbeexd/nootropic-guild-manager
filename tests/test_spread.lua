-- Test: ns.Spread runs a long job a few milliseconds a frame, finishes it,
-- runs `after` (also after an error), and a job with no frame clock at once.
-- Run with tests/run.sh (it passes the repo root as arg[1]).
local ROOT = arg[1]
local now, queue = 0, {}
debugprofilestop = function() return now end
C_Timer = { After = function(_, fn) queue[#queue + 1] = fn end }
CreateFrame = function() return setmetatable({}, { __index = function() return function() end end }) end
SlashCmdList, DEFAULT_CHAT_FRAME = {}, { AddMessage = function() end }
local ns = {}
ns.DB = { PERM_BY_TYPE = {} }
assert(loadfile(ROOT .. "/Core/Core.lua"))("NGM", ns)
assert(loadfile(ROOT .. "/Core/Records.lua"))("NGM", ns)

local function Frames() local n = 0 while queue[1] do table.remove(queue, 1)() n = n + 1 end return n end
local done, ended = 0, false
ns.Spread(function(pause) for _ = 1, 100 do now = now + 1 done = done + 1 pause() end end, "t", function() ended = true end)
assert(done == ns.BUDGET_MS and not ended, "only this frame's share at first: " .. done)
local frames = Frames()
assert(done == 100 and ended and frames == math.ceil(100 / ns.BUDGET_MS) - 1, frames)

ended = false
ns.Spread(function(pause) pause() end, "t", function() ended = true end)
assert(ended and #queue == 0, "a short job finishes at once")

ended = false
local said = {}
DEFAULT_CHAT_FRAME.AddMessage = function(_, m) said[#said + 1] = m end
ns.Spread(function(pause) now = now + 100 pause() error("boom") end, "t", function() ended = true end)
Frames()
assert(ended and said[1]:find("error in t", 1, true), "an error is reported and `after` still runs")

debugprofilestop = nil
done = 0
ns.Spread(function(pause) for _ = 1, 100 do done = done + 1 pause() end end, "t")
assert(done == 100 and #queue == 0, "no frame clock: all at once")
print("OK")
