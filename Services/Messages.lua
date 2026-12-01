--[[
    Nootropic Guild Manager - Custom recruitment messages
    Rules pick the whisper each player gets. Rules are checked top to bottom
    (their order is their priority); the first enabled rule whose filters all
    match the player decides the message. Players no rule matches get the
    Default message. Empty filters match everyone.

    Saved per guild in guild.recruit:
      useRules = true/false
      rules = { {
          id, name, enabled,
          classes = { [CLASSFILE] = true },          -- empty = any class
          races   = { ["night elf"] = true },        -- lowercase; empty = any race
          minLevel, maxLevel,                         -- nil = no limit
          zones   = "Elwynn, Westfall",               -- any part of the zone name; empty = anywhere
          text    = "message with $name, $class ...",
          preset  = CLASSFILE,                       -- one of the built-in class messages
      }, ... }
      classDefaults = true                    -- built-in class messages were added once

    Messages can be exported to plain text and imported back (see Export).
]]
local _, ns = ...
local D = ns.Data
local MS = {}
ns.Messages = MS

MS.RACES = { "Human", "Dwarf", "Night Elf", "Gnome", "Orc", "Undead", "Tauren", "Troll" }
MS.FACTION_RACES = {
    Alliance = { "Human", "Dwarf", "Night Elf", "Gnome" },
    Horde = { "Orc", "Undead", "Tauren", "Troll" },
}
-- Classes only one faction could play in original Classic. WoW: Forever lets
-- both factions play them (Horde Paladins exist), so every class gets a message.
local FACTION_CLASS = {}
local ONCE_FACTION_ONLY = { "PALADIN", "SHAMAN" } -- skipped by 1.12 and older

-- Built-in message for each class, in the same voice as D.DEFAULT_WHISPER
-- (a person recruiting: first name and a question). Each fits D.WHISPER_MAX
-- with the longest names (230 at most).
MS.CLASS_DEFAULTS = {
    WARRIOR = "Hey $first! I'm recruiting for $guild, a laid-back social guild where real life comes first. We're building a core to raid and could really use a Warrior up front. Want an invite?",
    PALADIN = "Hey $first! I'm recruiting for $guild, a laid-back social guild where real life comes first. We're building a core to raid and a Paladin would fit right in. Up for an invite?",
    HUNTER = "Hi $first! I'm recruiting for $guild, a laid-back social guild where real life comes first. We quest, run dungeons and we're building a core to raid. Room for you and your pet, want an invite?",
    ROGUE = "Hey $first! I'm recruiting for $guild, a chill social guild where real life comes first. We're building a core to raid and could always use a good Rogue. Want an invite?",
    PRIEST = "Hi $first! I'm recruiting for $guild, a laid-back social guild where real life comes first. We're building a core to raid and would love to have a Priest along. Interested?",
    SHAMAN = "Hey $first! I'm recruiting for $guild, a laid-back social guild where real life comes first. We're building a core to raid and would love a Shaman with us. Want an invite?",
    MAGE = "Hi $first! I'm recruiting for $guild, a laid-back social guild where real life comes first. We quest, run dungeons and we're building a core to raid. Could use a Mage, want an invite?",
    WARLOCK = "Hey $first! I'm recruiting for $guild, a laid-back social guild where real life comes first. We're building a core to raid and a Warlock would be great to have. Want an invite?",
    DRUID = "Hi $first! I'm recruiting for $guild, a laid-back social guild where real life comes first. We're building a core to raid and a Druid fits in anywhere. Interested in an invite?",
}
-- Earlier built-in messages, oldest first: a class message still word for
-- word one of these is swapped for the new one (edited ones are left alone).
MS.OLD_CLASS_DEFAULTS = {
    WARRIOR = {
        "Hi $name! $guild could use a sturdy Warrior like you for dungeons and raids. We're friendly and help each other level. Want an invite? Just reply \"invite\".",
        "Hi $name! $guild is a social guild where real life comes first. We quest, run dungeons and are building our core to raid, and a Warrior holding the front line fits right in. Want an invite? Just reply \"invite\"",
    },
    PALADIN = {
        "Hi $name! $guild would love a Paladin along - healing, tanking or Retribution, all welcome. Friendly guild with regular dungeon runs. Reply \"invite\" if you'd like to join.",
        "Hi $name! $guild is a social guild where real life comes first. We quest, run dungeons and are building our core to raid, and a Paladin who heals, tanks or smites fits right in. Want an invite? Just reply \"invite\"",
    },
    HUNTER = {
        "Hi $name! $guild is a friendly guild that quests, runs dungeons and raids together, and we'd love a Hunter (and pet) along. Want an invite? Just reply \"invite\".",
        "Hi $name! $guild is a social guild where real life comes first. We quest, run dungeons and are building our core to raid, and there's always room for a Hunter and their pet. Want an invite? Just reply \"invite\"",
    },
    ROGUE = {
        "Hi $name! $guild is looking for a Rogue to run dungeons and raids with. Friendly folks, no pressure. Reply \"invite\" if you want in.",
        "Hi $name! $guild is a social guild where real life comes first. We quest, run dungeons and are building our core to raid, and a Rogue's stuns and lockpicking are always welcome. Want an invite? Just reply \"invite\"",
    },
    PRIEST = {
        "Hi $name! Every group needs a good Priest, and $guild would love to have you. Friendly guild, regular dungeons and raids. Reply \"invite\" if you'd like to join.",
        "Hi $name! $guild is a social guild where real life comes first. We quest, run dungeons and are building our core to raid, and a Priest keeping everyone alive is always welcome. Want an invite? Just reply \"invite\"",
    },
    SHAMAN = {
        "Hi $name! $guild would love a Shaman for dungeons and raids - totems always welcome. Friendly guild that helps each other level. Reply \"invite\" if you'd like to join.",
        "Hi $name! $guild is a social guild where real life comes first. We quest, run dungeons and are building our core to raid, and a Shaman's totems make every group better. Want an invite? Just reply \"invite\"",
    },
    MAGE = {
        "Hi $name! $guild could use a Mage for dungeons and raids (and the odd portal). Friendly, helpful guild. Want an invite? Just reply \"invite\".",
        "Hi $name! $guild is a social guild where real life comes first. We quest, run dungeons and are building our core to raid, and a Mage is always welcome (portals and water too). Want an invite? Just reply \"invite\"",
    },
    WARLOCK = {
        "Hi $name! $guild is looking for a Warlock for dungeons and raids (summons appreciated!). Friendly, helpful guild. Reply \"invite\" if you'd like to join.",
        "Hi $name! $guild is a social guild where real life comes first. We quest, run dungeons and are building our core to raid, and a Warlock is always welcome (summons included). Want an invite? Just reply \"invite\"",
    },
    DRUID = {
        "Hi $name! $guild would love a Druid - tank, healer or damage, we can use it all. Friendly guild with regular dungeon runs. Reply \"invite\" if you'd like to join.",
        "Hi $name! $guild is a social guild where real life comes first. We quest, run dungeons and are building our core to raid, and a Druid who can tank, heal or DPS fits any group. Want an invite? Just reply \"invite\"",
    },
}

local function Faction()
    local f = UnitFactionGroup and UnitFactionGroup("player")
    return (f == "Alliance" or f == "Horde") and f or nil
end

-- Races shown in the editor: your faction's (all eight if it isn't known).
function MS:FactionRaces()
    return self.FACTION_RACES[Faction() or ""] or self.RACES
end

-- Classes your faction can play (every class in WoW: Forever).
function MS:FactionClasses()
    local out, mine = {}, Faction()
    for _, cls in ipairs(D.CLASSES) do
        if not (mine and FACTION_CLASS[cls] and FACTION_CLASS[cls] ~= mine) then out[#out + 1] = cls end
    end
    return out
end

local function Settings() return ns.Recruit:Settings() end
local function Changed() ns:Fire("MESSAGES_CHANGED") end

-- 1.08 had one message per class: turn those into rules once.
function MS:Migrate(r)
    if r.rules then
        -- 2.1.5 and 2.1.9: new built-in class messages
        for _, rule in ipairs(r.rules) do
            for _, old in ipairs(rule.preset and self.OLD_CLASS_DEFAULTS[rule.preset] or {}) do
                if rule.text == old then rule.text = self.CLASS_DEFAULTS[rule.preset] break end
            end
        end
        -- 1.10: gender filters removed (the game doesn't tell us a player's gender)
        for _, rule in ipairs(r.rules) do rule.sex = nil end
        if not r.classDefaults then
            local hadRules = #r.rules > 0
            self:AddClassDefaults(r, true)
            if not hadRules then r.useRules = true end
        elseif not r.classDefaultsAllFactions then
            -- 1.13: Paladin (Horde) and Shaman (Alliance) were left out before
            self:AddClassDefaults(r, true, ONCE_FACTION_ONLY)
        end
        r.classDefaultsAllFactions = true
        return
    end
    r.rules = {}
    r.nextRuleId = r.nextRuleId or 1
    for _, cls in ipairs(D.CLASSES) do
        local text = r.templates and r.templates[cls]
        if text and ns.Trim(text) ~= "" then
            local rule = self:Blank(r)
            rule.name = D:ClassName(cls)
            rule.classes[cls] = true
            rule.text = text
            rule.preset = cls
            r.rules[#r.rules + 1] = rule
        end
    end
    r.templates = nil
    self:AddClassDefaults(r, true)
    r.classDefaultsAllFactions = true
    if r.useRules == nil then r.useRules = true end
end

-- Adds the built-in message (turned on) for every class that doesn't have
-- one in the list, or only for the classes in `only`. Returns how many were added.
function MS:AddClassDefaults(r, silent, only)
    if not r and self:ReadOnly() then return 0 end -- (from the window; migrations pass r)
    r = r or Settings()
    if not r then return 0 end
    local have = {}
    for _, rule in ipairs(r.rules) do
        if rule.preset then have[rule.preset] = true end
        -- a message of your own for just one class counts too
        local only, n = nil, 0
        for cls in pairs(rule.classes or {}) do only, n = cls, n + 1 end
        if n == 1 and not next(rule.races or {}) and ns.Trim(rule.zones or "") == ""
            and (rule.minLevel or 1) <= 1 and (rule.maxLevel or 999) >= ns.Recruit:MaxLevel() then
            have[only] = true
        end
    end
    local wanted
    if only then
        wanted = {}
        for _, cls in ipairs(only) do wanted[cls] = true end
    end
    local added = 0
    for _, cls in ipairs(self:FactionClasses()) do
        if not have[cls] and (not wanted or wanted[cls]) then
            local rule = self:Blank(r)
            rule.name = D:ClassName(cls)
            rule.classes[cls] = true
            rule.text = self.CLASS_DEFAULTS[cls]
            rule.preset = cls
            r.rules[#r.rules + 1] = rule
            added = added + 1
        end
    end
    r.classDefaults = true
    if added > 0 and not silent then Changed() end
    return added
end

function MS:Blank(r)
    r = r or Settings()
    local id = r.nextRuleId or 1
    r.nextRuleId = id + 1
    return {
        id = id, name = "New message", enabled = true,
        classes = {}, races = {}, guild = "any", zones = "", text = "",
        minLevel = 1, maxLevel = ns.Recruit:MaxLevel(),
    }
end

function MS:Rules()
    local r = Settings()
    return r and r.rules or {}
end

function MS:Get(id)
    for i, rule in ipairs(self:Rules()) do
        if rule.id == id then return rule, i end
    end
end


function MS:New()
    if self:ReadOnly() then return end -- the guild's messages: read-only here
    local r = Settings()
    if not r then return end
    local rule = self:Blank(r)
    table.insert(r.rules, rule)
    Changed()
    return rule
end

function MS:Duplicate(id)
    if self:ReadOnly() then return end -- the guild's messages: read-only here
    local r = Settings()
    local src, i = self:Get(id)
    if not (r and src) then return end
    local copy = self:Blank(r)
    for k, v in pairs(src) do
        if k ~= "id" then
            if type(v) == "table" then
                copy[k] = {}
                for kk, vv in pairs(v) do copy[k][kk] = vv end
            else
                copy[k] = v
            end
        end
    end
    copy.name = src.name .. " (copy)"
    table.insert(r.rules, i + 1, copy)
    Changed()
    return copy
end

function MS:Delete(id)
    if self:ReadOnly() then return end -- the guild's messages: read-only here
    local r = Settings()
    local _, i = self:Get(id)
    if r and i then
        table.remove(r.rules, i)
        Changed()
    end
end

-- Moves a rule up (-1) or down (+1) in priority.
function MS:Move(id, delta)
    if self:ReadOnly() then return end -- the guild's messages: read-only here
    local r = Settings()
    local _, i = self:Get(id)
    if not (r and i) then return end
    local j = i + delta
    if j < 1 or j > #r.rules then return end
    r.rules[i], r.rules[j] = r.rules[j], r.rules[i]
    Changed()
end

function MS:Update(id, field, value)
    if self:ReadOnly() then return end -- the guild's messages: read-only here
    local rule = self:Get(id)
    if not rule then return end
    rule[field] = value
    Changed()
end

function MS:SetUseRules(on)
    local r = Settings()
    if r and not self:ReadOnly() then
        r.useRules = on and true or false
        Changed()
    end
end

------------------------------------------------------------------------
-- Matching
------------------------------------------------------------------------
-- Every filter must match; an empty filter matches anyone.
function MS:Matches(rule, p)
    if not rule.enabled or ns.Trim(rule.text or "") == "" then return false end
    if next(rule.classes) and not rule.classes[p.classFile or ""] then return false end
    if next(rule.races) and not rule.races[(p.race or ""):lower()] then return false end
    local lvl = tonumber(p.level) or 0
    if rule.minLevel and lvl < rule.minLevel then return false end
    if rule.maxLevel and lvl > rule.maxLevel then return false end
    local zones = ns.Trim(rule.zones or "")
    if zones ~= "" then
        local zone, hit = (p.zone or ""):lower(), false
        for part in zones:gmatch("[^,]+") do
            part = ns.Trim(part):lower()
            if part ~= "" and zone:find(part, 1, true) then hit = true break end
        end
        if not hit then return false end
    end
    return true
end

------------------------------------------------------------------------
-- The guild's messages (3.2, docs/PERMISSIONS.md): whoever may write them
-- shares a set; with "Everyone uses the guild's messages" (GS:lock_rmsg,
-- the Guild Master's) everyone uses it, otherwise it's where everyone
-- starts and they may write their own (Settings().ownMessages).
--   GS:rmsgs    "<useRules 0/1>;<count>"
--   GS:rmsg_d   the Default message
--   GS:rmsg_<n> one rule: "name;on;classes;races;min;max;guild;zones;text"
--               (classes and races comma lists, text last)
------------------------------------------------------------------------
local function Flat(s) return (tostring(s or ""):gsub("[\r\n]+", " "):gsub(";", ",")) end

local function RuleValue(rule)
    local cls, races = {}, {}
    for c in pairs(rule.classes or {}) do cls[#cls + 1] = c end
    for race in pairs(rule.races or {}) do races[#races + 1] = race end
    table.sort(cls) table.sort(races)
    return table.concat({ Flat(rule.name), rule.enabled and "1" or "0", table.concat(cls, ","), table.concat(races, ","),
        tostring(rule.minLevel or 1), tostring(rule.maxLevel or ns.Recruit:MaxLevel()), Flat(rule.guild or "any"),
        Flat(rule.zones), (tostring(rule.text or ""):gsub("[\r\n]+", " ")) }, ";")
end

local function ParseRule(v, id)
    local f = {}
    for part in (v .. ";"):gmatch("([^;]*);") do f[#f + 1] = part end
    if #f < 9 then return nil end
    local rule = { id = id, name = f[1], enabled = f[2] == "1", classes = {}, races = {},
        minLevel = tonumber(f[5]) or 1, maxLevel = tonumber(f[6]) or ns.Recruit:MaxLevel(), guild = f[7] ~= "" and f[7] or "any",
        zones = f[8], text = table.concat(f, ";", 9), shared = true }
    for c in f[3]:gmatch("[^,]+") do rule.classes[c] = true end
    for race in f[4]:gmatch("[^,]+") do rule.races[race] = true end
    return rule
end

-- The guild's set: { useRules, default, rules }, or nil when there's none
function MS:GuildSet()
    local head = ns.Sync:Value("GS:rmsgs")
    if not head or head == "" then return nil end
    local useRules, count = head:match("^(%d);(%d+)$")
    if not useRules then return nil end
    local set = { useRules = useRules == "1", default = ns.Sync:Value("GS:rmsg_d") or "", rules = {} }
    for n = 1, math.min(tonumber(count), 50) do
        local rule = ParseRule(ns.Sync:Value("GS:rmsg_" .. n) or "", -n)
        if rule then set.rules[#set.rules + 1] = rule end
    end
    return set
end

function MS:Locked() return ns.DB:Rule("lock_rmsg") == "1" end

-- Are this character's whispers using the guild's messages? Locked: always,
-- even before anyone shared them (then the NGM Addon's own default message).
function MS:UsingGuild()
    if self:Locked() then return true end
    if not self:GuildSet() then return false end
    return not (Settings() or {}).ownMessages
end

-- Shown but not editable: whispers use the guild's messages, and you may
-- not write them (whoever may writes them by editing their own, then Share)
function MS:ReadOnly()
    return self:UsingGuild() and not ns.DB:HasPerm("rmsg")
end

-- The messages the window shows: the guild's when read-only, else yours
function MS:ShownRules()
    if self:ReadOnly() then
        local set = self:GuildSet()
        return set and set.rules or {}
    end
    return self:Rules()
end

function MS:ShownGet(id)
    for i, rule in ipairs(self:ShownRules()) do
        if rule.id == id then return rule, i end
    end
end

-- The guild's Default message as whispers use it (the NGM Addon's own when
-- the guild has none)
function MS:GuildDefault()
    local set = self:GuildSet()
    return (set and set.default ~= "") and set.default or D.DEFAULT_WHISPER
end

function MS:SetOwn(on)
    local r = Settings()
    if not r or self:Locked() then return end
    r.ownMessages = on or nil
    Changed()
end

-- Share your messages as the guild's (the rmsg permission)
function MS:Publish()
    if not ns.DB:HasPerm("rmsg") then return nil, "Your rank can't write the guild's messages." end
    local r = Settings()
    if not r then return nil, "Not in a guild." end
    local rules = r.rules or {}
    if #rules > 50 then return nil, "Up to 50 messages can be shared." end
    local old = self:GuildSet()
    for n, rule in ipairs(rules) do ns.Sync:Set("GS:rmsg_" .. n, RuleValue(rule)) end
    for n = #rules + 1, old and #old.rules or 0 do ns.Sync:Set("GS:rmsg_" .. n, "") end
    ns.Sync:Set("GS:rmsg_d", (tostring(r.default or ""):gsub("[\r\n]+", " ")))
    ns.Sync:Set("GS:rmsgs", (r.useRules and "1" or "0") .. ";" .. #rules)
    Changed()
    return true
end

-- The message for a player: text, rule (nil = Default message).
function MS:Pick(p)
    if self:UsingGuild() then
        local set = self:GuildSet()
        if set and set.useRules then
            for _, rule in ipairs(set.rules) do
                if self:Matches(rule, p) then return rule.text, rule end
            end
        end
        return self:GuildDefault(), nil
    end
    local r = Settings()
    if not r then return "", nil end
    if r.useRules then
        for _, rule in ipairs(r.rules) do
            if self:Matches(rule, p) then return rule.text, rule end
        end
    end
    return r.default or "", nil
end

-- Short description of a rule's filters, e.g. "Mage, Priest - Night Elf - 10-29".
function MS:Summary(rule)
    local parts = {}
    local cls = {}
    for _, c in ipairs(D.CLASSES) do if rule.classes[c] then cls[#cls + 1] = D:ClassName(c) end end
    if #cls > 0 then parts[#parts + 1] = table.concat(cls, ", ") end
    local races = {}
    for _, race in ipairs(self.RACES) do if rule.races[race:lower()] then races[#races + 1] = race end end
    if #races > 0 then parts[#parts + 1] = table.concat(races, ", ") end
    local maxL = ns.Recruit:MaxLevel()
    if (rule.minLevel and rule.minLevel > 1) or (rule.maxLevel and rule.maxLevel < maxL) then
        parts[#parts + 1] = ("Lvl %s-%s"):format(rule.minLevel or 1, rule.maxLevel or ns.Recruit:MaxLevel())
    end
    if ns.Trim(rule.zones or "") ~= "" then parts[#parts + 1] = ns.Trim(rule.zones) end
    if #parts == 0 then return "Everyone" end
    return table.concat(parts, " - ")
end

------------------------------------------------------------------------
-- Import / export (plain text)
--
--   message: Night Elf Druids
--   on: yes
--   classes: Druid
--   races: Night Elf
--   levels: 10-60
--   zones: Teldrassil, Darkshore
--   text: Hi $name! ...
--
-- Blocks start with "message:". Missing lines mean "any". Lines starting
-- with # are ignored.
------------------------------------------------------------------------

function MS:Export(rules)
    rules = rules or self:Rules()
    local out = {
        "# Nootropic Guild Manager custom messages",
        "# Copy this text to share it. Import adds the messages back in this order.",
    }
    local maxL = ns.Recruit:MaxLevel()
    for _, rule in ipairs(rules) do
        out[#out + 1] = ""
        out[#out + 1] = "message: " .. (rule.name or "")
        out[#out + 1] = "on: " .. (rule.enabled and "yes" or "no")
        local cls = {}
        for _, c in ipairs(D.CLASSES) do if rule.classes[c] then cls[#cls + 1] = D:ClassName(c) end end
        out[#out + 1] = "classes: " .. (#cls > 0 and table.concat(cls, ", ") or "any")
        local races = {}
        for _, race in ipairs(self.RACES) do if rule.races[race:lower()] then races[#races + 1] = race end end
        out[#out + 1] = "races: " .. (#races > 0 and table.concat(races, ", ") or "any")
        out[#out + 1] = ("levels: %d-%d"):format(rule.minLevel or 1, rule.maxLevel or maxL)
        out[#out + 1] = "zones: " .. (ns.Trim(rule.zones or "") ~= "" and ns.Trim(rule.zones) or "any")
        out[#out + 1] = "text: " .. (rule.text or ""):gsub("[\r\n]+", " ")
    end
    return table.concat(out, "\n")
end

local function ClassFromName(name)
    name = ns.Trim(name):lower()
    for _, c in ipairs(D.CLASSES) do
        if c:lower() == name or D:ClassName(c):lower() == name then return c end
    end
end

local function RaceFromName(name)
    name = ns.Trim(name):lower():gsub("%s+", " ")
    if name == "nightelf" then name = "night elf" end
    if name == "scourge" then name = "undead" end
    for _, race in ipairs(MS.RACES) do
        if race:lower() == name then return race:lower() end
    end
end

local function IsAny(v) v = ns.Trim(v or ""):lower() return v == "" or v == "any" or v == "all" end

-- Reads exported text. Returns rules (not yet added) and a list of problems.
function MS:Parse(text)
    local rules, problems = {}, {}
    local cur
    local function finish()
        if not cur then return end
        if ns.Trim(cur.text) == "" then
            problems[#problems + 1] = ("\"%s\" has no text and was skipped."):format(cur.name)
        else
            rules[#rules + 1] = cur
        end
        cur = nil
    end
    local n = 0
    for line in ((text or "") .. "\n"):gmatch("([^\n]*)\n") do
        n = n + 1
        line = ns.Trim(line:gsub("\r", ""))
        if line ~= "" and line:sub(1, 1) ~= "#" then
            local key, value = line:match("^([%a ]-)%s*:%s*(.*)$")
            key = key and key:lower()
            if key == "message" or key == "name" then
                finish()
                cur = { name = value ~= "" and value:sub(1, 40) or "Imported message", enabled = true,
                    classes = {}, races = {}, guild = "any", zones = "", text = "" }
            elseif not cur then
                problems[#problems + 1] = ("Line %d is outside a message (start each one with \"message:\")."):format(n)
            elseif key == "on" or key == "enabled" then
                local v = value:lower()
                cur.enabled = not (v == "no" or v == "off" or v == "false" or v == "0")
            elseif key == "classes" or key == "class" then
                if not IsAny(value) then
                    for part in value:gmatch("[^,]+") do
                        local c = ClassFromName(part)
                        if c then cur.classes[c] = true
                        else problems[#problems + 1] = ("Unknown class \"%s\" in \"%s\"."):format(ns.Trim(part), cur.name) end
                    end
                end
            elseif key == "races" or key == "race" then
                if not IsAny(value) then
                    for part in value:gmatch("[^,]+") do
                        local race = RaceFromName(part)
                        if race then cur.races[race] = true
                        else problems[#problems + 1] = ("Unknown race \"%s\" in \"%s\"."):format(ns.Trim(part), cur.name) end
                    end
                end
            elseif key == "levels" or key == "level" then
                local lo, hi = value:match("^(%d*)%s*%-%s*(%d*)$")
                if not lo then lo = value:match("^(%d+)$") hi = lo end
                cur.minLevel, cur.maxLevel = tonumber(lo), tonumber(hi)
            elseif key == "zones" or key == "zone" then
                cur.zones = IsAny(value) and "" or value:sub(1, 120)
            elseif key == "guild" then
                -- older exports: only players without a guild are recruited now
            elseif key == "text" or key == "message text" then
                cur.text = value:sub(1, D.WHISPER_MAX)
            else
                problems[#problems + 1] = ("Line %d wasn't understood: %s"):format(n, line:sub(1, 40))
            end
        end
    end
    finish()
    return rules, problems
end

-- mode: "add" (after your messages) or "replace". Returns count, problems.
function MS:Import(text, mode)
    if self:ReadOnly() then return 0, { "Your whispers use the guild's messages, so yours can't be changed now." } end
    local r = Settings()
    if not r then return 0, { "Join a guild first." } end
    local parsed, problems = self:Parse(text)
    if #parsed == 0 then
        if #problems == 0 then problems[1] = "No messages found. Each one starts with \"message:\"." end
        return 0, problems
    end
    if mode == "replace" then wipe(r.rules) end
    local maxL = ns.Recruit:MaxLevel()
    for _, p in ipairs(parsed) do
        local rule = self:Blank(r)
        for k, v in pairs(p) do rule[k] = v end
        rule.minLevel = rule.minLevel or 1
        rule.maxLevel = rule.maxLevel or maxL
        -- an imported copy of a built-in class message counts as that preset
        for cls, text in pairs(self.CLASS_DEFAULTS) do
            if rule.text == text and rule.classes[cls] then rule.preset = cls end
        end
        r.rules[#r.rules + 1] = rule
    end
    Changed()
    return #parsed, problems
end
