-- Test: "Everyone uses the guild's messages" (the Guild Master's lock,
-- GS:lock_rmsg): whispers use the guild's even before any are shared, the
-- guild's are shown but not editable, and whoever may write them still edits
-- their own (that's how the guild's are written: Share as the Guild's).
-- Run with tests/run.sh (it passes the repo root as arg[1]).
local ROOT = arg[1]
local ns = {}
function ns:On() end function ns:Fire() end
function ns.Trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
ns.Data = { CLASSES = {}, ClassName = function(_, c) return c end, DEFAULT_WHISPER = "Built-in, $first" }
local r = { default = "Mine, $first", useRules = false, rules = {} }
ns.Recruit = { MaxLevel = function() return 60 end, Settings = function() return r end }
local values, rules, mayWrite = {}, {}, false
ns.Sync = { Value = function(_, k) return values[k] end, Set = function(_, k, v) values[k] = v return true end }
ns.DB = { Rule = function(_, k) return rules[k] end, HasPerm = function(_, k) if k == "rmsg" then return mayWrite end return true end }
assert(loadfile(ROOT .. "/Services/Messages.lua"))("NGM", ns)
local MS = ns.Messages
local p = { classFile = "MAGE", level = 30 }

-- no lock, none shared: yours
assert(MS:Pick(p) == "Mine, $first" and not MS:ReadOnly())

-- locked before anyone shared: the built-in message, not yours
rules.lock_rmsg = "1"
assert(MS:UsingGuild() and MS:ReadOnly(), "locked: the guild's, read-only")
assert(MS:Pick(p) == "Built-in, $first", "none shared: the NGM Addon's own")

-- read-only: nothing of yours changes
MS:SetUseRules(true)
assert(r.useRules == false, "can't turn on custom messages")
assert(MS:New() == nil and #r.rules == 0, "can't add one")
local n, problems = MS:Import("message: x\ntext: y")
assert(n == 0 and problems[1]:find("guild's"), "can't import")
assert(MS:AddClassDefaults() == 0, "can't add class defaults")

-- the guild shares a set: shown, and used
values["GS:rmsgs"] = "1;1"
values["GS:rmsg_d"] = "Guild default, $first"
values["GS:rmsg_1"] = "Mages;1;MAGE;;1;60;any;;Guild mage, $first"
assert(MS:Pick(p) == "Guild mage, $first")
assert(MS:Pick({ classFile = "WARRIOR", level = 30 }) == "Guild default, $first")
local shown = MS:ShownRules()
assert(#shown == 1 and shown[1].text == "Guild mage, $first", "the window shows the guild's")
assert(MS:ShownGet(shown[1].id).text == "Guild mage, $first")
assert(MS:Update(shown[1].id, "text", "changed") == nil and MS:GuildSet().rules[1].text == "Guild mage, $first")

-- whoever may write them: whispers still use the guild's, but their own stay editable
mayWrite = true
assert(MS:UsingGuild() and not MS:ReadOnly())
assert(MS:Pick(p) == "Guild mage, $first")
assert(MS:ShownRules() == r.rules, "the window shows theirs, to share")
assert(MS:New() ~= nil and #r.rules == 1, "they can add one")

-- unlocked, using the guild's by choice: shown read-only too, until Use My Own
rules.lock_rmsg, mayWrite = nil, false
assert(MS:UsingGuild() and MS:ReadOnly())
MS:SetOwn(true)
assert(not MS:UsingGuild() and not MS:ReadOnly() and MS:Pick({ classFile = "WARRIOR" }) == "Mine, $first")
print("OK")
