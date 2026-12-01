-- Test: rank tools (3.5): finding a guildmate by a typed name. WoW: Forever
-- names have two parts: both always work, the first alone only when unique.
-- Run with tests/run.sh (it passes the repo root as arg[1]).
local ROOT = arg[1]
local ns = {}
local function m(full) return { full = full, short = full:gsub("%-.*", ""), guid = "Player-1-" .. full } end
ns.Roster = { members = { m("Brindle Oak"), m("Marc Priest"), m("Marc Stone"), m("Grud Sama-Realm") }, byName = {} }
assert(loadfile(ROOT .. "/Services/RankTools.lua"))("NGM", ns)
local RT = ns.RankTools
assert(RT:Find("Brindle Oak").full == "Brindle Oak", "both names")
assert(RT:Find("  brindle   OAK ").full == "Brindle Oak", "any case, extra spaces")
assert(RT:Find("Brindle").full == "Brindle Oak", "first name alone when unique")
assert(RT:Find("Marc") == nil, "two Marcs: both names needed")
assert(RT:Find("Marc Stone").full == "Marc Stone")
assert(RT:Find("Grud Sama").full == "Grud Sama-Realm", "a realm tag doesn't matter")
assert(RT:Find("Oak") == nil and RT:Find("") == nil, "a second name alone isn't enough")
print("OK")
