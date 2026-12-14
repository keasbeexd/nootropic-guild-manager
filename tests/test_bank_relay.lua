-- Test: the guild bank lane (3.6.13) is passed on by any guildmate, not only officers.
-- The Guild Master (the only officer) scans and logs off; a member who was online
-- hands it all to a member who logs in later.
-- Run with tests/run.sh (it passes the repo root as arg[1]).
local ROOT = arg[1]
local Sim = dofile(ROOT .. "/tests/sim.lua")(ROOT)
local function check(name, ok) print(("%-66s %s"):format(name, ok and "ok" or "FAIL")) assert(ok) end

local g = Sim.Guild({ { "Gm Boss", 0, "Guild Master" }, { "Ann Member", 3, "Member" }, { "Bob Member", 3, "Member" } })
g.officerRank = 0
local T0 = g:Now() - 86400
local function R(v, t, a) return { v = v, t = t, a = a } end
local GM, ANN, BOB = g:Client("Gm Boss"), g:Client("Ann Member"), g:Client("Bob Member")
for _, c in ipairs({ GM, ANN, BOB }) do
  c.store["GS:bank_on"] = R("1", T0, "Gm Boss")
  c.store["GS:bank_mules"] = R("Gm Mule,Gm Boss,bkm", T0, "Gm Boss")
end

g:Login("Gm Boss") g:Login("Ann Member")
g:Settle()
g:As(GM, function()
  check("GM writes guild bank tab stock", GM.S:Set("BK:g1:1", "1;1;500;2589:3") == true)
  check("GM writes their bank character's stock", GM.S:Set("BK:mGm Mule:1", "1;1;;777:2") == true)
  check("GM shares their bank character", GM.S:Set("BC:Gm Mule", "1") == true)
end)
g:Settle()
check("Ann, online, has the tab", ANN.store["BK:g1:1"] and ANN.store["BK:g1:1"].v == "1;1;500;2589:3")
g:Logout("Gm Boss")
g:Settle()

g:Login("Bob Member")
g:Settle()
check("Bob gets the tab from Ann (no officer online)", BOB.store["BK:g1:1"] and BOB.store["BK:g1:1"].v == "1;1;500;2589:3")
check("and the bank character's stock", BOB.store["BK:mGm Mule:1"] and BOB.store["BK:mGm Mule:1"].v == "1;1;;777:2")
check("and its owner's consent", BOB.store["BC:Gm Mule"] and BOB.store["BC:Gm Mule"].v == "1")

-- a member still can't pass on the Guild Master's settings
check("settings stay officer-passed", not ANN.S:MayRelay("Ann Member", "guild"))
-- nor write a bank character's stock they don't own
g:As(ANN, function() check("Ann can't write the GM's bank character", ANN.S:Set("BK:mGm Mule:1", "2;1;;1:1") ~= true) end)
print("OK")
