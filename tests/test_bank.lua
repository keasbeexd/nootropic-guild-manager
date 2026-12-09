-- Test: Guild bank records (3.6): stock pages, requests and their stages, needs, bank character consent, the bank settings, limits and retention.
-- Run with tests/run.sh (it passes the repo root as arg[1]).
local ROOT = arg[1]
local NOW = 1800000000
local ns = {}
local guild = { members = {}, sync = { guild = {}, officer = {} } }
function ns:Fire() end function ns:On() end function ns:RegisterEvent() end
function ns.Debounce(_, _, fn) fn() end
function ns.Split(s, sep) local t = {} for p in (s .. sep):gmatch("(.-)" .. sep) do t[#t + 1] = p end return t end
function ns.IsOfficer() return false end
function ns.PlayerFullName() return "Me Self-R" end
function ns.NormalizeName(n) if n:find("-") then return n end return n .. "-R" end
function ns.ShortName(n) return (n:gsub("%-.*", "")) end
local permRanks = {}
local settings = { auditDays = 30 }
ns.DB = { PERM_BY_TYPE = {} }
function ns.DB:Guild() return guild end
function ns.DB:Now() return NOW end
function ns.DB:Settings() return settings end
function ns.DB:EnsureMember(f) guild.members[f] = guild.members[f] or {} return guild.members[f] end
function ns.DB:RootOf(n) return (n == "Mulealt-R") and "Owner Main-R" or n end
function ns.DB:PermRanks(k) return permRanks[k] end
function ns.DB:PermDef() return {} end
ns.Roster = { byName = {
  ["Gm Boss-R"] = { rankIndex = 0 }, ["Mira Officer-R"] = { rankIndex = 1 },
  ["Bob Member-R"] = { rankIndex = 4 }, ["Ann Member-R"] = { rankIndex = 4 },
  ["Owner Main-R"] = { rankIndex = 4 }, ["Mulealt-R"] = { rankIndex = 4 } } }
C_Timer = { After = function() end }
GetTime = function() return 100 end
IsInGuild = function() return true end
assert(loadfile(ROOT .. "/Core/Records.lua"))("NGM", ns) assert(loadfile(ROOT .. "/Core/Sync.lua"))("NGM", ns)
local S = ns.Sync
S.Pump = function() end
local P = S.PROTO
local function rec(sender, key, author, value, t)
  S:OnMessage(table.concat({ P, "R", key, tostring(t or NOW - 10), author, "", value }, "\t"), "GUILD", sender)
  local r = guild.sync.guild[key]
  return r and r.v
end
local function check(name, got, want) print(("%-62s %s"):format(name, got == want and "ok" or ("FAIL (got " .. tostring(got) .. ")"))) assert(got == want) end
S:OnMessage(P .. "\tD\tofficer\t", "OFFICER", "Mira Officer-R")

-- the lane
check("bank records have their own lane", S.LaneOf("BK:g1:1") .. S.LaneOf("BR:abc") .. S.LaneOf("BD:abc") .. S.LaneOf("BC:Mule-R"), "bankbankbankbank")
check("the bank lane is kept and sent on the guild channel", S.LANE_STORE.bank .. S.LANE_CHANNEL.bank, "guildGUILD")

-- permission rows: who may do what by default
check("everyone may see the bank", S:Allowed("Bob Member-R", "bankview"), true)
check("everyone may request", S:Allowed("Bob Member-R", "bankrequest"), true)
check("a member may not approve by default", S:Allowed("Bob Member-R", "bankapprove"), false)
check("an officer may approve by default", S:Allowed("Mira Officer-R", "bankapprove"), true)
check("an officer may post needs by default", S:Allowed("Mira Officer-R", "bankneeds"), true)
check("an officer may not manage the settings by default", S:Allowed("Mira Officer-R", "bankmanage"), false)
check("the Guild Master may manage the settings", S:Allowed("Gm Boss-R", "bankmanage"), true)

-- the settings
check("a member can't turn the bank on", rec("Bob Member-R", "GS:bank_on", "Bob Member-R", "1"), nil)
check("an officer can't either by default", rec("Mira Officer-R", "GS:bank_on", "Mira Officer-R", "1"), nil)
check("the Guild Master turns the bank on", rec("Gm Boss-R", "GS:bank_on", "Gm Boss-R", "1"), "1")
check("an officer passes on the Guild Master's setting", rec("Mira Officer-R", "GS:bank_limits", "Gm Boss-R", "4:3,5:1"), "4:3,5:1")
check("a limits value that isn't numbers is refused", rec("Gm Boss-R", "GS:bank_limits", "Gm Boss-R", "all:x"), "4:3,5:1")
check("bank_on only takes 0 or 1", rec("Gm Boss-R", "GS:bank_on", "Gm Boss-R", "maybe"), "1")
check("the Guild Master lists a bank character", rec("Gm Boss-R", "GS:bank_mules", "Gm Boss-R", "Mule-R,Owner Main-R,bkm"), "Mule-R,Owner Main-R,bkm")
check("the list is read back", S:BankMules()["Mule-R"].owner .. S:BankMules()["Mule-R"].reads, "Owner Main-Rbkm")
permRanks.bankmanage = { [1] = true }
check("an officer may manage once the rank is allowed", rec("Mira Officer-R", "GS:bank_on", "Mira Officer-R", "0"), "0")
permRanks.bankmanage = nil

-- stock
local page = "k1;1;1234;1:2,3:4"
check("a guildmate writes a guild bank tab page", rec("Bob Member-R", "BK:g1:1", "Bob Member-R", page), page)
check("a junk tab name is refused", rec("Bob Member-R", "BK:gx:1", "Bob Member-R", page), nil)
check("a malformed page is refused", rec("Bob Member-R", "BK:g2:1", "Bob Member-R", "x;y"), nil)
check("a stranger can't write a bank character's stock", rec("Bob Member-R", "BK:mMule-R:1", "Bob Member-R", "k1;1;;5:5"), nil)
check("the owner's character writes the mule's stock", rec("Owner Main-R", "BK:mMule-R:1", "Owner Main-R", "k1;1;;5:5"), "k1;1;;5:5")
check("the owner's linked alt writes it too", rec("Mulealt-R", "BK:nMule-R:1", "Mulealt-R", "k1;1;;9:1"), "k1;1;;9:1")
check("the listed mule itself may write its stock", rec("Mule-R", "BK:mMule-R:2", "Mule-R", "k1;2;;7:7"), "k1;2;;7:7")
check("an unlisted character can't write stock for itself", rec("Ann Member-R", "BK:mAnn Member-R:1", "Ann Member-R", "k1;1;;7:7"), nil)
check("a character not listed as a mule has no stock", rec("Owner Main-R", "BK:mNobody-R:1", "Owner Main-R", "k1;1;;5:5"), nil)
check("the stock key names the mule as its member", select(2, S.ParseKey("BK:mMule-R:2")), "Mule-R")

-- consent
check("the owner shares a mule", rec("Owner Main-R", "BC:Mule-R", "Owner Main-R", "1"), "1")
check("someone else can't answer for the owner", rec("Bob Member-R", "BC:Mule-R", "Bob Member-R", "0"), "1")
check("consent only takes 0, 1 or empty", rec("Owner Main-R", "BC:Mule-R", "Owner Main-R", "2"), "1")

-- requests
local req = "r;Bob Member-R;19019;1;;;for raid"
check("a member requests for himself", rec("Bob Member-R", "BR:k1a", "Bob Member-R", req), req)
check("a member can't request in someone else's name", rec("Bob Member-R", "BR:k1b", "Bob Member-R", "r;Ann Member-R;19019;1;;;"), nil)
check("a request for zero is refused", rec("Bob Member-R", "BR:k1c", "Bob Member-R", "r;Bob Member-R;19019;0;;;"), nil)
check("a request with a bad stage is refused", rec("Bob Member-R", "BR:k1d", "Bob Member-R", "z;Bob Member-R;19019;1;;;"), nil)
check("a member can't approve his own request", rec("Bob Member-R", "BR:k1a", "Bob Member-R", "a;Bob Member-R;19019;1;Bob Member-R;;for raid", NOW - 5), req)
local appr = "a;Bob Member-R;19019;1;Mira Officer-R;;for raid"
check("an officer approves", rec("Mira Officer-R", "BR:k1a", "Mira Officer-R", appr, NOW - 5), appr)
local sent = "s;Bob Member-R;19019;1;Mira Officer-R;Mira Officer-R;for raid"
check("an officer marks it sent", rec("Mira Officer-R", "BR:k1a", "Mira Officer-R", sent, NOW - 3), sent)
check("the finished request is a log entry", S.BankFinished(sent) and not S.BankFinished(appr), true)
check("the requester can cancel his own open request", rec("Bob Member-R", "BR:k1e", "Bob Member-R", req) == req and rec("Bob Member-R", "BR:k1e", "Bob Member-R", "c;Bob Member-R;19019;1;;;for raid", NOW - 2), "c;Bob Member-R;19019;1;;;for raid")
check("a member can't cancel another's request", rec("Ann Member-R", "BR:k1e", "Ann Member-R", "c;Bob Member-R;19019;1;;;", NOW - 1), "c;Bob Member-R;19019;1;;;for raid")
check("NGM Peon may move a request on", rec("Mira Officer-R", "BR:k1a", S.PEON, "s;Bob Member-R;19019;1;Mira Officer-R;Peon;done", NOW - 1) ~= nil, true)

-- retention
local old = { v = sent, t = NOW - 40 * 86400 }
settings.bankLogDays = 30
check("a finished request is kept 30 days by default", S:ExpiresAt("BR:old", old), old.t + 30 * 86400)
settings.bankLogDays = 90
check("or as many days as this copy chose", S:ExpiresAt("BR:old", old), old.t + 90 * 86400)
check("an open request never expires", S:ExpiresAt("BR:old", { v = req, t = NOW - 400 * 86400 }), nil)
check("a finished request over 30 days old isn't compared", S:Excluded("BR:old", old, NOW), true)
check("an open one is always compared", S:Excluded("BR:old", { v = req, t = NOW - 400 * 86400 }, NOW), false)

-- needs
local need = "19019;40;raid prep"
check("a member can't post a need", rec("Bob Member-R", "BD:n1", "Bob Member-R", need), nil)
check("an officer posts a need", rec("Mira Officer-R", "BD:n1", "Mira Officer-R", need), need)
check("an officer takes it down", rec("Mira Officer-R", "BD:n1", "Mira Officer-R", "", NOW - 1), "")
print("OK")
