-- Test: guild bank scan (3.6.13): the game doesn't know the tabs when the bank opens
-- (GetNumGuildBankTabs answers 0), yet every tab is still read.
-- Run with tests/run.sh (it passes the repo root as arg[1]).
local ROOT = arg[1]
local ns, events, timers, printed = {}, {}, {}, {}
-- like Core.lua: every handler is called with the event's name first
local handlers = {}
function ns:RegisterEvent(e, fn) handlers[e] = handlers[e] or {} table.insert(handlers[e], fn) events[e] = function(...) for _, f in ipairs(handlers[e]) do f(e, ...) end end end
function ns.Debounce(_, _, fn) fn() end
Enum = { PlayerInteractionType = { Banker = 8, GuildBanker = 10 } }
function ns:Fire() end
function ns:Print(s) printed[#printed + 1] = s end
ns.DB = {}
function ns.DB:Now() return 1000 end
C_Timer = { After = function(d, fn) timers[#timers + 1] = fn end }
local function runTimers() local t = timers timers = {} for _, fn in ipairs(t) do fn() end end

-- the game's guild bank
local known, current, queried = 0, 1, {}
local stock = { [1] = { [1] = 2589 }, [2] = { [5] = 14047 }, [3] = {} }
GetNumGuildBankTabs = function() return known end
GetGuildBankTabInfo = function(tab) return "Tab" .. tab, "icon", true end
QueryGuildBankTab = function(tab) queried[#queried + 1] = tab end
GetCurrentGuildBankTab = function() return current end
GetGuildBankItemLink = function(tab, slot) local id = stock[tab] and stock[tab][slot] return id and ("|Hitem:" .. id .. ":|h") end
GetGuildBankItemInfo = function() return "icon", 3 end
GetGuildBankMoney = function() return 500 end
GetGuildInfo = function() return "Home" end
local open = false
ns.BankFame = { IsOpen = function() return open end }

assert(loadfile(ROOT .. "/Services/BankScan.lua"))("NGM", ns)
local SC = ns.BankScan
local function check(name, got, want) print(("%-62s %s"):format(name, got == want and "ok" or ("FAIL (got " .. tostring(got) .. ")"))) assert(got == want) end

-- opens with no tabs known yet: nothing to ask for
open = true
events.GUILDBANKFRAME_OPENED()
check("no tabs known at open: nothing asked", #queried, 0)
-- the game answers the tab it shows anyway: read it
events.GUILDBANKBAGSLOTS_CHANGED()
check("the shown tab is read though never asked for", SC.found.g1 and SC.found.g1.items[2589], 3)
-- the tab list arrives: the rest are asked for
known = 3
events.GUILDBANK_UPDATE_TABS()
check("tabs asked for once known", #queried, 2)
current = 2
events.GUILDBANKBAGSLOTS_CHANGED()
check("tab 2 read", SC.found.g2 and SC.found.g2.items[14047], 3)
-- an empty tab is read once the player clicks it
current = 3
events.GUILDBANKBAGSLOTS_CHANGED()
check("an empty tab, shown, is read empty", SC.found.g3 and next(SC.found.g3.items), nil)
check("and kept", SC.found.g3 ~= nil, true)

-- the retry: tabs become known a moment after the open, with no tab-list event
SC.found, queried, known = {}, {}, 0
events.GUILDBANKFRAME_OPENED()
known = 2
runTimers()
check("a retry asks once the tabs are known", #queried, 2)
-- closed: a slot answer for a tab nobody asked for is left alone
SC.found, open, current = {}, false, 1
SC:OnGuildBankOpened() -- pending reset, but known = 2 asks again
SC.found = {}
known = 0 SC:OnGuildBankOpened()
events.GUILDBANKBAGSLOTS_CHANGED()
check("bank closed and nothing asked: not read", SC.found.g1, nil)

-- the personal bank: the game's slots, container -1 and one bank bag
local slots, held = { [-1] = 0, [6] = 0 }, {}
C_Container = {
    GetContainerNumSlots = function(bag) return slots[bag] or 0 end,
    GetContainerItemInfo = function(bag, slot) local id = held[bag] and held[bag][slot] return id and { itemID = id, stackCount = 2 } end,
}
NUM_BAG_SLOTS, NUM_BANKBAGSLOTS = 4, 7
SC:ScanBank()
check("bank closed: not read", SC.found.bank, nil)
-- opened by the interaction manager only (the event name comes first)
events.PLAYER_INTERACTION_MANAGER_FRAME_SHOW(10)
check("the guild banker is not the bank", SC.bankOpen, false)
events.PLAYER_INTERACTION_MANAGER_FRAME_SHOW(8)
check("the interaction manager opens the bank", SC.bankOpen, true)
runTimers()
check("bank slots not there yet: nothing kept", SC.found.bank, nil)
check("and counted as too early", SC.bk.early, 2)
slots[-1], slots[6], held = 28, 4, { [-1] = { [3] = 777 }, [6] = { [1] = 888 } }
events.PLAYERBANKSLOTS_CHANGED()
check("the bank arrives: read", SC.found.bank and SC.found.bank.items[777], 2)
check("bank bags too", SC.found.bank.items[888], 2)
held[-1][5] = 999
events.BAG_UPDATE_DELAYED()
check("a change while open is read", SC.found.bank.items[999], 2)
events.PLAYER_INTERACTION_MANAGER_FRAME_HIDE(8)
held[-1][6] = 111
events.PLAYERBANKSLOTS_CHANGED()
check("closed: changes no longer read", SC.found.bank.items[111], nil)

SC:Report()
check("/ngm bankscan names the guild bank side", printed[#printed]:find("^guild bank: opened") ~= nil and printed[#printed - 1]:find("^bank: opened") ~= nil, true)
print("OK")
