# NGM 3.5.4 (NGM Addon 3.5.4 and NGM Peon)

What ships and how it works on both sides. Signed off 2026-12-02 (the user
chose 3.5.4 over 3.6: new pieces of existing features, nothing brand new).

Ships together:

1. Hall of Fame requirement (Guild Master setting)
2. Hall of Fame cards on/off (Guild Master setting)
3. Audit: profile without leaving Audit, plus the right-click menu
4. One right-click menu everywhere (Find, Audit, the game's guild roster)
5. NGM Peon: connection checklist on My settings
6. Hall of Fame: every card's guild total (already built, branch `marc/3.5.4`)
7. Docs look-through of all three repos
8. Announce Champions, one line per category (PR #116, merged)

Rule kept from 3.2: every Guild Master setting is on both sides (the
Permissions page in game, the Permissions tab on NGM Peon), syncs both
ways, and is part of the Guild Info line.

---

## 1. Hall of Fame requirement

One choice for the whole guild, by the Guild Master:

| Choice | Who is on the boards |
|---|---|
| No requirements | everyone in the guild |
| Linking required | people with a character linked to NGM Peon (`/ngm link`) |
| NGM Addon required | people with the NGM Addon on one of their characters, linked or not |
| Linking and NGM Addon required | linked people who also have the NGM Addon on one of their characters |

- **Without NGM Peon** the choice isn't shown (user, 2026-12-02): nobody
  can link, and the boards only ever had NGM Addon users. Nothing changes for these guilds: the
  NGM Addon's own boards only ever had people with the NGM Addon.
- **Champion titles follow the boards**: only people who pass can win. Titles
  already given stay.
- One person = main and alts: a person passes if any of their characters does.
- The Hall of Fame tab says the rule under the cards in one short line, e.g.
  "Linked members only", so nobody wonders why they're missing.

### Records

Two locks, so 3.5 copies already accept them from the Guild Master and put
them in the Guild Info line (no false "strict" on copies that haven't
updated):

- `GS:lock_famelink` = "1": linking required
- `GS:lock_fameaddon` = "1": NGM Addon required (with famelink too: both)

The Permissions page shows one picker made from the two. NGM Peon's
`LOCKS` list gets both (its Permissions tab shows the same picker).

### Where the filtering happens

- **With NGM Peon:** NGM Peon builds the boards (Blizzard's numbers), so it
  filters. In game the boards come from NGM Peon already filtered.
- **"Linked"** NGM Peon knows itself (`member_links`).
- **"Has the NGM Addon"** NGM Peon does not know today (it knows device
  versions only). New: the Guild Master's and officers' NGM Addon codes
  (NGM2, `/ngm discord` and NGM Desktop) carry one new line:

      addon<TAB>name,name,...   characters seen with the NGM Addon (3.5.4)

  from the roster's `hasAddon` (the same thing the Find tab shows). NGM
  Peon keeps one timestamp per character (table `addon_seen`, by full name,
  migration 052), and someone counts as having it if it was seen in the
  last 60 days; rows older than 120 days are deleted. Older NGM
  Peon skips the line (unknown lowercase lines are skipped), older NGM Addon
  never sends it.
- This is a new piece of data NGM Peon keeps (only "this character has
  the NGM Addon", no version or settings): the privacy page gets one line
  about it (approved 2026-12-02).

---

## 2. Hall of Fame cards on/off

Every card gets a switch, Guild Master only, under a "Hall of Fame cards"
heading on the Permissions page in game and on NGM Peon's Permissions tab
(synced both ways).

- Off = the card is gone for everyone: not shown, no champion title, not
  in posts (Post, Announce Champions, NGM Peon's Discord posts). Its
  numbers are still kept, so turning it back on loses nothing.
- Records: `GS:feat_card_<key>` = "0" off (feature switches: 3.5 copies
  already accept and fingerprint them; they just keep showing the card).
- "Most Champion Wins" counts only the cards that are on.
- **Adding cards later:** each card is one line in `HF.STATS` (addon) and
  `CARDS` (ngm-hub `src/fame/stats.ts`), the same key on both sides; a test
  on each side checks the two lists match. A new card is **on** for every
  guild when it ships (like new features), and the changelog says so.
- Only cards we add: no custom cards made by the Guild Master (decided
  2026-12-02).

---

## 3. Audit

- **Click a member:** their profile opens beside Audit (the same panel Find
  uses, `ns.DetailPanel:Show`), and Audit stays where you were (list,
  filters, scroll). Today it switches to Find.
- **Right-click a member:** the right-click menu (4).
- Rows with several characters ("3 characters"): click does nothing, as
  today; the tooltip lists them.

---

## 4. One right-click menu everywhere

One menu builder (new `UI/MemberMenu.lua`) used by Find, Audit and the
game's guild roster (Communities). Same entries, same order, same
permission checks.

In the game's guild roster, Blizzard's own entries stay at the top (Whisper,
Invite, Ignore...) and ours come after them under "Nootropic Guild Manager",
so Whisper and Invite aren't shown twice there. In Find and Audit there are
no Blizzard entries, so ours include Whisper and Invite.

```
<Name>
  Open Profile
  Whisper                 (Find/Audit only)
  Invite to Group         (Find/Audit only; greyed when offline)
  ---
  Main / Alt          >   (who may link mains and alts)
  Rank                >   (the "Use the rank tools" row)
      Promote
      Demote
      Set rank...
      Remove from the guild
      Keep as is / Rank rules apply again
  Ban from the guild...   (or Unban; the "Ban and unban players" row)
  Hide from Hall of Fame  (or Show; the "Hide someone from the Hall of Fame" row)
  Remind to install       (as today)
```

- **Rank entries can't change ranks by themselves.** WoW: Forever only
  allows rank changes from a secure button the player clicks
  (docs/RANKS.md). So Promote, Demote, Set rank and Remove open Rank Tools
  with that member ticked and the change filled in, and you click Apply
  there. The menu entry says so in its tooltip ("Opens Rank Tools: click
  Apply"). Keep as is takes effect at once (it's a record, not a rank
  change).
- **Ban kicks too** (user, 2026-12-02): after the ban, Rank Tools opens with
  every character of theirs still in the guild lined up to be kicked (one
  Apply). Without the rank tools row or the game's Remove Member, the ban
  goes in and chat says to kick them from the game's roster.
- Entries you can't use aren't shown (no greyed lists of things you'll
  never be allowed to do). Yourself and the Guild Master: no rank or ban
  entries.
- **Taint:** our entries in the game's guild roster menu were the main
  suspect for the rank-change "blocked" message in November. The menu keeps
  to `Menu.ModifyMenu` and our buttons only open our own windows (no
  protected calls from the menu). A test zip goes to the user first, with
  `/console taintLog 1` on, before release.

---

## 5. NGM Peon: connection checklist on My settings

Extremely low-key: one short card at the top of My settings, only while
something is left, gone when everything is done. Three lines at most:

```
Get connected                            2 of 3
  [ ] NGM Addon                    Get it
  [x] Link with NGM Peon
  [x] Discord in WoW
```

- NGM Addon: `addon_seen` (needs 1). Link with NGM Peon: has
  `member_links`. Discord in WoW: the same data as NGM Peon's DX records
  (guild chat seen as your own account), shown only while the guild's chat
  reaches its Discord, as in game. Off with the guild's Get Connected switch.
- The same three steps as the NGM Addon's Get Connected (UI/ConnectGuide.lua:
  same order and titles), per the rule that NGM Peon mirrors the game.
- NGM Desktop stays a tip, not a step (decided 2026-11-27).
- No reminders, pings or DMs.

---

## 6. Every card's guild total (built)

Each card shows "Guild: <n>" when you're not on it. NGM Peon now sends every
card's total (it sent 4); without NGM Peon, officers' copies merge totals so
one copy missing someone's records doesn't count them low. Committed on
`marc/3.5.4` in both repos.

---

## 7. Docs look-through

All three repos (NGM Addon, ngm-hub, ngm-desktop): README, `docs/`,
CHANGELOG, NGM Peon's site pages (landing, privacy, help), and the
keasbeexd.github.io rows. Fix anything stale (known: the README's "UTC
months"; Hall of Fame months follow the guild's time zone since 3.4), and
document everything above in the same PRs.

---

## Order of work

1. ngm-hub: `addon` line, `addon_seen` migration, LOCKS + card switches,
   filtering, Permissions tab, My settings card, privacy line. Deploy before
   NGM Addon 3.5.4 is used (it's safe either way: older NGM Peon skips the line).
2. NGM Addon: MemberMenu.lua (Find, Audit, guild roster), Audit profile,
   Permissions page (requirement picker, card switches), Hall of Fame
   filtering and hidden cards, `addon` line.
3. Docs look-through, CHANGELOG 3.5.4 (folds in #116), Peon CHANGELOG.
4. One test zip (with the taint log on), then release.
