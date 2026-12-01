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
  refusing any. So Apply packs as many lines as fit in 255 bytes per click
  (about 12 one-step changes) and says how many are left ("Apply: 18 left").

## Who

- A new Permissions row, **Use the rank tools** (`GS:perm_ranktools`, group
  Members, default: only the Guild Master), on the NGM Addon's Permissions
  page **and** NGM Peon's Permissions tab, as every row is (one list each
  side: `ns.DB.PERMS` and ngm-hub `src/permissions.ts` `PERMS`). The game's
  own rank settings still apply on top: someone allowed here but whose rank
  can't promote or remove simply can't do those.
- Officers and below only ever see members below their own rank.

## Alt ranks

Set by the Guild Master only, in two places that mirror each other: Options >
Permissions in game (under the rank tools row) and NGM Peon's Permissions
tab, a small "Alt ranks" part with the two pickers:

- **Alt rank:** the rank alts should have (or "not used").
- **Officer alt rank:** the rank for alts of officers (or "same as Alt rank").
  An officer is a main whose rank has the game's Officer setting, the same
  rule the NGM Addon uses everywhere.

Kept as guild rules like the permissions: `GS:rank_alt` and
`GS:rank_offalt` (a rank number, "" not used / same), written only by the
Guild Master (in game, or on the dashboard as the Guild Master), part of the
Guild Info fingerprint like every other rule, and travelling both ways
exactly as the permission rows do: up with the Guild Master's update
(NGM2 `R` lines; NGM Peon's parser takes `GS:rank_*` alongside
`perm/feat/lock`), down with NGM Peon's code (written as the Guild Master).
Changed on either side, newest wins.

Which characters are alts comes from main/alt links (`M` records). With NGM
Peon, links between characters on the same Battle.net account are verified
and a false link is corrected (as since 3.0), so the guild doesn't have to
trust hand-made links.

The tools list every alt not on its alt rank, and every character on an
alt rank that isn't an alt any more (unlinked, or now a main), with the
rank each should get. Nothing changes until someone clicks.

## The window

**Rank Tools**, opened from the Find tab (a button for those the row
allows) and `/ngm ranktools` (not `/ngm ranks`: that's NGM Peon's Discord command):

1. **Alts:** the list above, each line "Brindle Oak: Member -> Alt", ticked.
   **Apply** changes the ticked ones.
2. **Selected members:** while Rank Tools is open, Find gets a tick column
   (it has none today); tick members (Find's filters help:
   rank, level, last online, `is:alt`, `main:`...), then in Rank Tools pick
   **Set rank to ...**, **Kick** or **Ban** (3.2's ban list: bans the
   person, main and alts, then kicks those in the guild). A preview lists
   exactly who and what before **Apply**.
3. **Keep as is:** a character can be marked so the alt rules skip it (a
   raid-ready alt kept on a raider rank, say). Shared with the guild, like
   other officer data, and shown in the list.

Every change shows in Audit and the roster log as today (the game reports
rank changes and kicks); the officer log notes "by the rank tools, <who>".

## Safety

- Always a preview, always a click. Kicks and bans ask again with the
  number of people.
- Stops at the first refused change and says why (rank too high, the game
  restricted it, not allowed).
- Never in combat; stops if combat or a restriction starts midway.
- Nothing automatic, ever, including on login or a timer started without
  a click.

## NGM Peon

- **Mirrors the settings:** the **Use the rank tools** row and the **Alt
  ranks** pickers on its Permissions tab (Guild Master edits, managers view),
  in step with the game both ways (above).
- **The ranks themselves** reach NGM Peon with its roster sync (every 6
  hours, or Sync now), and rank roles follow as today.
- Not in 3.5: listing "alts not on the alt rank" on the dashboard.

## Steps

1. Test builds (done): SetGuildRankOrder is forbidden (test4); one click
   of a secure macro button runs several lines (test5), up to 255
   characters (test6).
2. Permissions row and the two alt rank settings, in game and on NGM Peon
   (both lists, the parser, the dashboard's Permissions tab); Keep as is
   records.
3. The window: Alts section, then Selected members (set rank, kick, ban).
4. Tests, docs (README, PERMISSIONS.md), test zip for an in-game check.
