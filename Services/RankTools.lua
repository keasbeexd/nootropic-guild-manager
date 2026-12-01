--[[
    Nootropic Guild Manager - Rank tools (3.5, docs/RANKS.md)
    WoW: Forever forbids addons to change ranks or kick themselves:
    C_GuildInfo.SetGuildRankOrder was refused as forbidden from a typed
    command and from a timer alike (3.5.0-test4). Promote, demote and remove
    are the game's secure slash commands (/gpromote, /gdemote, /gremove:
    SlashCommandUtil.CheckAddSecureSlashCommand), which a secure button can
    run as a macro when the player clicks it, as GRM's "macros" do. Each
    /gpromote or /gdemote moves someone one rank.

    Step 1, a probe for the test build: can one click run several lines?
    /ngm ranktest <name> opens a small window with one button; its click
    runs "/gdemote <name>" then "/gpromote <name>" (or the other way round
    for someone on the lowest rank), so they end where they started, and the
    window says how many of the two the game carried out.
]]
local _, ns = ...
local RT = {}
ns.RankTools = RT

RT.PROBE_WAIT = 3

-- The game's own slash words (localized), with the English ones as a fallback.
function RT.Slash(key, fallback)
    local s = rawget(_G, "SLASH_" .. key .. "1")
    return (type(s) == "string" and s ~= "") and s or fallback
end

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
    local gi = rawget(_G, "C_GuildInfo")
    if not (gi and gi.GetGuildRankOrder and guid) then return nil end
    local ok, order = pcall(gi.GetGuildRankOrder, guid)
    return ok and order or nil
end

-- The macro lines that move `name` from rank order `from` to `to` (one
-- /gdemote per step down, one /gpromote per step up).
function RT.Lines(name, from, to)
    local lines = {}
    local word = to > from and RT.Slash("GUILD_DEMOTE", "/gdemote") or RT.Slash("GUILD_PROMOTE", "/gpromote")
    for _ = 1, math.abs(to - from) do lines[#lines + 1] = word .. " " .. name end
    return lines
end

------------------------------------------------------------------------
-- The probe window (test build)
------------------------------------------------------------------------
function RT:BuildProbe()
    if self.probe then return self.probe end
    local f = CreateFrame("Frame", "NootropicGMRankTest", UIParent, "BasicFrameTemplateWithInset")
    f:SetSize(380, 170)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()
    tinsert(UISpecialFrames, f:GetName())
    if ns.Widgets and ns.Widgets.SetTitle then ns.Widgets.SetTitle(f, "Rank tools test") end
    f.Text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.Text:SetPoint("TOPLEFT", 16, -34)
    f.Text:SetPoint("RIGHT", -16, 0)
    f.Text:SetJustifyH("LEFT")
    -- the game runs the macro only from this secure button, on a click
    local b = CreateFrame("Button", "NootropicGMRankTestButton", f, "SecureActionButtonTemplate,UIPanelButtonTemplate")
    b:SetSize(200, 26)
    b:SetPoint("BOTTOM", 0, 16)
    b:SetText("Run the test")
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("type", "macro")
    b:HookScript("PostClick", function() RT:Watch() end)
    f.Button = b
    -- the game's own lines about rank changes, counted while a test runs
    f:RegisterEvent("CHAT_MSG_SYSTEM")
    f:SetScript("OnEvent", function(_, _, text)
        if not RT.watching or type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then return end
        if text:find(RT.watching, 1, true) then RT.seen = RT.seen + 1 end
    end)
    self.probe = f
    return f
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
    local away = from < ranks and from + 1 or from - 1
    local name2 = ns.ChatName and ns.ChatName(e.full) or e.short
    local lines = {}
    for _, l in ipairs(self.Lines(name2, from, away)) do lines[#lines + 1] = l end
    for _, l in ipairs(self.Lines(name2, away, from)) do lines[#lines + 1] = l end
    local f = self:BuildProbe()
    f.Button:SetAttribute("macrotext", table.concat(lines, "\n"))
    self.target, self.from, self.lines = e, from, lines
    f.Text:SetText(("One click runs these two lines:\n|cffffffff%s|r\n|cffffffff%s|r\n%s ends on the rank they're on now, if the game runs both."):format(lines[1], lines[2], e.short))
    f:Show()
end

-- After the click: what the game did.
function RT:Watch()
    local e = self.target
    -- (PostClick comes for the press and the release: count from the first)
    if not e or self.watching then return end
    self.watching, self.seen = e.short, 0
    C_Timer.After(self.PROBE_WAIT, function()
        local seen, now = RT.seen, RT:RankOrder(e.guid)
        RT.watching = nil
        local verdict = (seen >= 2 and now == RT.from) and "|cff40ff40Both lines ran: one click can do several changes.|r"
            or seen == 1 and ("|cffff8040Only the first line ran: one change per click.|r Put %s back on their rank by hand."):format(e.short)
            or "|cffff2020Nothing ran.|r"
        ns:Print(("Rank test: the game reported %d of 2 rank changes for %s; now on rank %s (was %d). %s"):format(seen, e.short, tostring(now), RT.from, verdict))
        if RT.probe then RT.probe:Hide() end
    end)
end
