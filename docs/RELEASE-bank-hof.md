# Bank Hall of Fame (NGM Addon and NGM Peon)

Design for sign-off. Asked for in issue #122 (Guild Bank Logging), decided
with the Guild Master on 2026-12-09, after 3.6 shipped. Ships as 3.6.2, a small release after 3.6.1.

## What it is

Two new Hall of Fame leaderboards:

| Card | Counts |
|---|---|
| Gold donated | copper deposited into the guild bank, shown as gold |
| Items donated | a raw count of items deposited (a stack of 20 is 20), no value weighting |

They work like every other card: all time, this month and last month; a
person's main and alts add up; officers can leave someone out; the Guild
Master has an on/off switch per card (`GS:feat_card_<card>`, Options and the
Permissions tab on NGM Peon); NGM Peon shows and posts them the same as in game.
The two cards also need the Guild Bank setting (`GS:bank_on`): with the bank off
they are hidden even if their switch is on, and return when it is turned on.

Not in scope: withdrawals are never subtracted, gold requests do not exist,
and nothing here changes the 3.6 bank (items only for requests).

## Where the numbers come from (checked on the `forever` branch of Gethe/wow-ui-source)

Blizzard's own Guild Bank window on Forever reads two logs, so both exist
there:

- Gold: `QueryGuildBankLog(MAX_GUILDBANK_TABS + 1)`, then
  `GetNumGuildBankMoneyTransactions()` and `GetGuildBankMoneyTransaction(i)`
  returning `type, name, amount, year, month, day, hour`. Event
  `GUILDBANKLOG_UPDATE`. Only `type == "deposit"` counts (the other types are
  withdraw, repair, withdrawForTab, buyTab, depositSummary, buyRename,
  refundRename).
- Items: per tab, `QueryGuildBankLog(tab)`, then `GetNumGuildBankTransactions(tab)`
  and `GetGuildBankTransaction(tab, i)` returning
  `type, name, itemLink, count, tab1, tab2, year, month, day, hour`. Only
  `type == "deposit"` counts (withdraw and move do not).

What the logs do not give us, and how the design copes:

1. **No entry IDs, and times are "ago" offsets** (year, month, day, hour
   before now), not timestamps. Two scans overlap, so an entry must not be
   counted twice. Plan: each copy keeps the last log it read per log (per
   tab for items). A new read is lined up against it by sequence (the newest
   end of the old list found inside the new list) and only the entries after
   that point are new. Identical back-to-back deposits stay distinct because
   the match is by sequence, not by set.
2. **The log is a short window** (how many entries it holds on Forever is not
   verified; measure in game). Deposits that scroll out before anyone opens
   the bank are lost, so these boards undercount in a guild that rarely
   opens it. The tab says so ("counted when an officer opens the guild
   bank") instead of pretending to be exact.
3. **Only someone who can see the log reads it** (Blizzard's own rank
   permission for the log tabs). Every copy that opens the bank with access
   reads it; nothing is scanned in the background.
4. **A month needs a date.** The event's month comes from now minus the
   offset (hour precision), then the guild's month (`HF.Month`) puts it in
   this or last month. Hour precision can misplace an event at the exact
   month turn; acceptable, noted.

Names in the log are character names; the board maps them to the roster and
adds a person's characters together, as the other cards do.

## Sharing

Same rule as the Hall of Fame numbers: numbers in a period only ever go up,
and copies merge by taking the higher number per person, so officers who saw
different parts of the log converge and nobody can lower a total. Record
shape (names settled in the build, in `Core/Records.lua`):

| Key | Value | Written by |
|---|---|---|
| `BH:<member>` | `1;<month>;<donor>~<g all>,<g this>,<g last>,<i all>,<i this>,<i last>/...` (base 36, capped at 3500 bytes, biggest donors kept) | one per copy that read the log; boards take the higher number per donor |

3.6.5: the totals are counted from a kept log. Each copy keeps every entry it reads (all kinds, money and item tabs; time estimated from the game's "hours ago"), and shares them as `BL:<member>` = `1;<hours>,<kind>,<tab>,<who>,<item>,<count>/...` (base 36, newest first, capped at 3500 bytes; kind d deposit, w withdraw, m move, r repair, f withdrawn for a tab, b tab bought; tab 0 is the money log). Copies merge entries one to one when kind, tab, person, item and count match within two hours. Totals = the 3.6.4 tally (kept as the base; the first read after updating is marked old so it isn't counted twice) plus the kept deposits; entries older than the Audit's retention fold into the tally. The Audit's **Guild bank log** filter lists them.

Own sync lane is not needed (selfOnly, low lane). The hub reads it from the update code (BH is in the bank list) and fills the cards for Peon guilds.
The cards are added to `HF.STATS` as computed cards, so the switches, the
Hall of Fame tab, the posts and Options pick them up like any other card.

## NGM Peon

Peon is read-only for the bank, and the addon is the only source of these
numbers, so the hub reads the `BH:` records through the bridge and adds the
two cards to its own boards (dashboard, Hall of Fame posts in Discord, champion
titles if enabled). Guilds with Peon use `HB:` boards made by the hub, so
the hub must include these cards or Peon guilds would see them in the dashboard
but not in game. The hub deploys first, as for 3.6. The switches are on both
sides.

## Decided on 2026-12-09

1. **On by default**, like the other cards; the Guild Master can switch each off.
2. **Champion titles: yes.** Each card's monthly leader wins a title and adds to Most Champion Wins, like the others.
3. **Items from any tab** count.
4. **A small release (3.6.2).**

## Order of work

1. Log reader and the sequence matching, with tests (feed fake logs: overlap,
   repeats, a log that scrolled past, month turn).
2. `BH:` records and merge, the two cards, the Options and Permissions switch,
   the Hall of Fame tab.
3. Hub: read `BH:`, add the cards to boards, dashboard and posts, tests.
4. In-game checks: log window size, hour offsets, a second officer scanning.
5. Docs in all three repos, same PR (README, CHANGELOG, docs, site text).
