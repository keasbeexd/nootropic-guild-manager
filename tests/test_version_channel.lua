-- Test: the version check across guilds (3.5, Services/VersionChannel.lua):
-- joins quietly (no chat window, taken out of every window, notices
-- filtered), says its version once, trusts a newer version only from two
-- players, answers someone behind once after a wait unless someone else
-- answers first, and does nothing in chat lockdown.
-- Run with tests/run.sh (it passes the repo root as arg[1]).
local ROOT = arg[1]
local ns = {}
function ns:Fire() end function ns:On() end
local events = {}
function ns:RegisterEvent(e, fn) events[e] = fn end
function ns.PlayerFullName() return "Me Self" end
function ns.NormalizeName(n) return n end
ns.version = "3.5.0"
function ns.CompareVersions(a, b)
  local function parts(v) local t = {} for n in v:gmatch("%d+") do t[#t + 1] = tonumber(n) end return t end
  local x, y = parts(a), parts(b)
  for i = 1, 3 do if (x[i] or 0) ~= (y[i] or 0) then return (x[i] or 0) < (y[i] or 0) and -1 or 1 end end
  return 0
end
local checked = 0
ns.Roster = { GROUP_PREFIX = "NGMVer", heard = {},
  IsRelease = function(v) return v:match("^%d+%.%d+%.%d+$") ~= nil end,
  CheckVersion = function() checked = checked + 1 end }

local timers, now = {}, 100
C_Timer = { After = function(t, fn) timers[#timers + 1] = { t = t, fn = fn } end }
GetTime = function() return now end
local function RunTimers() local list = timers timers = {} for _, x in ipairs(list) do x.fn() end end
local lockdown, inChannel = false, false
local sent, removed, filters, joins = {}, {}, {}, 0
C_ChatInfo = {
  SendAddonMessage = function(prefix, msg, chan, target) sent[#sent + 1] = { prefix, msg, chan, target } return 0 end,
  RegisterAddonMessagePrefix = function() end,
  InChatMessagingLockdown = function() return lockdown end,
}
JoinTemporaryChannel = function(name, password, frame) joins = joins + 1 assert(frame == nil, "no chat window") inChannel = true end
-- the player's own channels (the game lists id, name, disabled for each)
local mine = {}
GetChannelList = function()
  local out = {}
  for _, c in ipairs(mine) do out[#out + 1] = c[1] out[#out + 1] = c[2] out[#out + 1] = false end
  if inChannel then out[#out + 1] = 5 out[#out + 1] = "NGMAddon" out[#out + 1] = false end
  return unpack(out)
end
GetChannelName = function(name) if inChannel and name == "NGMAddon" then return 5 end return 0 end
RemoveChatWindowChannel = function(i, name) removed[#removed + 1] = i .. ":" .. name end
ChatFrameUtil = { AddMessageEventFilter = function(event, fn) filters[event] = fn end }
NUM_CHAT_WINDOWS = 3
math.random = function() return 0 end

assert(loadfile(ROOT .. "/Services/VersionChannel.lua"))("NGM", ns)
local VC = ns.VersionChannel
VC:Init()
assert(events.CHAT_MSG_ADDON, "listens")

-- runs the timers until the channel is joined (or `max` rounds pass)
local function Wait(max) local n = 0 while joins == 0 and n < max do RunTimers() n = n + 1 end return n end
-- login: the player's channel list is still empty, so nothing is joined
RunTimers()
for _ = 1, 8 do RunTimers() end
assert(joins == 0, "no channels yet: not joined")
-- channels arrive one after another: the list must stop changing first
mine = { { 2, "Trade" } }
for _ = 1, 3 do RunTimers() end
mine = { { 1, "General" }, { 2, "Trade" } }
RunTimers(); RunTimers()
assert(joins == 0, "list just changed: not joined")
-- a zone change keeps it out for a while
events.PLAYER_ENTERING_WORLD()
RunTimers(); RunTimers(); RunTimers(); RunTimers()
assert(joins == 0, "zone change: not joined")
-- in chat lockdown: no join, tried again later
lockdown = true
now = now + 10
Wait(6)
assert(joins == 0, "lockdown: no join")
lockdown = false
Wait(3) -- the retry
assert(joins == 1, "joined once the list was calm")
RunTimers() -- the check after joining
assert(#removed == 3, "taken out of every chat window")
assert(filters.CHAT_MSG_CHANNEL_NOTICE and filters.CHAT_MSG_CHANNEL, "notices and text filtered")
assert(filters.CHAT_MSG_CHANNEL_NOTICE(nil, "CHAT_MSG_CHANNEL_NOTICE", "YOU_CHANGED", "", "", "5. NGMAddon") == true, "our notice hidden")
assert(filters.CHAT_MSG_CHANNEL_NOTICE(nil, "CHAT_MSG_CHANNEL_NOTICE", "YOU_CHANGED", "", "", "2. Trade") == nil, "other channels untouched")
assert(select("#", filters.CHAT_MSG_CHANNEL(nil, "CHAT_MSG_CHANNEL", "hi", "", "", "2. Trade")) == 0, "a kept line returns nothing")
assert(#sent == 1 and sent[1][2] == "V\t3.5.0" and sent[1][3] == "CHANNEL" and sent[1][4] == "5", "said once")

local function hear(sender, v, name)
  local other = name ~= nil
  events.CHAT_MSG_ADDON(nil, "NGMVer", "V\t" .. v, "CHANNEL", sender, name or "NGMAddon", nil, other and 7 or 5, name or "NGMAddon")
end
-- a newer version from one player isn't trusted; from two, it counts
hear("Troll One", "9.9.9")
assert(checked == 0 and not ns.Roster.heard["9.9.9"], "one player: not trusted")
hear("Ann", "3.6.0"); hear("Ann", "3.6.0")
assert(checked == 0, "the same player twice is still one")
hear("Bob", "3.6.0")
assert(checked == 1 and ns.Roster.heard["3.6.0"], "two players: a newer release")
-- another channel's messages are ignored
hear("Cat", "3.7.0", "OtherChannel"); hear("Dan", "3.7.0", "OtherChannel")
assert(not ns.Roster.heard["3.7.0"])

-- someone behind: answered once after a wait (the say limit has passed)
now = now + 1000
hear("Old Timer", "3.4.0")
assert(#sent == 1 and VC.answerAt, "waits before answering")
RunTimers()
assert(#sent == 2 and sent[2][2] == "V\t3.5.0", "answered")
-- someone behind, but another copy answers first: ours isn't sent
now = now + 1000
hear("Old Two", "3.4.0")
hear("Fast Friend", "3.5.0")
RunTimers()
assert(#sent == 2, "someone else answered first")
-- several behind at once: one answer
now = now + 1000
hear("A", "3.3.0"); hear("B", "3.3.0"); hear("C", "3.2.0")
RunTimers()
assert(#sent == 3, "one answer for many")
-- our own echo is ignored
hear("Me Self", "3.4.0")
assert(not VC.answerAt)
-- test builds never announce themselves, and a test version heard is ignored
ns.version = "3.5.0-test12"
VC.saidAt = nil
now = now + 1000
local before = #sent
assert(VC:Say() == false and #sent == before, "a test build says nothing")
ns.version = "3.5.0"
local checks = checked
hear("Tester One", "3.9.0-test1"); hear("Tester Two", "3.9.0-test1")
assert(checked == checks and not ns.Roster.heard["3.9.0-test1"], "test versions heard: ignored")
print("OK")
