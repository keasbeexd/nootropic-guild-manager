# Rank tools (NGM Addon 3.5)

Goal: one place to change many members' ranks at once, and keep alts on the
guild's alt ranks without anyone tracking them by hand. Like GRM's macro
tool, but every change is still a click: the NGM Addon never changes a
rank, kicks or bans on its own.

## What the game gives us (WoW: Forever UI source, branch `forever`, and test builds)

- **Changing ranks and kicking directly is forbidden to addons.**
  `C_GuildInfo.SetGuildRankOrder` (what Blizzard's own roster menu calls)
  was refused as forbidden in 3.5.0-test4, from a typed command and from a
  timer alike. `Promote`, `Demote` and `Uninvite` are the game's **secure
  slash commands** (`/gpromote`, `/gdemote`, `/gremove`), registered with
  `SlashCommandUtil.CheckAddSecureSlashCommand`, so addon code can't call
  them either.
- **What works: a secure macro button the player clicks**, as GRM's
  "macros": a `SecureActionButtonTemplate` button with `type = "macro"` and
  `macrotext` holding the lines (`/gdemote Brindle Oak`), set outside combat.
  Each click runs its lines (`C_Macro.RunMacroText`). Each `/gpromote` or
  `/gdemote` moves someone one rank, so "set to rank X" is that many lines.
  The slash words come from the game's own (localized) `SLASH_GUILD_*1`.
- `C_GuildInfo.GetGuildRankOrder(guid)` (reading ranks), `CanGuildPromote()`,
  `CanGuildDemote()`, `CanGuildRemove()` and `GuildControlGetRankFlags`: what
  your rank may do. Nobody can move anyone to or above their own rank.
- **Tested:** one click runs several lines (test5), up to **255 characters**
  of macro text (test6: 12 of 14 lines ran, 245 characters; the 13th would
  pass 255). The server took 12 rank changes from one click without
  refusing any. So Apply sends **10 lines per click** (one rank step each),
  fewer when long names would pass 255 bytes, and says how many are left.
- **One step per member per click** (test10): several `/gpromote` for the
  same person in one click lost a step (Trial, Member, Member: two landed on
  the same old rank). A click carries at most one line per member, and Apply
  waits 1.5 seconds between clicks so each step lands first.

## Who

- A new Permissions row, **Use the rank tools** (`GS:perm_ranktools`, group
  Members, default: only the Guild Master), on the NGM Addon's Permissions
  page and NGM Peon's Permissions tab (one list each side, mirrored). The
  game's own rank settings still apply on top: nobody can move anyone to or
  above their own rank, or kick without the game's permission.

## Auto-rank rules (one list, in game and on NGM Peon)

NGM Peon already has auto-ranks (Guild settings > Ranks: rules, "suggest
demotions" after quiet days, an officer channel for its suggestions). They
become one list shared with the game: edited in either place, the same
rules, and Rank Tools applies their suggestions with a click. Kinds:

- **Members:** "Rank A -> Rank B when" any of: days in the guild, level,
  Social Butterfly hours (last 30 days), linked to NGM Peon (today's rules).
- **Alts:** "Alts whose main is on Rank A to Rank B -> Rank X"
  (the two ranks go in either order; the saved rule reads highest rank
  first, as on NGM Peon), e.g. "alts of mains on Raider to Veteran ->
  Alt", "alts of mains on Guild Master to Officer -> Officer Alt" (the real rank names). This replaces separate alt
  rank settings. Which characters are alts comes from main/alt links; with
  NGM Peon, links between characters of one Battle.net account are verified
  and false links corrected (as since 3.0).
- **Quiet:** the existing "suggest demotions after N quiet days" stays a
  notice, with no target rank (user, 2026-12-01): the same line NGM Peon posts
  in the officer channel, "▼ Clifton Umbra (Trial) hasn't been active in game
  or on Discord for 14 days.", also shows in Rank Tools' **Notices**.

Who edits the rules (user, 2026-12-11, 3.6.8): **the Guild Master only**, on
both sides: the rules, **Suggest changes from the rules** and the quiet days.
Before 3.6.8 it was whoever the Use the rank tools row allowed; that row now
only decides who sees the suggestions and uses Rank Tools. When Suggest
changes is on, every copy whose rank has the row is told in game ("Rank
Tools: 3 members the auto-rank rules would move", once per change, at most
every 10 minutes), and NGM Peon posts the same to its officer channel.

Without NGM Peon (user, 2026-12-01): the rules work in game on their own,
with the conditions the game knows; Social Butterfly hours and "linked"
are only offered with NGM Peon.

Where they're worked out:

- **In game,** from what the game knows: days in the guild (join dates),
  level, mains and alts, last online.
- **NGM Peon** adds what only it knows (Social Butterfly hours, linked or
  not, Discord activity) and keeps posting its suggestions to the officer
  channel; its code tells the game which members meet those conditions, so
  the game's list matches the dashboard's.

## The window

**Rank Tools**, opened from the Find tab (for those the row allows) and
`/ngm ranktools` (not `/ngm ranks`: that's NGM Peon's Discord command).
While Suggest changes from the rules is on and the rules have suggestions
waiting, a pulsing red **!!!** shows just left of the Rank Tools button (for those the row
allows); it goes away once the roster shows the changes made.

1. **Suggestions:** everyone an auto-rank rule moves, each line "Brindle Oak:
   Member -> Alt (alts of Veteran to Raider)", ticked: what's ticked is what
   **Apply** does (no separate step), 10 lines a click. Members just changed
   are held back for a minute (or until the roster shows their new rank), so
   a quick second click can't move them twice.
2. **Notices:** quiet members, as NGM Peon words them ("▼ Clifton Umbra
   (Trial) hasn't been active in game or on Discord for 14 days."), with no
   target: officers decide, using Selected members if they act.
3. **Selected members:** set **any** rank below your own for many at once,
   not only the rules' ones. While Rank Tools is open, every Find row has a
   **tick box** at its left (only for members below your rank; the columns
   move over to make room); ticking adds them here at once, and **Tick All
   on Find** ticks everyone Find shows (search and filter there first:
   rank, level, last online, `is:alt`, `main:`...). Then **Set Rank to ...**,
   **Kick** or **Ban** (3.2's ban list: bans the person, main and alts, then
   lines up kicking those in the guild).
4. **Keep as is:** a character the rules skip (a raid-ready alt kept on a
   raider rank, say). Shared with the guild, like other officer data.
5. **From the right-click menu** (3.5.4, `UI/MemberMenu.lua`): Find, the
   Audit and the game's guild roster share one menu. Its **Rank** entries
   (promote, demote, set rank, remove) open Rank Tools with that member
   ticked and the change filled in (`RankToolsView:OpenFor`); Apply is
   still the click. Keep as is is set from the menu at once.

Every change shows in Audit and the roster log as today (the game reports
rank changes and kicks); the officer log notes "by the rank tools, <who>".

## Safety

- Always a preview, always a click. Kicks and bans ask again with the
  number of people.
- Stops at the first refused change and says why.
- Never in combat; stops if combat or a restriction starts midway.
- Nothing automatic, ever, including on login or a timer started without a
  click. NGM Peon only ever suggests.

## NGM Peon

- **Mirrors:** the **Use the rank tools** row; the auto-rank rules and
  settings, edited on the dashboard or in game, in step both ways.
- **The ranks themselves** reach NGM Peon with its roster sync (every 6
  hours, or Sync now), and rank roles follow as today.

## Steps

1. Test builds (done): SetGuildRankOrder is forbidden (test4); one click of
   a secure macro button runs several lines (test5), up to 255 characters
   (test6).
2. The row (done, both sides). The auto-rank rules shared both ways (the
   Alts kind added on NGM Peon; a rules editor in game), Keep as is records.
3. The window: Suggestions, then Selected members (any rank, kick, ban).
4. Tests, docs (README, PERMISSIONS.md), test zip for an in-game check.
