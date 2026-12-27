--[[
    Nootropic Guild Manager - Version check across guilds (3.5)
    Every copy joins a quiet custom chat channel and says its version once a
    session, so a player hears of a new release from anyone running the NGM
    Addon, not only guildmates and group members (Services/Roster.lua does
    those). As Total RP 3 does on WoW: Forever: JoinTemporaryChannel works
    without a click outside chat lockdown (encounters, keystone runs, PvP
    matches); addon messages then go over "CHANNEL" with the channel number.

    Never gunks up chat: the channel is joined without a chat window, taken
    out of every window (RemoveChatWindowChannel, the plain call: Blizzard's
    chat frame tables aren't touched, so nothing taints), and its notices and
    any text typed in it are filtered out of chat frames.

    Anyone can join a custom channel, so nothing heard there is trusted on
    its own: a newer version counts only once TRUST different players have
    said it (a single player can't announce a fake release). A copy hearing
    an older version answers once, after a random wait, unless someone else
    answers first, so hundreds of copies don't all reply at once.

    Never moves your chat channels: a custom channel takes the first free
    number and chat colors follow the number, so joining early could make
    General 2 and Trade 3. It waits until the player's channel list has
    stopped changing (the same for CALM seconds in a row, longer while a
    number below the last one is free, since the game joins its own channels
    one after another), and never joins within ZONE_QUIET seconds of a
    zone change or loading screen, when the game joins and leaves its zone
    channels. The same approach as the Overlord addon.
]]
local _, ns = ...
local VC = {}
ns.VersionChannel = VC

VC.NAME = "NGMAddon"          -- letters only: channel names can't hold "-"
VC.JOIN_AFTER = 20             -- seconds after login before the calm wait starts
VC.JOIN_SPREAD = 20            -- plus up to this, so a raid logging in isn't one burst
VC.CALM = 3                    -- seconds the player's channel list must stay the same
VC.CALM_HOLE = 10              -- the same, while a number below their last channel is free
VC.CALM_MAX = 60               -- seconds of waiting at most, calm or not
VC.ZONE_QUIET = 5              -- seconds kept clear after a zone change or loading screen
VC.RETRY = 60                  -- try again this long after a refused join or lockdown
VC.TRIES = 10
VC.TRUST = 2                   -- different players before a newer version counts
VC.ANSWER_WAIT = { 3, 15 }     -- seconds, random: someone else may answer first
VC.ANSWER_EVERY = 300          -- at most one answer per five minutes

VC.saidBy = {}                 -- [version] = { [sender] = true }
VC.tries = 0

local function Now() return GetTime and GetTime() or 0 end

local function Lockdown()
    if InCombatLockdown and InCombatLockdown() then return true end
    local CI = rawget(_G, "C_ChatInfo")
    if CI and CI.InChatMessagingLockdown then
        local ok, on = pcall(CI.InChatMessagingLockdown)
        if ok and on then return true end
    end
    return ns.GuildRules and ns.GuildRules.Restricted and ns.GuildRules.Restricted() or false
end

-- The channel's number while we're in it, else nil.
function VC:Number()
    if not GetChannelName then return nil end
    local ok, id = pcall(GetChannelName, self.NAME)
    if ok and type(id) == "number" and id > 0 then return id end
    return nil
end

-- Is this (a channel name or "5. NGMAddon") ours?
local function Ours(s)
    if type(s) ~= "string" or (issecretvalue and issecretvalue(s)) then return false end
    s = s:lower()
    local want = VC.NAME:lower()
    return s == want or s:match("^%d+%.%s*(.+)$") == want
end
VC.Ours = Ours

-- Out of every chat window (the plain call; Blizzard's tables untouched)
function VC:Hide()
    if not RemoveChatWindowChannel then return end
    for i = 1, (NUM_CHAT_WINDOWS or 10) do pcall(RemoveChatWindowChannel, i, self.NAME) end
end

-- Notices ("Joined Channel: ...") and anything typed in it never reach chat.
-- A filter returns nothing for a line it keeps: the game reads what we
-- return, and even false from us taints its chat handler, so reporting a
-- player then failed on the hidden line numbers (3.6.22).
function VC:Filter()
    if self.filtered then return end
    local util = rawget(_G, "ChatFrameUtil")
    local add = util and util.AddMessageEventFilter
    if not add then return end
    self.filtered = true
    local function hide(_, _, ...)
        local n = select("#", ...)
        for i = 1, math.min(n, 12) do
            if Ours((select(i, ...))) then return true end
        end
    end
    for _, event in ipairs({ "CHAT_MSG_CHANNEL_NOTICE", "CHAT_MSG_CHANNEL_NOTICE_USER", "CHAT_MSG_CHANNEL", "CHAT_MSG_CHANNEL_JOIN", "CHAT_MSG_CHANNEL_LEAVE" }) do
        pcall(add, event, hide)
    end
end

-- The player's own channels (ours left out) as a signature, and the first
-- free number below their last one (a channel of the game still to come).
local function Snapshot()
    local list = GetChannelList and { pcall(GetChannelList) }
    if not list or not list[1] then return "", false end
    local used, top, parts = {}, 0, {}
    for i = 2, #list, 3 do
        local id, name = list[i], list[i + 1]
        if type(id) == "number" and type(name) == "string" and not (issecretvalue and issecretvalue(name)) and not Ours(name) then
            used[id] = true
            if id > top then top = id end
            parts[#parts + 1] = id .. ":" .. name
        end
    end
    table.sort(parts)
    local hole = false
    for n = 1, top do if not used[n] then hole = true end end
    return table.concat(parts, ","), hole
end

local function ZoneQuiet() return VC.zoneAt and Now() - VC.zoneAt < VC.ZONE_QUIET end

-- Once the player's channel list has been calm, join (see the header).
function VC:Calm()
    if self:Number() then self:Joined() return end
    local sig, hole = Snapshot()
    self.samples = (self.samples or 0) + 1
    if sig ~= "" and sig == self.last and not ZoneQuiet() then self.stable = (self.stable or 0) + 1 else self.stable = 0 end
    self.last = sig
    if self.stable >= (hole and self.CALM_HOLE or self.CALM) or self.samples >= self.CALM_MAX then
        self:Join()
    elseif C_Timer then
        C_Timer.After(1, function() VC:Calm() end)
    end
end

function VC:Join()
    if self:Number() then self:Joined() return true end
    if ZoneQuiet() and C_Timer then -- not counted as a try
        C_Timer.After(self.ZONE_QUIET, function() VC:Join() end)
        return false
    end
    self.tries = self.tries + 1
    if self.tries > self.TRIES or not JoinTemporaryChannel then return false end
    if Lockdown() then
        if C_Timer then C_Timer.After(self.RETRY, function() VC:Join() end) end
        return false
    end
    self:Filter()
    pcall(JoinTemporaryChannel, self.NAME) -- no chat window: nothing shown
    if C_Timer then
        C_Timer.After(3, function()
            if VC:Number() then VC:Joined() else C_Timer.After(VC.RETRY, function() VC:Join() end) end
        end)
    end
    return true
end

function VC:Joined()
    self:Hide()
    if not self.said then self:Say() end
end

-- Says this copy's version (released versions only), at most once per wait.
function VC:Say()
    local id = self:Number()
    if not id or not (ns.Roster and ns.Roster.IsRelease and ns.Roster.IsRelease(ns.version)) then return false end
    if Lockdown() then return false end
    if self.saidAt and Now() - self.saidAt < self.ANSWER_EVERY then return false end
    local CI = rawget(_G, "C_ChatInfo")
    if not (CI and CI.SendAddonMessage) then return false end
    local ok = pcall(CI.SendAddonMessage, ns.Roster.GROUP_PREFIX, "V\t" .. ns.version, "CHANNEL", tostring(id))
    if ok then self.said, self.saidAt = true, Now() end
    return ok
end

-- A version said in the channel by `sender`.
function VC:Heard(msg, sender)
    if type(msg) ~= "string" or type(sender) ~= "string" then return end
    if ns.NormalizeName and ns.NormalizeName(sender) == ns.PlayerFullName() then return end
    local v = msg:match("^V\t([^\t]+)$")
    local R = ns.Roster
    if not v or #v > 20 or not (R and R.IsRelease(v)) then return end
    local cmp = ns.CompareVersions(v, ns.version)
    if cmp < 0 then
        -- they're behind: answer once, after a wait, unless someone does first
        if self.answerAt or (self.saidAt and Now() - self.saidAt < self.ANSWER_EVERY) then return end
        local wait = self.ANSWER_WAIT[1] + math.random() * (self.ANSWER_WAIT[2] - self.ANSWER_WAIT[1])
        self.answerAt = Now() + wait
        if C_Timer then
            C_Timer.After(wait, function()
                if VC.answerAt then VC.answerAt = nil VC:Say() end
            end)
        end
        return
    end
    -- someone as new as us or newer answered: ours isn't needed
    self.answerAt = nil
    if cmp == 0 then return end
    local by = self.saidBy[v] or {}
    self.saidBy[v] = by
    by[sender] = true
    local n = 0
    for _ in pairs(by) do n = n + 1 end
    if n >= self.TRUST and not R.heard[v] then
        if R.Heard then R:Heard(v) else R.heard[v] = true end
        R:CheckVersion()
    end
end

function VC:Init()
    local CI = rawget(_G, "C_ChatInfo")
    if not (CI and CI.SendAddonMessage and JoinTemporaryChannel) then return end
    if CI.RegisterAddonMessagePrefix then pcall(CI.RegisterAddonMessagePrefix, ns.Roster.GROUP_PREFIX) end
    ns:RegisterEvent("CHAT_MSG_ADDON", function(_, prefix, msg, channel, sender, target, _, localID, name)
        if prefix ~= ns.Roster.GROUP_PREFIX or channel ~= "CHANNEL" then return end
        if issecretvalue and (issecretvalue(msg) or issecretvalue(sender)) then return end
        local id = VC:Number()
        if not (Ours(name) or Ours(target) or (id and localID == id)) then return end
        pcall(VC.Heard, VC, msg, sender)
    end)
    for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "LOADING_SCREEN_ENABLED", "LOADING_SCREEN_DISABLED" }) do
        ns:RegisterEvent(event, function() VC.zoneAt = Now() end)
    end
    if C_Timer then
        C_Timer.After(self.JOIN_AFTER + math.random() * self.JOIN_SPREAD, function() VC:Calm() end)
    end
end
