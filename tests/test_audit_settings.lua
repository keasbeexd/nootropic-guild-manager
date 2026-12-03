-- Test: the Audit's lines for guild settings (Services/Audit.lua): Hall of
-- Fame cards, features, the Hall of Fame's requirement and the message locks
-- read as words, not record keys (3.5.4).
-- Run with tests/run.sh (it passes the repo root as arg[1]).
local ROOT = arg[1]
local ns = { ShortName = function(n) return n end }
ns.DB = { PermDef = function() return nil end,
  FEATURES = { { key = "recruit", label = "Recruiting" } } }
ns.HallOfFame = { STATS = { { key = "fish", label = "Fish caught" } } }
assert(loadfile(ROOT .. "/Services/Audit.lua"))("NGM", ns)
local AU = ns.Audit
local function D(ref, new) return AU:Describe({ typ = "GS", ref = ref, old = "", new = new }) end

assert(D("feat_card_fish", "0") == 'Hall of Fame card "Fish caught" turned off', D("feat_card_fish", "0"))
assert(D("feat_card_fish", "") == 'Hall of Fame card "Fish caught" turned on')
assert(D("feat_recruit", "0") == '"Recruiting" turned off for the guild')
assert(D("feat_recruit", "") == '"Recruiting" turned on for the guild')
assert(D("lock_famelink", "1") == "Hall of Fame: linking required")
assert(D("lock_fameaddon", "") == "Hall of Fame: NGM Addon no longer required")
assert(D("lock_rmsg", "1") == "Everyone uses the guild's recruitment messages: on")
assert(D("lock_imsg", "") == "Everyone uses the guild's install reminder text: off")
assert(D("officers", "1") == "Guild setting changed: officers")
print("OK")
