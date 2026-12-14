-- Test: the guild bank lane, and the Guild Master's permissions, switches, locks and
-- Guild Bank settings (3.6.13), are passed on by any guildmate, not only officers.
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
  c.store["GS:bank_mules"] = R("Gm Mule,Gm Boss,bkm", T0, "Gm Boss")
end

g:Login("Gm Boss") g:Login("Ann Member")
g:Settle()
g:As(GM, function()
  check("GM writes guild bank tab stock", GM.S:Set("BK:g1:1", "1;1;500;2589:3") == true)
  check("GM writes their bank character's stock", GM.S:Set("BK:mGm Mule:1", "1;1;;777:2") == true)
  check("GM shares their bank character", GM.S:Set("BC:Gm Mule", "1") == true)
  check("GM turns the bank on", GM.S:Set("GS:bank_on", "1") == true)
  check("GM sets a permission row", GM.S:Set("GS:perm_bankview", "3") == true)
  check("GM sets a switch and a lock", GM.S:Set("GS:feat_bank", "1") == true and GM.S:Set("GS:lock_bank", "1") == true)
  check("GM names the officer ranks", GM.S:Set("GS:officers", "Guild Master") == true)
  check("GM edits their profile", GM.S:Set("P:Gm Boss", "Holy;;Alchemy:150") == true)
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
local function has(c, key, v) return c.store[key] ~= nil and c.store[key].v == v end
check("Ann has every setting", has(ANN, "GS:bank_on", "1") and has(ANN, "GS:officers", "Guild Master") and has(ANN, "P:Gm Boss", "Holy;;Alchemy:150"))
check("Bob gets 'bank on' from Ann", has(BOB, "GS:bank_on", "1"))
check("and the permission row, switch and lock", has(BOB, "GS:perm_bankview", "3") and has(BOB, "GS:feat_bank", "1") and has(BOB, "GS:lock_bank", "1"))
check("but not the officer rank names (officers only)", BOB.store["GS:officers"] == nil)
check("nor the GM's profile (officers only)", BOB.store["P:Gm Boss"] == nil)
-- what a member passes on that only officers may: refused
check("Bob refuses officer ranks passed on by a member", BOB.S:SenderAllowed("GS", nil, "officers", BOB.S.TYPES.GS,
  { a = "Gm Boss", v = "Member" }, { sender = "Ann Member", key = "GS:officers" }) == false)
check("Bob accepts 'bank on' passed on by a member", BOB.S:SenderAllowed("GS", nil, "bank_on", BOB.S.TYPES.GS,
  { a = "Gm Boss", v = "1" }, { sender = "Ann Member", key = "GS:bank_on" }) == true)
-- the GM comes back: the rest arrives
g:Login("Gm Boss")
g:Settle()
check("the GM back online: Bob gets the rest", has(BOB, "GS:officers", "Guild Master") and has(BOB, "P:Gm Boss", "Holy;;Alchemy:150"))

-- a member still can't pass on the Guild Master's settings
check("the guild lane as a whole stays officer-passed", not ANN.S:MayRelay("Ann Member", "guild"))
-- nor write a bank character's stock they don't own
g:As(ANN, function() check("Ann can't write the GM's bank character", ANN.S:Set("BK:mGm Mule:1", "2;1;;1:1") ~= true) end)
print("OK")
