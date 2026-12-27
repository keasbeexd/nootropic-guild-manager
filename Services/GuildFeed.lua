--[[
    Nootropic Guild Manager - Guild Feed: guild news in your chat
    Lines in your own chat window, each with a sound if you like (Options,
    Guild Feed; the NGM Addon's own, a few of the game's, or any from
    LibSharedMedia when another addon brings it). Nothing is ever sent to
    guild chat. As NGM Peon's guild feed, minus what the game already says
    (promotions, demotions, leaves and kicks are its own lines):
      level-ups        "Pip reached level 31!"
      max level        "Pip reached level 60, the highest!" (3.5.2)
      joins            "Pip joined the guild, invited by Marc." (3.5.2): takes
                       the place of the game's line, with the inviter from
                       the guild event log when the game lets us read it
      name changes     "Pip is now Pippa." (3.5.2; same character, new name)
    Your own level-ups are left to the game. The first roster after a login
    or /reload only notes everyone's level and name, so nothing is announced
    twice.
    (New events from NGM Peon: Services/Events.lua, E:Announce.)
]]
local _, ns = ...
local F = {}
ns.GuildFeed = F

F.MAX_LINES = 5 -- per roster update: a guild-wide jump is a few lines, not a flood

-- The sounds to pick from (Options, Guild Feed), for level-ups and for new
-- events, each its own choice (F.FEEDS). Saved as a key: "off" no sound,
-- "ngm:<name>" our own, "kit:<SOUNDKIT name>" the game's, "lsm:<name>" one
-- from LibSharedMedia. A choice that's gone (an addon removed) plays the
-- feed's fallback instead.
local SOUND_DIR = "Interface\\AddOns\\NootropicGuildManager\\Media\\Sounds\\"
F.OWN_SOUNDS = {
    { key = "ngm:chime", name = "NGM Chime", file = SOUND_DIR .. "Chime.ogg" },
    { key = "ngm:fanfare", name = "NGM Fanfare", file = SOUND_DIR .. "Fanfare.ogg" },
    { key = "ngm:horn", name = "NGM Horn", file = SOUND_DIR .. "Horn.ogg" },
    { key = "ngm:harp", name = "NGM Harp", file = SOUND_DIR .. "Harp.ogg" },
    { key = "ngm:bells", name = "NGM Bells", file = SOUND_DIR .. "Bells.ogg" },
}
-- names checked against Forever's own list (wow-ui-source, forever branch:
-- Blizzard_SharedXML/Mainline/SoundKitConstants.lua); any this client
-- lacks is left out. (LEVEL_UP isn't on Forever's list.)
F.GAME_SOUNDS = {
    { key = "kit:IG_QUEST_LIST_COMPLETE", name = "Quest complete" },
    { key = "kit:READY_CHECK", name = "Ready check" },
    { key = "kit:MAP_PING", name = "Map ping" },
    { key = "kit:RAID_WARNING", name = "Raid warning" },
}
F.OFF = "off"
-- each feed's setting, and what plays when its choice is gone
-- (default: the sound before one is picked; none means Off)
F.FEEDS = {
    levelUp = { choice = "levelUpSoundChoice", fallback = "ngm:chime" },
    event = { choice = "eventSoundChoice", fallback = "ngm:horn" },
    maxLevel = { choice = "maxLevelSoundChoice", fallback = "ngm:fanfare", default = "ngm:fanfare" },
    join = { choice = "joinSoundChoice", fallback = "ngm:bells", default = "ngm:bells" },
}
F.JOIN_WAIT = 4 -- seconds to wait for the guild event log (who invited them)

-- LibSharedMedia-3.0, only when another addon loaded it (we don't bring it)
local function SharedMedia()
    return LibStub and LibStub("LibSharedMedia-3.0", true) or nil
end

local function Own(key)
    for _, s in ipairs(F.OWN_SOUNDS) do if s.key == key then return s end end
end

local function GameAvailable(key)
    local kit = key:match("^kit:(.+)$")
    return kit and SOUNDKIT and SOUNDKIT[kit] and true or false
end

-- What the picker lists: { own = {...}, game = {...}, shared = { names } }.
-- Shared leaves out LibSharedMedia's "None" and the sounds we registered.
function F:SoundChoices()
    local out = { own = F.OWN_SOUNDS, game = {}, shared = {} }
    for _, s in ipairs(F.GAME_SOUNDS) do
        if GameAvailable(s.key) then out.game[#out.game + 1] = s end
    end
    local lsm = SharedMedia()
    local names = lsm and lsm:List("sound")
    if names then
        local ours = {}
        for _, s in ipairs(F.OWN_SOUNDS) do ours[s.name] = true end
        for _, name in ipairs(names) do
            if name ~= "None" and not ours[name] then out.shared[#out.shared + 1] = name end
        end
    end
    return out
end

-- The sound a key plays: "file", path or file id; or "kit", SOUNDKIT name.
-- nil when it isn't available on this computer.
function F:ResolveSound(key)
    if type(key) ~= "string" then return nil end
    local own = Own(key)
    if own then return "file", own.file end
    if GameAvailable(key) then return "kit", key:sub(5) end
    local name = key:match("^lsm:(.+)$")
    local lsm = name and SharedMedia()
    local data = lsm and lsm:Fetch("sound", name, true)
    if data and data ~= 1 then return "file", data end -- 1 is LibSharedMedia's "None"
end

-- A feed's saved choice: "off", the sound if it's still there, else the
-- feed's fallback.
function F:SoundKey(feed)
    local f = F.FEEDS[feed]
    local key = ns.DB:Settings()[f.choice]
    if key == nil then key = f.default end
    if key == nil or key == F.OFF then return F.OFF end
    if self:ResolveSound(key) then return key end
    return f.fallback
end

function F:SoundName(key)
    if key == F.OFF then return "Off" end
    local own = Own(key)
    if own then return own.name end
    for _, s in ipairs(F.GAME_SOUNDS) do if s.key == key then return s.name end end
    return key:match("^lsm:(.+)$") or key
end

function F:PlaySound(key)
    local how, what = self:ResolveSound(key)
    if how == "kit" then ns.PlaySound(what)
    elseif how == "file" and PlaySoundFile then pcall(PlaySoundFile, what) end
end

-- A feed's sound, unless it's off.
function F:PlayFeed(feed)
    local key = self:SoundKey(feed)
    if key ~= F.OFF then self:PlaySound(key) end
end

local last, lastGuid -- full name -> level, guid -> full name, as of the previous roster

-- Who levelled since the last roster: { { full, short, classFile, level } }
function F.Changes(members, before)
    local out = {}
    for _, e in ipairs(members) do
        local was = before[e.full]
        -- a level read as 0 (the roster not loaded yet) is no ding
        if was and was > 0 and e.level and e.level > was then out[#out + 1] = e end
    end
    return out
end

-- Who changed name since the last roster (same character): { { e, from } }
function F.Renames(members, before)
    local out = {}
    for _, e in ipairs(members) do
        local was = e.guid and before[e.guid]
        if was and was ~= e.full then out[#out + 1] = { e = e, from = was } end
    end
    return out
end

local function MaxLevel()
    return ns.Recruit and ns.Recruit.MaxLevel and ns.Recruit:MaxLevel() or 60
end

local function Colored(e, name)
    return ("|c%s%s|r"):format(ns.ClassHex(e and e.classFile), name)
end

function F:OnRoster()
    local members = ns.Roster.members or {}
    if #members == 0 then return end
    local now, guids = {}, {}
    for _, e in ipairs(members) do
        now[e.full] = e.level
        if e.guid then guids[e.guid] = e.full end
    end
    if last then
        local s = ns.DB:Settings()
        local me, told, sound = ns.PlayerFullName(), 0, nil
        if ns.DB:FeatureOn("levelups") and (s.levelUps ~= false or s.maxLevel ~= false) then
            local top = MaxLevel()
            for _, e in ipairs(F.Changes(members, last)) do
                if e.full ~= me and told < F.MAX_LINES then
                    if e.level >= top and s.maxLevel ~= false then
                        told = told + 1
                        ns:Print(("%s reached level %d, the highest!"):format(Colored(e, e.short or e.full), e.level))
                        sound = "maxLevel"
                    elseif e.level < top and s.levelUps ~= false then
                        told = told + 1
                        ns:Print(("%s reached level %d!"):format(Colored(e, e.short or e.full), e.level))
                        sound = sound or "levelUp"
                    end
                end
            end
        end
        if lastGuid and s.nameChanges ~= false then
            for _, r in ipairs(F.Renames(members, lastGuid)) do
                if told < F.MAX_LINES then
                    told = told + 1
                    ns:Print(("%s is now %s."):format(ns.ShortName(r.from), Colored(r.e, r.e.short or r.e.full)))
                end
            end
        end
        if sound then F:PlayFeed(sound) end
    end
    last, lastGuid = now, guids
end

------------------------------------------------------------------------
-- Joins: the game's "Pip has joined the guild." becomes our line, with
-- who invited them (the guild event log's "invite" entry, read when the
-- game answers QueryGuildEventLog; without it, the line goes out anyway).
------------------------------------------------------------------------
local pending = {} -- full name -> true while we wait for the event log

local function Escape(s) return (s:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")) end

-- "^(.+) has joined the guild%.$", from the game's own string (any language)
function F.JoinPattern()
    local s = rawget(_G, "ERR_GUILD_JOIN_S")
    if type(s) ~= "string" or not s:find("%s", 1, true) then s = "%s has joined the guild." end
    return "^" .. Escape(s):gsub("%%%%s", "(.+)") .. "$"
end

function F:JoinsOn() return ns.DB:Settings().joins ~= false end

local function SameName(a, b)
    a, b = ns.NormalizeName(a), ns.NormalizeName(b)
    if not (a and b) then return false end
    if a == b then return true end
    -- one side with a surname, the other without: the first names
    if not (a:find(" ", 1, true) and b:find(" ", 1, true)) then
        return a:match("^(%S+)") == b:match("^(%S+)")
    end
    return false
end

-- Who invited `name`: the newest "invite" for them in the event log, from
-- the last hour or so. nil when the log has none (or we may not read it).
function F:Inviter(name)
    if not (GetNumGuildEvents and GetGuildEventInfo) then return nil end
    local ok, n = pcall(GetNumGuildEvents)
    if not ok then return nil end
    local best, bestAge
    for i = 1, n or 0 do
        local typ, p1, p2, _, y, mo, d, h = GetGuildEventInfo(i)
        if typ == "invite" and p1 and p1 ~= "" and p2 and SameName(p2, name) then
            local age = (((y or 0) * 365 + (mo or 0) * 30 + (d or 0)) * 24) + (h or 0)
            if age <= 1 and (not bestAge or age <= bestAge) then best, bestAge = p1, age end
        end
    end
    return best and ns.ShortName(ns.NormalizeName(best)) or nil
end

function F.JoinLine(name, by, classFile)
    local who = ("|c%s%s|r"):format(ns.ClassHex(classFile), ns.ShortName(name))
    if by then return ("%s joined the guild, invited by %s."):format(who, by) end
    return ("%s joined the guild."):format(who)
end

function F:TellJoin(full)
    if not pending[full] then return end
    pending[full] = nil
    local e = ns.Roster and ns.Roster.byName and ns.Roster.byName[full]
    ns:Print(F.JoinLine(full, self:Inviter(full), e and e.classFile))
    self:PlayFeed("join")
end

function F:OnJoin(name)
    local full = ns.NormalizeName(name)
    if not full or full == ns.PlayerFullName() or pending[full] then return end
    pending[full] = true
    if QueryGuildEventLog then pcall(QueryGuildEventLog) end
    if C_Timer then C_Timer.After(self.JOIN_WAIT, function() F:TellJoin(full) end) else self:TellJoin(full) end
end

-- the event log came in: anyone waiting whose inviter is in it goes now
function F:OnEventLog()
    for full in pairs(pending) do
        if self:Inviter(full) then self:TellJoin(full) end
    end
end

function F:Init()
    ns:On("ROSTER_UPDATED", function() F:OnRoster() end)
    local pattern = F.JoinPattern()
    local function joined(msg)
        if type(msg) ~= "string" or (issecretvalue and issecretvalue(msg)) then return nil end
        local name = msg:match(pattern)
        if name and ns.NormalizeName(name) ~= ns.PlayerFullName() then return name end
    end
    ns:RegisterEvent("CHAT_MSG_SYSTEM", function(_, msg)
        if not F:JoinsOn() then return end
        local name = joined(msg)
        if name then F:OnJoin(name) end
    end)
    ns:RegisterEvent("GUILD_EVENT_LOG_UPDATE", function() F:OnEventLog() end)
    -- the game's own join line is replaced by ours while joins are on
    local util = rawget(_G, "ChatFrameUtil")
    local add = (util and util.AddMessageEventFilter) or rawget(_G, "ChatFrame_AddMessageEventFilter")
    if add then
        pcall(add, "CHAT_MSG_SYSTEM", function(_, _, msg)
            -- nothing at all unless it's hidden: any value we return, false
            -- too, taints the game's chat handler (see VersionChannel)
            if F:JoinsOn() and joined(msg) ~= nil then return true end
        end)
    end
    -- our sounds, for other addons' sound pickers too (PLAYER_LOGIN: every
    -- addon that brings LibSharedMedia has loaded)
    local lsm = SharedMedia()
    if lsm then
        for _, s in ipairs(F.OWN_SOUNDS) do pcall(lsm.Register, lsm, "sound", s.name, s.file) end
    end
end
