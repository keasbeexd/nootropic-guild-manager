# NGM 3.6: Guild Bank (NGM Addon 3.6 and NGM Peon)

Design for sign-off. Scope decided with the Guild Master on 2026-12-09:
3.6 is the guild bank and nothing else (it is the biggest feature so far).
"Available for" is 3.7.

Ideas only from Forever Guild Bank (CurseForge 1743420, All Rights
Reserved): no code, art or wording.

Rule kept from 3.2: every Guild Master setting and permission is on both
sides (the Permissions page in game, the Permissions tab on NGM Peon),
syncs both ways, and is part of the Guild Info line.

---

## What it is

A Bank tab in the NGM Addon (and a Bank tab on NGM Peon's dashboard):

| View | Who | What |
|---|---|---|
| Stock | see-the-bank ranks | searchable list of everything the guild holds, per source, with "scanned X ago" |
| Requests | members and officers | ask for an item, officers approve and mark it sent |
| Log | see-the-bank ranks | finished requests: who asked, who approved, who sent |
| Needs | everyone sees, officers post | what the guild wants donated, against what the stock holds |
| My bank characters | the owner | turn a character into a bank character (a "mule") and pick what it shares |

**Items only.** The guild bank's gold is shown read-only on the Stock view.
Nobody can request gold, and nothing in NGM touches gold.

**No mail and no hand-out automation.** The officer gives the item in game
however they like (mail, trade, bank) and then tells NGM it is sent. NGM
only tracks the status.

---

## 1. Sources of stock

Any number of sources, each shown on its own in the Stock view:

- **The guild bank**, one source per tab.
- **Bank characters (mules)**: any number, from any number of owners
  (accounts), in the guild or not.

### The guild bank

- Scanned when someone who may see a tab opens the guild bank (event
  `GUILDBANKFRAME_OPENED`, then `GetGuildBankTabInfo`, `GetGuildBankItemInfo`,
  `GetGuildBankItemLink`, `GetGuildBankMoney`; checked on Forever's UI source,
  branch `forever`, 2026-12-09).
- Only the tabs that player may view are written. A tab nobody could see
  keeps its last scan; a scan never deletes another tab's data.
- Whoever scanned last wins (newest-wins, the usual rule), and the view
  says who scanned and when.
- Reading only: NGM never deposits, withdraws or moves anything.

### Mules, including ones outside the guild

NGM's saved data (`NootropicGuildManagerDB`) is shared by every character of
an account, so a mule that is in no guild (or another guild) feeds the guild
without any cross-guild messages:

1. The owner logs into the mule. NGM scans what the owner turned on.
2. The next time the owner logs into a character in the guild, that
   character puts the snapshot into guild sync as the owner's.
3. Everyone's Stock view shows the mule as a source, "scanned X ago".

Per-mule switches, set by the owner on My bank characters (any mix):

| Switch | Default | Reads |
|---|---|---|
| Bags | on | the mule's bags |
| Bank | on | the mule's bank (Forever's bank tabs, `C_Bank` and `C_Container`) |
| Its own guild's bank | **off** | the guild bank of the guild the mule is in, only tabs the mule may view |

"Its own guild's bank" means another guild's stock appears in this guild's
NGM, so it stays off until the owner turns it on, with a one-line note
saying exactly that. Taking items out of it needs that guild's withdraw
rights, so such items are marked "withdraw first" and nothing more.

**Registering a mule** takes two people, so a random alt cannot pose as
bank stock:

1. The owner marks the character as a bank character (a registration).
2. Someone with the approve permission accepts it. Until then its stock
   is not shown.

A mule's stock is only as fresh as its last login.

### What is stored

Per item the item ID and the stack total, nothing else (lean sync):
`id*count,id*count` in base 36, per source and tab. Item names and icons
come from the game's item data at display time. Limit: gear that differs
only by random stats or upgrades shows as one line (open question 1).

---

## 2. Requests

One record per request, moving through stages:

| Stage | Meaning | Who sets it |
|---|---|---|
| Requested | member asked | the requester |
| Approved, not yet sent | officer said yes, item still to give | approve permission |
| Sent | handed over; leaves the Requests list, goes into the Log | approve permission |
| Declined | officer said no; leaves the list, goes into the Log | approve permission |
| Cancelled | requester withdrew it while it was still Requested | the requester |

- A request is an item (shift-click a link into the box, or pick from the
  Stock view's Request button), a quantity, an optional note.
- The requester's own view shows the stage of every request of theirs, so
  they know when to look in their mail or their trade window.
- Each stage can be set in game or on NGM Peon (dashboard Bank tab), either
  way; the newest change wins.
- The record carries who requested, who approved, who sent and when, so the
  Log needs nothing else. Sent, declined and cancelled requests are kept
  as the Log for a set time (open question 2).
- Every stage change also lands in the Audit tab.

### Limits per rank

A Guild Master setting, one row per rank on the Permissions page:
how many requests a rank may have open at once (0 = may not request).
Default for every rank: unlimited, so nothing changes until the Guild
Master sets it (open question 3: add a cooldown too?).

Enforced where the request is made (the Request button refuses and says why)
and shown to officers as "over limit" on the request, so an officer decides.
Not refused during sync: a rule that depends on a copy's own state would
make copies disagree.

---

## 3. Needs

- Officers (a permission) post what the guild wants: an item, how many,
  an optional note, done or removed.
- Everyone who may see the bank sees the Needs list with the stock beside
  it ("have 12 of 40"), so members know what to bring.
- Needs travel to NGM Peon and show on its Bank tab too.

---

## 4. Permissions (new rows, Guild Master sets them, ranks only)

| Group | Row | Default |
|---|---|---|
| Guild Bank | See the bank (stock, log, needs) | Everyone |
| Guild Bank | Request items | Everyone |
| Guild Bank | Approve and send requests, accept bank characters | Officers |
| Guild Bank | Post guild needs | Officers |

Plus "Open requests allowed" per rank (section 2). Same enforcement wording
as the other rows: rules on shared data are refused by every copy; hiding the
tab is enforced by the NGM Addon only (a modified copy could still read what
it was sent). Stock is guild data and travels to every copy in the guild.

---

## 5. NGM Peon (full mirror)

- **Uploads and replies** use new `NGM2` and `NGMP1` lines, under the same
  rule as every upload: judged by the sender's Battle.net-linked rank, never
  by the file's claimed author. The hub parser rejects unknown lines, so the
  hub is deployed before the addon ships (as for 3.1).
- **Dashboard Bank tab** (same permissions as the game): Stock, Requests,
  Log, Needs, My bank characters (list and accept). Linked members can
  request; approvers can approve and mark sent from the site.
- **Officer channel:** one short line per new request ("New bank request:
  <name> wants <n> x <item>"), and when a request is marked sent, a line in
  the same channel. Channel setting on Guild settings, off until the guild
  picks one (like the other channels).
- **Permissions tab** gets the same four rows and the per-rank limits.
- **Privacy:** stock, requests and the log are guild data, shown only to
  members of that guild who may see the bank. Privacy page gets one line
  naming what is kept: item stock, requests with requester and status.
- Not in 3.6: Discord slash commands for the bank (open question 4).

---

## 6. Technical

New file `Services/Bank.lua` (scans, mule registry, requests, needs, limits),
`UI/BankView.lua` (the tab, plus My bank characters). New files need a full
game restart (TOC change).

New record types (names to settle in the build, all in `Core/Records.lua`):

| Key | Value | Written by |
|---|---|---|
| `BK:<source>` | `time;label;id*count,...` per source and tab | scanner, or the mule's owner |
| `BM:<mule>` | `owner main;flags` | the owner |
| `BA:<mule>` | `1` accepts, `""` revokes | approve permission |
| `BR:<id>` | `stage;item;qty;note;requester;approver;sender;times` | see section 2 |
| `BD:<id>` | `item;qty;note;state` | post-needs permission |
| `GS:bank_limit_<rank>` | open requests allowed | Guild Master |

- Own sync lane `bank` at low priority (like recipes and Hall of Fame stats),
  so 3.5 copies, which don't know the lane, ignore it and the login
  budget holds. Snapshot size is checked in a test (a full 8-tab bank is
  about 800 slots; compressed bundle size to be measured).
- 3.5 copies and the Guild Info line: how rows they don't know affect their
  fingerprint is checked in the build, as was done for `perm_ranktools` in
  3.5 (rule: no false "strict" for guilds that still have 3.5 copies).
- Controller: Bank rows and buttons follow docs/CONTROLLER.md (gamepad-focus
  rows, our own menus, no Blizzard menu in gamepad style).
- Taint: scans only read; nothing on protected frames. Whether our own
  `QueryGuildBankTab` calls are needed (or only reading what the bank frame
  already loaded) is tested in game.
- Tests in `tests/`: records and authoring rules, request stages and
  who may move them, limits, mule registration (owner and acceptance),
  snapshot encode/decode, sync lane size.

---

## 7. Docs (same PR as the code, all three repos)

- Addon: README (features, commands), docs/ARCHITECTURE.md (record keys),
  docs/PERMISSIONS.md (rows), CHANGELOG 3.6.0, TOC, in-game help
  (`/ngm help`), CurseForge and Wago text, screenshots.
- ngm-hub: Peon CHANGELOG "NGM Addon 3.6", privacy.html and the site's
  changelog page, dashboard text per docs/DESIGN.md.
- ngm-desktop: README line.

---

## Order of work

1. Records, permissions rows and tests (no UI).
2. Scanners: guild bank, mules, My bank characters (with a test build for
   in-game scans first: a scan result printed to chat).
3. Bank tab: Stock, Requests, Log, Needs.
4. Hub: parser lines, dashboard Bank tab, officer-channel lines.
5. Docs in all three repos, test zip, in-game test across two characters
   and one outside-guild mule.

---

## Open questions

1. **Item identity.** Item ID and count only (lean; gear with different
   stats shows as one line), or keep full item links (exact gear, but
   several times the sync size)? Recommended: ID only.
2. **Log retention.** How long are finished requests kept? Recommended:
   180 days, then dropped.
3. **Limits.** Only "open requests at once" per rank, or also a cooldown
   between requests? Recommended: open requests only for 3.6.
4. **Discord.** Dashboard and officer-channel lines only, or also a
   `/ngm bank` slash command (stock lookup)? Recommended: not in 3.6.
