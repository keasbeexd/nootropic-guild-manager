-- Test: the Guild Info code (3.2, docs/PERMISSIONS.md): the Guild Master
-- pastes it (never written by the NGM Addon); every copy reads it only while
-- the game restricts nothing, as GRM does, and keeps the last code read;
-- rules count when they match, and while they don't, every row is only the
-- Guild Master.
local ROOT = arg[1]
local ns = {}
local store, guild, gm = {}, {}, false
local info = "Welcome to the guild!"
local reads, writes, combat, active = 0, 0, false, false
local events, printed = {}, {}
function ns:Fire() end
function ns:On(e, fn) events[e] = fn end
function ns:RegisterEvent(e, fn) events[e] = fn end
function ns:Print(m) printed[#printed + 1] = m end
function ns.Debounce(_, _, fn) fn() end
local function Hash(s) local h = 0 for i = 1, #s do h = (h * 31 + s:byte(i)) % 4294967291 end return h end
local function B36(n) local d, s = "0123456789abcdefghijklmnopqrstuvwxyz", "" repeat local r = n % 36 s = d:sub(r + 1, r + 1) .. s n = (n - r) / 36 until n == 0 return s end
ns.Sync = { Store = function() return store end, Value = function(_, k) return store[k] and store[k].v end, Hash = Hash, Base36 = B36,
  CheckAll = function() ns.checked = true end }
ns.DB = { Guild = function() return guild end, IsGuildMaster = function() return gm end,
  PERMS = { { key = "links" }, { key = "signup" } } }
C_GuildInfo = { GetInfoText = function() reads = reads + 1 return info end, SetInfoText = function() writes = writes + 1 end }
InCombatLockdown = function() return combat end
Enum = { AddOnRestrictionType = { Combat = 0, Encounter = 1 } }
C_RestrictedActions = { IsAddOnRestrictionActive = function(t) return active and t == 1 end }
local timers = {}
C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
assert(loadfile(ROOT .. "/Services/GuildRules.lua"))("NGM", ns)
local GR = ns.GuildRules
GR:Init()
local function check(name, got, want) print(("%-62s %s"):format(name, got == want and "ok" or ("FAIL (got " .. tostring(got) .. ")"))) assert(got == want) end

-- no code in the Guild Info, every rule the default: nothing to check
GR:Refresh()
check("no code, no rules: not stale", GR:Stale(), false)
check("no code, no rules: defaults", GR:Value("perm_links"), nil)
-- rules set but no line (never pasted, or deleted): strict (3.5)
store["GS:perm_links"] = { v = "1" }
store["GS:feat_fame"] = { v = "0" }
GR:Refresh()
check("rules set, no code: strict", GR:Stale(), true)
check("...every row only the Guild Master", GR:Value("perm_links"), "-")
check("...a feature turned off stays off", GR:Value("feat_fame"), "0")
-- reset to the defaults (empty records): no line needed again
store["GS:perm_links"], store["GS:feat_fame"] = { v = "" }, { v = "" }
GR:Refresh()
check("rules back to the defaults: no code needed", GR:Stale(), false)
store["GS:perm_links"] = { v = "1" }
store["GS:feat_fame"] = { v = "0" }

-- the Guild Master: the line to paste (never written)
gm = true
GR:Refresh()
check("the Guild Master's line isn't in place yet", GR:LineInPlace(), false)
timers[1]()
check("...told at login, with the line", printed[1] and printed[1]:find(GR:Line(), 1, true) ~= nil, true)
info = info .. "\n" .. GR:Line() -- pasted
check("pasted: in place", GR:LineInPlace(), true)

-- 3.5.1: mid-sync (half the rules in), nothing is said; once settled and matching, still nothing
local health = "busy"
ns.Sync.Health = function() return health end
local deferred
ns.Debounce = function(_, _, fn) deferred = fn end
local n = #printed
store["GS:perm_signup"] = { v = "1" } -- arrives first; the rest of the sync is still coming
events.GUILD_SETTINGS_CHANGED()
deferred()
check("mid-sync mismatch: nothing said", #printed, n)
store["GS:perm_signup"] = nil -- the sync settles back on the rules the line matches
health = "ok"
deferred()
check("settled and matching: still nothing", #printed, n)
ns.Debounce = function(_, _, fn) fn() end

-- new permissions sync in (NGM Peon's dashboard, say): the Guild Master is told once
store["GS:perm_signup"] = { v = "1" }
n = #printed
events.GUILD_SETTINGS_CHANGED()
check("new permissions synced: told to update the code", printed[#printed]:find("New permissions were synced", 1, true) ~= nil and #printed == n + 1, true)
events.GUILD_SETTINGS_CHANGED()
check("...once for that line", #printed, n + 1)
info = info:gsub("NGM:%w+", GR:Line())
events.GUILD_SETTINGS_CHANGED()
check("...not once it's pasted", #printed, n + 1)
store["GS:perm_signup"] = nil
info = info:gsub("NGM:%w+", GR:Line())

-- a member's copy: matching
gm = false
GR:Refresh()
check("matching: the rules count", GR:Value("perm_links"), "1")

-- a made-up rule arrives that doesn't match the code: strict
store["GS:perm_links"] = { v = "1,4" }
GR:Refresh()
check("not matching: stale", GR:Stale(), true)
check("...a sync check asks for the rules", ns.checked, true)
check("...every row only the Guild Master", GR:Value("perm_links"), "-")
check("...even rows never set", GR:Value("perm_signup"), "-")
check("...switches as they last matched", GR:Value("feat_fame"), "0")
-- a lock (or a feature turned off) that never matched still holds: it hands nobody anything
store["GS:lock_rmsg"] = { v = "1" }
store["GS:feat_crafting"] = { v = "0" }
GR:Refresh()
check("...a lock that never matched still holds", GR:Value("lock_rmsg"), "1")
check("...so does a feature turned off", GR:Value("feat_crafting"), "0")
store["GS:feat_fame"] = { v = "" } -- the Guild Master turned it on: not until it matches
GR:Refresh()
check("...a feature turned back on waits for the code", GR:Value("feat_fame"), "0")
store["GS:lock_rmsg"], store["GS:feat_crafting"], store["GS:feat_fame"] = nil, nil, { v = "0" }
GR:Refresh()

-- in combat (or any restriction): the Guild Info isn't read; the last code counts
local before = reads
combat = true
GR:Refresh()
check("in combat: not read", reads, before)
check("...the last code read still counts (strict)", GR:Value("perm_links"), "-")
combat, active = false, true
GR:Refresh()
check("an encounter (any restriction): not read", reads, before)
active = false

-- the Guild Master changes it for real and pastes the new line; restrictions lift
gm = true
local line = GR:Line()
gm = false
info = info:gsub("NGM:%w+", line)
events.ADDON_RESTRICTION_STATE_CHANGED(nil, 1, 0)
check("restrictions lifted: read again, matching", GR:Value("perm_links"), "1,4")
check("...and no longer stale", GR:Stale(), false)
-- someone deletes the line from the Guild Info: strict, not unchecked
info = info:gsub("NGM:%w+", "")
events.ADDON_RESTRICTION_STATE_CHANGED(nil, 1, 0)
GR.effective = nil
GR:Refresh()
check("line deleted: strict", GR:Stale(), true)
check("...every row only the Guild Master", GR:Value("perm_links"), "-")
check("the NGM Addon never writes the Guild Info", writes, 0)
print("OK")
