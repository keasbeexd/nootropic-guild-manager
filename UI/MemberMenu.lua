--[[
    Nootropic Guild Manager - the right-click menu on a guildmate (3.5.4,
    docs/RELEASE-3.5.4.md)

    One menu, the same everywhere: Find, the Audit tab and the game's guild
    roster (Guild & Communities). In the game's roster Blizzard's own entries
    (Whisper, Invite...) stay above ours, so ours leave those out there.
    Entries you may not use aren't shown.

    Rank entries can't change a rank by themselves: WoW: Forever only lets a
    secure button the player clicks do that (docs/RANKS.md). They open Rank
    Tools with the member ticked and the change filled in; Apply is clicked
    there. Keep as is is a record, so it's set at once.
]]
local _, ns = ...
local W = ns.Widgets
local MM = {}
ns.MemberMenu = MM

local function RankName(i)
    for _, r in ipairs(ns.DB:GuildRanks()) do if r.index == i then return r.name end end
    return "Rank " .. (i + 1)
end

-- The Rank submenu, or nil when you can't use it on them
function MM:RankItems(e)
    local RT, RV = ns.RankTools, ns.RankToolsView
    if not (RT and RV and RT:MayUse()) then return nil end
    if e.full == ns.PlayerFullName() or e.rankIndex == 0 then return nil end
    local mine = RT:MyRank()
    if e.rankIndex <= mine then return nil end -- the game: only ranks below your own
    local full, last = e.full, #ns.DB:GuildRanks() - 1
    local tip = { title = "Rank Tools", text = "Opens Rank Tools with " .. e.short .. " ticked and this filled in: click Apply there." }
    local items = {}
    if e.rankIndex - 1 > mine then
        items[#items + 1] = { text = "Promote to " .. RankName(e.rankIndex - 1), tooltip = tip,
            func = function() RV:OpenFor(full, { kind = "rank", to = e.rankIndex - 1 }) end }
    end
    if e.rankIndex < last then
        items[#items + 1] = { text = "Demote to " .. RankName(e.rankIndex + 1), tooltip = tip,
            func = function() RV:OpenFor(full, { kind = "rank", to = e.rankIndex + 1 }) end }
    end
    local set = {}
    for _, r in ipairs(ns.DB:GuildRanks()) do
        if r.index > mine and r.index ~= e.rankIndex then
            set[#set + 1] = { text = r.name, func = function() RV:OpenFor(full, { kind = "rank", to = r.index }) end }
        end
    end
    if #set > 0 then items[#items + 1] = { text = "Set rank", submenu = set } end
    items[#items + 1] = { text = "Remove from the guild...", tooltip = tip, func = function()
        W.Confirm(("Remove %s from the guild? Rank Tools opens: then click Apply."):format(e.short), function()
            RV:OpenFor(full, { kind = "kick" })
        end)
    end }
    local kept = RT:Kept(full)
    items[#items + 1] = { text = kept and "Rank rules apply again" or "Keep as is",
        tooltip = { title = "Auto-rank rules", text = kept and "The auto-rank rules suggest changes for " .. e.short .. " again." or "The auto-rank rules leave " .. e.short .. " where they are." },
        func = function()
            local ok, err = RT:SetKept(full, not kept)
            if not ok and err then ns:Print(err) end
            if RV.Refresh and RV.frame and RV.frame:IsShown() then RV:Refresh() end
        end }
    return items
end

-- The menu's entries for guildmate `e` (a roster entry). opts:
--   openProfile  function: how this place opens their profile
--   ingame       true in the game's own roster menu (Whisper and Invite are Blizzard's there)
function MM:Items(e, opts)
    opts = opts or {}
    local full = e.full
    local items = {}
    if not opts.ingame then items[#items + 1] = { text = e.short, isTitle = true } end
    items[#items + 1] = { text = "Open Profile", func = function()
        if opts.openProfile then opts.openProfile(full) else ns.DetailPanel:Show(full, ns.UI and ns.UI.frame) end
    end }
    if not opts.ingame then
        items[#items + 1] = { text = "Whisper", func = function()
            local target = ns.ChatName(full)
            if ChatFrame_SendTell then ChatFrame_SendTell(target)
            elseif ChatFrameUtil and ChatFrameUtil.SendTell then ChatFrameUtil.SendTell(target) end
        end }
        items[#items + 1] = { text = "Invite to Group", disabled = not e.online, func = function()
            local target = ns.ChatName(full)
            if C_PartyInfo and C_PartyInfo.InviteUnit then C_PartyInfo.InviteUnit(target)
            elseif InviteUnit then InviteUnit(target) end
        end }
    end
    local rest = {}
    -- main and alts
    if ns.DB:CanEditLinks() then
        local cur = ns.Roster.byName[full] or e
        local alt
        if cur.isAlt then
            alt = {
                { text = "Change main...", func = function() ns.DetailPanel:PickMainFor(full) end },
                { text = "Make " .. cur.short .. " the main", func = function() ns.DB:MakeMain(full) end },
                { text = "Unlink from " .. (cur.mainShort or "main"), func = function() ns.DB:ClearMain(full) end },
            }
        else
            alt = {
                { text = "Mark as alt of...", func = function() ns.DetailPanel:PickMainFor(full) end },
                { text = "Add an alt...", func = function() ns.DetailPanel:PickAltFor(full) end },
            }
        end
        -- the pickers live on the profile: open it first
        for _, it in ipairs(alt) do
            local f = it.func
            if it.text:find("%.%.%.$") then
                it.func = function()
                    if opts.openProfile then opts.openProfile(full) else ns.DetailPanel:Show(full, ns.UI and ns.UI.frame) end
                    f()
                end
            end
        end
        rest[#rest + 1] = { text = "Main / Alt", submenu = alt }
    end
    -- ranks (the "Use the rank tools" row)
    local ranks = self:RankItems(e)
    if ranks then rest[#rest + 1] = { text = "Rank", submenu = ranks } end
    -- the ban list (the "Ban and unban players" row)
    if ns.DB:HasPerm("ban") and e.rankIndex ~= 0 and full ~= ns.PlayerFullName() and ns.Bans then
        if ns.Bans:IsBanned(full) then
            rest[#rest + 1] = { text = "Unban", func = function()
                local n, err = ns.Bans:Unban(full)
                ns:Print(n and (e.short .. " is no longer banned.") or ("|cffff2020" .. (err or "That didn't work.") .. "|r"))
            end }
        else
            rest[#rest + 1] = { text = "Ban from the guild...",
                tooltip = { title = "Ban", text = "Bans " .. e.short .. " with all their characters, then opens Rank Tools with those in the guild lined up to be kicked: click Apply there." },
                func = function() ns.BanView:AskBan(full, function(who) MM:KickBanned(who) end) end }
        end
    end
    -- the Hall of Fame (officers: leave someone out, main and alts together)
    local HF = ns.HallOfFame
    if HF and HF:CanHide() then
        local person = e.main or full
        local chars = { person }
        for _, a in ipairs(ns.Roster.altIndex[person] or {}) do chars[#chars + 1] = a end
        local hidden = false
        for _, c in ipairs(chars) do if HF:Hidden(c) then hidden = true end end
        rest[#rest + 1] = { text = hidden and "Show in Hall of Fame" or "Hide from Hall of Fame",
            tooltip = { title = "Hall of Fame", text = "Leaves this person (main and alts) out of every card and champion title, for the whole guild. Use it if their numbers look wrong." },
            func = function() for _, c in ipairs(chars) do HF:SetHidden(c, not hidden) end end }
    end
    local remind = ns.InstallReminder and ns.InstallReminder:MenuItem(e)
    if remind then rest[#rest + 1] = remind end
    if #rest > 0 then
        items[#items + 1] = { divider = true }
        for _, it in ipairs(rest) do items[#items + 1] = it end
    end
    return items
end

-- After a ban from the menu: every character of theirs still in the guild,
-- lined up in Rank Tools to be kicked (the game only lets a click kick:
-- Apply). Without the rank tools or the game's Remove Member, chat says so.
function MM:KickBanned(full)
    local root = ns.DB:RootOf(full)
    local members = {}
    for _, m in ipairs(ns.Roster.members or {}) do
        if ns.DB:RootOf(m.full) == root then members[#members + 1] = m end
    end
    if #members == 0 then return end
    local RT, RV = ns.RankTools, ns.RankToolsView
    local canRemove = not CanGuildRemove or CanGuildRemove()
    if not (RT and RV and RT:MayUse() and canRemove) then
        ns:Print(("%s is still in the guild: kick them from the game's guild roster (your rank can't use Rank Tools to)."):format(ns.ShortName(full)))
        return
    end
    RV:OpenFor(members[1].full, { kind = "kick", members = members })
    ns:Print(("Rank Tools: click Apply to kick %d character%s."):format(#members, #members == 1 and "" or "s"))
end

-- Our menu, on its own (Find, Audit)
function MM:Show(owner, e, opts)
    if not e then return end
    W.ShowMenu(owner, self:Items(e, opts))
end

-- Our part of the game's own roster menu (Menu.ModifyMenu's root)
function MM:AddTo(root, e, opts)
    if not e then return end
    opts = opts or {}
    opts.ingame = true
    root:CreateDivider()
    root:CreateTitle("Nootropic Guild Manager")
    W.BuildMenu(root, self:Items(e, opts))
end
