-- Test: the right-click menu on a guildmate (3.5.4, UI/MemberMenu.lua): the
-- same entries in Find, the Audit and the game's guild roster (there without
-- Whisper and Invite, which are Blizzard's), only what you may use, and rank
-- entries that open Rank Tools filled in instead of changing ranks.
-- Run with tests/run.sh (it passes the repo root as arg[1]).
local ROOT = arg[1]
local ns = {}
function ns:Print(m) ns.printed = m end
ns.PlayerFullName = function() return "Marc Priest" end
ns.ChatName = function(n) return n end
ns.ShortName = function(n) return (n:gsub(" .*", "")) end
local perms = { ban = true }
local linksOK, rankTools, canHide = true, true, true
ns.DB = {
  CanEditLinks = function() return linksOK end,
  HasPerm = function(_, k) return perms[k] == true end,
  GuildRanks = function() return { { index = 0, name = "GM" }, { index = 1, name = "Officer" }, { index = 2, name = "Raider" }, { index = 3, name = "Member" } } end,
}
local pip = { full = "Pip Tink", short = "Pip", rankIndex = 2, online = true, isAlt = false }
local gm = { full = "Gus Master", short = "Gus", rankIndex = 0 }
ns.Roster = { byName = { ["Pip Tink"] = pip, ["Gus Master"] = gm }, altIndex = {} }
local banned = {}
ns.Bans = { IsBanned = function(_, f) return banned[f] end, Unban = function() return 1 end }
local askedBan
ns.BanView = { AskBan = function(_, full, onBanned) askedBan = full if onBanned then onBanned(full) end end }
local hidden = {}
ns.HallOfFame = { CanHide = function() return canHide end, Hidden = function(_, c) return hidden[c] end, SetHidden = function(_, c, h) hidden[c] = h end }
ns.InstallReminder = { MenuItem = function() return { text = "Remind to install", func = function() end } end }
local kept = {}
ns.RankTools = { MayUse = function() return rankTools end, MyRank = function() return 1 end,
  Kept = function(_, f) return kept[f] end, SetKept = function(_, f, on) kept[f] = on return true end }
local opened
ns.RankToolsView = { OpenFor = function(_, full, action) opened = { full = full, action = action } end }
local profiles = {}
ns.DetailPanel = { Show = function(_, full) profiles[#profiles + 1] = full end, PickMainFor = function() end, PickAltFor = function() end }
ns.UI = { frame = {} }
local confirmed
ns.Widgets = { ShowMenu = function(_, items) ns.shown = items end,
  Confirm = function(_, fn) confirmed = true fn() end,
  BuildMenu = function(root, items) root.items = items end }
assert(loadfile(ROOT .. "/UI/MemberMenu.lua"))("NGM", ns)
local MM = ns.MemberMenu

local function texts(items)
  local out = {}
  for _, it in ipairs(items) do if not it.divider then out[#out + 1] = it.text end end
  return table.concat(out, "|")
end
local function find(items, text)
  for _, it in ipairs(items) do if it.text == text then return it end end
end

-- Find: everything this officer may use, in the doc's order
local items = MM:Items(pip, {})
assert(texts(items) == "Pip|Open Profile|Whisper|Invite to Group|Main / Alt|Rank|Ban from the guild...|Hide from Hall of Fame|Remind to install", texts(items))

-- the game's roster: the same, without the title, Whisper and Invite (Blizzard's own are there)
local root = { CreateDivider = function() end, CreateTitle = function(self, t) self.title = t end }
MM:AddTo(root, pip, {})
assert(root.title == "Nootropic Guild Manager")
assert(texts(root.items) == "Open Profile|Main / Alt|Rank|Ban from the guild...|Hide from Hall of Fame|Remind to install", texts(root.items))

-- each place opens the profile its own way
local where
MM:Items(pip, { openProfile = function(f) where = f end })[2].func()
assert(where == "Pip Tink")
MM:Items(pip, {})[2].func()
assert(profiles[#profiles] == "Pip Tink", "default: the profile beside the main window")

-- rank entries open Rank Tools filled in (never a rank change from the menu)
local rank = find(items, "Rank").submenu
assert(texts(rank) == "Demote to Member|Set rank|Remove from the guild...|Keep as is", texts(rank)) -- Officer is your own rank: no promote
find(rank, "Demote to Member").func()
assert(opened.full == "Pip Tink" and opened.action.kind == "rank" and opened.action.to == 3)
assert(texts(find(rank, "Set rank").submenu) == "Member", "only ranks below yours, not their own")
find(rank, "Remove from the guild...").func()
assert(confirmed and opened.action.kind == "kick")
find(rank, "Keep as is").func()
assert(kept["Pip Tink"] == true)
assert(find(find(MM:Items(pip, {}), "Rank").submenu, "Rank rules apply again"))

-- a member two ranks below you can be promoted
local mem = { full = "Ann Ash", short = "Ann", rankIndex = 3 }
ns.Roster.byName["Ann Ash"] = mem
local r2 = find(MM:Items(mem, {}), "Rank").submenu
assert(r2[1].text == "Promote to Raider", r2[1].text)

-- only what you may use: no rank tools, no ban, no links, no HoF hiding
perms.ban, linksOK, rankTools, canHide = false, false, false, false
assert(texts(MM:Items(pip, {})) == "Pip|Open Profile|Whisper|Invite to Group|Remind to install", texts(MM:Items(pip, {})))
perms.ban, rankTools = true, true
-- never on the Guild Master or yourself
assert(not find(MM:Items(gm, {}), "Rank") and not find(MM:Items(gm, {}), "Ban from the guild..."))
local me = { full = "Marc Priest", short = "Marc", rankIndex = 1 }
assert(not find(MM:Items(me, {}), "Rank") and not find(MM:Items(me, {}), "Ban from the guild..."))
-- Ban from the menu: bans, then lines up kicking every character of theirs in the guild
local alt = { full = "Pip Alt", short = "Pipalt", rankIndex = 3 }
ns.Roster.members = { pip, alt, mem }
ns.DB.RootOf = function(_, f) return (f == "Pip Alt" and "Pip Tink") or f end
find(MM:Items(pip, {}), "Ban from the guild...").func()
assert(askedBan == "Pip Tink")
assert(opened.action.kind == "kick" and #opened.action.members == 2, "main and alt")
-- without the rank tools: the ban only, and chat says to kick them
rankTools, opened = false, nil
MM:KickBanned("Pip Tink")
assert(opened == nil and ns.printed:find("still in the guild"))
rankTools = true

-- banned: Unban instead
banned["Pip Tink"] = true
assert(find(MM:Items(pip, {}), "Unban"))

print("OK")
