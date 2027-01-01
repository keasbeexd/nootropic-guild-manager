# Changelog

Every release is on the [releases page](https://github.com/keasbeexd/nootropic-guild-manager/releases) with a `-forever.zip` that WowUp installs. Versions 2.12 and newer sync with each other; older versions use older sync protocols and don't exchange data with them (2.12 still shows their version, so they're told to update).

## 3.6.24

Less stuttering again, after a full performance pass against a made-up guild of 1,500 with a maxed-out bank and 20 bank characters, and a bank fix. NGM Peon and NGM Desktop don't need an update.

- **Syncing takes far less work in big guilds.** Records are fingerprinted once, not after every change, and answering a guildmate who asks for many records is spread over several frames.
- **The roster is rebuilt a few members at a time**, also when main and alt links arrive.
- **Who Can Craft search is about nine times faster**, and opening a member's profile no longer reads every recipe list in the guild.
- **Opening a Recruit list no longer searches every synced record once per player** for bans.
- **The guild bank's stock is worked out once** until something in it changes, not several times on each redraw of the Bank tab.
- **Big jobs are spread over several frames** instead of holding up one: getting the guild's data ready after login, sharing the Hall of Fame boards and crowning champions, and Who Can Craft searches. Small guilds won't notice a difference.
- **Less work** on the roster's version column, on schedules in profiles and in the roster log.
- **A bank character that changes guilds no longer mixes up the banks.** The old guild's tabs it had looked at could be shared as the new guild's, its old bank stayed listed, and one that joined your guild could appear as another guild's bank too. If wrong stock is showing, opening the guild bank again replaces it for every tab your guild has.

## 3.6.23

Less stuttering, mostly for officers in big guilds with a big guild bank. NGM Peon and NGM Desktop don't need an update.

- **Old guild bank scans no longer overwrite newer ones.** Every bag change (loot, ammo) made your copy share the guild bank as you last saw it, even days ago, over a newer look from someone else. Their copy then put it back, and everyone received each round. An older look now never replaces a newer one.
- **Opening the guild bank no longer makes every guildmate send the log back.** Each copy that received new bank log entries then shared them again, with its own totals. Now only copies that have read the bank themselves do.
- **Less work taking in shared bank logs** when the bank's history is long.
- **Requests view: much faster with many open requests.** It read the whole bank's stock again for every request.
- **Synced records no longer redo the whole roster once per member.** When news about many members arrived together, everything that follows the roster ran again for each of them. It now runs once for the lot.
- **Hall of Fame: much less work.** Each member's numbers and each bank donation record are now read once, not again for every board. Officers' copies share the boards one period at a time instead of all three in one frame.
- **Bags are read once, a moment after they change**, not on every shot of ammo or piece of loot.
- **The Audit and Guild Bank tabs do less in the background**: names of bank items that load late no longer redo the Audit again and again, and the guild bank log's lines are only worded when shown or searched.

The guild bank fixes work copy by copy: they help most once most of the guild has updated.

## 3.6.22

- **Fixed a Lua error when reporting a player.** The addon's two chat filters (for the version channel and the join line) made the game treat its chat handling as coming from the addon, so removing the reported player's messages failed.

## 3.6.21

- **/ngm bug shows what is slow.** Anything the NGM Addon runs that holds the game up for 50 ms or more (a game event, an internal message or a timed job) is listed in the report with its name, the slowest time and how often, plus the guild's size as counts. It tells us which job causes a "script ran too long" report. Nothing is kept unless it was slow, and nothing is sent anywhere.
- **One broken handler no longer stops the others.** When a game event ran several of the addon's handlers and one failed, the rest of that event's handlers were skipped (for example a roster update could skip Sync's start-up). Each now runs on its own, and the error is still reported.
- **Guild bank logs: less work on "script ran too long" in big guilds.** Every time a Hall of Fame number changed, the addon decoded the bank logs of every guild member again, all in one frame. It now skips logs it has already taken in and takes new ones a few at a time.

## 3.6.20

- **Rank Tools: alts no longer go up to Member and back.** A rule like "Initiate up to Member" also matched alts, so an alt was promoted past Alt to Member, then demoted back on the next run. An alt now follows only the alt rules.
- **Fixed a Lua error in raid groups.** Checking Hall of Fame numbers compared a player ID the game hides in raids (a "secret string"). Those are skipped now.

## 3.6.19

- **NGM Desktop: updates of any size reach NGM Peon.** Every copy of the addon has its own bank donation record, so in a big guild the update an officer's game sends outgrew what NGM Peon takes ("Too big"). A big update now goes in parts, and donation records that only repeat what others say are left out.

## 3.6.18

- **Supporters list: Mobold**, for supporting NGM on Ko-fi.

## 3.6.17

- **Guild bank logs: no more "script ran too long" in combat.** Taking in the logs other copies share compared each entry with every other entry that looked alike, which got very slow on a busy bank. It now checks only the few that are close in time.
- **Supporters list: Riverjack**, for boosting the Discord and for all the testing and feature ideas.

## 3.6.16

- **About: a Supporters list**, thanking the people who support NGM.

## 3.6.15

- **Events: you can sign up without linking to NGM Peon.** The Discord post shows you by character name, and once you link, the entry becomes yours, so you don't show twice. Linking is still recommended: the event and chat say so until you do. It reaches Discord when an officer with NGM Desktop reloads or logs out. If some of your characters are linked, sign up on a linked one, or type /ngm link in Discord again. Officers need this version too, or their copy won't pass these sign-ups on.
- **Events: signing up works when your main isn't the linked character.** Get Connected showed you as linked, but sign-ups looked only at your main.
- **Links no longer expire for members.** A link older than 60 days was forgotten, so you were told to link again.

## 3.6.14

- **Find: see who is linked to NGM Peon.** Search `is:linked` or `is:unlinked`, or pick **Filter > NGM Peon**. Any of a player's characters counts. Both need NGM Peon and show nobody until your copy has received its links. With Rank Tools' **Tick All on Find**, this changes the rank of everyone unlinked in one go.

## 3.6.13

- **Guild bank: the stock loads even when the game doesn't know the tabs as the bank opens.** On a first open the game can answer "0 tabs", so no tab was asked for and every tab clicked afterwards was ignored: the Bank tab stayed empty. Now the tabs are asked for again a moment later and when the game sends the tab list, and any tab shown while the bank is open is read.

- **Guild bank: the backup ways of noticing the bank opened now work.** Since 3.6.6 the addon also watches the game's interaction event and the bank window, for clients where the usual event never comes, but both read the wrong argument and never fired. On those clients the guild bank was never scanned and its logs never read.

- **Guild bank logs (Hall of Fame): when the game still knows no tab 3 seconds after opening, it looks again** (up to 4 times) instead of reading the gold log alone. `/ngm bankdebug` says how many looks it took.

- **Bank characters: the personal bank is read only once the game has sent it, and again when items move.** It was read once, 1 second after opening, and could keep an empty bank if the contents were late. It is now read after 1 and 4 seconds, on every change while open, never while closed, and the bank's opening is noticed the same three ways as the guild bank's.

- **Guild bank: any guildmate passes the bank on, not only officers.** Stock (the guild bank's tabs and the bank characters'), requests, needs and the owners' consent now reach a member who logs in while no officer is online, from whoever was. Who may write each is unchanged: the guild bank's tabs anyone who opens it, a bank character's stock only its owner, requests and needs as the Permissions page says. The Guild Bank settings too (on/off, bank characters, request limits), so the Bank tab shows for someone who logs in while no officer is online.

- **The Guild Master's permissions, feature switches and locks are passed on by any guildmate too.** The Guild Info code still has to match them before they count. The officer and recruiter ranks, recruit and invite messages, rank tools rules, everyone's profiles and the rest are still passed on by officers only.

- **`/ngm bankscan` adds a bank line and a guild bank line:** times opened, tabs the game knows, tabs viewable, tabs waiting, the game's answers and tabs read.

## 3.6.12

- **Rank Tools: the red alert is three red "!!!", three times the size.** It still sits just left of the Rank Tools button and pulses while the auto-rank rules have suggestions waiting.

## 3.6.11

- **Rank Tools: a pulsing red "!" beside the Rank Tools button (just left of it) while there are suggestions waiting.** Shown only for those who may use the rank tools, with Suggest changes from the rules on; it clears when the roster shows the changes made.

- **Rank Tools: Apply only says "sent" when the button really held those lines, and shows the game's answer.** If the button's commands differ from the queue, Apply says nothing was sent and leaves the queue as it is (click again). For 4 seconds after each click, the game's error text or system message is printed as "Rank Tools: the game said: ...", since the server can refuse a step without a word in chat.

## 3.6.10

- **Rank Tools: alts rules take the two ranks in either order, and read highest first.** The Add an alts rule form now goes "Alts of mains on [highest] to [lowest] go on [rank]", picking them the other way round works too, and a saved rule reads the same way, matching NGM Peon's dashboard.

## 3.6.9

- **The Guild Bank Stock view opens again on game versions without the old coin function.** Two reports (#137, #139) showed "Something went wrong showing this: ...BankView.lua:595: attempt to call a nil value" as soon as the guild bank had been read, so no stock showed. The Stock view called the game's `GetCoinTextureString`, which these game versions only have as `C_CurrencyInfo.GetCoinTextureString`. The Stock view, the Hall of Fame log and `/ngm bug` now use whichever one exists, and plain text ("12g 34s 56c") if neither does. `/ngm bug` lists the function under "Game functions missing" when neither exists.

## 3.6.8

- **Rank Tools: member rules can ask for Social Butterfly hours and for being linked.** The Add a member rule form in Auto-Rank Rules only had days and level, though NGM Peon's dashboard has had Social Butterfly hours (30 days) and Must be linked all along, and rules made there already showed in the list. With NGM Peon connected, the form now has a Social Butterfly hours box and a Must be linked tick, so those rules can be made in game too and show on the dashboard. Without NGM Peon the two are hidden, as the game can't judge them.

- **Auto-ranks are the Guild Master's.** The rules, Suggest changes from the rules and the quiet days are now changed by the Guild Master only, in game and on NGM Peon's dashboard (before, whoever had the Use the rank tools row). With Suggest changes on, every copy whose rank has that row is also told in game when the rules would move someone (once per change, at most every 10 minutes), alongside NGM Peon's officer channel post. The NGM Peon part needs the hub update that goes live with this release.

## 3.6.7

- **The guild bank is noticed however the game says it opened.** A report (#133) showed a copy that received the bank's logs but never the game's "guild bank opened" event, so it never read them and the Gold donated and Items donated cards stayed blank. The Hall of Fame log, the guild bank item scan and `/ngm bankdebug` now also notice the bank from the game's interaction event and from the bank window itself, whichever comes first. The deposits already in the log at a copy's first read are still not counted (earlier versions counted them), so make one deposit after the first read. The `/ngm bankdebug` report now lists which signals told your copy the bank opened.

## 3.6.6

- **`/ngm bankdebug` (or `/ngm banktest`): a report for guild bank problems.** It opens the `/ngm bug` window with a Guild bank part: whether the game's bank functions exist, how often the bank opened and the game answered, what each log held (counts by kind, no names), what your copy kept and counted, what it shared and why not when it didn't, and what the Hall of Fame shows for your character. Open the guild bank first and the command reads the logs again (about 15 seconds) so the report is live. Copy it into a bug report; it holds no names. `/ngm bug` now has the same part whenever the Guild Bank is on.
- **The bank's tab logs are asked for after the tabs are known.** The tab logs used to be asked for from the list of tabs at the moment the bank opened, which the game may not have filled in yet; they are now asked for a few seconds later.

## 3.6.5

- **The Guild Bank Stock view scales to any number of bank characters.** One grid of every item from every source, one icon per item with the summed count. Hover shows where each part is held ("Mulename (Jim's): 20", newest scan first, the guild bank first); your own bank characters are green. A **Filter** button (like Find's) narrows it to the guild bank, to chosen bank characters, to one owner, or leaves out other guilds' banks, and Sort has Name, Quality and Type. A line next to it says how many sources, and hover lists them with their scan age. The grid lays itself out again when you resize the window.
- **Officers see who holds a requested item.** Each open request shows "Held by: ..." from the current stock. Who may handle requests is still the Approve and send permission.
- **Several bank characters in one other guild are one source.** They share "Tradeguild's bank (Mulea, Muleb)", counted once, instead of doubling it. Removing one keeps the source while another is still in it.
- **Removing a bank character deletes what it left.** Its stock pages, its answer and what it saw are removed from your saved data (every copy does this by itself); the same when its owner stops sharing. The Remove confirmation says so. A 3.6.4 copy doesn't know other guilds' shared banks and won't show them until it updates.
- **The guild bank log is kept and shared.** The game's log holds only the last 25 entries a tab, so every copy that opens the guild bank now keeps every deposit, withdrawal, move and repair it reads (with an estimated time), shares them with the guild, and merges what others share, so no one has to be there to catch an entry. The Audit has a new **Guild bank log** filter. The Gold donated and Items donated cards are counted from this merged log; entries are kept as long as the Audit keeps its own (they then fold into each person's totals, which are kept for good), and the totals from 3.6.4 and earlier carry over unchanged. The log goes to the whole guild, from the tabs the person who read it can view. A 3.6.4 copy ignores it.
- **NGM Peon's dashboard** has the same Stock (with Filter and "Held by"), and now offers Keep me signed in and Sign out everywhere. New file content only; restart the game fully after updating.

## 3.6.4

- **Requests are private to who can act on them.** The Requests view shows the whole guild's open requests only to ranks that can approve them; everyone else sees their own (and their alts'). NGM Peon's Guild Bank page does the same.
- **The Guild Bank Stock view is a grid.** Item icons with their count, like the game's own guild bank, instead of a list of cards. Hover shows the item and where each part is held; right click opens a menu with Request.
- **Cleaner Hall of Fame line.** "To be on the boards: ..." no longer adds "(the Guild Master's choice)".
- **The "My bank characters" window asks by itself, like Get Connected.** When the Guild Master lists one of your characters as a bank character, the window opens a little after login (and when the list arrives or changes) with Share / Don't Share for each, until every one is answered. Not Now closes it until the next login. No Don't Show Again: it needs your answer. Once answered it stops. Options and /ngm mules still open it to change an answer.
- **Gold donated and Items donated need the Guild Bank turned on.** With the Guild Bank setting off, the two cards are hidden for everyone (no champion title, not posted, not in Most Champion Wins), even if their switch is on; turn the bank on and they come back with their numbers. A line under the card switches in Options says so.

## 3.6.2

- **Two new Hall of Fame cards: Gold donated and Items donated** (asked for in #122). They count deposits into the guild bank, read from the bank's own logs whenever someone opens the guild bank (a stack of 20 is 20 items; withdrawals are never subtracted). Like every card they have a Guild Master switch (on by default), a monthly champion title, and a place in Most Champion Wins, and a person's main and alts add up. A deposit that left the log before anyone opened the bank isn't counted. New file, so restart the game fully after updating.

## 3.6.1

- **No more shifted chat channels.** The quiet `NGMAddon` version channel could join before General and Trade and take their channel number, so General became 2, Trade 3, and their chat colors changed (reported on CurseForge). It now waits until your own channels have stopped changing, and stays clear of zone changes, before joining (the same way the Overlord addon does it).

## 3.6.0

- **Guild Bank.** A new tab for what the guild has to give out. It reads the guild bank's tabs when you open the bank, and any number of **bank characters** (mules, also ones outside the guild: their owner chooses what is shared, in `/ngm mules`). Gold is shown, never requested.
- **Requests.** Members ask for an item and a count, with a note. Officers approve, decline or mark it sent (you hand the item over by hand); the requester sees where it stands. Each rank has a limit of open requests **per member**. Finished requests are in the Audit under "Guild bank requests" and expire after 30 days.
- **What the guild needs.** Officers post items the guild wants, and the tab shows how many the guild has.
- **Five new permission rows** (Options > Permissions): see the guild bank, request, approve and send, post needs, and manage its settings (Guild Master by default).
- **With NGM Peon:** the dashboard shows the bank (read only; everything is done in game), and the guild can pick an officer channel where each request is posted and then updated as it is approved, sent, declined or cancelled.

## 3.5.6

- **No more blocked action when a guild setting changes in combat.** An officer changing a guild setting (or your rank changing) mid-fight made the NGM Addon lay out its tabs again, and the game blocked it ("SetClampRectInsets", reported from 3.5.5). The tabs now wait until the fight is over.

## 3.5.5

- **Controller: no more blocked action after a right-click menu.** With a controller, opening one of the NGM Addon's right-click menus and then getting a game popup made the game block its own action bar ("SetPreferredGamepadInteractTarget", reported from 3.5.4). In gamepad style the menus are now a small list of the NGM Addon's own: A picks, B closes, a submenu opens in place with Back on top. With the mouse nothing changes.
- **Controller: a game popup keeps its buttons.** LB / RB, X and Y only do the NGM Addon's things while one of its windows has the controller; with a popup, another window or the game in front, they do the game's.
- **The Hall of Fame says who's on the boards:** a line near the top, "To be on the boards: Linking and NGM Addon required" (or whichever the Guild Master picked; NGM Addon required without NGM Peon).

## 3.5.4

- **Who is on the Hall of Fame** (Options > Permissions, Guild Master, with NGM Peon): No requirements, Linking required, NGM Addon required, or Linking and NGM Addon required. Champion titles follow. Without NGM Peon it isn't needed (the boards are NGM Addon users already), so it isn't shown.
- **Turn Hall of Fame cards off** (the same page): an off card is hidden, gives no title, isn't posted and doesn't count toward Most Champion Wins. Its numbers are kept. Both choices are on NGM Peon's Permissions tab too.
- **One right-click menu everywhere:** Find, the Audit tab and the game's guild roster now have the same entries, with **Ban** and **Rank** (promote, demote, set rank, remove, keep as is) added. Rank entries open Rank Tools filled in; click Apply there. Ban lines up kicking all their characters the same way.
- **The Audit keeps your place:** clicking a member opens their profile beside it instead of jumping to Find. Right-click opens the menu.
- **Announce Champions posts a line per card,** a click each, after a heading.
- **Every card shows the guild's total** ("Guild: ...") when you're not on it, the same with or without NGM Peon.
- **The Audit reads guild settings in words,** like: Hall of Fame card "Fish caught" turned off, or Hall of Fame: linking required. Before, it showed record names.

## 3.5.3

- **The window stays shut in combat.** Since 3.5.0 the game blocked opening it in a fight (from the Guild & Communities tab, the minimap button or a key), and counted it as a blocked action. Now it says "Not in combat" instead, and closes as a fight starts.

## 3.5.2

- **More of NGM Peon's guild feed in your chat** (Options, Guild Feed), each with its own switch. Promotions, demotions and leaves are left to the game's own lines.
  - **Who invited new members:** "Pip joined the guild, invited by Marc." in place of the game's "has joined the guild" line, with its own sound (NGM Bells). Without an inviter in the game's guild log, the line goes out without one.
  - **Max level:** "Pip reached level 60, the highest!", with its own sound (NGM Fanfare).
  - **Name changes:** "Pip is now Pippa."

## 3.5.1

- **No false "update the Guild Info code" warning.** The Guild Master's game waits until it has caught up with the guild before comparing the Guild Info line with the permissions (it could warn while the permissions were still coming in, though the line was right).
- **Get Connected waits for the sync too,** so it doesn't pop up for someone already linked before their links have come in.

## 3.5.0

- **Rank Tools** (Find's Rank Tools button, `/ngm ranktools`), for ranks the Guild Master allows (Permissions: Use the rank tools; Guild Master only by default):
  - **Auto-rank rules, shared with NGM Peon:** "Rank A to Rank B" after days in the guild or a level (with NGM Peon also Social Butterfly hours or being linked), and **alts rules**: "Alts of mains on Raider to Veteran go on Alt". Change them in game or on the dashboard; both follow.
  - **Suggestions** from the rules, ticked; right-click someone to **keep them as they are**. **Quiet** members are listed (no rank suggested), as NGM Peon's officer channel says them.
  - **Selected members:** while Rank Tools is open, Find's rows have tick boxes (or tick everyone Find shows); then set any rank below yours, kick, or ban (with all their characters).
  - **Apply** runs up to 10 changes a click through the game's own /gpromote, /gdemote and /gremove (the game doesn't let addons change ranks any other way) one step per member per click, and says how many clicks are left.
- **Hall of Fame posts as a list.** A card's Post sends a heading ("HALL OF FAME: Fish caught (all time)"), then the button turns into **Next 2/5**: each click posts the next line (its top 3, then where it's from), always in order. The game lets addons post one chat line per click. Announce Champions works the same way.
- **Hear about new releases from anyone.** Copies of the NGM Addon tell each other their version over a quiet chat channel (never shown in your chat windows), not only within the guild and your group. Behind? One chat line, a "!" on the minimap button, and an update step in Get Connected.
- **The Guild Info code can't be switched off by deleting it.** Once the Guild Master has set any permission, switch or lock, a missing line counts like a wrong one: everyone's permissions are Guild Master only until it's back. With every rule at its default, no line is needed.
- **The message of the day for NGM Peon.** The Guild Master's and officers' updates carry the guild's message of the day, so NGM Peon posts can show it with {motd} and follow it when it changes.
- **What the weekly reset brings.** Upcoming Events says it: weekly quests are available again, and raid lockouts are cleared.
- **Nootropic Guild Manager (NGM Addon)** in the game's addon list, as on the addon sites.

## 3.4.1

- **Locked messages really are locked.** With "Everyone uses the guild's messages" on, the Recruitment tab's Default message and the Custom Messages window show the guild's messages and can't be edited (only whoever may write the guild's messages edits theirs, to share). The same for the install reminder text. Before, members could still type their own there, and if the guild hadn't shared any messages yet, or a copy's rules didn't match the Guild Info code, their own were sent.

## 3.4.0

- **Hall of Fame months in the guild's time zone.** A month starts at midnight where the guild plays, not midnight UTC, so "This month" no longer turns over in the evening of the last day for guilds in the Americas. With NGM Peon it's the time zone in its Event Settings; without it, the Guild Master's computer clock. Champions are crowned on the 2nd in that time zone too.
- **More controller support.** LB / RB switch tabs, X opens the selected row's right-click menu (Find, Recruitment, Do Not Whisper, column headers, professions in a profile) and Y jumps to the search box. A line along the bottom shows these while you play with a controller. Hall of Fame cards and raid readiness can be selected for their tooltips; the resize corner is skipped.
- **Get Connected in the welcome tour.** For guilds using NGM Peon, the tour has a Get Connected page with each step and where it stands.

## 3.3.0

- **Post the Hall of Fame in guild chat.** Each card has a Post button: one line with the card's top 3 for the period you're looking at, and where it comes from, so guildmates without the NGM Addon see it too. Who may post is the Permissions page's Hall of Fame row, now named "Post the Hall of Fame in guild chat" (it also covers Announce Champions).
- **A clearer character profile.** Under the name, one fact a line: Discord, Rank, Roles, Alts (or Alt of), when they joined and got their rank (officers), and champion titles. The Discord name is always there, click to copy.
- **Discord names from Discord.** With NGM Peon, a linked player's Discord name is their @username, set by NGM Peon and kept up to date: it can't be edited in game, and an edit made elsewhere doesn't stick. Players not linked fill in their own as before.
- **Find without the repeated counts.** The line under the search box only says "showing 4 of 44" when a search or filter narrows the list; the counts are in the status line at the bottom, which now says "using the NGM Addon".
- **The welcome tour, tidied.** Your Profile says only what you can change; the Guild Master's Permissions page scrolls instead of running off the window; Skip the tour sits under the page dots; Finish saves and reloads, so NGM Desktop sends your setup to NGM Peon right away.
- **NGM Desktop only for guilds using NGM Peon.** An alt in a guild without NGM Peon no longer leaves an update that NGM Peon turns down every time.
- **A shorter /ngm bug.** It keeps the newest 5 problems, only from the version you're running, and /ngm bug clear empties it.

## 3.2.1

- **Public notes on Find.** A Public Note column, sortable, and searchable as before.
- **Every column starts shown,** Second Name included.
- **Clickable counts.** Under the window, "34 members" lists everyone and "8 online" lists who's on now, as "using the NGM Addon" already did.
- **The Permissions menu ticks right.** Ticks show straight away and quick clicks stick; on a default, its ranks are ticked and ticking another adds to them.
- **Add to Do Not Whisper** defaults to Ranks that invite, like the other recruiting rows.

## 3.2.0

- **Permissions: the Guild Master decides who may do what.** Options has a Permissions page with every row in one place: linking mains and alts, editing profiles, choosing your own main on NGM Peon's dashboard, creating each kind of event, editing anyone's events, signing up, recruiting, Do Not Whisper, install reminders, banning, the Audit tab, the Officer Log, the Hall of Fame, and NGM Peon's codes and news. Recruiting only ever reaches ranks the game lets invite, and the other recruiting rows only ranks that may recruit. Each can be everyone, officers, chosen ranks or only the Guild Master; until the Guild Master picks, everything works as before. Only the Guild Master changes them; everyone else sees what their rank may do. Every copy of the NGM Addon checks shared changes against them, so a changed copy can't get round them.
- **Turn features off for the whole guild:** Recruiting, Play Together, Upcoming Events, the Overview, Who Can Craft, the Hall of Fame, level-ups in chat, install reminders and Get Connected.
- **The guild's recruitment messages and install reminder text.** Whoever the Guild Master allows shares theirs as the guild's, and everyone starts from them. With **Everyone uses the guild's messages** (or text), nobody can use their own.
- **Always on the same rules.** The Guild Master pastes a short code into the Guild Info (as GRM does; the Permissions page has **Copy the line**), and every copy checks its rules against it. Rules that don't match aren't used: until they do, every permission is Guild Master only.
- **A ban list.** Ban a player and all their characters go with them, by the game's own character ID, so a rename doesn't get round it. Anyone who invites a banned player gets a big warning at once, recruiting skips them, and whoever may see the list is told if one is in the guild. **Ban List** on the Recruitment tab, `/ngm bans`, or the guild roster's right-click menu. Who may ban, see the list and see the reasons is on the Permissions page. The list stays in the game: NGM Peon keeps none of it.
- **With NGM Peon, the same rules on Discord.** Its dashboard has a Permissions tab with the same rows (only the Guild Master changes them), and the Discord post's sign-up buttons, event creation and Tank / Healer / DPS picks follow them.
- **`/ngm bug`: a report to send us.** If something goes wrong, `/ngm bug` opens a short report to copy into a bug report: your versions, which options are on, the other addons you run, and what went wrong. When the game blocks the NGM Addon ("Interface action failed because of an AddOn"), it notes which action and where, and chat points to `/ngm bug`. Nothing personal goes in it, and nothing is sent anywhere by itself.

## 3.1.0

- **Works with a controller.** In the game's gamepad mode, the NGM Addon's windows join the game's own controller navigation: the D-pad moves between buttons, lists and boxes, A clicks, B closes, and the triggers switch between open windows. Fuller controller support (shoulder buttons for tabs, row menus, search) is coming in a later version.
- **Resets and holidays on Upcoming Events.** The tab now shows when the next daily reset is, at the top, and lists the next weekly reset and the game's holidays for the next 30 days below NGM Peon's events, each with its times (your own) and the game's description. The NGM Addon reads them from the game itself, so they're there without NGM Peon too.
- **Resets and holidays in Discord.** The Guild Master's and officers' NGM Addon now sends them to NGM Peon too (through NGM Desktop, or `/ngm discord`). On the dashboard, Guild settings, **Resets and holidays**, NGM Peon can add them to your server's Events list and post in a channel as each one starts. The dashboard's Upcoming Events tab lists them as the game does.
- **Create events in game.** Upcoming Events has **Create Event**: kind, title, day, time, length and description, with buttons and steppers so a controller works it too. **Edit** on the card changes or cancels it. Without NGM Peon, the Guild Master and officers create events and your guild sees them at once. With NGM Peon, its Event Settings decide which ranks create what, as on the dashboard, and NGM Peon posts the event in Discord. Each event is edited where it was made: in game, or on the dashboard.
- **Sign up in game.** Every event has **Tank**, **Healer**, **DPS** (or **Going**), **Tentative** and **Can't come**, with the same role limits and bench as NGM Peon's post, and **Change character** to bring an alt. With NGM Peon, sign-ups in game and on Discord both count, and your characters must be linked to NGM Peon to sign up (type /ngm link in Discord).
- **Between the game and Discord.** Changes travel when someone with NGM Desktop reloads or logs out: your own with your NGM Desktop, everyone's with an officer's. **Send to Discord** on Upcoming Events sends yours now (it reloads your UI), and each card says what isn't on Discord yet.
- **Event cards match the Discord post.** A cancelled event says **Cancelled:** in red before its title, sign-ups close, and it stays until NGM Peon deletes its post (your guild's "Clear old posts"), whether it was cancelled in game or on the dashboard. Events that have started stay with sign-ups closed while their post does. Each card says how long until it starts, and an event made in game stays editable in game after NGM Peon posts it.
- **Reminders in game.** When an event's Discord post has a reminder, you get the same reminder in chat, at the same time, if you're signed up (not for Can't come).
- **Always told when something isn't in step.** After anything you change in game (an event, a sign-up, a main or alt, Tank / Healer / DPS), chat says who sees it and when Discord gets it. Event cards and the member panel keep an orange "Not on Discord yet" line until NGM Peon has it, and Upcoming Events says when NGM Peon's news last came in. NGM Peon's dashboard says "Not in game yet" the other way.
- **Get Connected.** With NGM Peon, a short checklist shows each step between your game and Discord, and where it stands: linking your characters (`/ngm link` in Discord) and connecting Discord in WoW (Options, Social) so your guild chat shows in Discord as you, with a button straight to it. A note under them says NGM Desktop is there to help your guild sync faster. It opens by itself after every login and /reload while a step is left (**Not Now** closes it until the next; **Don't Show Again** until the next version of the NGM Addon), and any time with `/ngm connect` or Options.
- **Fixed "Interface action failed because of an AddOn"** when right-clicking a portrait: Do Not Whisper is now only on chat names, never on the target, party or raid frames' menus. The NGM Addon's confirmations also use its own small window now, not the game's shared popups.
- **Safer with NGM Peon's records.** Only an officer's copy can bring them in, so nobody can pass records off as NGM Peon's by naming a character after it.
- `/ngm events check` shows what the game's calendar gives: resets, holidays and how many entries it found.

## 3.0.16

- **One Hall of Fame for everyone, without NGM Peon.** Each member's NGM Addon used to work out the boards from its own copy of guildmates' numbers, so members missing some of them (offline when they came in, or on a version too old to sync) saw different leaders and winners. Now officers' NGM Addons put the boards together every 10 minutes and share them, and everyone sees that same board, with who put it together and when. An officer missing some numbers can't lower it: the higher number for each person wins. Champions are crowned from it too.
- **November counts the same for everyone.** Members on versions before 3.0.8 still shared "This month" counted from when they installed the NGM Addon. November (and "Last month" in December) is now worked out from their all-time numbers, whatever version they're on.

## 3.0.15

- **Level-ups on time.** Guildmates' level-ups in chat could come up to an hour late: the game only sends a fresh guild roster when asked, and the NGM Addon asked only at login and when you opened a tab. It now asks once a minute (not during combat), so a ding shows within a minute. Levels, zones and notes on the Find tab stay current the same way.

## 3.0.14

- **Key bindings for every tab.** The game's Key Bindings now have a Nootropic Guild Manager section with a key for each tab: Find, Upcoming Events, Overview, Hall of Fame, Play Together, Recruitment and Audit. A tab's key opens the window right on that tab, and pressing it again closes the window. No keys are set until you pick them.
- **Pick a sound for new events and one for level-ups.** In Options, Guild Feed, **Show new guild events** and **Show guild level-ups** each have their own **Sound**: Off, five of the NGM Addon's own (**NGM Chime**, **NGM Fanfare**, **NGM Horn**, **NGM Harp**, **NGM Bells**), a few of the game's, and every sound from **SharedMedia** if another addon you use brings it. Picking one plays it. The level-up sound used to be the game's quest-complete sound, so a guildmate's ding sounded like your own quest; if you had it on, you now hear NGM Chime. The NGM Addon's five sounds show up in other addons' SharedMedia sound lists too.

## 3.0.13

- **New events are announced in your chat.** When a raid, dungeon or event from NGM Peon reaches the game, by NGM Desktop, `/ngm peon` or from an officer through guild sync, a line says what it is, when (your time) and where to sign up. Once per event.
- **Guildmates' level-ups in chat**, while you're online ("Pip reached level 31!"), with an optional sound. Both are in Options, Guild Feed, and appear only in your own chat: nothing is ever sent to guild chat.
- **Fixed an error when right-clicking a boss** (for example to set focus): the Do Not Whisper menu entry read the boss's name, which the game now hides from addons. It's left out for anyone who isn't a player.
- **Safer with the game's hidden values.** Whispers and system messages the game hides from addons in some fights are skipped instead of read. Event records no longer leave stray entries in your saved data.
- **A simpler last page in the welcome tour:** no commands, just that the NGM Addon can sync with NGM Peon (ngmpeon.app) to keep your guild's Discord and the NGM Addon in step.

## 3.0.12

- **About says what's shared.** A new What's Shared section (Options, About) lists what your copy shares with guildmates, what only officers see, what never leaves your computer (your private notes), and what goes to NGM Peon and when.
- **More links on About:** What's new and Privacy (both on ngmpeon.app), next to ngmpeon.app and Bugs and ideas. About also mentions NGM Desktop now, and that the NGM Addon isn't affiliated with Blizzard Entertainment or Discord.

## 3.0.11

- **Auto-ranks know when people really joined.** NGM Peon's "days in the guild" counted from when it first saw someone, since Blizzard's roster has no join dates, so members who joined before your guild was linked looked newer than they are. The Guild Master's and officers' codes for NGM Peon (`/ngm discord`, or NGM Desktop by itself) now carry the join dates their game read from the guild log: all of them once, then only new joins.

## 3.0.10

- **Profile dates fixed.** 3.0.9's "Joined" and "since" line showed a wrong number of days, with "ago" twice. Each now has its own line with the real time since: "Joined Nov 9, 2026 (9 days ago)" and "Trial since Nov 10, 2026 (8 days ago)".

## 3.0.9

- **Join date and rank on the profile.** Officers see, right under the online status, when a member joined and since when they've held their rank, with how long ago: "Joined Oct 12, 2026 (5 weeks ago) - Officer since Nov 3, 2026 (2 weeks ago)". It used to be only in the Officer tab's Change History.
- **Badges on a line of their own.** On Discord and champion titles now sit together under the status line, and wrap instead of being cut off after a long zone name.
- **View all in Audit opens the Audit tab.** From a profile shown outside the main window (like the game's Guild window), it ran the search but left the Audit tab closed.
- **Event text from Discord is shown as plain text.** Events you bring in for yourself (not an officer) had any `|` codes in their titles kept, so a title could show as a fake link, color or icon. They're now tidied like everything else the guild shares. (NGM Peon also stops sending them, so this only matters for older copies of its code.)

## 3.0.8

- **Ready for [NGM Desktop](https://github.com/keasbeexd/ngm-desktop/releases/latest)**, the desktop app for NGM Peon and the NGM Addon (Windows, macOS and Linux). With the app installed, the NGM Addon leaves its update for NGM Peon in its saved data at every logout and `/reload`, and the app sends it by itself: the same as `/ngm discord`, without the copy and paste. A member's carries only their own characters' mains and roles. Without the app, nothing changes.
- **NGM Peon's news comes in by itself** with NGM Desktop: events, mains and roles, Discord names and the Hall of Fame load at every login and `/reload`, as if pasted into `/ngm peon` (same rules), and chat says "NGM Desktop sync complete". **Reload and Sync** (bottom right of the window, or `/ngm reload`) does a `/reload` to send your changes and bring the news in now.
- **The Hall of Fame's November is the whole of November.** WoW: Forever opened on 4 November, so everyone started the month at zero: "This month" now counts from then, not from when you installed the NGM Addon, and November's champions (crowned 2 December) are decided on the full month. From December on, every month counts as before. In a guild using NGM Peon, the champion tooltips now say NGM Peon crowns them on the 2nd.
- **Options shows only what your rank can use.** The Recruiting page is for ranks that can invite, and the Officers page for officers; everyone else sees one line saying who uses it, instead of settings they can't change.
- **Clear names.** In-game text calls the three parts the NGM Addon (this addon), NGM Peon (the Discord bot and dashboard) and NGM Desktop (the desktop app).
- **New license from this version: PolyForm Shield 1.0.0.** The NGM Addon stays free, and its code stays public for anyone to read and check. It may be used and changed for anything except building a competing product. Versions up to 3.0.7 stay MIT, as does aigoodandy's original code.

## 3.0.7

- **Invite permission read correctly.** The addon read each rank's "Invite Member" setting from the wrong checkbox (Promote), so ranks that can invite but not promote, like a Raid Leader or Recruiter, counted as unable to recruit for everyone else. Their recruiting (who was whispered, who replied, Do Not Whisper removals) now syncs with the rest of the recruiters, and NGM Peon's Ranks tab shows Invites correctly after the Guild Master's next `/ngm discord` code (Sync tab, step 2). Your own Recruitment tab was never affected.
- Install reminder wording: once per 30 days per player, alts included (README and Options).

## 3.0.6

- **Officers can send step 2.** An officer can now type `/ngm discord` and paste the code on NGM Peon's dashboard (Sync tab, step 2), signing in with Battle.net, so mains, Tank / Healer / DPS and When we play don't wait on the Guild Master. Rank names and permissions still come in only from the Guild Master's code (only their game sees every rank's settings), and `/ngm discord setup` stays the Guild Master's.
- The once-a-day reminder tells officers about step 2 as well, counting from the last code NGM Peon got from anyone in the guild.
- **Install reminders know alts.** Remind someone on their main and their alts show "(reminded)" too, not "(missing)", in the Find tab, tooltips and profiles (which character got it is in the tooltip). Still once per 30 days for the whole player.

## 3.0.5

- **The Hall of Fame matches NGM Peon.** In a guild using NGM Peon, the Hall of Fame tab shows NGM Peon's leaderboards: Blizzard's statistics for the whole guild, addon or not, the same as on its dashboard and in Discord. They come in with `/ngm peon`, and an officer's copy shares them with the guild. Without NGM Peon, nothing changes.
- Screenshots for the WowUp Hub (WowUp's GitHub addon listing).

## 3.0.4

- **Officers are reminded too.** When nobody has brought NGM Peon's code into the game for 3 days, officers get the same once-a-day nudge as the Guild Master (`/ngm peon`, Sync tab step 3), so new events and roles don't wait on one person.
- `/ngm help` lists only what your rank can use: `/ngm discord` for the Guild Master, `/ngm peon` and `/ngm audit` for officers, recruiting for ranks that may invite. Someone else typing `/ngm discord` is told to ask the Guild Master.

## 3.0.3

- **Clearer next steps for NGM Peon.** Every step says where it happens: the dashboard opens with `/ngm dashboard` in your Discord, and its Sync tab steps are numbered to match. `/ngm help` lists the NGM Peon commands in order, with who runs each. Typing `/ngm link` or `/ngm dashboard` in game tells you to type it in Discord instead.
- The welcome tour's last page mentions NGM Peon (and, for the Guild Master, how to set it up). Upcoming Events says where events are made and how they reach the game.
- **Bugs and ideas** on the About page: a link to copy for reporting a bug or suggesting a feature.

## 3.0.2

- **You're told when a new version is out:** at login and /reload, as soon as you hear of it, and every hour after while you're behind, with where to get it (CurseForge, Wago or GitHub). The addon can't go online itself, so it hears of new versions three ways: guildmates who already updated, anyone running NGM in your party or raid, and NGM Peon's code (/ngm peon), which carries the newest release.
- Test builds don't count: someone testing an unreleased version never makes the guild think an update is out.

## 3.0.1

- **Recruiters see the Recruitment tab again.** It follows your rank's **Invite Member** setting in the game, the same as whispers and invites already did; in 3.0.0 only officers saw it.

## 3.0.0

NGM meets your guild's Discord, and looks like it belongs in the game. **3.0 syncs with 2.12**, so guildmates can update at their own pace.

- **NGM Peon, your guild's herald (optional).** NGM Peon is a Discord bot and a dashboard at **ngmpeon.app** that carries word between the game and your guild's Discord: rank roles, events with sign-ups, a guild feed, Social Butterfly from Discord chat and voice, and more. The addon still works entirely on its own; add NGM Peon whenever your Discord should join in.
- **Two codes carry it across.** The Guild Master (or an officer) types `/ngm discord` to make a code for NGM Peon (ranks, rank permissions, mains and alts, Tank / Healer / DPS, when the guild plays, the tabard's colors), and `/ngm peon` to bring NGM Peon's code back into the game (mains, roles, Discord names, champions and events), shared with the whole guild. The dashboard's Sync tab walks you through both, and the Guild Master is reminded after 3 days without a sync.
- **Upcoming Events tab.** The guild's dungeons, raids and nights made on the NGM Peon dashboard: when, how long, who's coming and where to sign up in Discord. Shared with the guild like everything else.
- **Champions from NGM Peon.** When your guild uses NGM Peon, the Hall of Fame's monthly champions come from it (counted from Blizzard's data for everyone), so the game and Discord always agree.
- **The game's own look.** Blizzard's own windows, buttons, side tabs, scroll bars and fonts throughout (every alphabet shows), with the accents (headings, labels, the open tab, bars) in **your guild tabard's colors**, the same as on ngmpeon.app. Any tabard reads well: the colors are brightened or darkened just enough. Without a tabard: herald blue. Messages use the game's own red, green and gray.
- **NGM's banner is the icon**, in your tabard's colors, on the window, the minimap button and the Guild & Communities tab. The icon and theme choices in Options are gone: it's always your guild's.
- **The Guild & Communities tab** sits under Blizzard's own side tabs, spaced and sized like them, wherever they are.
- **Leaner:** the /who and recruiting watchers stop whenever nothing they follow is on screen.
- **Options > About** links to **ngmpeon.app** only: downloads, help, bug reports and NGM Peon.
- **Sharing switches only for what's yours alone:** your recipes and when you usually play. Your spec, professions, statistics and guild chat time are always shared, since they're public anyway (Blizzard's API, inspecting you, guild chat), and everyone online near your level shows in Play Together.

## 2.12.0

Sync, rebuilt from the ground up: lean, stricter, and fast in big guilds. **Everyone in the guild needs 2.12**: older versions don't sync with it (they still see your version, and are told to update).

- **Nothing sent while nothing changes.** No more background checks every few minutes. Changes are sent once, bundled and compressed. When you log in, your copy sends one tiny fingerprint of its data and one guildmate answers: if it matches, that's two short messages and done.
- **Exactly what's missing, from the right person.** If something differs, the two copies narrow it down (32 groups, then the people in the groups that differ), and yours fetches only what it lacks: from each person who wrote it if they're online, otherwise from an officer, with the work spread over the officers online. In a simulated 300-member guild: a login with nothing new costs about 70 bytes, a member back after a few days with 60 changes to fetch is caught up in about 30 seconds, and a brand-new install has everything in about 2 minutes.
- **Members whose guild messages go nowhere.** WoW: Forever sometimes accepts a player's guild addon messages and delivers them to nobody. Their copy now notices within seconds (its own messages never come back) and goes through one online officer: a short hello, an acknowledgement, then their data. The officer passes on only that player's own records.
- **Officers and recruiters follow the game's own rank settings** (Guild Control: **Officer** and **Invite Member**). Change them in the game and the addon follows. Every copy checks each person's current rank, so a demoted or departed officer stops being trusted at once. **Options > Permissions** now only asks what the game doesn't: who may link mains and alts, edit their own profile, and edit guildmates' profiles (the separate Recruit permission is gone).
- **A simpler tooltip, the same everywhere** (the addon's lists, Play Together, and the game's guild roster): the game's own header (name, rank, level, race and class, zone), then main or alt (and whose), spec, role, the two main professions, Discord, their addon version (or, without the addon, whether they've been reminded to install it), and your private note. Usually online and the rest are on the profile.
- **Only guild and officer messages are read** (plus, on officers' copies, those whispers from guildmates). Party, raid and other whispers are ignored.
- **Sync at a glance:** a dot next to the version number in the window: green in sync, yellow working on it, grey nobody online to compare with, red a problem. Hover for details, click to check now. `/ngm sync` shows the same, and `/ngm diag` is shorter.
- Your own records come back on a new install (your usual play hours and Hall of Fame history, from guildmates who have them).
- **Your guild's tabard is the addon's icon** (window, minimap button, the Guild & Communities tab; the Options header and About page keep the addon's own medallion), and the Nootropic medallion the only other choice in Options, and what's shown outside a guild or without a tabard. Everyone moves to the tabard once; pick the medallion again in Options if you prefer it. The Ale Mug and Brewfest Stein icons are gone.
- The tabard looks right at small sizes: the minimap button, the Guild & Communities tab and the Options previews show the guild's emblem on its own background color, with one ring (the button's or tab's own), instead of stray pieces of the game's guild portrait art.
- **A player's main and alts share what's about the player:** their Discord name (all their characters show the one set most recently on any of them; edit it on any and it changes for all), when they usually play (all their characters' hours together), and the addon version (the newest seen on any of them: an alt shows its main's and the other way round; unlink an alt and it shows its own again). Professions, recipes, raid readiness, spec and roles stay with each character.
- The contact note is gone from profiles (only the Discord name is kept).
- **Find:** alts always sort right under their main, whatever the sort (a family goes where its first character sorts), and are tagged "alt" just left of the online icon. The game's guild roster no longer gets an "alt" tag on its rows (its tooltip already says main or alt). A new **Last Online** column ("Online", or how long ago) sorts by who's online.
- **Who Can Craft?** shows each recipe with the icon of what it makes (WoW: Forever gives many crafting spells a placeholder icon), and drops the "green: online now" legend.
- The minimap button's icon sits centered in its ring, with no gap under it (laid out the way WoW: Forever's own minimap buttons are).
- The window is always titled "Nootropic Guild Manager" (the option to use your guild's name is gone).

## 2.11.0

- **New sync, simpler and stricter.** Every copy now checks, per author, the time of their newest record and a checksum over all of them, and asks for exactly that author's records since a time when something differs. A member's check names only themselves (a few dozen characters); officers' checks name everyone, since they pass everyone's data on. The old group checksums, record lists and re-send markers are gone.
- **Members whose guild messages go nowhere.** Rarely, the game accepts someone's guild addon messages but delivers them to nobody, while their whispers still get through. Every guild message normally comes back to its sender, so a copy that hears none of its own back now whispers them to an online officer (2.11 or later), who passes on that member's own records, and only theirs. `/ngm sync` shows whether your guild channel works and who you're sending through.
- **Officers recognised by rank.** Members can't see the officer channel, so they couldn't tell who the officers were, and refused data officers passed on, Hall of Fame champions officers recorded, and install reminders officers sent. The Guild Master's copy now records which ranks are officer ranks (only the Guild Master can), and every copy checks that against the roster.
- **Tighter intake.** Only guild and officer addon messages are read, plus whispers from guildmates to an officer passing their data on. Party, raid and other whispered messages are ignored.
- `/ngm sync <name>` shows what has arrived from that guildmate this session, which shard you and they are on, and how their messages arrive. `/ngm sync` also counts every addon message heard and any that couldn't be read, with the reason.
- Older copies still receive live changes from 2.11 and send theirs, but they no longer repair gaps with it: everyone should update.

## 2.10.1

- Fix: a player with more than one character sharing a first name (say "Mykkie Sickyy" and "Mykkie Frost") could have the addon think they were playing the other one. Everything they sent was then signed with the wrong character's name, and guildmates rightly refused it: their version never showed, and none of their data arrived. The addon now picks the character that's online with your class and level.
- `/ngm sync <name>` shows what has arrived from that guildmate this session: how many messages of each kind, when the last one came, and how many of their records were applied, already known, or refused.
- `/ngm sync` also shows how much of the queue is your own data versus data being passed on, and how often the game held messages back.

## 2.10.0

- Leaner sync. When two copies find their data differs, they now swap a compact list of what each has in the differing parts, and send each other only the records that are actually missing or out of date, instead of re-sending everything in those parts. Catching up after time offline is much faster and uses far less of the game's addon-message allowance.
- Recruitment statuses (the hundreds of "whispered / invited / declined" entries) now sync in their own lane, only between members whose rank may recruit. Everyone else no longer stores or exchanges them, so their own data isn't held up behind them.
- Big records (recipe lists, for example) are sent compressed with the game's own compression, once everyone online with the addon is on 2.10 or later.
- Works with older copies: while anyone online still runs 2.9 or earlier, the old way is used with them.

## 2.9.3

- Fix: a new member's data (version, professions, Hall of Fame…) could take ages to reach anyone, or never seem to. When copies compare data, every copy also passed on every recruitment status and Do Not Whisper entry it knew (600+ in our guild), queuing hundreds of messages, and the member's own records waited behind them. Now a member passes on only their own records, first; officers still pass on everything. The same record is also never queued twice while it's waiting to go out.

## 2.9.2

- Fix: changing someone's rank in the game's guild window could be blocked ("NootropicGuildManager has been blocked from an action only available to the Blizzard UI"). The addon's alt labels on that roster were added in a way that left Blizzard's row data marked as touched by an addon, and the rank dropdown reads that data. They're now added the way Blizzard intends (after their code, without touching it).
- The "alt" label on the game's guild roster sits at the right edge of the name column on every row, with a dark backing, instead of sometimes landing in the Rank column.
- The /who whisper buttons no longer read protected text on screen (it filled the game's error log on every search).
- Opening Options during combat says to wait, instead of being blocked by the game.
- `/ngm sync` also shows how many records from guildmates were refused this session, and the last one with the reason (who sent it, which record, why), to track down a guildmate whose data never shows up.

## 2.9.1

- Fix: some guildmates showed version **"old"** even on the latest version. At login the game first gives only your first name, and the addon announced your version under it ("Deja" instead of "Deja Rollupz"), which guildmates rightly refuse. It now waits until the roster gives your full name, and re-sends your version once every session, so one lost at a quick /reload is fixed at the next login.
- A guildmate whose version hasn't arrived yet now shows a grey **?** instead of a red "old".

## 2.9.0

- **Champion titles:** last month's Hall of Fame champions carry their title all month, in gold on their profile and in tooltips (Find, Play Together and the game's guild roster): "November's Champion: Quests completed, Kills". A person's alts show their main's titles.
- **Champions are crowned on the 2nd** of each month (a day for everyone's numbers to arrive), by the first officer's copy online. The Hall of Fame shows when: "Next champions crowned Tuesday 1 December, 7 pm (in 12 days)" in your own time. On the 1st it says the points are being tallied and when the champions will be crowned, and each card's "Last month" line reads "tallying..." until then. Cards always show the officially crowned champions, so they match the titles. The officer whose addon crowns them gets a chat message saying the winners can now be announced.
- **Recount:** for one day after crowning (until 00:00 UTC on the 3rd), late numbers can still change a winner, for someone whose last session hadn't reached anyone yet. A category only changes when someone has caught up with or passed the crowned number, so an officer whose copy is missing numbers can never undo a correction. The officer whose copy corrects it gets a chat message with what changed, and the Announce button's tooltip notes the champions changed since the last announcement. After the recount day, the month is final.
- **Announce Champions** (officers, top of the Hall of Fame tab): one click posts last month's champions to guild chat, split into lines if needed. Hover first to see exactly what will be posted and who announced them last.
- **Checking Hall of Fame numbers:** when an officer inspects a guildmate, their copy quietly compares the guildmate's real game statistics (the game's statistics comparison) with what the guildmate's addon shares. Officers see the result in that person's tooltip: "match the game", or which numbers are higher than the game says. Nothing happens automatically; an officer can **Hide from Hall of Fame**. Each guildmate is checked at most every 6 hours, only when you inspect them.
- **Security review fixes:** line breaks and other control characters in data from other copies of the addon are now stripped, as for your own edits (they could fake extra lines in tooltips); batch ids from other copies must be the addon's own short ids; Hall of Fame check results travel only on the officer channel, so other members never receive them; Announce Champions only names current guildmates. The Announce tooltip now says when the champions were corrected after anyone's announcement: "Corrected 2 Dec by Marc, AFTER Shawn last announced on 2 Dec".
- The minimap button no longer shows two rings: the medallion's own gold ring is trimmed there, so the minimap's border is the only one. (Other icon styles and the window portrait are unchanged.)

## 2.8.2

- On the Find tab, **(missing)** in the Addon Version column is a button (blue) while someone can be reminded: one click whispers them the install reminder, and it turns into a grey **(reminded)**. Hover it first to see the exact whisper. Offline members show a grey (missing), since whispers need them online.

## 2.8.1

- **Remind to install** shows the exact whisper (with their name filled in) when you hover the button on a profile or the right-click menu entry.
- The reminder text is now edited in a multi-line box under **Options > Install Reminder**, saved as you type, with a length counter (whispers top out at 255 characters) and a **Default Text** button. Add your Discord invite to it if you'd like the reminder to cover that too.

## 2.8.0

- **Social Butterfly** on the Hall of Fame: hours spent in guild chat conversations. The day is split into 15-minute blocks; a block counts when you and at least one guildmate both spoke in it, at most 8 blocks a day, so ten messages in a row count once and talking to yourself counts for nothing. Only the time is shared, never what was said (part of **Share my statistics**).
- **Champions:** each Hall of Fame card shows last month's champion at the bottom. Winner takes all; a tie makes everyone at the top a champion.
- **Most Champion Wins**, a new card: titles won, all time and by month. Titles are written down by an officer's copy of the addon on the 3rd of each month (once everyone's numbers have arrived), so nobody can award themselves one.
- **Mains and alts always count as one person** on every Hall of Fame card and for champions: their numbers (and Social Butterfly hours) add up. The Hall of Fame's "Count alts" box is gone (Overview keeps its own).
- **Harder to cheat:** the game only lets an addon read its own player's statistics, so an edited copy could lie about its own numbers. Every statistic now has a generous ceiling (per day of play since WoW: Forever opened, and per month), a month can never beat all time, and anyone whose shared numbers break a limit is left out of the Hall of Fame. Officers can also **Hide from Hall of Fame** (right-click on Find) anyone whose numbers look wrong; it's shared and audited.
- Install reminders can only be sent in your own name and only about guildmates (an edited copy could otherwise have blocked reminders for the whole guild).

## 2.7.3

- **Remind to install:** guildmates without the addon show **(missing)** in the Addon Version column. Right-click them on Find, on the game's guild roster, or use the button on their profile, to send a one-click whisper saying why the addon is worth having and where to get it. Shared with the whole guild: each person is reminded at most once per 30 days, and the column then shows **(reminded)** with who did it. Edit the text in **Options > Install Reminder Text** (`$first`, `$name` and `$guild` are filled in). Search `is:missing` lists everyone without the addon.
- **Hall of Fame:** a line under the totals shows how many guildmates aren't on the board yet (no addon), with a button that lists them.
- **Discord names** show with an @ (`@keasbeexd`), whether or not you typed one, and copying gives the plain name. Profiles with a Discord name get an **On Discord** badge.

## 2.7.2

- **Fix: syncing between guildmates on different server shards.** WoW: Forever quietly tags every name with the shard the player lives on (for example `-CAMWOWUS1Realm2PvP` for one guildmate and `-CAMWOWUS2Realm2PvP` for another), so each copy of the addon filed the same person under a different name. Shared data did arrive, but landed on a name that wasn't on the roster: guildmates didn't show as using the addon, their spec, hours and Hall of Fame numbers were missing, and some of their changes were refused. Names are now stored without the tag, data from older copies is tidied as it arrives, and your saved data is tidied once when you log in (duplicates merged, the newer record kept, private notes combined).
- **Everyone should update.** 2.7.2 reads data from older versions, but older versions can't read what 2.7.2 sends.
- Fix: the recruitment whisper button (the envelope) could appear on the Guild & Communities roster, on your own row, after a /who search that included you. It now stays on the /who list, and never shows for you or a guildmate.

## 2.7.1

- Overview: the counts and percentages next to each bar no longer run into the bar.
- Play Together: the level and how far it is from yours (for example "Level 21 (-6)") is no longer cut off.
- README and addon pages now have in-game screenshots of every tab.

## 2.7.0

- **Overview tab** for everyone: how many of each class, level band and profession, and **When we play**, a week heatmap of how many guildmates usually play in each two-hour block (from the hours they share; hover for who). Click a bar to list those members on Find. Counts members online in the last 7, 30 or 90 days, or everyone; each person once as their main unless **Count alts** is on. `/ngm overview`.
- **Hall of Fame tab** for everyone: guild leaderboards from the game's own character statistics, the top five for quests, kills, dungeon and raid bosses, dungeons entered, honorable kills, battlegrounds and duels won, epics looted, deaths (and from falling), flights, hearthstones, fish and hugs, with guild totals. All time, this month or last month; alts added up under their main unless **Count alts** is on. Each member's addon shares their own numbers, never gold; **Share my statistics** in Options > Sharing turns it off and clears them. `/ngm hof`.

## 2.6.3

- Fix: the close button (X) did nothing in combat on every window: Who Can Craft?, profiles, the main window, Do Not Whisper, custom messages, the Invite prompt, the member picker and the welcome tour. They close straight away now. (Escape already worked.)

## 2.6.2

- Fix: whispers stuck needing **Send Next** for every one. If the game blocked a single automatic whisper, the addon switched to click-to-send and saved that for good. It now lasts only until a `/reload` or your next login, and updating to 2.6.2 switches everyone back to automatic. `/ngm diag` shows whether whispers are automatic and, if the game blocked one, what and when.

## 2.6.1

- The Find tab's **Sort** button is gone again; sort by clicking a column header.
- **Every column is shown by default** except Second Name: Level, Class, Location, Rank and Addon Version now start on, so you can sort by level or rank straight away. If you never changed your columns, they switch over once; if you did, yours are kept (Options > Reset > List Columns, or right-click a header > Show all, gets the new default).
- The Version column is now called **Addon Version**.

## 2.6.0

- A Sort menu on the Find tab (removed again in 2.6.1).

## 2.5.3

- The first release uploaded to CurseForge and Wago (2.5.2 only reached GitHub). No changes in game.

## 2.5.2

- Now on **CurseForge** (https://www.curseforge.com/wow/addons/nootropic-guild-manager) and **Wago Addons** (https://addons.wago.io/addons/nootropic-guild-manager), as well as GitHub. Every release goes to all three, so install from whichever app you use; WowUp finds it on any of them.

## 2.5.1

- **Sync limits**: a guildmate's copy can't flood everyone's saved data: values are capped at 4,000 bytes, recipe lists need a real profession ID (at most 12 per member), and a non-officer can add at most 500 new records per 10 minutes.
- Releases are now published automatically (GitHub today; CurseForge and Wago once their projects exist). See docs/PUBLISHING.md.

## 2.5.0

- **Welcome tour** on first launch (and once for everyone updating): a page per tab, your sharing choices, your profile basics (Discord, contact note, roles), and for the Guild Master the permissions. Reopen it from Options or `/ngm welcome`.
- **Sharing options** (Options > Sharing): Share my spec and professions, Share my recipes, Learn when I usually play, and Show me in Play Together. Turning one off stops sharing it and clears what was already shared; hiding from Play Together is respected by everyone's copy.
- Fix: when someone stops sharing their spec and professions, guildmates' copies drop them right away instead of after a reload.

## 2.4.0

- **Who Can Craft?** Every recipe your guildmates know, searchable, with online crafters first. Recipes are shared automatically when someone with the addon opens one of their profession windows (only recipes they've learned, never someone else's linked list). Open it from the Find tab's **Who Can Craft?** button or `/ngm craft <name>`. Each profile's professions show a **Recipes** button.
- **Raids tab on profiles.** Raid readiness worked out by each member's own addon: the Onyxia attunement (Drakefire Amulet, from quest 6602 Horde / 6502 Alliance or the amulet itself) and the Brooch of the Wardens for The Barrow Deeps' prison. The Barrow Deeps and Hyjal Summit need no attunement.
- **About page** in Options: what the addon does, credits, and links to the maintainer's site, the Nootropic Discord and the GitHub page.
- **New icon**: the Nootropic Medallion, the addon's own artwork (also the logo on GitHub), is now the icon on the window, the minimap button, the Guild & Communities shortcut and the AddOns list. The game's Ale Mug and Brewfest Stein icons and your guild emblem are still choices in Options.
- A **How It Works** introduction at the top of Options.
- Documentation: in-game introductions, this changelog, `docs/ARCHITECTURE.md`, and an offline test suite in `tests/`.

## 2.3.0

- **Play Together** tab for everyone: guildmates online near your level (your zone first) and guildmates who usually play at this hour. `/ngm play`.

## 2.2.1

- The **Recruit** permission defaults to officers (guilds that already picked ranks keep their choice).
- New **Edit their own profile** permission, everyone by default.

## 2.2.0 — first public release

- **Sync checks the sender.** A shared record only counts if the player who sent it may make that change; only officers may pass on other people's records; permission settings only count from the current Guild Master. Before this, any guildmate could forge someone's profile or the Guild Master's permissions with a hand-made addon message.
- Escape codes in shared text are defused; oversized chunked messages are refused.
- Taking someone off the Do Not Whisper list needs the Recruit permission (anyone can still add).
- Cleanup of code left from removed features.

## 2.1.10

- Guild invites by copy and paste: the Invite prompt shows `/ginvite First Last` to copy (Ctrl+C), then Enter, Ctrl+V, Enter. WoW: Forever blocks every invite that comes from an addon, including `/ginvite` put in the chat box by one.

## 2.1.9

- Whispers read like a person typed them: first name (new `$first` token), "I'm recruiting for...", and a question instead of "Just reply invite". `yeah` joined the invite keywords.

## 2.1.8

- Invite tried putting `/ginvite` in the chat box (still blocked; see 2.1.10).

## 2.1.7

- The secure Invite button stays above the visible one (it could slip underneath and miss clicks). Invite added to `/ngm diag`.

## 2.1.6

- Invites through a secure `/ginvite` button, replacing the popup that called the blocked invite function (still blocked on Forever; see 2.1.10).

## 2.1.5

- Built-in class messages rewritten in the default message's voice.

## 2.1.4

- **Do Not Whisper window** (`/ngm dnw`): the permanent list plus everyone whispered in the last 14 days, with the time left.
- **Add to Do Not Whisper** on the right-click menu of names in chat and on unit frames.
- Whispers per hour is a setting (40 by default).

## 2.1.3

- Whispers fit WoW's 255-character limit with Forever's two-part names: a shorter default message, first name only when needed, never cut mid-word. Editors show the longest a message can get.
- `no` joined the Do Not Whisper words, and only answers to the addon's own whisper can put someone on the list.

## 2.1.2

- Options text and checkbox hints wrap instead of overlapping or running off the page. Settings left over from tags cleared.

## 2.1.1

- Options page text overlap fixed; new default recruitment message.

## 2.1

- **Roster change log** in the Audit tab: joins (with who invited), rejoins, leaves, kicks, promotions and demotions from the guild event log, plus level-ups, note changes and name changes from the roster. Join dates and "rank since" on profiles.
- Tags removed. New sync protocol (5).

## 2.0

- Launch release for WoW: Forever, slimmed down from aigoodandy's 1.x: guild reviews, ratings, map sharing, polls/stats/goals, kudos, About me/status/pronouns, the compact roster, the recruiting bar, roster export and tab customization removed. Hybrid with the game's Guild & Communities roster. Guild Master permissions. MIT licence.
