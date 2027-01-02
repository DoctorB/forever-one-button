# Changelog

## 1.2.34 - 2027-01-02

### Fixed

- **Bloodthirst no longer held for many seconds**: pressing an ability
  just before the end of the global cooldown, while another one was
  already queued, could be mistaken for a long cooldown, and the ability
  then waited after every use (Bloodthirst held about 18 seconds).
- **Intercept no longer wasted right after Charge**: while Charge is still
  carrying you to the enemy, Intercept (and Charge after Intercept) no
  longer comes up, so its rage and cooldown stay for when you need them.

## 1.2.33 - 2027-01-02

### Fixed

- **More room on the grid**: the automatic fill no longer puts an ability
  in cell 20, whose default key (CTRL-SHIFT-0) does not reach the game. An
  ability already placed there moves to a free cell. Useful with dual spec,
  when both specs need their own cells. Cells you filled yourself are
  never touched.

## 1.2.32 - 2027-01-01

### Fixed

- **Spare rage no longer wasted when tanking in a group**: Heroic Strike
  (and Cleave against several enemies) almost never came up, because
  Sunder Armor was always ready ahead of it, so the rage piled up. Now,
  with 40 rage or more, Heroic Strike comes up while you wait for the
  global cooldown: it does not use it, so Sunder Armor, Shield Slam and
  Revenge keep their place.

## 1.2.31 - 2026-12-28

### Fixed

- **Abilities without a cooldown no longer wait after use**: when the game
  refused an ability for another reason, the button could mistake it for
  a cooldown and hold that ability for several seconds after every use
  (seen with Sunder Armor). Now it only learns a cooldown when the ability
  really could not be ready yet.

## 1.2.30 - 2026-12-24

### Fixed

- **No more abilities suggested before they are ready**: sometimes an
  ability with a cooldown (Revenge, Thunder Clap, Shield Slam) came up a
  moment before its cooldown was over, the game refused it, and the
  ability that was really ready had to wait. Now, when the game answers
  "Ability is not ready yet", the button remembers how long that ability
  needs and waits for it, while the other abilities keep going. What it
  learns is forgotten when you level up or change talents.
- **Interrupts wait for the global cooldown**: Shield Bash and the other
  interrupts were suggested while the game could not use them yet; now
  they come up as soon as they can be used, still ahead of everything else.

## 1.2.29 - 2026-12-13

### Changed

- **Quiet while mounted**: on a mount or on a flight path the button shows
  nothing and suggests nothing, so no ability knocks you off your mount.
  It comes back as soon as you are on foot.

## 1.2.28 - 2026-12-11

### Fixed

- **Spells refused as "Immune" or "Invalid target" come back**: before, one
  refusal kept the spell away from that kind of creature, or from that
  player, until the next /reload, so a short immunity (a boss phase, a
  player's protective shield) could hide it for the rest of the session,
  later battlegrounds included. Now a creature that refuses a spell is not
  asked again for two minutes, a player for 12 seconds and never past the
  end of the fight, and everything is forgotten when you change zone or
  enter an instance.
- **Steadier pace with Heroic Strike, Cleave, Maul, Raptor Strike and
  Auto Shot**: these attacks no longer make the button wait as if they had
  started a new global cooldown when the game hides cooldown timers.
- **No more error popups from the button**: if something goes wrong while
  the suggestions are worked out, the button keeps quiet until it works
  again instead of showing a Lua error every moment. `/fob status` lists
  how many times it happened.
- Long sessions with many battlegrounds no longer pile up memory for every
  enemy player seen casting.

## 1.2.27 - 2026-12-10

### Fixed

- **Fewer "Ability is not ready yet" messages, every class**: the next
  action is offered when the game is ready to take it, at the end of the
  global cooldown, instead of right after the previous cast. The rotation
  keeps its pace; interrupts are still offered at once.

## 1.2.26 - 2026-12-09

### Changed

- **Better distance reading, every class**: the button now tells more
  precisely how far your target is, also between melee and 8 yards. Spells
  that hit around you, such as Frost Nova, Arcane Explosion, Fire Nova,
  Magma Totem, Hellfire and Holy Nova, follow the real distance more
  closely, and the melee checks for cooldowns and racials are more
  reliable. When the readings disagree the button behaves as before.
- **Warrior**: Thunder Clap is suggested when your target is just out of
  melee but within its reach, such as an enemy running away or one you are
  still closing on. Not right after Charge or Intercept.

## 1.2.25 - 2026-12-09

### Changed

- **Every class, long cooldowns and racials**: Blood Fury, Berserking,
  Elune's Light and Eureka! are now suggested in every class's leveling
  list, together with Adrenaline Rush, Rapid Fire, Bestial Wrath, Arcane
  Power, Combustion and Power Infusion, only in fights that need them (an
  elite or boss, a player, two or more enemies, or an enemy three or more
  levels above you). Melee classes also wait for the enemy to be in melee.
- **Abilities that need a weapon or a shield**: Shield Slam and Shield
  Block are suggested only with a shield, Ambush only with a dagger.
- **Damage over time on elites**: Corruption, Moonfire, Rend and the like
  are no longer dropped as an elite nears death; it lives long enough for
  them to finish. On ordinary enemies nothing changes.
- **Healing items**: a potion or other item you cannot use right now (above
  your level, or limited to another zone) is no longer suggested; the best
  one you can use is.
- **Mage**: at levels 1 to 3, before Frostbolt is learned, Fireball is
  suggested.
- **Priest**: Shadow Word: Death waits while your own health is below 40 %,
  since it costs health.
- **Enhancement shaman**: alone against an ordinary enemy, Earth Shock is
  used on cooldown; Flame Shock is kept for groups and elites, where fights
  last long enough for it.
- **Feral druid**: before Cat Form is learned (level 20), the button shifts
  you into Bear Form and follows the bear attacks.

## 1.2.24 - 2026-12-09

### Changed

- **Warrior, long cooldowns**: Death Wish, Recklessness and the damage
  racials (Blood Fury, Berserking, Elune's Light, Eureka!) wait for a
  fight that needs them (an elite or boss, a player, two or more enemies,
  or an enemy three or more levels above you) and for the enemy to be in
  melee, so they are ready for the pull that matters.
- **Arms**: Sweeping Strikes is suggested with two or more enemies in
  melee.
- **Fury**: Reckless Swings is suggested when you are short of rage, above
  half health and in melee, never on an enemy about to die.
- **Protection, alone**: Sunder Armor goes to five stacks only on elites
  and bosses; an ordinary enemy gets one, and the rage goes to your
  attacks. In a group nothing changes.

## 1.2.23 - 2026-12-09

### Fixed

- Options window: no more cut-off text under "Cells", and the on/off
  switches are easier to read at a glance.

## 1.2.22 - 2026-12-09

### Changed

- **New look for the options and share windows**: a cleaner dark design
  with on/off switches, -/+ buttons and short explanations under each
  setting.
- **Cells & keys**: one **Set key** button per cell. Next to it, **Clear**
  empties a filled cell and one link gives back the default key or
  removes it.

## 1.2.21 - 2026-12-08

### Fixed

- **Battle Shout** (and other buffs) is no longer asked for again and again
  when a stronger version from someone else is already active and you
  have no enemy targeted. It waits a minute before trying again, as it
  already did with an enemy targeted.

## 1.2.20 - 2026-12-08

### Fixed

- **Concussion Blow** is now also suggested against elite creatures, as
  1.2.19 intended. Before, it was only suggested against players.

## 1.2.19 - 2026-12-07

### Added

- **Concussion Blow** for Protection Warriors. Against players it is
  suggested whenever it is ready and the player is in melee range. Against
  creatures it is used on elites only.

## 1.2.18 - 2026-12-05

### Fixed

- **Revenge** is no longer asked for again and again when the game refuses
  it because the block, dodge or parry that allows it has just run out. It
  comes back as soon as it can be used again.

## 1.2.17 - 2026-11-29

### Fixed

- Minor fixes.

## 1.2.16 - 2026-11-28

### Fixed

- **Heroic Strike and Cleave out of melee range, again.** The fix of 1.2.15
  did not always work: these attacks could still be suggested when the
  enemy had moved away. They now wait as soon as your other melee attacks
  are out of range.

## 1.2.15 - 2026-11-28

### Fixed

- **Heroic Strike, Cleave and the other attacks that land with your next
  swing** are no longer suggested while the enemy is out of melee range.
  Before, the addon kept asking for them when the enemy had moved away and
  the game refused every press.

## 1.2.14 - 2026-11-26

### Fixed

- **Critical health: the next healing item.** When your best healing item
  was just used, the next one you carry on a cell (a healthstone, for
  example) is now suggested instead of nothing.
- **"A more powerful spell is already active" on Rend and other debuffs.**
  The spell is now skipped only on that enemy, for half a minute. Before,
  it was skipped on every enemy for a minute.
- **Protection Warriors against players:** Battle Stance for Hamstring now
  waits while Heroic Strike or Cleave is queued, so the rage for Hamstring
  is still there after the switch.
- **Two enemies at once:** going back to an enemy that still has your Rend,
  Corruption or another damage-over-time spell no longer suggests it again.
- A spell is no longer wrongly marked as useless against a kind of enemy
  when the game refuses something else at the same moment.

## 1.2.13 - 2026-11-25

### Added

- **Up to 30 cells.** You can now show up to 30 cells (options, first tab). The
  new cells use `CTRL-1`...`CTRL-0` by default; change or remove them in
  *Cells & keys*, which now lists the cells 15 at a time. The automatic fill
  only uses the cells you show.
- **Protection Warriors against players: Hamstring and Disarm.** Against a
  player in melee the addon suggests Battle Stance, then Hamstring, then
  Defensive Stance straight away, at most once every 12 seconds and only
  when the switch costs you little or no rage (Tactical Mastery). Disarm is
  suggested against Warriors, Rogues, Paladins and Shamans when your health
  drops below 60%. Against monsters nothing changes. Show 30 cells to make
  room for Battle Stance, Hamstring and Disarm.

## 1.2.12 - 2026-11-24

### Fixed

- **Warriors: Charge is suggested again.** With a target 8 to 25 yards away,
  out of combat, Charge now shows up first on the panel, ready to press.
  Before, it never showed up as the next move.

## 1.2.11 - 2026-11-22

### Changed

- **Protection Warriors no longer use Sunder Armor on players.** Against
  players the rage now goes to Heroic Strike, Rend and Revenge. Against
  monsters nothing changes.

## 1.2.10 - 2026-11-22

### Changed

- **Protection Warriors fight players properly.** In battlegrounds the
  addon no longer suggests tank moves that do nothing against players:
  no Taunt, Sunder Armor only once per player, and Demoralizing Shout
  only when two or more enemies are around you. The rage goes to Heroic
  Strike and your other attacks instead. Against monsters nothing changes.

### Fixed

- **Battle Shout no longer gets stuck.** When another warrior's stronger
  Battle Shout is already on you, the addon stops suggesting yours for a
  minute and moves on to your next ability.

## 1.2.9 - 2026-11-22

### Fixed

- **`/pvp` works again with the addon on.** It was blocked, and so were
  other game commands that only the game itself may use.
- **New spells and your potion always find a cell.** When all 20 cells were
  taken, a new spell (say, Shield Wall) or your healing potion was left out.
  Now a cell holding a spell your current talent tree no longer uses (say,
  Hamstring after switching to Protection) makes room for it. Cells you
  filled yourself are never touched.

## 1.2.8 - 2026-11-21

### Fixed

- A small fix for the last cell of the grid. Nothing changes in what the
  addon suggests or in how you play.

## 1.2.7 - 2026-11-20

### Fixed

- **Warriors:** on some characters the game gives Charge a different spell
  number, and the addon did not recognise it. It is now suggested to close
  the distance, gets its own cell, and Defensive Stance waits a moment after
  you charge, as for every other Warrior. Thanks to the player who sent the
  log that showed it!

### Please keep the addon up to date

That log came from a version several releases old. Many of the things it
showed had already been fixed, so the quickest way to a better addon is often
just updating it: check for updates in your addon manager, or download the
latest version from CurseForge. And if you send a log, please update first,
so it helps with what is still left to fix. Thank you!

## 1.2.6 - 2026-11-20

### Fixed

- **Warriors:** Victory Rush is suggested as an emergency heal only when a
  living enemy is within reach. After a kill with no other enemy close by,
  it no longer stays on the button while it cannot be used.
- A spell that fails on a dead enemy is no longer skipped on other enemies
  of the same kind for the rest of the session.

## 1.2.5 - 2026-11-17

### New

- **Minimap button.** Click the round button on the minimap to open the
  options. Right-click locks or unlocks the grid, and you can drag the
  button along the edge of the minimap. You can hide it in the options
  (Layout).

### Changed

- **Clearer options window.** Settings are grouped under short titles,
  every option explains itself when you hover it, and options that depend
  on another one are greyed out while that one is off. The cells page shows
  each spell with its icon and name.
- **Empty cells** show the Forever One Button logo in grey instead of a
  question mark.

## 1.2.4 - 2026-11-16

### New

- **Protection warriors tanking in a group.** When you are in a party or
  raid, the addon now helps you keep the enemies on you:
  - **Taunt** when your target turns to attack someone else in the group.
  - **Shield Block** after Revenge against elites or when you face two or
    more enemies.
  - **Sunder Armor** keeps coming after 5 applications, to hold threat.
  - A red line above the buttons tells you how many enemies are **not
    attacking you**. When one gets loose, Thunder Clap and Demoralizing
    Shout come first; from two, Challenging Shout.

## 1.2.3 - 2026-11-15

### Fixed

- **Warriors:** Demoralizing Shout is no longer suggested again each time
  you switch target in a pack. It covers every enemy around you, so it
  comes back only when it wears off or in the next fight.

## 1.2.2 - 2026-11-15

### Changed

- **Protection warriors:** after Charge, Defensive Stance waits until you
  have spent the rage from the Charge, so it is no longer thrown away.
- **Protection warriors:** against enemies you have seen casting, the
  addon keeps 10 rage for Shield Bash, so it is ready when they cast again.
- **Rogues:** at 5 combo points Eviscerate comes before Slice and Dice;
  Slice and Dice uses 3 or 4 points.
- **Rogues:** when Garrote fails because you are not behind the target, it
  is not suggested again until you change target.

## 1.2.1 - 2026-11-14

### New

- **Rogues, openers from stealth.** In stealth the addon suggests Garrote,
  or Cheap Shot when you are in front of the target and Garrote is refused.
- **Rogues:** Expose Armor on elites and bosses, at 5 combo points, once
  while it lasts. Gouge now gets a button next to Kick (not with the
  "Kick only" interrupt setting).

### Changed

- **Rogues while leveling:** Slice and Dice waits for 3 combo points on a
  target above half health, and Eviscerate spends your points before the
  target dies (5 points, 3 below 35% health, 2 below 20%). Fewer Slice and
  Dice are wasted in short fights.

## 1.2.0 - 2026-11-11

### New

- **Poisons, stones and oils with one key.** No more picking the item and
  then clicking your weapon: press one key and the right coating goes on
  the right weapon.
  - To set it up: Game Menu > Options > Key Bindings > AddOns >
    Forever One Button > **Apply the next weapon coating**, and pick a key.
  - Press it out of combat. Each press applies one coating; wait until it
    finishes, then press again for the next one. When everything is on,
    the key does nothing.
  - You can also just click the icon in the reminder row, as before.
- **Rogues:** a poison on each weapon. Instant Poison on the main hand and
  Deadly Poison on the off hand, unless you choose others on the
  *Reminders* page of the options. A poison and a sharpening stone can sit
  on the same weapon, so you are reminded of both.
- Stones and oils are now reminded for your off-hand weapon too.
- Coatings are reminded again shortly before they run out, not only once
  they are gone.

## 1.1.9 - 2026-11-09

### New

- When you come back from being away (AFK), the addon now reminds you about
  a log that is ready to send, wherever you are, not only in an inn or a
  city.
- If the log is off, coming back from being away may show a short, friendly
  question: would you like to help improve the addon? Click
  **[Turn on the log]** or **[No thanks]**. It asks at most three times, a
  week apart, and never again once you answer. The addon works exactly the
  same either way.

## 1.1.8 - 2026-11-08

### Fixed

- Warrior with Protection talents, while leveling: the button no longer sits
  idle for half of every fight. Heroic Strike waited for 40 rage, and at low
  level there was nothing else to press in the meantime. Now Heroic Strike
  is suggested as soon as you can afford it, until you learn Shield Slam;
  from then on it again waits for spare rage, so Shield Slam and Revenge
  keep theirs. Rend is now part of the list too, after Sunder Armor.
  In game, at level 11, the time the button waited for Heroic Strike went
  from about half of each fight to none.

### Thank you

This fix came straight from a shared diagnostic log. If you would like to
help in the same way, type `/fob log on`, play as usual, then click the
green **[Share the log]** link that appears in chat (or type `/fob share`)
and paste the line at <https://trace.lucabottani.dev>. Your character and
realm names are removed first, and nothing is sent unless you paste it
there. The addon works the same with the log off: helping is entirely up to
you, and every log is welcome.

## 1.1.7 - 2026-11-08

### You can help make Forever One Button better

Every class, level and situation plays a little differently, and we can
only test so many of them ourselves. If the addon ever suggests the wrong spell, or
the right one at the wrong moment, the quickest way to get it fixed is a
diagnostic log from your own play. If you would like to help, it takes a
minute:

1. Type `/fob log on` and play as usual. The log is off until you do this.
2. After about 30 minutes of play, when you are in an inn or a city, a chat
   line appears with a green **[Share the log]** link. (You can also type
   `/fob share` at any time.)
3. Click the link, copy the line in the window (Ctrl+A, Ctrl+C), paste it at
   <https://trace.lucabottani.dev> and press Send. Back in game, click
   **I sent it**.

What you send: the spells and items the addon suggested and you cast, the
game's own messages (such as "Out of range"), timings, your class, level,
language and the addon version. Your character and realm names are removed
before you see the line, and nothing leaves your computer unless you paste
it on that page. The page does not store your IP address, logs are read only
to improve the addon and are deleted after 180 days.

You do not have to do anything: the addon works the same with the log off.
But every log helps, and the fix below came straight from one. Thank you!

### Fixed

- Spells pressed during the global cooldown are no longer replaced by the
  next suggestion. The game queues a spell pressed during the global
  cooldown; the addon then moved on to the next spell at once, and pressing
  that one made the game cast it instead. With a Rogue, Sinister Strike went
  off in place of Slice and Dice about 4 times in 10, with "Another action
  is in progress" errors. Now the spells below a queued spell wait for it, at
  most 1.5 seconds. Heroic Strike and the other attacks on the next swing
  are not affected.

### Diagnostic log

- Each change of the suggestions records, for every spell, whether it is
  ready or why it waits (cooldown, not enough energy, rage or mana, its
  condition, range...). This is what showed the problem above.
- `/fob share` and the chat reminder are new (see above). After you click
  **I sent it**, the shared part of the log is removed; **Close** keeps it
  so you can try again.

## 1.1.6 - 2026-11-07

- Warrior, leveling lists (Arms and Fury): Hamstring is suggested first when
  the target runs away in fear, so it cannot come back with friends. Once
  per flight: it is not suggested again for 10 seconds.
- Diagnostic log (`/fob log on`): it now holds 20,000 entries instead of
  5,000, enough for a 2-3 hour session (5,000 held about 76 minutes of
  leveling). It also records why a press was refused by the game (target
  not in front, out of range, not enough energy...) and failed casts, and
  `scripts/analyze_log.py` lists them. Suggestions are unchanged.

## 1.1.5 - 2026-11-06

- No more unwanted target switch at the end of a fight. The last key
  presses could reach the game just after the target died; the game then
  picked the nearest enemy by itself. Now:
  - Heroic Strike (and other attacks on the next swing: Cleave, Maul,
    Raptor Strike) is no longer suggested again once it is queued; the next
    ready spell takes position 1 until the swing.
  - With no living enemy targeted (dead target, no target, friendly
    target), the grid status line says "no enemy targeted". Spells on
    yourself (shouts, seals, stances, the emergency heal) are still
    suggested.

## 1.1.4 - 2026-11-05

- Live WoW Forever client: the installation instructions point to the live
  client folder `World of Warcraft\_forever_\Interface\AddOns\` instead of
  the beta folder. Suggestions and bindings are unchanged.

## 1.1.3 - 2026-10-21

- Small internal timing fix. Suggestions, bindings and the panel are
  unchanged.

## 1.1.2 - 2026-10-21

- The addon has its own icon in the AddOns list instead of the question mark.

## 1.1.1 - 2026-10-20

- Spells that only work on some creatures are no longer suggested on the
  others: Exorcism and Holy Wrath only on undead and demons, Turn Undead
  and Shackle Undead on undead, Banish, Enslave Demon, Hibernate, Scare
  Beast, Soothe Animal, Polymorph and Sap on their own creature types.
  Their cell turns grey on a target they cannot affect.
- When the game refuses a cast with "Invalid target" or "Immune", that spell
  is no longer suggested against that kind of creature until the next
  /reload. A hit that lands as "Immune" after a successful cast is not
  detected (the combat log is not available to addons on Forever).

## 1.1.0 - 2026-10-19

- Cooldowns on the panel: while a cell's cooldown runs, its icon is greyed
  out under a cooldown swipe (the global cooldown is not shown). This works
  in combat too, where Forever hides cooldown timers, and right after the
  cast or the potion, when the panel used to show the action as ready again.
  The suggestions follow the same rule: an action on cooldown is no longer
  suggested as ready in the moment after you use it.
- Readiness at a glance: a blue icon means not enough mana, rage or energy,
  a grey icon that the action cannot be used right now (wrong stance, no
  target, Execute not available). Item cells show how many you carry.
- The action to use now stands out: its cell has a gold frame, a large "1"
  and a pulsing glow, and the first icon of the queue strip is larger and
  framed. Upcoming actions that are not ready yet keep a grey number and no
  frame.
- Countdown numbers on the swipe follow the client option *Show numbers for
  cooldowns*.

## 1.0.2 - 2026-10-18

- Spell ranks, all classes: a newly learned rank now replaces the old one
  in its cell. Before, a rank still sitting on the hidden Blizzard bar kept
  the cell (and the suggestion) on that rank, so a level-19 character could
  still be casting rank 1. Every spell cell, also the ones you placed and
  also with automatic filling off, now uses the highest rank you know.
- Critical health: below 30 % health in a fight, a healing spell on a cell
  (the class's first ready one, else your healing potion or healthstone)
  takes position 1, with a green frame. Options *Combat*: on/off and the threshold (10-60 %).

## 1.0.1 - 2026-10-16

- Options window: the engine features no longer run past the bottom of the
  window. They are now on two pages, *Combat* and *Reminders*, with the
  buttons and values in their own column so no label is covered.

## 1.0.0 - 2026-10-16

First public release for WoW Forever.

- Built-in suggestion engine, no other addon needed: priority lists for all
  nine classes and their talent trees (single target, cleave, aoe). The list
  follows the tree you spent the most talent points in.
- Leveling lists from level 1 to 59 that grow with every ability you learn;
  the level-60 lists from 60.
- Conditions that work with Forever's hidden combat values (rage, energy,
  mana, buffs, DoTs, cooldowns, stances, combo points, enemy count): an
  unknown value never holds a suggestion back.
- Only your tree's list is suggested, so the panel never bounces between
  stances; when you are in the wrong stance, it tells you which one to use.
- A clear "wait" when nothing can be pressed; Charge when you are out of
  melee; DoTs and Sunder Armor are not suggested again while they last.
- Burst cue: a ready big cooldown moves to position 2 (purple frame).
- Interrupts: an icon left of the grid shows the interrupt, the enemy's cast
  and your key (red "!" on the cell); crowd control on casts that cannot be
  kicked.
- Defensive column right of the grid: cooldowns, potions and healthstones
  ordered by how hurt you are, the big ones held until you need them; pet
  heal and revive.
- Clickable reminders out of combat: class buffs, flasks and elixirs, Well
  Fed food, scrolls, weapon stones and oils, shaman imbues, stealth, and
  food, drink or bandages after a fight.
- Action panel of up to 20 secure buttons that fill themselves and never
  move; you bind and press every key. Your best healing item gets a cell
  that follows what is in your bags.
- Every feature can be switched in the options (`/fob`, Features page) or
  with `/fob feature <name> on|off`.
- License: GPL-3.0-or-later. Priority and class data from Just Assisted
  Combat (wealdly, GPL-3.0), whose level-60 lists derive from wowsims (MIT).

## 0.2.0 - unreleased

- Cells fill automatically from JustAC's ability pool
  (`JustAC-BlizzardAPI.GetRotationSpells`): first free cell, never moved;
  new ranks replace the old one in the same cell; cleared spells stay out.
- Default keys `SHIFT-1…0` / `CTRL-SHIFT-1…0`; `Unbind` removes the key,
  `Default` restores it.
- Cells are saved per character (`ForeverOneButtonCharDB`); 0.1.0 cells move
  to the first character that logs in.
- Default grid: 20 cells in 10 columns.
- Option to hide Blizzard's bottom bar (main action bar, micro menu, bags)
  while keeping the stance and experience bars; keys keep working.
- The automatic fill also includes JustAC's gap closers (Charge, Intercept...),
  which JustAC suggests from a separate list, not from its rotation pool.
- The grid title bar is always shown: right-click locks or unlocks it, left-drag
  moves it while unlocked; the position is saved in SavedVariables (also when
  combat starts mid-drag) and restored after `/reload`.
- Optional diagnostic log (`/fob log`, `ForeverOneButtonLog`) of casts and
  combat transitions, with `scripts/analyze_log.py`.

## 0.1.0 - unreleased

First version. Offline suites pass; in-game verification is pending.

- Action Panel grid of up to 20 secure action buttons with user-assigned
  spells/items and override key bindings; changes only out of combat.
- JustAC suggestions from `JustAC-SpellQueue` / `GetCurrentSpellQueue`:
  numbered marks on the cells and a queue strip in JustAC order; explicit
  states for missing JustAC, errors, unreadable data, empty queue and waits.
- `/fob` commands and an options window limited to bindings and UI
  settings.
