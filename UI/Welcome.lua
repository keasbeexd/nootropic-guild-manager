--[[
    Nootropic Guild Manager - Welcome tour
    A short walkthrough shown once on first launch (and to existing users once
    after 2.5.0), reopenable from Options or /ngm welcome:

      welcome   what the addon is
      tour      one page per tab: Find, Play Together, Who Can Craft?,
                Profiles and Raids, Recruitment (ranks that may recruit),
                Audit (officers)
      sharing   the Sharing switches (Services/Sharing.lua)
      profile   your Discord name and roles
      connect   with NGM Peon: Get Connected's steps and where each stands
      perms     Guild Master only: who may do what
      done      where to find things later

    Settings().welcomeDone records that it was finished or skipped.
]]
local _, ns = ...
local W, D = ns.Widgets, ns.Data
local WL = {}
ns.Welcome = WL

local WIDTH, HEIGHT = 600, 440
local BODY_W = WIDTH - 140
local GRAY = "|cff9d9d9d"

------------------------------------------------------------------------
-- Pages
------------------------------------------------------------------------
local TAB_ICONS -- filled in from the main window's icons when built

local function Pages()
    local list = {
        { key = "welcome", icon = D.LOGO, full = true, title = "Welcome to Nootropic Guild Manager",
          text = "Your whole guild in one window, built for WoW: Forever.\n\n"
              .. "Every guildmate running the NGM Addon shares what their own copy knows: spec, professions, recipes, raid attunements and when they usually play. The more of the guild uses it, the more it knows.\n\n"
              .. "This short tour shows what's where and lets you choose what you share. It takes about a minute." },
        { key = "find", icon = TAB_ICONS[1], title = "Find",
          text = "Search the whole guild by name, class, spec, profession, Discord or notes. Every main is grouped with their alts.\n\n"
              .. ("Type words to search, or use fields like " .. ns.GOLD .. "prof:alchemy|r, " .. ns.GOLD .. "spec:holy|r or " .. ns.GOLD .. "is:online|r. Right-click a column header to choose columns. Click anyone to open their profile.\n\n")
              .. GRAY .. "On the game's own Guild roster you'll also see alt markers, richer tooltips and Profile on the right-click menu.|r" },
        { key = "events", icon = TAB_ICONS[7], title = "Upcoming Events",
          text = "The guild's events for the next 30 days: dungeons, raids and guild nights, with the time (your own), how long, and how many are coming.\n\n"
              .. ("Sign up in " .. ns.GOLD .. "Discord|r, with the buttons on each event's post: the tab says which channel. Events are created on the " .. ns.GOLD .. "NGM Peon dashboard|r (/ngm dashboard in Discord).") },
        { key = "overview", icon = TAB_ICONS[5], title = "Overview",
          text = "The guild at a glance: how many of each class, level and profession, counting the people who've played lately.\n\n"
              .. (ns.GOLD .. "When we play|r is a week heatmap from the hours guildmates share: hover a block to see who usually plays then. Click any bar to list those members on the Find tab.") },
        { key = "hof", icon = TAB_ICONS[6], title = "Hall of Fame",
          text = ("Guild leaderboards from everyone's character statistics: quests, kills, dungeon bosses, honorable kills, deaths, flights, fish, hugs and more, plus " .. ns.GOLD .. "Social Butterfly|r, the time spent chatting with guildmates, and what members donate to the guild bank (gold and items).\n\n")
              .. ("Each card's leader for the month is its " .. ns.GOLD .. "champion|r, shown on the card all next month; titles add up on " .. ns.GOLD .. "Most Champion Wins|r. Each member's own addon shares their numbers (never the gold they carry), the same ones Blizzard publishes; donations are counted from the guild bank's log. With " .. ns.GOLD .. "NGM Peon|r, the boards cover the whole guild, the same as on Discord.") },
        { key = "together", icon = TAB_ICONS[2], title = "Play Together",
          text = "Who to play with right now: guildmates online within a few levels of you (people in your zone first), and guildmates who usually play at this hour.\n\n"
              .. "Usual hours are learned from when people actually play, so this list grows over the first few days." },
        { key = "craft", icon = "Interface\\Icons\\Trade_Alchemy", title = "Who Can Craft It?",
          text = "Every recipe your guildmates know, in one search, with crafters who are online first.\n\n"
              .. ("Open it from the " .. ns.GOLD .. "Who Can Craft?|r button on the Find tab, or type " .. ns.GOLD .. "/ngm craft flask|r.\n\n")
              .. "Your own recipes are shared when you open one of your profession windows, so open each of yours once." },
        { key = "profiles", icon = "Interface\\Icons\\INV_Misc_Head_Dragon_01", title = "Profiles and Raids",
          text = "Every profile shows spec, roles, professions (and their recipes), Discord, when they usually play, and your own private notes about them, which never leave your computer.\n\n"
              .. ("The " .. ns.GOLD .. "Raids|r tab shows raid readiness: the Onyxia attunement and the Barrow Deeps key, worked out by each member's own addon.") },
    }
    if ns.Recruit:MayRecruit() then
        list[#list + 1] = { key = "recruit", icon = TAB_ICONS[3], title = "Recruitment",
            text = ("Search " .. ns.GOLD .. "/who|r for players without a guild, tick the ones you like, and send friendly whispers one at a time.\n\n")
                .. "Anyone whispered by the guild is locked for 14 days, and anyone who says no goes on the shared Do Not Whisper list, so nobody gets pestered twice.\n\n"
                .. ("When someone replies yes, an Invite prompt shows the " .. ns.GOLD .. "/ginvite|r line to copy and paste: WoW: Forever only accepts invites you type yourself.") }
    end
    if ns.IsOfficer() then
        list[#list + 1] = { key = "audit", icon = TAB_ICONS[4], title = "Audit (officers)",
            text = "Every change across the guild: who changed what and when, plus joins, leaves, kicks, promotions, level-ups and note changes from the guild log.\n\n"
                .. "Profiles also get an Officer tab with the officer log, the character's history, when they joined and since when they've held their rank." }
    end
    list[#list + 1] = { key = "sharing", icon = "Interface\\Icons\\INV_Letter_15", title = "What You Share",
        text = "Two things only your copy of the NGM Addon knows: your recipes and when you usually play. Keep them to yourself if you like; change it any time in Options > Sharing." }
    list[#list + 1] = { key = "profile", icon = "Interface\\Icons\\INV_Misc_Note_01", title = "Your Profile",
        text = "A few basics guildmates see on your profile." }
    -- with NGM Peon: the Get Connected steps (UI/ConnectGuide.lua), the same
    -- as /ngm connect; after the tour it opens by itself while one's to do
    if ns.ConnectGuide and ns.ConnectGuide:Available() then
        list[#list + 1] = { key = "connect", icon = D.LOGO, full = true, title = "Get Connected",
            text = "Your guild uses NGM Peon on Discord. These steps put your game and Discord together. /ngm connect shows them any time." }
    end
    if ns.DB:IsGuildMaster() then
        list[#list + 1] = { key = "perms", icon = "Interface\\Icons\\INV_Crown_01", title = "Permissions (Guild Master)",
            text = "Choose which ranks may do each of these. \"Officers\" means the ranks the game marks Officer (Guild Control). You can change this any time in Options > Permissions." }
    end
    list[#list + 1] = { key = "done", icon = D.LOGO, full = true, title = "You're All Set",
        text = "Open the NGM Addon any time from the minimap button. Options has everything from this tour.\n\n"
            .. ("Is your guild on Discord? The NGM Addon can sync with " .. ns.GOLD .. "NGM Peon|r (ngmpeon.app) to keep your guild's Discord and the NGM Addon in step:\n")
            .. "- Discord roles that match your guild ranks\n"
            .. "- Events with sign-ups, listed in the NGM Addon too\n"
            .. "- Mains and alts, and who plays Tank, Healer or DPS\n"
            .. "- Discord names on guildmates' profiles\n"
            .. "- The Hall of Fame for the whole guild\n\n"
            .. (GRAY .. "Finish reloads the game to save your setup (and send it to NGM Peon with NGM Desktop).|r") }
    return list
end

------------------------------------------------------------------------
-- Window
------------------------------------------------------------------------
local function Check(parent, text, hint)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(26, 26)
    local label = cb.Text or cb.text
    if type(label) ~= "table" then
        label = cb:CreateFontString(nil, "OVERLAY", "NGMFontText")
        label:SetPoint("LEFT", cb, "RIGHT", 4, 1)
    end
    label:SetFontObject("NGMFontText")
    label:SetText(text)
    local h = parent:CreateFontString(nil, "OVERLAY", "NGMFontDimSmall")
    h:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -2)
    h:SetWidth(BODY_W - 34)
    h:SetJustifyH("LEFT")
    h:SetText(hint)
    cb.Hint = h
    return cb
end

local function Input(parent, label, maxLetters, width)
    local fs = parent:CreateFontString(nil, "OVERLAY", "NGMFontLabelSmall")
    fs:SetText(label)
    local eb = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    eb:SetSize(width, 22)
    eb:SetAutoFocus(false)
    eb:SetMaxLetters(maxLetters)
    eb:SetPoint("TOPLEFT", fs, "BOTTOMLEFT", 6, -2)
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    eb.Label = fs
    return eb
end

function WL:Build()
    local f = CreateFrame("Frame", "NootropicGMWelcome", UIParent, "BasicFrameTemplateWithInset")
    ns.Theme:Skin(f)
    W.CombatSafeClose(f)
    f:SetSize(WIDTH, HEIGHT)
    f:SetPoint("CENTER", 0, 40)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()
    tinsert(UISpecialFrames, f:GetName())
    ns.Gamepad:Register(f, "window")
    W.SetTitle(f, "Nootropic Guild Manager")
    -- closing it any way counts as done (it can always be reopened)
    f:SetScript("OnHide", function() WL:SaveProfile(); ns.DB:Settings().welcomeDone = true end)
    self.frame = f

    TAB_ICONS = ns.UI.DEFAULT_TAB_ICONS

    -- a gold-edged picture frame for each page's icon
    local pic = CreateFrame("Frame", nil, f, "BackdropTemplate")
    pic:SetSize(76, 76)
    pic:SetPoint("TOPLEFT", 22, -44)
    pic:SetBackdrop({ bgFile = W.WHITE, edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14,
        insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    ns.Theme:Fill(pic, ns.Theme.C.bg1)
    ns.Theme:EdgeColor(pic, ns.Theme.C.yellow)
    self.icon = pic:CreateTexture(nil, "ARTWORK")
    self.icon:SetPoint("TOPLEFT", 6, -6)
    self.icon:SetPoint("BOTTOMRIGHT", -6, 6)
    self.pic = pic

    self.title = f:CreateFontString(nil, "OVERLAY", "NGMFontTitle")
    self.title:SetPoint("TOPLEFT", pic, "TOPRIGHT", 18, -4)
    self.title:SetWidth(BODY_W)
    self.title:SetJustifyH("LEFT")

    self.text = f:CreateFontString(nil, "OVERLAY", "NGMFontText")
    self.text:SetPoint("TOPLEFT", self.title, "BOTTOMLEFT", 0, -10)
    self.text:SetWidth(BODY_W)
    self.text:SetJustifyH("LEFT")
    self.text:SetJustifyV("TOP")
    self.text:SetSpacing(3)

    -- page-specific controls live in their own frames below the text
    self.extras = {}
    self:BuildSharing(f)
    self:BuildProfile(f)
    self:BuildPerms(f)
    self:BuildConnect(f)

    -- footer
    self.back = W.Button(f, "Back", 90, 24, "alt")
    self.back:SetPoint("BOTTOMLEFT", 16, 14)
    self.back:SetScript("OnClick", function() WL:Go(WL.index - 1) end)
    self.next = W.Button(f, "Next", 110, 24)
    self.next:SetPoint("BOTTOMRIGHT", -16, 14)
    self.next:SetScript("OnClick", function()
        if WL.index >= #WL.pages then WL:Finish() else WL:Go(WL.index + 1) end
    end)
    self.skip = CreateFrame("Button", nil, f)
    self.skip:SetSize(90, 16)
    self.skip.Text = self.skip:CreateFontString(nil, "OVERLAY", "NGMFontDimSmall")
    self.skip.Text:SetPoint("CENTER")
    self.skip.Text:SetText("Skip the tour")
    self.skip:SetScript("OnClick", function() f:Hide() end)
    self.skip:SetScript("OnEnter", function(b) b.Text:SetTextColor(1, 1, 1) end)
    self.skip:SetScript("OnLeave", function(b) b.Text:SetTextColor(0.6, 0.6, 0.6) end)

    self.dots = {}
    self.dotBar = CreateFrame("Frame", nil, f)
    self.dotBar:SetSize(10, 10)
    self.dotBar:SetPoint("BOTTOM", 0, 34)
    -- "Skip the tour" centered under the page dots
    self.skip:SetPoint("TOP", self.dotBar, "BOTTOM", 0, -4)

    ns:On("GUILD_SETTINGS_CHANGED", function() if f:IsShown() then WL:RefreshPerms() end end)
end

-- Sharing page: the same switches as Options > Sharing
function WL:BuildSharing(f)
    local p = CreateFrame("Frame", nil, f)
    p:SetSize(BODY_W, 220)
    self.extras.sharing = p
    local rows = {
        { "recipes", "Share my recipes", "So guildmates can find you in Who Can Craft?. Shared when you open a profession window." },
        { "learn", "Learn when I usually play", "Shares a summary of the hours you usually play (this character), for Play Together and your profile." },
    }
    p.checks = {}
    local y = 0
    for _, r in ipairs(rows) do
        local cb = Check(p, r[2], r[3])
        cb:SetPoint("TOPLEFT", -4, y)
        cb:SetScript("OnClick", function(b)
            local on = b:GetChecked() and true or false
            if r[1] == "learn" then ns.Profile:SetLearn(on) else ns.Sharing:Set(r[1], on) end
        end)
        p.checks[r[1]] = cb
        y = y - 44
    end
end

-- Profile page: Discord, roles
function WL:BuildProfile(f)
    local p = CreateFrame("Frame", nil, f)
    p:SetSize(BODY_W, 220)
    self.extras.profile = p
    p.discord = Input(p, "Discord name", ns.Profile.DISCORD_MAX, 220)
    p.discord.Label:SetPoint("TOPLEFT", 0, 0)
    local rl = p:CreateFontString(nil, "OVERLAY", "NGMFontLabelSmall")
    rl:SetPoint("TOPLEFT", 0, -52)
    rl:SetText("Roles you play on this character")
    p.roles = {}
    local x = 0
    for _, r in ipairs(D.ROLES) do
        local cb = CreateFrame("CheckButton", nil, p, "UICheckButtonTemplate")
        cb:SetSize(26, 26)
        cb:SetPoint("TOPLEFT", x - 4, -68)
        local label = cb.Text or cb.text
        if type(label) ~= "table" then
            label = cb:CreateFontString(nil, "OVERLAY", "NGMFontText")
            label:SetPoint("LEFT", cb, "RIGHT", 4, 1)
        end
        label:SetFontObject("NGMFontText")
        label:SetText(("|T%s:16|t %s"):format(r.icon, r.label))
        cb.key = r.key
        cb:SetScript("OnClick", function() WL:SaveRoles() end)
        p.roles[#p.roles + 1] = cb
        x = x + 130
    end
    p.locked = p:CreateFontString(nil, "OVERLAY", "NGMFontDimSmall")
    p.locked:SetPoint("TOPLEFT", 0, -104)
    p.locked:SetWidth(BODY_W)
    p.locked:SetJustifyH("LEFT")
end

-- Guild Master page: one row per permission, grouped as in Options, in a
-- scroll box between the text and the footer (there are more rows than fit)
local PERM_ROW, PERM_GROUP = 30, 24
function WL:BuildPerms(f)
    local p = W.TryCreate("ScrollFrame", "NootropicGMWelcomePerms", f, "ScrollFrameTemplate", "UIPanelScrollFrameTemplate")
    p:EnableMouseWheel(true)
    self.extras.perms = p
    local content = CreateFrame("Frame", nil, p)
    p:SetScrollChild(content)
    p.rows = {}
    local w = BODY_W - 26 -- room for the scroll bar
    local y, group = 0, nil
    for _, perm in ipairs(ns.DB.PERMS) do
        if perm.group ~= group then
            group = perm.group
            if y < 0 then y = y - 6 end
            local g = content:CreateFontString(nil, "OVERLAY", "NGMFontLabelSmall")
            g:SetPoint("TOPLEFT", 0, y - 4)
            g:SetText(ns.Theme.Upper(group))
            y = y - PERM_GROUP
        end
        local label = content:CreateFontString(nil, "OVERLAY", "NGMFontText")
        label:SetPoint("TOPLEFT", 0, y - 4)
        label:SetWidth(w - 216)
        label:SetJustifyH("LEFT")
        label:SetText(perm.label)
        local btn = W.Button(content, "", 206, 22)
        btn:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, y)
        btn:SetScript("OnClick", function(b) ns.Options:PermMenu(b, perm.key) end)
        W.Tooltip(btn, perm.label, perm.hint)
        p.rows[#p.rows + 1] = { key = perm.key, btn = btn }
        y = y - math.max(PERM_ROW, math.ceil(label:GetStringHeight()) + 10)
    end
    content:SetSize(w, -y)
end

-- Get Connected page: one row per step (title, Done / To do, what to do, a button)
function WL:BuildConnect(f)
    local p = CreateFrame("Frame", nil, f)
    p:SetSize(BODY_W, 220)
    p.rows = {}
    self.extras.connect = p
end

local CONNECT_STATE = { done = "|cff6cbf5aDone|r", todo = "|cfffe8019To do|r", unknown = GRAY .. "Not seen yet|r" }

function WL:RefreshConnect()
    local p = self.extras.connect
    local y = 0
    local steps = ns.ConnectGuide:Steps()
    for i, s in ipairs(steps) do
        local r = p.rows[i]
        if not r then
            r = CreateFrame("Frame", nil, p)
            r.Title = r:CreateFontString(nil, "OVERLAY", "NGMFontLabelSmall")
            r.Title:SetPoint("TOPLEFT", 0, 0)
            r.State = r:CreateFontString(nil, "OVERLAY", "NGMFontLabelSmall")
            r.State:SetPoint("TOPRIGHT", 0, 0)
            r.Text = r:CreateFontString(nil, "OVERLAY", "NGMFontTextSmall")
            r.Text:SetPoint("TOPLEFT", r.Title, "BOTTOMLEFT", 0, -3)
            r.Text:SetJustifyH("LEFT")
            r.Button = W.Button(r, "", 130, 22)
            p.rows[i] = r
        end
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 0, y)
        r:SetWidth(BODY_W)
        r.Title:SetText(("%d. %s"):format(i, s.title))
        r.State:SetText(CONNECT_STATE[s.state] or "")
        r.Text:SetWidth(BODY_W)
        r.Text:SetText(s.text)
        local h = r.Title:GetStringHeight() + 3 + r.Text:GetStringHeight()
        r.Button:SetShown(s.button ~= nil)
        if s.button then
            r.Button:SetText(s.button.label)
            r.Button:SetScript("OnClick", s.button.fn)
            r.Button:ClearAllPoints()
            r.Button:SetPoint("TOPLEFT", r.Text, "BOTTOMLEFT", 0, -5)
            h = h + 28
        end
        r:SetHeight(h)
        r:Show()
        y = y - h - 10
    end
    for i = #steps + 1, #p.rows do p.rows[i]:Hide() end
    p:SetHeight(-y)
end

function WL:RefreshPerms()
    for _, row in ipairs(self.extras.perms.rows) do row.btn:SetText(ns.DB:PermText(row.key)) end
end

function WL:RefreshSharing()
    local c = self.extras.sharing.checks
    c.recipes:SetChecked(ns.Sharing:Get("recipes"))
    c.learn:SetChecked(ns.Profile:LearnEnabled())
end

function WL:RefreshProfile()
    local p = self.extras.profile
    local me = ns.PlayerFullName()
    local canContact = ns.DB:Guild() and ns.Profile:CanEditContact(me)
    local canRoles = ns.DB:Guild() and ns.Sync:CanWrite("RL:" .. me)
    local discord = ns.Profile:Contact(me)
    local linked = ns.DB:Guild() and ns.Profile:LinkedToPeon(me)
    -- linked to NGM Peon: shown as @username, as guildmates see it
    p.discord:SetText(discord and (linked and ns.Profile.DiscordLabel(discord) or discord) or "")
    p.discord:SetEnabled(canContact and true or false)
    local m = ns.DB:GetMember(me)
    local have = {}
    for k in ((m and m.roles) or ""):gmatch("[^,]+") do have[k] = true end
    for _, cb in ipairs(p.roles) do
        cb:SetChecked(have[cb.key] or false)
        cb:SetEnabled(canRoles and true or false)
    end
    -- one line per fact, each only as true as it is for you
    local lines = {}
    if not IsInGuild() then
        lines[1] = "Join a guild to fill these in: they're shared with your guild."
    else
        if linked and discord then
            lines[#lines + 1] = "Discord name: set by NGM Peon from your linked Discord account, and kept up to date by it: if you change your Discord username, it changes here too. It can't be edited in game."
        elseif linked then
            lines[#lines + 1] = "Discord name: you're linked to NGM Peon, so it comes from your Discord account (your @username). It shows here with NGM Peon's next news and stays up to date by itself."
        elseif not canContact then
            lines[#lines + 1] = "Discord name: your rank can't change it (the Guild Master's Permissions). An officer can."
        end
        if not canRoles then
            lines[#lines + 1] = "Roles: your rank can't change them (the Guild Master's Permissions). An officer can."
        end
        if canContact or canRoles then
            lines[#lines + 1] = GRAY .. "Optional. Saved when you move on; change them later with your profile's Edit button.|r"
        end
    end
    p.locked:SetText(table.concat(lines, "\n"))
end

function WL:SaveProfile()
    local p = self.extras and self.extras.profile
    if not (p and IsInGuild() and ns.DB:Guild()) then return end
    local me = ns.PlayerFullName()
    if ns.Profile:CanEditContact(me) then
        local d = ns.Profile:Contact(me)
        local nd = ns.Trim(p.discord:GetText() or "")
        if nd ~= (d or "") then ns.Profile:SetContact(me, nd) end
    end
end

function WL:SaveRoles()
    local me = ns.PlayerFullName()
    if not (ns.DB:Guild() and ns.Sync:CanWrite("RL:" .. me)) then return end
    local set = {}
    for _, cb in ipairs(self.extras.profile.roles) do
        if cb:GetChecked() then set[cb.key] = true end
    end
    ns.DB:SetRoles(me, set)
end

------------------------------------------------------------------------
-- Navigation
------------------------------------------------------------------------
function WL:Go(i)
    if self.extras.profile:IsShown() then self:SaveProfile() end
    i = math.max(1, math.min(#self.pages, i))
    self.index = i
    local page = self.pages[i]
    self.icon:SetTexture(page.icon or D.LOGO)
    if page.full then self.icon:SetTexCoord(0, 1, 0, 1) else self.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93) end
    self.title:SetText(page.title)
    self.text:SetText(page.text)
    for key, frame in pairs(self.extras) do frame:SetShown(key == page.key) end
    local extra = self.extras[page.key]
    if extra then
        extra:ClearAllPoints()
        extra:SetPoint("TOPLEFT", self.text, "BOTTOMLEFT", 0, -16)
        if page.key == "perms" then
            extra:SetPoint("BOTTOMRIGHT", self.frame, "BOTTOMRIGHT", -40, 52)
            if extra.SetVerticalScroll then extra:SetVerticalScroll(0) end
        end
        if page.key == "sharing" then self:RefreshSharing()
        elseif page.key == "profile" then self:RefreshProfile()
        elseif page.key == "perms" then self:RefreshPerms()
        elseif page.key == "connect" then self:RefreshConnect() end
    end
    self.back:SetShown(i > 1)
    self.next:SetText(i == #self.pages and "Finish" or (i == 1 and "Start the Tour" or "Next"))
    self.skip:SetShown(i < #self.pages)
    -- page dots
    for n = 1, #self.pages do
        local dot = self.dots[n]
        if not dot then
            dot = self.dotBar:CreateTexture(nil, "ARTWORK")
            dot:SetSize(8, 8)
            dot:SetTexture("Interface\\Common\\Indicator-Gray")
            self.dots[n] = dot
        end
        dot:ClearAllPoints()
        dot:SetPoint("CENTER", self.dotBar, "CENTER", (n - (#self.pages + 1) / 2) * 14, 0)
        dot:SetTexture(n == i and "Interface\\Common\\Indicator-Yellow" or "Interface\\Common\\Indicator-Gray")
        dot:Show()
    end
    for n = #self.pages + 1, #self.dots do self.dots[n]:Hide() end
end

-- Finish: everything is saved, then the game reloads, which writes it to
-- disk (so nothing set up here is lost) and NGM Desktop, if installed, sends
-- it to NGM Peon right away. Skip and the close button don't reload.
-- The reload runs straight from the click, as the main window's Reload and
-- Sync does: hiding the window first (its OnHide, the gamepad hooks) left
-- the game refusing it (3.2.2-test6, /ngm bug: blocked). So save first,
-- reload, and only close the window if it didn't.
function WL:Finish()
    self:SaveProfile()
    ns.DB:Settings().welcomeDone = true
    if not (InCombatLockdown and InCombatLockdown()) then
        if ns.DiscordCode and ns.DiscordCode:DesktopInstalled() then
            ns.DiscordCode:ReloadAndSync()
        else
            ns:Print("Reloading to save your setup.")
            local reload = (C_UI and C_UI.Reload) or ReloadUI
            if reload then pcall(reload) end
        end
    end
    -- still here: in combat, or the game didn't reload
    self.frame:Hide()
    ns:Print("Saved. Type |cffffffff/reload|r " .. ((InCombatLockdown and InCombatLockdown()) and "after the fight " or "") .. "to send it on.")
end

function WL:Open()
    if not self.frame then self:Build() end
    self.pages = Pages()
    self.frame:Show()
    self:Go(1)
end

-- First launch (and once for everyone updating to 2.5.0).
function WL:Init()
    if ns.DB:Settings().welcomeDone then return end
    C_Timer.After(8, function()
        if ns.DB:Settings().welcomeDone then return end
        if InCombatLockdown() then
            ns:RegisterEvent("PLAYER_REGEN_ENABLED", function()
                if not ns.DB:Settings().welcomeDone and not (WL.frame and WL.frame:IsShown()) then WL:Open() end
            end)
            return
        end
        WL:Open()
    end)
end
