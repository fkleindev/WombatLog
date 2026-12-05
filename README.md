# WombatUI (formerly WombatLog)

**A modern interface for World of Warcraft, built around a better combat log.**

WombatUI gives the game's interface a fresh, consistent look: unit frames,
nameplates, action bars, minimap, chat, quest tracker and more, all with rounded
panels, soft shadows and smooth animations. At its heart is the combat log it started
as: a clean, live feed of your own fights that no other part of the UI does for you.
Every part is optional, so you can use all of WombatUI or just the pieces you like.

| Client | Version | Where hits come from |
| --- | --- | --- |
| WoW Forever | 1.60.1 | Estimated from the events addons may still read |
| Classic Era (incl. Hardcore, Season of Discovery) | 1.15.9 | Exact, from the combat log |
| TBC Anniversary | 2.5.6 | Exact, from the combat log |
| Mists of Pandaria Classic | 5.5.4 | Exact, from the combat log |
| Retail (Midnight) | 12.1 | Estimated, best effort (see below) |

## The combat log

What sets WombatUI apart. Your combat events show up in a borderless, transparent
window that fades in when combat starts and fades out a few seconds after it ends:
every hit, heal, miss and proc you deal or take, readable at a glance, with live
numbers on top. On Forever and Retail, where addons can no longer read the combat log,
WombatUI rebuilds the feed from the events that are still allowed (see
[How it works and its limits](#how-it-works-and-its-limits)).

- A scrolling feed of your own combat events: each row has the spell icon, the
  amount and the spell name, colored by school or event type.
- Your outgoing events line up on the left and incoming ones on the right.
- Running DoTs get one pinned row each, which counts up its damage, ticks and crit
  ticks and shows the time left. When the DoT ends, the row scrolls away.
- Crits stand out: a bigger gold number with a pop-in animation, a flash and a
  light sweep, a gold icon border and a CRIT tag.
- The header shows live DPS and HPS, a fight timer, damage dealt and taken, and the
  biggest hit of the fight.
- **Swing timer** built into the log window, for main hand, off hand and ranged
  auto-attacks.
- **Crit alerts**, both optional and independent of each other: a pop-up over your
  character and a sound whenever you land a crit.
- **Crit streaks and records:** crits in a row grow a "x3 CRIT STREAK" banner with a
  rising sound, and beating a personal record shows "NEW RECORD!" with a fanfare.
- **Proc alerts** for buffs you choose, such as Clearcasting.
- **Fight summary** after each fight, plus a **journal** with your fight history,
  personal records and session stats.

## A modern interface

The game's own frames in WombatUI's look. They stay the game's underneath, so clicks,
menus, Edit Mode and other addons keep working. Each one is off by default.

- **Modern unit frames** for you, your pet, your target, its target, your party and your focus
  (not on Classic Era, which has none): a round, square or no
  portrait with a level badge, slim bars on a rounded panel, the name and health in
  the bar. Elite, rare and boss units get an ornament around their portrait in
  their own color, with a glint running over it (as fast and bright as you like)
  and an optional outline in a color of each kind's own. Each kind
  can wear its own style: blades, a classic dragon resting its head on the
  portrait, a laurel wreath, a crown, flames or a halo of rays. You can give
  yourself an ornament of your own, with its own style, color and glow. Lost health trails behind the bar,
  heals flash green, low health pulses red, a new target slides in, the frame glows
  in combat and the portrait shakes when hit. The bars glide to new values, and your
  power bar marks what the spell you cast will take, like the resource display. Blizzard's frames keep working
  underneath (clicks, menus, auras, Edit Mode). Your party gets the same look, smaller
  than your own frame like the game's or, if you like, just as big, with the spacing
  between them of your choice, their pets, offline, dead and ghost shown in the bar,
  members out of range faded, and a preview to set it all up without a group
  (Retail's raid-style party frames stay as they are).
- **Nameplates** in the same look in place of the game's, for enemies and allies
  (allies can show just the name): the name above or in the bar, level and the elite
  ornament, health, the raid icon, a cast bar under it (with its own color for casts
  you can't interrupt), the auras you put on the unit plus any you list (and a list
  of ones never to show), quest mobs marked, the target glowing and a little bigger,
  threat colors that turn around for tanks, an execute mark, and the unit frames'
  damage trail, heal flash and smooth bars. Size, look and stacking are yours to set.
  The game's plates keep working underneath; in dungeons and raids friendly plates
  stay the game's.
- **Action bars:** flat buttons with rounded corners, your own border, background
  and state colors, a panel behind each bar, soft hover, press and "ready"
  animations, no gryphons or bar art, and key bindings and macro names that can be
  hidden. The bag bar and the micro menu (spellbook, talents and so on) can get the
  same look. Blizzard's own XP bar and quest tracker can be hidden.
- **Minimap** in the same look in place of the game's: square with rounded corners
  or round, with a border and shadow, the zone name above it (in its PvP color,
  click for the world map), the clock below (local or server time, 12 or 24 hours,
  click for the calendar, right-click for the stopwatch, a mark for calendar
  invitations) and your coordinates on it. Mail, tracking, queues and the dungeon
  difficulty sit in its corners, zoom buttons beside them, and it zooms back out
  after a while. The other addons' minimap buttons gather in a drawer beside it, in
  the same look, opening on a click or always there. It fades in, pulses on new mail
  and glows in combat. Size, scale and place are yours to set.
- **Chat** in the same look: the game's chat windows get a rounded panel with border
  and shadow, flat tabs with a mark under the active one and a glow for news, and
  the input box below in the color of the channel you type in. The game's buttons
  make way for a menu (copy the chat, social, channels) and a jump to the newest
  line. Short channel names, timestamps, names in class colors with their level,
  clickable web links, your name highlighted, a sound on whispers, the arrow keys
  paging through what you sent, and panel and text fading when nothing happens. The
  windows stay the game's.
- **Tooltips** in the same look: a rounded panel with border and shadow, the border
  in the color of a player's class, a mob's reaction or an item's quality, and fonts
  of your choice. Units get their name in class color, a health bar inside the
  panel, their target (">> YOU <<" when it's you), their guild with the rank and the
  unit frames' ornament for elite, rare and boss mobs. Item and spell IDs on request,
  an anchor of their own you can drag anywhere, or at the cursor over the world.
- **Quest tracker:** a modern list of the quests you watch, in place of the game's
  quest tracker (hidden while it's on). Each quest shows its objectives with a bar for
  every count; progress fills the bar and lights the objective up, a quest that gets
  done flashes and says it's ready to turn in, and quests glide in, out and into place.
  Click a quest to follow it: on Retail that's the game's focused quest with the arrow
  and waypoint, elsewhere WombatUI keeps its own per character, which the quest
  progress cards follow too. Shift-click opens the quest log, right-click offers follow,
  share, fold and stop watching. Each quest folds to its title, the header folds the
  whole list, and it can fold up by itself in combat. A compact view shows each quest
  on one line with one bar, and only the followed one in full. On Retail it also lists
  watched world quests and the bonus objectives around you. Quest items get buttons
  beside the list that keep working in combat. It can also grow upward: the header
  sits at the bottom and the quests stack up from it, for a tracker low on the screen.

## In combat

- **Personal resource display** under your character: health, power, druid mana,
  combo points and a cast bar. While you cast, the power the spell will take
  shimmers on the bar.
- **Spell reminders:** icons that light up while a spell you chose wants attention,
  either because it just became usable (Riposte after a parry, Overpower, Execute)
  because its buff on you is missing or about to run out (Battle Shout, Arcane
  Intellect), or because your debuff on your target is missing or about to run out
  (DoTs, Sunder Armor, Hunter's Mark), or because your target is casting something
  you can interrupt (Kick, Pummel, Counterspell). On Forever and Retail, where auras are hidden
  from addons in combat, reminders go on from what they last saw and from your own
  casts. Each reminder can show the key to press and play its own sound;
  WombatUI brings a set of soft sounds made for this (soft bell, double ping,
  pluck, marimba, glass, ready, wood block).
- **Range indicator:** a small dot (or the spell's icon) on nameplates shows whether
  they are in range of your spell, green in range and red out of range. Enemies and
  allies each get their own spell, picked automatically for your class or chosen by
  you, so a priest checks Smite on mobs and Flash Heal on the group. Only a frame of
  its own hangs on the plate, so it works next to other nameplate addons. Friendly
  nameplates need to be switched on in the game (Shift+V), and in dungeons and raids
  the game doesn't hand them to addons.
- **Global cooldown ring** at the mouse cursor that runs down during the global
  cooldown and changes color in the spell queue window, when the game already takes
  your next spell.

## Leveling and quests

- **Kill alerts:** a rewarding pop-up when a mob you fought dies, with the XP you got
  counting up, "LEVEL UP!", a multi-kill counter and a sound that rises with each
  kill in a row (your XP bar can fill under it, too). Quests you turn in get the same
  pop-up with the quest's name.
- **XP tracker:** a small XP bar on a dark panel with rounded corners, hanging from
  the top edge of the screen. When XP comes in it grows downward, fills with a glow,
  lights up the XP just gained and opens up to show "+342 XP" counting up, followed
  by where it came from ("+342 XP · Defias Thug", a quest's name, "Discovery"), and
  your exact XP ("12,345 / 20,000 XP"), then settles back. XP from kills colors
  the whole fill red (a color of its own), XP from quests in the quest alert's
  color, until the bar's animation takes over. More XP while it is big keeps it big
  and adds up. Moving the mouse over it opens it, too. An animation keeps the bar
  moving, also while it is open, and steps aside while XP comes in (waves, stripes,
  rainbow, sparkle, shine, pulse or liquid), on the filled part, the whole bar or with its own animation for the
  empty part.
- **Quest progress:** a card that pops up when one of your quests moves on, with all
  its objectives. The one that just changed lights up with a "+1", and every "kill X"
  or "collect X" objective has a bar that fills from the old count to the new one
  (bonus objectives show their percent on Retail). Objectives just done get a check
  mark, and a full bar folds away after a moment to save room (objectives that were
  already done show without one). When the last one is done the card says "Quest
  complete!". Several quests at once stack. It pops up freely or hangs under the XP tracker, can wait until the
  fight is over, and can replace the game's yellow "Kobold Vermin slain: 3/10".
  A quest with a time limit keeps its card on top until it is done, with the time
  left next to its name and a bar that runs empty, yellow in the last minute and
  pulsing red in the last 15 seconds. Optionally the quest you follow (the focused one
  with the arrow, or the first in the quest tracker where there is none) keeps its
  card up too, under those.
- **Flight path timer:** shows up by itself when you take a flight path: where you
  come from and where you are going as two map pins joined by an arc, a gryphon, wind
  rider or bird (by your faction, or your pick) flying along it, the time left and when
  you arrive. The first times are worked out from the game's own flight routes and
  marked with ~; every flight is measured, so a route you have flown shows its real
  time and the other estimates adjust to how fast flights really are. Stops on the way
  count, a `/reload` in the air keeps the timer, and the flight map's tooltips show the
  flight time too. Movable.
- **Sparkles:** quest objects glitter again on Forever, as they did in Classic. The
  game's own sparkle (a hidden setting there) is kept on, also after a graphics preset
  switches it off. On top of that, the object in front of you (quest object, corpse
  with loot, herb or ore vein, each on its own) can get an effect of WombatUI's:
  sparks, a glow, an icon with an arrow or a beam of light, with a subtle, normal or
  strong preset, size, opacity, speed, number of sparks and a color per kind. It is
  dim until you can reach the object and grey when your skill is too low. It uses
  the game's interaction target (about 15 yards) and switches on its "Enable Interact
  Key"; the old values come back when the effect is off. The idea comes from the
  Forever addons that do the same, such as Forever Loot Sparkles.
- **Session tracker** for leveling: XP per hour, time and kills to the next level,
  kills, deaths and money.

## Bags and tools

- **Quest items:** items a quest in your log still asks for but that aren't quest
  items themselves (cloth, ore, meat for a turn-in) get a glow around their slot and a
  quest icon in your bags (colour, pulse and icon size adjustable), and their tooltip names the quest and your progress. At a merchant a
  right-click on one asks before it is sold; if one is sold anyway (dragged onto the
  merchant, or from a bag addon), you're offered to buy it back. Works in the game's
  bags, Bagnon, AdiBags and Baganator; the tooltip and the buy-back offer work with
  any bag addon.
- **Bag slots:** bags show on their icon how many slots they have, in the colour of
  their kind, and special bags (herbs, soul shards, leather, enchanting, quivers, ammo
  pouches, ...) a small icon of what they take. In the bags, on the bag bar and on the
  bank's bag slots. Works in the game's bags, Bagnon, AdiBags and Baganator.
- **Macro builder:** build macros from blocks instead of typing them. Each line is a
  command (/cast, /use, /castsequence, /target, /startattack and more) with its
  parts, each part a row of condition chips (Shift, @mouseover, @focus, enemy, in
  combat, "or" groups) and a slot you drag spells from your spellbook or items from
  your bags into. Existing macros open as blocks, a counter keeps an eye on the 255
  characters, a check flags unknown spells and conditions, and each line shows live
  what it would do right now (hold Shift, change your target). Saving writes the
  macro straight into the game's macros, general or for this character, ready to
  drag onto a bar. `/wl macro`, Ctrl-click on the minimap button or the "Builder"
  button in the game's macro window.
- **Minimap button** and an addon compartment entry.

## Settings and languages

- A **welcome screen** on each character's first login: every feature with a short
  description and a switch, plus the language. `/wl welcome` brings it back.
- A settings window of its own with live preview, color pickers, filters, search and profiles.
- Available in English, German, French, Spanish and Italian. It follows your game
  language by default and can be switched in the settings.

Every feature can be turned off on its own in the settings.

## Installation

1. Download or clone this repository.
2. Copy the folder to `<WoW install>\<_client_>\Interface\AddOns\WombatLog` of your
   client (for example `_classic_era_`, `_anniversary_`, `_classic_`, `_retail_`). The folder
   must contain `WombatLog.toc` and the `Media` folder.
3. Restart the game, or `/reload` if it was already running.

## Usage

| Command | What it does |
| --- | --- |
| `/wl` | Opens the settings window (also from Esc > Options > AddOns > WombatUI) |
| `/wl welcome` | Opens the welcome screen: every feature with a switch, and the language |
| `/wl test` | Runs a fake fight (with a crit streak, a sample record and a proc) so you can see everything outside combat |
| `/wl journal` | Opens the journal: fight history, records, session |
| `/wl macro` | Opens the macro builder |
| `/wl session` / `/wl session reset` | Shows or resets the current session |
| `/wl unlock` / `/wl lock` | Lets you drag the window to a new place |
| `/wl reset` | Resets the current profile to defaults |
| `/wl trace` | Prints the raw hits, casts and swings to chat with timestamps (toggle) |
| `/wl debug` | Shows whether your health and power are readable right now, and any texts missing from the current translation |

While the settings panel is open, the window shows a sample feed that updates as you
change settings.

## Settings

The settings open on an **Overview**: every feature with its on/off switch, a Test
button and a button to its settings, plus "Unlock everything" to move all of them at
once. The sidebar groups the features under *Combat*, *Leveling & quests*, *Interface*
and *General*. Bigger features are split into sub-tabs along the top; their first one
holds the on/off switch and the same *Position* block everywhere (unlock, reset
position).

The **search** at the top right finds any setting by name: typing lists the matches
as "Feature » Sub-tab » Setting", and a click (or Enter for the first one) goes there
and lights the setting up.

- **Combat log**
  - *Layout:* window width, max rows, row height and spacing, row background
    opacity (0 = fully transparent), spell icons and names, incoming and outgoing
    events each on the left or right, newest row on top or bottom, dimming of older rows, an optional border
    around the window (color, thickness, spacing, background), fonts (built-in plus
    LibSharedMedia), text sizes, outline, short or full numbers.
  - *Header:* which header parts to show (DPS, HPS, timer, totals, biggest hit).
  - *Crits:* each crit effect on or off, pop size, crit number size and the crit
    highlight color.
  - *Colors:* each event type and the seven damage schools.
  - *Events:* which event types to show, pin running DoTs (on by default: one
    counting row per DoT instead of a row per tick; the minimum amount and "only
    crits" filters then don't apply to DoT ticks), minimum amounts, "only crits"
    filters and the strict group filter.
  - *General:* on/off, when the window shows (only in combat or always), how long it stays
    after combat, fade times, clearing the log when a new fight starts, drag to
    move, X/Y position, scale, window opacity and frame layer.
- **Crit alerts:** *Visual* (the pop-up, its position, look, fonts and outline), *Sound*, and
  *Streaks & records* (see below).
- **Proc alerts:** *General* (on/off, sound, position), *Buffs* (type a name or spell ID, or
  pick from the buffs you gained recently) and *Look* (size, color).
- **Spell reminders:** *General* (on/off, only in combat, how early buffs and
  debuffs count as running out, position, sound), *Spells* (type a name or spell ID, choose "Usable",
  "Buff", "Debuff" or "Interrupt" and optionally the key to show on the icon, or add a suggestion for your
  class; each reminder can also get its own sound or stay silent, and show only in
  combat or always). The list shows only your class's reminders, so characters
  sharing a profile don't see each other's. and *Look* (icon size, scale, spacing,
  color, names, glow, animations).
- **Range indicator:** *General* (on/off, enemies, allies, allies only players, only
  in combat, show in and out of range or only one of them), *Spells* (the spell for
  enemies and for allies: automatic, off, one of your class's spells or any spell you
  type; saved per class) and *Look* (dot or spell icon, size, opacity, glow, colors,
  where on the plate and offsets).
- **Kill alerts:** *General* (on/off, kills without XP, what to show, display time,
  position), *Sound* (sound, channel, rising pitch for multi-kills), *Look* (text size, scale,
  XP color, fonts, outline) and *XP bar* (length, thickness, texture,
  background, segments, border, color, fill speed, and effects: spark, gloss, the
  XP just gained lighting up, glow, rested XP, percent text; off by default) and
  *Quest alert* (on/off, quest name, color, sound).
- **XP tracker:** *General* (on/off, hide at max level, level, XP gained text, XP
  source, exact XP when opened, open on mouse over, hide Blizzard's XP bar while you
  level (where Blizzard shows your reputation in the same spot at max level, it stays), how big and how long it grows,
  position along and distance from the top edge), *Look* (length, thickness, scale,
  color, background opacity, kill XP color, text size, font, outline), *XP bar* (the same
  options as the kill alert's bar) and *Animation* (style, speed,
  strength, wavelength and color for the filled part, optionally stretched over the
  whole bar, and a separate one for the empty part).
- **Quest progress:** *General* (on/off, free or under the XP tracker, display time,
  quests at once, bars, dim the other objectives, "Quest complete!" banner, wait until
  the fight is over, hide the game's quest progress text, always show quests with a
  time limit, always show the focused quest, hide Blizzard's quest tracker, position), *Look* (width, scale,
  background opacity, colors, text size, font, outline), *Bars* (thickness,
  color, texture, background, segments, border, fill speed, hide full bars, spark, gloss, light,
  glow) and *Sound* (on progress, on completion, channel).
- **Quest tracker:** *General* (on/off, test, compact view, fold up in combat, world
  quests and bonus objectives, tooltip, quest item buttons with their side and size,
  position, growing upward and the highest the list may get) and *Look* (width, scale, background,
  colors for the followed quest and for changed and done objectives, titles by
  difficulty or one color, quest level, text, and the bars: thickness, color, texture,
  segments, border, fill speed, spark, gloss, light and glow).
- **Quest items:** on/off, glow and/or icon, glow colour and pulse, icon size, ask before selling, the quest in the tooltip.
- **Flight timer:** on/off, test, flight time in the flight map's tooltips, time of
  arrival, mount, color, scale, text size, fonts and outline, forgetting the learned
  times, position.
- **Bag slots:** on/off, also on the bag bar and the bank, number of slots, icon for
  special bags, number in the kind's colour, size.
- **Sparkles:** *General* (the game's own sparkle, own effect on/off, quest objects,
  corpses with loot, herbs, ore veins, only out of combat) and *Look* (style,
  intensity preset, size, opacity, speed, sparks, height, a color per kind).
- **Swing timer:** on/off, off-hand and ranged bars, time left, lane height and
  colors.
- **Global cooldown:** on/off, only in combat, color in the spell queue window, size,
  opacity, thickness, runs empty or fills up, faint ring behind it, colors and the
  offset from the cursor.
- **Resource display:** *General* (on/off, position, when it shows, fade times, opacity),
  *Look* (size, bar texture, gloss, border, background, bar order), and one sub-tab
  each for *Health*, *Power* (with druid mana), *Combo points* and *Cast bar*.
- **Fight summary:** *Summary* (display time, scale, position: unlock it to drag the card) and *History &
  records* (how many fights to keep, minimum fight length, personal records).
- **Session:** session tracker and an optional session line above the log window.
- **Action bars:** *General* (modern action buttons, turning them off needs a reload;
  the same look for the bag bar and the micro menu; hide the bar art; show or hide
  key bindings and macro names), *Buttons* (corner radius up to round, icon zoom, border
  thickness, color and opacity, background, shadow, and the mouse-over, pressed and
  active colors), *Bars* (a panel behind each bar with padding, corner radius,
  color, border and shadow) and *Animations* (fading mouse-over light, the icon
  dipping in on use, a flash when a cooldown ends). Buttons, Bars and Animations
  need the modern action buttons.
- **Unit frames:** *General* (on/off, portrait style, texts), one sub-tab each for
  *Player*, *Target*, *Target of target*, *Focus* and *Pet* (on/off, bar width,
  portrait size, bar heights and an offset), *Party* (the same, plus the same size as
  your own frame, spacing, fading out of range, the party pets and a preview), *Look* (bar texture, health color,
  panel, border, shadow) and *Effects* (the elite ornament with its glint, glow,
  outline, and each kind's style and color, your own ornament with its style, color
  and glow, and every animation on its own, smooth bars and the spell cost mark).
- **Nameplates:** *General* (on/off, enemies, allies, name only, stacking, size),
  *Look* (bar texture, health color, panel, border, shadow), *Texts* (name, health
  text, level, ornament, raid icon), *Cast bar*, *Auras* (size, count, timers and the
  always/never lists) and *Extras* (target, threat, execute mark, quest mobs,
  animations).
- **Custom sounds:** your own sounds for every sound list. Put `.ogg` or `.mp3` files
  into `Interface\AddOns\WombatLog\Media\Custom\`, restart the game (it only sees new
  files after a restart, `/reload` is not enough) and add each file by name. They
  then show up as "Custom: ..." wherever you pick a sound. Updating WombatUI can
  replace the addon folder, so keep a copy of your sounds.
- **Macro builder:** what it does and a button that opens it.
- **Chat:** *General* (on/off, tabs, input box, the game's buttons, arrow keys,
  fading), *Look* (panel, border, accent color), *Messages* (short channel names,
  timestamps, class colors, levels, web links, your name) and *Sounds* (whispers,
  your name).
- **Tooltips:** *General* (on/off, test, item and spell IDs, our anchor or the
  game's spot, at the cursor over the world, position), *Look* (panel, border, item
  quality border, font and text size) and *Units* (class colors for name and border,
  health bar with texture, height and text, the unit's target, guild rank, ornament).
- **Minimap:** *General* (on/off, shape, size, scale, zoom, position), *Look*
  (border, corner radius, shadow, labels and icons), *Info* (zone name, coordinates,
  clock), *Buttons* (status icons, the drawer for addon buttons, the minimap button:
  click for the journal, right-click for settings, Shift-click for a test fight,
  Ctrl-click for the macro builder) and *Animations*.
- **Language:** "Automatic" (your game language, English if there is no translation
  for it) or any installed language. It applies to all characters and takes effect
  after a reload.
- **Profiles:** all your characters share the same list of profiles, and each
  character remembers which one it uses. You can create, copy, delete and reset
  profiles.

## Crit alerts

Both alerts trigger on your own damage and heal crits. They don't depend on the log
window, its filters or "only crits" settings, and each has its own on/off switch in
**Settings → Alerts**.

- **Visual alert:** a pop-up over your character with the spell icon, the crit amount
  and the spell name, plus a glow burst. You can set the display time, number size,
  scale and color, and turn the icon, name and glow on or off. Unlock it to drag it
  anywhere.
- **Sound alert:** comes with three sounds made for WombatUI (Chime, Coin, Impact),
  plus some built-in WoW sounds, any LibSharedMedia sounds and your own custom sounds.
  Picking a sound in the
  list plays it. You can choose the sound channel and a minimum time between sounds,
  so multi-crits don't stack up.
- Both alerts have a minimum amount and an option to include heal crits.
- **Crit streaks:** from your second crit in a row, the visual alert shows a
  "x2 CRIT STREAK" banner that grows and changes color (gold, orange, red with a pulse
  from x5). The sound can rise in pitch with the streak: your chosen crit sound,
  raised further with every crit (WombatUI's own sounds only; sounds from WoW or
  SharedMedia play unchanged). Any normal hit or miss ends
  the streak.
- **Record alert:** when a hit beats one of your personal records, the alert shows
  "NEW RECORD!" and plays a short fanfare. Banner and sound can be turned off
  separately.

## Proc alerts

A second alert window, independent of the crit alert, that pops up whenever you gain a
buff from your list. In **Settings → Procs** you can type a buff name or spell ID, or
add a buff from the "Recently gained buffs" list. The alert has its own sound,
duration, size, color and position.

## Swing timer

A thin lane in the log window, right under the header, that restarts with every
auto-attack: main hand, off hand (when dual wielding) and ranged (Auto Shot, wands).
When several run at the same time they share the lane, so the feed below never
shifts. Durations come from your current weapon speed. The lane moves, scales and
fades with the log window; turning the swing timer off removes it from the window.

## Global cooldown

A ring at the mouse cursor that shows only while the global cooldown runs and runs
down with it. In its last moments the game already accepts your next spell (the spell
queue window, the game's `SpellQueueWindow` setting, 400 ms by default): the ring
changes color, so the next key press isn't lost. The time comes from the global
cooldown's own spell (61304). Forever and Retail may keep it secret in combat; then
your own casts start the ring with the last length the game told, 1.5 seconds until
it told one.

## Personal resource display

A compact stack of bars under your character, styled like the rest of WombatUI:

- **Health:** class color or your own color, with optional text on the left and
  right: value, value/max, percent or missing.
- **Power:** mana, rage, energy or focus, colored by type, with the same text
  options. While you cast, the part of the bar the spell will take pulses and a
  glint runs over it; when the cast ends it fades. Spells without a cast time (and
  channels, which pay at the start) briefly flash the part they took. Works for the
  druid mana bar too, in your own color, and can be turned off.
- **Druid mana:** a thin mana bar while you're in bear or cat form.
- **Combo points:** for rogues and druids in cat form, as a segmented bar, squares,
  circles or diamonds, in one color or a gradient from the first to the last point.
- **Cast bar:** spell icon, name and time left. It turns grey for uninterruptible
  casts and shows "Interrupted" in red when a cast is cut off. While the display is
  on, the game's own cast bar is hidden (an option, on by default).

By default it shows while you're in combat or while your health or power isn't full
(rage counts while it's above 0), and it fades out otherwise. You can also show it
only in combat, or always. Every bar can be turned off on its own, the bars can be
put in any order, and the whole display has its own switch.

In combat the game keeps your own health and power secret from addons. The bars
still fill correctly because the game draws them directly, but the numbers in the
text may disappear while you fight. Out of combat they're exact.

## Fight summary and journal

After each fight a small card shows duration, DPS, HPS, crit rate, biggest hit,
longest crit streak, your top five spells and any new records. Click it to open the
fight in the journal, right-click to close it, and drag it to move it.

The **journal** (`/wl journal`, or click the minimap button) has three tabs:

- **Fights:** your recent fights with a full spell breakdown: total, share, hits,
  crit rate, average and maximum.
- **Records:** best normal hit and best crit per spell, best DPS (from fights of at
  least 10 s by default) and longest crit streak.
- **Session:** session time, time in combat, fights, kills, deaths, XP gained, XP
  per hour, time and kills to the next level, rested XP and money.

History, records and the session are saved per character. A `/reload` continues the
session, and logging in again starts a new one. Test fights are never saved.

## How it works and its limits

**Classic clients** (Era, TBC Anniversary, Mists Classic) still give addons the
combat log (`COMBAT_LOG_EVENT_UNFILTERED`). There every row comes straight from it,
with the real source, target, spell and flags: nothing is guessed, AoE hits on mobs
you haven't targeted count too, and a pinned DoT ends exactly when its debuff fades
(`CombatLog.lua`). The rest of this section is about the other clients.

**Forever and Retail** use the Midnight addon restrictions: addons can't read the
combat log, and some values are kept secret during combat. WombatUI builds its feed
from the events that are still allowed (`Sources.lua`). On Retail that is best
effort: whatever the client keeps secret is left out.

| Source | Used for |
| --- | --- |
| `UNIT_COMBAT` (player, target) | Damage and heals on you and on your target, misses and avoids |
| `PLAYER_SWING`, `UNIT_SPELLCAST_SUCCEEDED` | Working out which of the hits on your target are yours, and naming them |
| `UNIT_AURA` | Buffs and debuffs gained, applied and faded; proc alerts |
| `PLAYER_SWING`, `UnitAttackSpeed` | Swing timer |
| `CHAT_MSG_COMBAT_XP_GAIN`, `PLAYER_XP_UPDATE` | Kills, XP per kill and per hour, XP tracker |
| `QUEST_COMPLETE`, `QUEST_FINISHED`, `QUEST_TURNED_IN` | Quest alerts |
| `QUEST_LOG_UPDATE`, `QUEST_WATCH_UPDATE`, `C_QuestLog` / `GetQuestLogTitle`, `GetQuestLogLeaderBoard` | Quest progress: the objectives read again and compared after every change |
| `C_QuestLog.GetTimeAllowed` / `GetQuestTimers`, `GetQuestIndexForTimer` | Quest progress: the time left on quests with a time limit |
| `C_QuestLog.GetQuestIDForQuestWatchIndex` / `GetQuestIndexForWatch`, `C_SuperTrack`, `GetTasksTable`, `GetQuestLogSpecialItemInfo` | Quest tracker: the watched quests, the one you follow, bonus objectives nearby, quest items |
| `UI_INFO_MESSAGE` | Hiding the game's quest progress text (optional) |
| `outlineModeShowLootEffectWhenDisabled`, `SoftTarget*` CVars, `PLAYER_SOFT_INTERACT_CHANGED`, `C_NamePlate`, `SetUnitCursorTexture`, `UnitIsInInteractRange`, `CanLootUnit` | Sparkles: the game's sparkle, the interaction target, what it is and whether it is in reach |
| `C_Container`, `BAG_UPDATE_DELAYED`, `MERCHANT_SHOW` / `_CLOSED`, `GetBuybackItemLink`, `BuybackItem` | Quest items: marks in the bags, asking before a sale, buying back |
| `GetItemInfoInstant` (item subclass), `C_TooltipInfo.GetHyperlink` / a hidden tooltip, `CONTAINER_SLOTS`, `GetInventoryItemLink` | Bag slots: kind of bag and its number of slots |
| `TAXIMAP_OPENED`, `TakeTaxiNode`, `C_TaxiMap.GetAllTaxiNodes`, `GetNumRoutes` / `TaxiGetNodeSlot`, `UnitOnTaxi` | Flight path timer: the route you picked with its stops, take-off and landing |
| `NAME_PLATE_UNIT_ADDED` / `_REMOVED`, `C_NamePlate`, `nameplateMotion`, `UnitCastingInfo` / `UnitChannelInfo`, `C_UnitAuras` / `UnitAura`, `UnitThreatSituation`, `GetRaidTargetIndex` | Nameplates: our plates on the game's, their cast bars, auras, threat colors and raid icons |
| `Minimap` (`SetMaskTexture`, `SetZoom`), `GetMinimapShape`, `GetMinimapZoneText` / `GetZonePVPInfo`, `C_Map.GetPlayerMapPosition`, `GetGameTime`, `HasNewMail`, `GetInstanceInfo` / `GetDifficultyInfo`, `C_Calendar.GetNumPendingInvites`, LibDBIcon | Minimap: the game's map in our frame, zone, coordinates, clock, status icons and the drawer for addon buttons |
| `ChatFrame` windows (`AddMessage`, `SetTimeVisible`), `FCFTab_UpdateColors`, `ChatEdit_UpdateHeader`, `ChatTypeInfo`, `SetItemRef`, `CHAT_MSG_WHISPER` | Chat: our look on the game's windows, the message changes, web links and whisper sounds |
| `PLAYER_MONEY`, `PLAYER_DEAD` | Session money and deaths |
| `PLAYER_REGEN_DISABLED` / `_ENABLED` | Showing and hiding the window |

### How hits are matched to your abilities

Every hit on your target is matched to the swing or cast most likely behind it:

- **Built-in spell data:** WombatUI ships the facts for every class spell of all
  classes and all ranks, generated from each client's own game data (one
  `SpellData_<Client>.lua` per client, since spell IDs and mechanics differ): damage school,
  direct damage or heal, damage over time with its tick interval and duration, channeling,
  "on next swing" and projectiles, and spells that never deal damage (Hunter's
  Mark, Concussive Shot, seals). These are right from the first cast. Learning only
  fills in what isn't in the table, such as pets, items and racials.

- **Order:** hits arrive in the order you cast, so the oldest unused cast wins,
  and each hit uses up its cast.
- **School:** WombatUI learns each spell's damage school and its usual delay
  from cast to hit, but only from clear cases where just one cast was in flight.
  After that, a holy hit goes to Judgement and a physical one to Crusader Strike,
  even when both were cast within a split second.
- **Spells that never hit**, such as buffs, seals and auras, are recognised after a
  few casts and no longer claim hits.
- **On-hit procs:** spell damage arriving together with a swing is shown as a proc,
  for paladins named after the active seal.
- **Ranged auto attacks** (Auto Shot, wands) are matched like spells, so every
  arrow shows up under its own name instead of being added to another ability.
- **Damage over time:** most DoTs tick every 3 seconds from when they were
  applied, so a tick is matched to the debuff of yours whose timing fits. The
  timing comes from the debuff itself when the game lets addons read it, and
  otherwise from your cast (in combat on Forever, debuffs are often hidden). WombatUI
  also learns each DoT's damage school. Serpent Sting ticks therefore stay Serpent
  Sting even after you put Hunter's Mark on the target, and a debuff that never
  ticks doesn't take them.
- **Combined hits:** sometimes the game reports two abilities as one hit. When a
  damage spell gets no hit of its own but another hit landed in its window, the row
  shows both abilities' icons and names (for example "Crusader Strike + Judgement");
  with more than two, a "+N" counts the rest. Combined hits don't count toward
  personal records.

What WombatUI has learned is saved for all your characters and keeps improving as
you play. `/wl trace` shows what the game actually reports.

As a result:

- **Only your target, you and your pet are visible.** AoE hits on mobs you haven't
  targeted, and heals on party members you haven't targeted, can't be seen by
  addons.
- **In a group, deciding which hits are yours is a best guess.** A hit on your
  target counts as yours when it lands right after your own swing or cast. With the
  strict group filter on (the default), hits that don't match are dropped. With it
  off, they're shown dimmed and don't count toward your DPS.
- **Damage-over-time ticks and pet hits** are named by a best guess: your most recent
  debuff on the target, or "Pet". In a group, they usually don't match anything and
  are dropped.
- **Statistics only cover what WombatUI can see**, so DPS, records and the spell
  breakdown leave out AoE hits on mobs you haven't targeted.
- **Swing timer:** the game doesn't tell addons about parry haste or swing resets, so
  the bar can be off by a little in those cases.
- **Values the game keeps secret are skipped.** The game hides some values from
  addons during combat, and WombatUI never shows or calculates with them.
- **Secret hit amounts (Forever since release).** `UNIT_COMBAT` amounts arrive as
  secret values. The game still draws them, so rows and crit alerts show the real
  numbers, but WombatUI can't add them up or compare them. DPS, HPS and totals then
  come from Blizzard's damage meter (`C_DamageMeter`, `DamageMeter.lua`), or show "-"
  without it. The spell breakdown is sorted by hits, the biggest hit, records and the
  minimum-amount filters pause, and DoT pins show the latest tick instead of a sum.

## Files

| File | Purpose |
| --- | --- |
| `Locales/Locales.lua` | Translation lookup, language choice and the names WombatUI translates itself |
| `Locales/<code>.lua` | One file per language (`enUS`, `deDE`, `frFR`, `esES`, `itIT`) |
| `Core.lua` | Settings defaults, profiles, the fight start/end cycle, filters, slash commands |
| `FlightData_*.lua` | Generated flight times for every hop between two flight masters, one file per client |
| `SpellData_*.lua` | Generated facts for every class spell, one file per client (school, DoT ticks and duration, channels, …) |
| `Sources.lua` | Forever and Retail: turns game events into feed entries and decides which hits are yours |
| `CombatLog.lua` | Classic clients: turns the combat log into feed entries |
| `Display.lua` | The window, header, rows, animations and live preview |
| `Stats.lua` | Fight statistics, history, records, crit streaks and the session tracker |
| `DamageMeter.lua` | Your DPS, HPS and totals from Blizzard's damage meter while hit amounts are secret (Forever) |
| `Alerts.lua` | Crit, streak, record and proc alerts (visual and sound) |
| `Reminders.lua` | Spell reminders (usable spells, buffs to refresh) |
| `XPBar.lua` | The XP bar widget shared by the kill alert and the XP tracker |
| `KillAlert.lua` | Kill and quest alerts (XP, XP bar, multi-kills) |
| `XPTracker.lua` | XP tracker that is always shown and grows when XP comes in |
| `QuestProgress.lua` | Quest progress cards: all objectives, the changed one lit, bars for counts |
| `QuestTracker.lua` | Quest tracker: the watched quests with bars and animations, following, folding, quest item buttons |
| `Sparkle.lua` | Sparkles: the game's own sparkle kept on, and an effect on the interaction target |
| `QuestItems.lua` | Quest marks in the bags for items your quests need, sell question, tooltip |
| `BagButtons.lua` | The bag item buttons (game's bags, Bagnon, AdiBags, Baganator) for the features that draw on them |
| `BagSlots.lua` | Number of slots and kind of bag on bag items |
| `Report.lua` | Fight summary card and the journal window |
| `Swing.lua` | Swing timer lane inside the log window |
| `GCD.lua` | Global cooldown ring at the mouse cursor |
| `FlightTimer.lua` | Flight path timer: the route on an arc, learning flight times, the time in the flight map's tooltips |
| `Resources.lua` | Personal resource display |
| `Minimap.lua` | Minimap button and addon compartment entry |
| `Chat.lua` | The chat windows in WombatUI's look, with short channel names, timestamps, levels, web links and more |
| `Tooltips.lua` | The game's tooltips in WombatUI's look: class and quality borders, health bar, target, guild rank, ornament, IDs, own anchor |
| `MinimapFrame.lua` | The minimap in WombatUI's look: the game's map in our frame, its labels, icons and the drawer for addon buttons |
| `MacroBuilder.lua` | The macro builder: macros from blocks, live preview, checks and saving |
| `BlizzardUI.lua` | Changes to Blizzard's UI: hiding its XP bar, modern action buttons and bars |
| `UnitFrames.lua` | Modern player, pet, target, target of target, focus and party frames over Blizzard's |
| `Nameplates.lua` | Nameplates in WombatUI's look on the game's plates: health, cast bar, auras, threat and more |
| `Config.lua` | The settings panel |
| `Welcome.lua` | Welcome screen on each character's first login |
| `Media/Gradient.tga` | White-to-transparent texture used for the row backgrounds |
| `Media/Glow.tga` | Radial glow used by the crit alert |
| `Media/Corner.tga` | Quarter disc for the XP tracker's rounded corners |
| `Media/Round00-50.tga` | Rounded squares (corner radius 0-50 % of the side) for the modern action buttons |
| `Media/Ring10-30.tga` | Rings (10, 20 and 30 % of the radius wide) for the global cooldown ring |
| `Media/Diamond.tga` | Diamond mask for diamond-shaped combo points |
| `Media/FlightPin.tga`, `Media/Flight<Gryphon\|Wyvern\|Bird>.tga` | Map pin and flying mounts of the flight path timer |
| `Media/Sounds/*.ogg` | Alert sounds (crit, streak, record, proc) |
| `tools/gen_spelldata.py` | Regenerates the `SpellData_*.lua` files from each client's game data via wago.tools (`--all`, or `--flavor forever\|vanilla\|tbc\|mists\|retail [--build x.y.z.n]`) |
| `tools/gen_flightdata.py` | Regenerates the `FlightData_*.lua` files from each client's flight routes via wago.tools (same options as `gen_spelldata.py`) |
| `tools/gen_media.py` | Regenerates everything in `Media` (`pip install numpy soundfile`) |
| `tools/check_locales.py` | Checks every language file for missing texts and mismatched `%s`/`%d` placeholders (`--template` prints all texts for a new language) |

## Translations

Every text's key is its English wording, so anything not yet translated shows in
English. To add a language:

1. Copy `Locales/deDE.lua` to `Locales/<code>.lua` with the game's locale code
   (`ptBR`, `ruRU`, ...) and change its `RegisterLocale` line to that code and the
   language's own name.
2. Translate the values on the right, keeping every `%s`, `%d` and `|cff...|r` as they are.
3. Add the file to `WombatLog.toc` under the other `Locales` lines.
4. Run `python3 tools/check_locales.py`.

The language then shows up in the language picker by itself.

## Reporting problems

Run `/console scriptErrors 1` so errors show on screen, reproduce the problem, and
open an issue with the full error text, and the output of `/wl debug` (it shows which
client and which data source WombatUI detected). Forever is new, so its API can
still change between patches: at release, for example, hit amounts became secret.
