-- Test: Find's "is:linked" / "is:unlinked" and the Filter menu's NGM Peon
-- choice. Run with tests/run.sh (it passes the repo root as arg[1]).
local ROOT = arg[1]
local peonGuild, linked = true, { ["Ann Alt"] = true, ["Bob Linked"] = true }
local ns = { Data = {}, Sync = { PeonGuild = function() return peonGuild end, Linked = function(_, n) return linked[n] == true end } }
local family = { ["Ann Main"] = { "Ann Main", "Ann Alt" }, ["Ann Alt"] = { "Ann Main", "Ann Alt" } }
ns.Profile = { LinkedToPeon = function(_, n)
    for _, c in ipairs(family[n] or { n }) do if peonGuild and linked[c] then return true end end
    return false
end }
assert(loadfile(ROOT .. "/Services/Roster.lua"))("NGM", ns)
local R = ns.Roster
for _, n in ipairs({ "Ann Main", "Ann Alt", "Bob Linked", "Cid Loose" }) do
    R.members[#R.members + 1] = { full = n, search = { is = "\nmain\nmissing", name = n:lower() } }
end
local function found(q, opts)
    local out = {}
    for _, e in ipairs(R:Query(q, opts)) do out[#out + 1] = e.full end
    return table.concat(out, ",")
end
local function check(name, got, want) print(("%-60s %s"):format(name, got == want and "ok" or "FAIL: " .. got)) assert(got == want) end

check("linked: any of the player's characters counts", found("is:linked"), "Ann Main,Ann Alt,Bob Linked")
check("unlinked", found("is:unlinked"), "Cid Loose")
check("excluding", found("-is:unlinked"), "Ann Main,Ann Alt,Bob Linked")
check("the Filter menu", found("", { link = "unlinked" }), "Cid Loose")
check("other is: words still work", found("is:missing is:unl"), "Cid Loose")
linked = {}
check("no links received yet: nobody counts as unlinked", found("is:unlinked"), "")
check("...nor in the Filter menu", found("", { link = "unlinked" }), "")
peonGuild = false
check("without NGM Peon: the search finds nobody", found("is:unlinked"), "")
check("...and a saved filter choice is ignored", found("", { link = "unlinked" }), "Ann Main,Ann Alt,Bob Linked,Cid Loose")
print("OK")
