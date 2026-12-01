--[[
    Nootropic Guild Manager - Rank tools (3.5, docs/RANKS.md)
    Step 1, a probe for the test build: does the game let an addon change a
    rank from a timer, or does each change need its own click? (Blizzard's
    docs mark C_GuildInfo.SetGuildRankOrder as HasRestrictions, but say
    nothing about a hardware event.)

    /ngm ranktest <name>: moves that guildmate one rank down (or up, if
    they're on the lowest rank) straight from the command, then, two seconds
    later from a timer, back to where they were, and says what happened.
    Only someone your rank may change; nothing else is touched.
]]
local _, ns = ...
local RT = {}
ns.RankTools = RT

RT.PROBE_WAIT = 2

local function GI() return rawget(_G, "C_GuildInfo") end

-- The guildmate for a typed name, or nil. WoW: Forever names have two
-- parts: "Brindle Oak" (any case, extra spaces ignored) always works; the
-- first part alone ("Brindle") only when one guildmate has it.
function RT:Find(name)
    name = (name or ""):lower():gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
    if name == "" then return nil end
    local first
    for _, e in ipairs(ns.Roster.members or {}) do
        local short = (e.short or ""):lower()
        if short == name or (e.full or ""):lower() == name then return e end
        if short:match("^(%S+)") == name then first = first and "many" or e end
    end
    return first ~= "many" and first or nil
end

-- Where a member is now (1 = Guild Master), from the game.
function RT:RankOrder(guid)
    local gi = GI()
    if not (gi and gi.GetGuildRankOrder and guid) then return nil end
    local ok, order = pcall(gi.GetGuildRankOrder, guid)
    return ok and order or nil
end

-- Sets a member's rank. true, or false and why.
function RT:SetRank(guid, order)
    local gi = GI()
    if not (gi and gi.SetGuildRankOrder) then return false, "the game has no SetGuildRankOrder" end
    if gi.IsGuildRankAssignmentAllowed then
        local ok, allowed = pcall(gi.IsGuildRankAssignmentAllowed, guid, order)
        if ok and not allowed then return false, "the game doesn't allow that rank for them" end
    end
    local ok, err = pcall(gi.SetGuildRankOrder, guid, order)
    if not ok then return false, tostring(err) end
    return true
end

function RT:Probe(name)
    if InCombatLockdown and InCombatLockdown() then ns:Print("Not in combat.") return end
    local e = self:Find(name)
    if not (e and e.guid) then ns:Print(("Rank test: no single guildmate called %q. Use both names, e.g. /ngm ranktest Brindle Oak."):format(name or "")) return end
    local from = self:RankOrder(e.guid)
    local mine = ns.Roster.byName[ns.PlayerFullName()]
    local myOrder = mine and mine.guid and self:RankOrder(mine.guid)
    if not (from and myOrder) then ns:Print("Rank test: the game didn't say the ranks.") return end
    if from <= myOrder + 1 then ns:Print(("Rank test: %s isn't below your rank by enough to move them."):format(e.short)) return end
    local ranks = GuildControlGetNumRanks and GuildControlGetNumRanks() or 10
    local to = from < ranks and from + 1 or from - 1
    local ok, why = self:SetRank(e.guid, to)
    ns:Print(("Rank test, from your command: %s rank %d -> %d: %s."):format(e.short, from, to, ok and "sent" or ("refused (" .. why .. ")")))
    if not ok then return end
    C_Timer.After(self.PROBE_WAIT, function()
        local now1 = RT:RankOrder(e.guid)
        local ok2, why2 = RT:SetRank(e.guid, from)
        ns:Print(("Rank test, from a timer (no click): back to rank %d: %s."):format(from, ok2 and "sent" or ("refused (" .. why2 .. ")")))
        C_Timer.After(RT.PROBE_WAIT, function()
            local now2 = RT:RankOrder(e.guid)
            ns:Print(("Rank test result: after the command they were on rank %s, after the timer on rank %s. %s"):format(
                tostring(now1), tostring(now2),
                now2 == from and "|cff40ff40Timers work: one click can change many.|r"
                    or "|cffff8040The timer's change didn't happen: each change needs its own click.|r (Put them back by hand.)"))
        end)
    end)
end
