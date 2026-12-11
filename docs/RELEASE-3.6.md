# NGM 3.6: Guild Bank (NGM Addon 3.6 and NGM Peon)

Design for sign-off. Scope decided with the Guild Master on 2026-12-09:
3.6 is the guild bank and nothing else (it is the biggest feature so far).
"Available for" is 3.7.

Ideas only from Forever Guild Bank (CurseForge 1743420, All Rights
Reserved): no code, art or wording.

Rule kept from 3.2: every Guild Master setting and permission is on both
sides (the Permissions page in game, the Permissions tab on NGM Peon),
syncs both ways, and the five permission rows are part of the Guild Info
line (the fingerprint covers `perm_`, `feat_` and `lock_` rows).

Decided on 2026-12-09 (after the first draft):

- Where stock comes from is chosen by the Guild Master, in a new **Guild
  Bank settings** tab, which a permission row lets chosen ranks into.
- Mules read bags, bank **and mailbox**, plus (optionally) their own guild's bank.
- Items are stored by item ID and count only.
- Finished requests expire after a fixed 30 days (no setting); they show in the Audit under "Guild bank requests", with item names.
- Limits are per rank, counted per member (a Trial may have 1 open request, and every Trial gets their own 1).
- No `/ngm bank` command: dashboard and channel lines only.

---

## What it is

A Bank tab in the NGM Addon (and a read-only Guild Bank tab on NGM Peon's dashboard):

| View | Who | What |
|---|---|---|
| Stock | see-the-bank ranks | searchable grid of everything the guild holds, like the game's guild bank: one icon per item with the summed count; hover for where each part is held (your own bank characters in green), right click to Request; a Filter (guild bank, bank characters, one owner, other guilds' banks) and Sort (3.6.5) |
| Requests | members and officers | ask for an item, officers approve and mark it sent |
| Needs | everyone sees, officers post | what the guild wants donated, against what the stock holds |
| Guild Bank settings | ranks the Guild Master lets in | the sources (mules and what each reads), per-rank request limits |

**Items only.** The guild bank's gold is shown read-only on the Stock view.
Nobody can request gold, and nothing in NGM touches gold.

**No mail and no hand-out automation.** The officer gives the item in game
however they like (mail, trade, bank) and then tells NGM it is sent. NGM
only tracks the status.

---

## 1. Guild Bank settings (new tab, both sides)

The tab is where the guild decides what counts as stock. It exists in game
(a Guild Bank tab on the main window's settings side, only shown to ranks
allowed in) (NGM Peon only shows it).

- **Who is allowed in** is a permission row on the Permissions page,
  "Manage the guild bank settings", set by the Guild Master like every
  other row. Default: only the Guild Master.
- **Inside it**, anyone allowed in can:
  - turn the **guild bank** on or off as a source (default on),
  - add and remove **mules**, and choose what each one reads,
  - set the **open requests allowed per rank** (section 4).
- Changes are shared guild settings (`GS:bank_on`, `GS:bank_mules`,
  `GS:bank_limits`): they go to NGM Peon (shown there, never changed there), and only someone
  allowed to manage the bank settings may write them. They are not in the
  Guild Info line (only the five `perm_bank*` rows are).

### Adding a mule

For each mule the settings hold three things:

| Field | Choices |
|---|---|
| Character | the mule's name (typed, or picked if it is in the guild) |
| Owner | a guildmate, picked from the roster: whose account holds the mule |
| Reads | any mix of **Bags**, **Bank**, **Mailbox**, **Its own guild's bank** |

The owner matters because only the owner's copy can know what the mule
holds, and a guild must not accept stock for "Mulename" from just anybody:
a mule's stock is only accepted from the owner's characters (main and alts,
by the existing main/alt links).

**Consent.** A mule is the owner's character, so the first time the owner
logs in after being named, NGM asks once "Guild bank settings name <mule>
as a bank character and want to share its <bags, bank, mailbox>. Share?"
Declining keeps it out of the stock (and tells the officers). This is one
yes or no, not a setup. The My bank characters window opens by itself,
laid out like Get Connected (UI/ConnectGuide.lua), with Share and
Don't Share buttons: it opens a little after every login, and when the list
arrives or changes, until each of your bank characters is answered. Not Now
closes it until the next login.
There is no Don't Show Again: it needs an answer. It works in any guild.

**The answer can be changed any time.** Options has a "My bank characters"
page listing every mule that names the player as owner, each with Share
or Don't share (and what it reads, as the Guild Master set it). Someone who
declined, talked it over with the Guild Master, and changed their mind goes
there and switches it on; the next scan then shares it. The same page
turns sharing off again. `/ngm mules` opens that page (name open to change).
Officers see the state ("shared", "declined", "not asked yet") next to each
mule in Guild Bank settings, so they know why one is missing.

"Its own guild's bank" means another guild's stock appears in this guild's
NGM, so choosing it shows a one-line note saying exactly that, and the
owner's prompt names it. Taking items out of it needs that other guild's
withdraw rights, so those items are marked "withdraw first" and nothing more.

---

## 2. Sources of stock

Any number, each its own line in the Stock view:

- **The guild bank**, one source per tab.
- **Mules**: any number, from any number of owners (accounts), in this
  guild, in another guild, or in none. The mixed grid adds them all; the
  Filter picks which to show.
- **Another guild's bank** (3.6.5): bank characters in the same other guild
  share one source, `o<Guild>`, named with the characters in it. The newest
  scan wins, so two of them never double it. It is shown while one of its
  characters is still listed and sharing.
- **Removing a bank character** deletes its pages, its answer and what its
  owner's characters saw, on every copy by itself (`BK:Purge`).

### The guild bank

- Scanned when someone who may see a tab opens the guild bank (event
  `GUILDBANKFRAME_OPENED`, or from 3.6.7 also the interaction manager's
  GuildBanker event or the bank window showing, whichever comes first;
  then `GetGuildBankTabInfo`, `GetGuildBankItemInfo`,
  `GetGuildBankItemLink`, `GetGuildBankMoney`; checked on Forever's UI
  source, branch `forever`, 2026-12-09).
- Only the tabs that player may view are written. A tab nobody could see
  keeps its last scan; a scan never deletes another tab's data.
- Newest scan wins, and the view says who scanned and when.
- Reading only: NGM never deposits, withdraws or moves anything.

### Mules

NGM's saved data (`NootropicGuildManagerDB`) is shared by every character of
an account, so a mule in no guild (or another guild) feeds the guild without
any cross-guild messages:

1. The owner logs into the mule. NGM scans what the guild bank settings
   say that mule reads: bags and bank when they are open, the **mailbox**
   when the mule opens a mailbox (`MAIL_SHOW`, then `GetInboxNumItems` and
   `GetInboxItem` for each attachment; on Forever's mail frame, to be
   confirmed in the build).
2. The next time the owner logs into a guild character, that character puts
   the snapshot into guild sync as the owner's.
3. Everyone's Stock view shows the mule as a source, "scanned X ago".

Mailbox stock counts what is attached to the mule's mail until the owner
takes it; mail that expires or is returned drops out at the next scan, and
the view labels it "in the mailbox".

A mule's stock is only as fresh as its last login (and, for the mailbox,
its last time at a mailbox).

### What is stored

Per item the **item ID and the stack total, nothing else** (lean sync):
`id*count,id*count` in base 36, per source and tab (and per bags, bank,
mailbox for a mule). Item names and icons come from the game's item data
at display time. Known limit: gear that differs only by random stats or
upgrades shows as one line.

---

## 3. Requests

One record per request, moving through stages:

| Stage | Meaning | Who sets it |
|---|---|---|
| Requested | member asked | the requester |
| Approved, not yet sent | officer said yes, item still to give | approve permission |
| Sent | handed over; leaves the Requests list, stays in the Audit | approve permission |
| Declined | officer said no; leaves the list, stays in the Audit | approve permission |
| Cancelled | requester withdrew it while it was still Requested | the requester |

- A request is an item (shift-click a link into the box, or the Stock
  view's right click menu), a quantity, an optional note.
- The requester's own view shows the stage of every request of theirs.
- Each stage is set in game only (NGM Peon shows it). The newest change
  wins.
- The record carries who requested, who approved, who sent and when.
- Every stage change also lands in the Audit tab.

---

## 4. Limits per rank (per member)

A setting in Guild Bank settings, one row per rank: how many requests each
member of that rank may have open at once (0 = may not request). Default for every rank:
unlimited, so nothing changes until someone sets it. Per rank only for now.

Enforced where the request is made (the Request button refuses and says why)
and shown to officers as "over limit" on the request, so an officer decides.
Not refused during sync: a rule that depends on a copy's own state would
make copies disagree.

---

## 5. Needs

- Officers (a permission) post what the guild wants: an item, how many,
  an optional note, done or removed.
- Everyone who may see the bank sees the Needs list with the stock beside
  it ("have 12 of 40"), so members know what to bring.
- Needs travel to NGM Peon and show on its Guild Bank tab.

---

## 6. Permissions (new rows, Guild Master sets them, ranks only)

| Group | Row | Default |
|---|---|---|
| Guild Bank | See the bank (stock, log, needs) | Everyone |
| Guild Bank | Request items | Everyone |
| Guild Bank | Approve and send requests | Officers |
| Guild Bank | Post guild needs | Officers |
| Guild Bank | Manage the guild bank settings (sources, limits) | Only the Guild Master |

Same enforcement wording as the other rows: rules on shared data are
refused by every copy; hiding the tabs is enforced by the NGM Addon only (a
modified copy could still read what it was sent). Stock is guild data and
travels to every copy in the guild.

---

## 7. NGM Peon (read-only view)

Decided 2026-12-09: NGM Peon only shows the bank. Everything that changes
it (requests, approvals, needs, settings, bank characters) is done in the
NGM Addon, so there is one place to act and no two-way conflicts.

- **Uploads** carry the bank's records in the usual `NGM2` update code,
  judged like every upload by the sender's Battle.net-linked rank, never by
  the file's claimed author. NGM Peon never writes a bank record and never
  sends one back in `NGMP1`. The hub parser must accept the new keys, so
  the hub is deployed before the addon ships (as for 3.1).
- **Dashboard Guild Bank tab** (read only, same permission as seeing the
  bank in game): Requests, What the guild needs, Stock. Items show as an
  ID with a Wowhead link (the hub has no item names).
- **Permissions tab** gets the same five rows (the Guild Master sets them
  there or in game, as for every row).
- **Privacy:** stock, requests and needs are guild data, shown only to
  members of that guild who may see the bank. The privacy page gets one
  line naming what is kept.
- **Officer channel (optional):** on the dashboard's News & posts tab a manager
  picks a channel (off until picked). When the game syncs, each new request
  is posted there as one message, and the same message is edited as the
  request is approved, sent, declined or cancelled (colour and status line),
  so officers see what is still waiting and what another officer already
  handled. Finished requests are not deleted. NGM Peon only reads the
  records; it never changes a request.
- Not in 3.6: any Discord command for the bank, and any `/ngm bank`.

---

## 8. Technical

New file `Services/Bank.lua` (scans, mule list, requests, needs, limits),
`UI/BankView.lua` (the tab) and the settings tab. New files need a full game
restart (TOC change).

New record types (names to settle in the build, all in `Core/Records.lua`):

| Key | Value | Written by |
|---|---|---|
| `BK:<source>` | `time;label;id*count,...` per source and tab | scanner, or the mule's owner |
| `BR:<id>` | `stage;item;qty;note;requester;approver;sender;times` | see section 3 |
| `BD:<id>` | `item;qty;note;state` | post-needs permission |
| `GS:bank_*` | guild bank on/off, the mule list (character, owner, reads), per-rank limits | the manage-settings permission |
| `GS:perm_bank*` | the five permission rows | Guild Master |

- Own sync lane `bank` at low priority (like recipes and Hall of Fame stats),
  so 3.5 copies, which don't know the lane, ignore it and the login budget
  holds. Snapshot size is checked in a test (a full 8-tab bank is about 800
  slots; compressed bundle size to be measured).
- 3.5 copies and the Guild Info line: the fingerprint is pattern based
  (`perm_`, `feat_`, `lock_`), so the new `perm_bank*` rows are included by
  3.5 copies too. Still to confirm in game with a 3.5 copy (rule: no false
  "strict" for guilds that still have 3.5 copies).
- Controller: Bank rows and buttons follow docs/CONTROLLER.md (gamepad-focus
  rows, our own menus, no Blizzard menu in gamepad style).
- Taint: scans only read; nothing on protected frames. Whether our own
  `QueryGuildBankTab` calls are needed (or only reading what the bank frame
  already loaded) is tested in game.
- Tests in `tests/`: records and authoring rules, request stages and who may
  move them, limits, the mule list (owner check, consent), snapshot
  encode/decode, retention, sync lane size.

---

## 9. Docs (same PR as the code, all three repos)

- Addon: README (features), docs/ARCHITECTURE.md (record keys),
  docs/PERMISSIONS.md (rows), CHANGELOG 3.6.0, TOC, in-game help
  (`/ngm help`), CurseForge and Wago text, screenshots.
- ngm-hub: Peon CHANGELOG "NGM Addon 3.6", privacy.html and the site's
  changelog page, dashboard text per docs/DESIGN.md.
- ngm-desktop: README line.

---

## Order of work

1. Records, permission rows and tests (no UI).
2. Scanners: guild bank, mules (bags, bank, mailbox), with a test build
   first that prints what a scan found to chat.
3. Guild Bank settings tab, then the Bank tab: Stock, Requests, Needs.
4. Hub: parser lines, dashboard Bank tab and settings, officer-channel lines.
5. Docs in all three repos, test zip, in-game test across two characters
   and one outside-guild mule.

---

## Open points

None. The mule consent prompt stays, changeable later (section 1).
The slash command name for the My bank characters page (`/ngm mules`) can
still change.
