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
-- macro lines: one /gdemote per step down, one /gpromote per step up, two-part names whole
local L = RT.Lines("Brindle Oak", 3, 5)
assert(#L == 2 and L[1] == "/gdemote Brindle Oak", L[1])
L = RT.Lines("Brindle Oak", 5, 4)
assert(#L == 1 and L[1] == "/gpromote Brindle Oak")
assert(#RT.Lines("X Y", 4, 4) == 0)
SLASH_GUILD_PROMOTE1 = "/gbefoerdern"
assert(RT.Lines("X Y", 5, 4)[1] == "/gbefoerdern X Y", "the game's own (localized) word")
print("OK")
