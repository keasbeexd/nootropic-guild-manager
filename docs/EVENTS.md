# Events made in game, and in-game sign-ups (3.1)

Design for the NGM Addon and NGM Peon (ngm-hub). Decided with the user on
2026-11-25.

## What players get

- **Create** on the Upcoming Events tab: kind (Dungeon, Raid, Event), title,
  date and time (your own), length, description. The same lengths as NGM
  Peon's form.
- **Edit** and **Cancel** on the event's card: your own events; officers
  anyone's (with NGM Peon: its managers). An event made in game stays
  editable in game after NGM Peon posts it.
- **The card mirrors the Discord post** (with NGM Peon): "Cancelled:" before
  the title in red, how long until it starts, the same sign-up lists, and
  sign-ups closed once it starts or is cancelled. A card stays as long as its
  post does: NGM Peon's "Clear old posts" after the event ends, or after it
  was cancelled (on either side). With Never, or without NGM Peon: until the
  event ends.
- **Reminders** as NGM Peon's: at the post's reminder time, a chat line for
  each event you're signed up for (not Can't come), once.
- **Out of sync, said so:** every change made in game (create, edit, cancel,
  sign up, change character) says in chat who sees it now and when Discord
  gets it, and its card keeps an orange "... not on Discord yet" line until
  NGM Peon has it (Send to Discord does it at once with NGM Desktop). On
  Discord and the dashboard, the same note the other way: in game after the
  next update.
- **Sign up** on every event's card: Tank, Healer, DPS, Tentative, Can't come
  for dungeons and raids; Going, Tentative, Can't come for events. Role limits
  and the bench as NGM Peon's (dungeon 1 / 1 / 3 by default). You sign up as
  your main; Change character picks an alt, as on Discord.
- Guilds **without NGM Peon** get all of this through guild sync. Guilds
  **with NGM Peon** get it both ways: made in game, posted in Discord; signed
  up in game, counted on the Discord post, and the other way round.

## Who may create

- **With NGM Peon** (the guild has `GS:peon`): NGM Peon's Event Settings, sent
  to the game as `GS:evranks` = `dungeon=<rank>;raid=<rank>;event=<rank>;officers=<0|1>;keep=<minutes|->`
  (the lowest rank that may create that kind, `-` = managers only; officers:
  whether the dashboard's "Officers can change settings" makes them
  managers; keep: "Clear old posts" in minutes, `-` = Never, so a cancelled
  event leaves the game with its post). Managers always may: the Guild Master, officers if that's on.
  (Discord's Manage Server permission also makes a manager on the dashboard;
  the game can't see it, so those people create on the dashboard.) A member
  has at most 10 upcoming events of their own, as on the dashboard. The
  Create button only offers the kinds your rank may make.
- **Without NGM Peon:** the Guild Master and officers.

## Records (Core/Records.lua)

Every copy judges each record by these rules, as for all records.

    EG:<id>            an event made in game
                       "kind;starts;minutes;creator;state;title;description"
                       id: base-36 creation time + 2 random base-36 digits
                       creator: the character that made it (kept on edits)
                       state: "" on, "x" cancelled
                       numbers base 36; no tabs or line breaks; "|" sent as "/"
    ES:<event>:<member>  a sign-up: "part;picked;time"
                       event: "g<EG id>" or "p<NGM Peon id>"
                       part: tank, healer, dps, going, tentative, absent ("" = withdrawn)
                       picked: the character brought ("" = the member's main)
                       written by the member themselves only
    GS:evranks         who may create, from NGM Peon (above)
    LK:<member>        "1": this character is linked to NGM Peon (written by
                       NGM Peon only; "" = unlinked)
    EL:<NGM Peon id>   NGM Peon's post for an event:
                       "<EG id>;<tank>,<healer>,<dps>;<remind>;<cancelled>[;<EV value>]"
                       (the event made in game it came from, "" if made on the
                       dashboard; its role limits, "" = no limit; its reminder,
                       minutes before, and when it was cancelled, base 36, ""
                       if not; a cancelled post carries its event as an EV
                       value, since NGM Peon no longer lists it as upcoming;
                       written by NGM Peon only)

- `EG` may be written by the creator (if allowed to create that kind) and by
  officers; edits keep the creator. Past events stop being editable once
  they've started; records for events over 7 days ago are dropped (ttl).
- `ES` is self-only. Sign-ups close when the event starts, as on Discord.
- An event made in game is listed at once for the whole guild.

## With NGM Peon

Nothing new travels in its own line type: NGM Addon 3.0 refuses NGM Peon
codes with lines it doesn't know, so everything below is records (`R` lines,
which 3.0 skips by record type) or extra fields on existing lines.

**Game to NGM Peon (NGM2, NGM Desktop or `/ngm discord`):** `EG` and `ES`
records join M, RL and JN in the `R` lines, under the update code's trust
rule: an officer's or the Guild Master's code carries everyone's, a member's
only their own. A `got` line says how far the game has NGM Peon's news, so
the dashboard can say what isn't in game yet.

- `EG`: NGM Peon posts it in the kind's channel (Event Settings) with its
  default limits, or edits or cancels the post it made for it. It checks the
  creator's rank against Event Settings (the creator's character must be
  linked: that's how NGM Peon knows the rank, and whose event it is). Each
  `EG` id is posted once (events.game_id).
- `ES`: the sign-up counts on the Discord post (as the character picked, or
  their main). With NGM Peon, a player with
  no linked character signs up in game too, shown by the character's name
  (Discord's buttons still need a link), and the event card and the chat line
  after signing up recommend linking. Once any of their mains and alts is
  linked, the character they're on and the one they bring must be linked, else
  there are no buttons but "Not all your characters are linked". NGM Peon
  never takes an unlinked character's `ES` for a linked person. It keeps an
  unlinked sign-up against the main's character, and moves it to the Discord
  account on linking (or to the main once mains and alts say so): the newer
  entry stays, and the other name comes back as "" so nobody shows twice. An
  unlinked member has no NGM Desktop upload of their own, so theirs reaches
  NGM Peon with the Guild Master's or an officer's.

**NGM Peon to game (NGMP1, NGM Desktop or `/ngm peon`):**

- `EL:<id>` records link NGM Peon's event to the `EG` it came from, so the
  addon lists it once, as NGM Peon's, with its Discord post; and carry the
  post's role limits. (An `E` line can't grow: the `EV` record it becomes
  ends with the description, and 3.0 copies check its shape.)
- Sign-ups on a linked event: in game they're written under NGM Peon's id
  (`ES:p<id>:...`); ones written before the link (`ES:g<EG id>:...`) are
  read with them, newest per member wins.
- Every sign-up NGM Peon has comes back as `ES:p<id>:<member>` records
  written by NGM Peon (each member's main as the member name; "" for
  none, a withdrawal from the game included), at the time it last changed,
  and a second after the game's for a change that came from the game. So
  NGM Peon's copy replaces the game's (newest wins, whatever the member's
  name), and the game knows a sign-up is on Discord exactly when the newest
  copy is NGM Peon's.
- `GS:evranks` as an `R` line, and `LK:<member>` for every linked character
  (cleared when they unlink). After linking, the addon counts them as linked
  from the next update from NGM Peon; Discord's buttons work at once.
- `EL` also carries the post's reminder (the game reminds those signed up at
  the same time) and, once cancelled, when; a cancelled post isn't upcoming,
  so its `EL` carries the event itself, sent while the post is up.
- `at` (when the code was made) and, through NGM Desktop, `mine` (how far
  NGM Peon has that computer's own changes): with `has`, these tell each side
  what the other has (docs/ARCHITECTURE.md, NGM Peon).

Each event is edited where it was made: events made on the dashboard show
"Made on the dashboard: edit it there" in game where Edit would be (to
managers), and events made in game show "Made in game: edit it there" on the
dashboard's Create Events tab.

## The window

The Upcoming Events tab gets Create Event and Send to Discord; cards get the
sign-up buttons, Change character and Edit (Cancel Event is in the form); the
form is a popup window. Both are registered with the gamepad interface
(docs/CONTROLLER.md) and use buttons, steppers and edit boxes, so smart
navigation finds them.

## Status

Built in 3.1.0, on both sides, with tests: records and rules, the form,
sign-ups, NGM Peon posting, editing, cancelling and sign-ups both ways,
cards that mirror the Discord post, reminders, and the in-step notes. NGM
Peon is deployed before the NGM Addon's tag (an older NGM Peon refuses the
new NGM2 lines).
