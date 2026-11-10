# Changelog

## 1.5.4

This will likely be the last update. Arrowhead recently announced they'll be banning mods, and the post was vague
enough that it may cover Lua scripts too.

**Users**
- Chinese, Japanese and Korean text is now drawn bold. The game's only font with those characters draws them in thin
  strokes, lighter than its numbers and Latin letters. Every text with them, in the loader's menu and in every mod
  that draws text through the loader, now gets thicker strokes, with nothing to set. Text without them looks as
  before.
- MDL3 can run under the loader through its boot stub. Mods made for MDL3 are left to it instead of being started
  twice, and F9 shows them as Run by MDL3 (or Left to MDL3, not running).
- In the compact menu, a search too long for the header keeps its last letters in view, with "..." in front, so you
  can see what you just typed and what Backspace erases.

**Modders**
- A `chef.text` call whose text (as translated) has CJK characters now draws it two more times, 1 px right and 1 px
  down, in the same layer, color and size. It still returns the same width, so `chef.text_width`, centering and row
  layouts don't move. Each extra draw uses its own text slot. A see-through text (alpha under 255) is drawn once.
- `-- @loader mdl3` marks a mod for MDL3. When MDL3's boot stub (first line `-- MDL3 boot stub`) is deployed under the
  loader and will run, the loader leaves the mod to it; with no stub, the stub held off by the crash guard, or a stub
  that fails to load, the mark is ignored and the loader starts the mod. `HD2-Requires: chef-shared-loader` wins over
  the mark. A mod whose `HD2-Requires:` names a mod left to MDL3 waits for the stub's init and starts once MDL3 has
  started it. The stub runs as a plain boot script (full access, under the watchdog and crash guard) and is named MDL3
  in logs and CRASH RECOVERY. A game callback that a mod it starts sets the plain way (`function update(dt)`) is put
  back after each of the stub's calls and run right after the stub's own, as with Rat's stub. See "MDL3's boot stub"
  in MODDING.md.
- Once your mod has stopped, code of it that still runs (a function another mod holds) can't rename its entry
  (`chef.title`), open a log (`chef.own_log`), spawn a unit or an effect (`chef.spawn`, `chef.particles`) or save a
  table (`chef.save_table`): they give `the mod is off`, as `chef.save` already did. A paused mod's still work, and
  `chef.call` still works for its stop calls.
- `chef.save_table`'s reason for a failed save names the file only, not its folder (which has the Windows user name).
- `bit` gives LuaJIT's answers for numbers of 2^51 and up too, so a hash written the LuaJIT way
  (`h = bit.tobit(h * 16777619)`) matches what it gave before 7.2.0, and huge numbers no longer raise an error.
- A mod writing another mod's shared name (`chef.share`) is logged once per pair of mods and name, at most 64 lines a
  launch, instead of on every write.

## 1.5.3

**Users**
- Holding an arrow key in the F9 menu now keeps it moving, as the controller's D-pad does: one step at once, then a
  steady run after a short wait. A held Right still opens a mod or a fold, presses a button or starts a key capture
  only once, and a held D-pad Right into an open fold no longer changes its first option.
- A short press on the D-pad no longer jumps several steps in the F9 menu while another mod speeds up the game's
  clock (for example a mod that skips the drop's zoom), and the sped-up clock no longer shortens the 2-second
  touchpad / View hold that opens the menu.
- In F9 > CRASH RECOVERY, RETRY on a running mod that couldn't be restarted now gives it its skipped calls back at
  once, instead of at the next launch. Each row now shows the mod's name with RETRY, and after the press what's
  happening: AFTER MENU CLOSES, RUNNING, WHEN SWITCHED ON or NEXT LAUNCH, or SHORTLY when it's pressed while a world
  is still loading (it's done once the world settles).
- The hint words at the bottom of the F9 menu (MOVE, OPEN, CLOSE and the rest) are yellow now, to match the menu's
  headings. The keys and the controller's buttons next to them look as before. The note above the hints that warns
  of a key clash is orange now, not yellow. The search's typing hints no longer show Enter, which sends the text to
  the game's chat.

**Modders**
- While a player holds an arrow key on your slider, choice or color row, its `on_change` can now fire about 10 times
  a second, as it already could with a held D-pad.
- Another loader can now tell Chef Shared Loader that its player switched a mod off there: a `modules` entry of its
  `CowboyBingusModLoader` / `HD2ModLoader`, or a `__boot_mod_loader.mods` state, that starts with `disabled` (MDL3
  writes `disabled by user`). Chef Shared Loader then leaves that mod to that loader instead of starting it, and F9
  lists it as `Left to <loader>, switched off there`. See "For other loaders" in MODDING.md.
- Three `why` texts in `chef.mods()`, the health file and `mod_stopped` changed: `tried again when this menu closes`
  is now `will run again after the menu closes`, `tried again from the options menu` is now
  `retried from the options menu`, and `needs <mod> (left to <loader>, which starts after this: tried again then)`
  is now `needs <mod> (left to <loader>, which starts after this: retried then)`.

## 1.5.2

**Users**
- The F9 menu's search moved from `/` to Enter. Press Enter (ENTER SEARCH) and the game's chat box opens: that's the
  search box now, and the list follows as you type. Backspace erases.
- To finish, press Escape (ESC DONE) or click: the chat box closes without sending, the results stay, and the arrows
  take it from there. Enter with text in the box (ENTER SENDS) sends that text to the other players as a chat message,
  and the loader can't stop that. With nothing typed, Enter just closes the box. F9 does nothing until you finish
  typing, and `/` does nothing now.
- On the keyboard, Right now does every row's job: it opens a mod, flips a toggle, starts a key capture and presses a
  button. Enter on a row starts a search instead. The controller and the mouse work as before.
- The loader's unit scan (what Treasure Radar finds loot with) now switches off only after 4 launches in a row crash
  while it runs, not 2, so crashes from something else don't turn it off so easily. If 1.5.1 switched it off, this
  update turns it back on.
- The hang watchdog no longer stops a healthy mod because the game stalled during its call (a slow engine call, the PC
  hitching): time with no Lua running is left out, within a limit, so a real endless loop is still stopped. The log now
  names the file and function a hung mod was running.
- Two copies of a mod with the same name, one an addon and one boot-style, no longer both run: only the one deployed
  last does.
- Options you change while `chef_loader_settings.txt` is read-only or locked are no longer lost at the next launch.
- A mod you switch off in the menu still gets to save when the game closes.
- With "Controller in this menu" set to Off, the menu shows the keyboard's hints and the mouse cursor right away.
- When the menu can't find the mouse cursor, other mods can still hold the mouse.
- Speed: a mod that refreshes its unit watch every frame no longer keeps the unit scan running back to back, a mod that
  reads a lot of game objects no longer writes a crash-trace line on every read, and a few smaller speed and memory
  fixes.

**Modders**
- `chef.button` rows take Right, the controller's confirm or a click. The keyboard's Enter no longer presses one.
- While the menu is open, in a search too, your mod's key and mouse reads and `chef.typed()` still answer nothing, so a
  search never fires your hotkey.
- Another loader can now host the core in an environment of its own. The core runs its own `init` at its first
  `update` when nothing called it, never runs the host's callbacks twice, and if its start fails, the host's own
  callbacks keep running. Thanks to MCTimeRL for the report and the suggested fix (issue 16).
- When the ship loads into the mission's world, `mission_end` now comes before the `world` event and carries the
  mission's world id, in a late start's replay too.
- A paused mod (switched off, with no `on_stop`) still gets its shutdown as the game closes: the `shutdown` hook and
  event, a look-alike's `on_shutdown` and its guards' stop, so it can save.
- A stopped copy's `chef.save` and `chef.set` answer `nil, 'the mod is off'`, and its BingusRuntime guard and
  `open_log` are refused.
- When an `on_change` callback sets its own row again, the callbacks after it hear only the new value. Each
  ModOptionsMenu `on_change` callback has its own crash key, so a crash skips only that one.
- `chef.spawn` and `chef.particles` refuse a position that isn't finite numbers (`nil, 'x, y, z: finite numbers'`).
- `chef.units_near` with a negative radius finds nothing, `chef.arc` with no angle draws nothing, and `chef.key_label`
  hands back a name over 64 bytes as it is.
- `debug.traceback` starts at your own code, and a nil passed to a `bit` function is a "bad argument" at your line.
- HD2 Lua Runtime mods: a GUI made while the mod is paused stays hidden until it's back on, and `handle.missing()` also
  names the calls a need depends on.
- A dev-mode reload with the menu open sends the new copy the `menu` event with `true`.
- Hang watchdog: a gap of over 0.5 s between its checks (no Lua ran) comes off the clock of the call and its callers.
  The first gap comes off whole, then up to twice the call's limit in all (6 s, 20 s at launch), one budget shared by
  every call inside it. An `HD2-Boot` mod's or boot script's `init` and the `after_startup` callbacks at launch get the
  start's 10 s. A listener run inside a call that hung is no longer slowed into a hang of its own, and a mod looping on
  a hung boot script's callback is stopped now.
- README and MODDING fixes: the log line for an addon stopped after 20 errors, what happens when a start hangs, and
  that material values aren't undone on stop.
- Language files: the menu's hints use SENDS and DONE now, and no longer draw RESULTS or EXIT.

## 1.5.1

**Users**
- Fixed the hang watchdog switching off healthy mods for no reason, sometimes several in one session. A one-off game
  stall no longer counts against a mod either.
- Menu opacity and Monitor opacity now fade only the background: text stays solid and readable at every setting.

**Modders**
- `chef.capture`'s one-a-second limit now counts real seconds, so a mod that freezes the game, like a photo mode, keeps
  getting pictures instead of one and then refusals.

## 1.5.0

**Safety**
- Saved data keeps every byte. A string in `chef.save` and a saved table (`chef.save_table`), keys included, come back as
  they were: `\xHH` stands for a control byte in `chef_loader_settings.txt`, so a NUL or a byte 26 can't cut the file and
  lose the lines after it, and a raw byte 26 an older build left there no longer cuts it either.
- A table that saves always loads, up to exactly 256 KB, and a bigger one stops at 256 KB straight away instead of
  freezing the game. `chef.save` holds 256 KB per mod. A slow settings save no longer repeats every 3 s: the next waits
  20 times as long as it took.
- A settings file that's there but can't be read at launch (another program has it locked) isn't replaced. That launch runs
  without its values, nothing is saved over the file until it reads, and what changed meanwhile goes on top of it then.
- A switch-off holds. Any of a file's mods saved off keeps the whole package off, also when an update adds a mod to the
  file, and a mod switched off stays off even if its stop crashes the game.
- A log that can't open no longer moves a launch's files: only the log goes to `%LOCALAPPDATA%` for that launch, and the
  state and the settings stay where they are. The first move of your files to the game's folder can't leave a short copy
  behind, a failed move still loads your settings, and an old file that differs from the one in the new place is kept as
  `<name>.kept`, not removed.
- Crash information survives a locked state file, and a saved crash is no longer lost when the file can't be replaced. A
  locked trace file no longer blames a working mod for an old crash, launch after launch.
- Crash learning reaches a mod's callbacks. A crash in `chef.after_startup`, a `chef.on` listener, an `on_change`, a
  button's `run`, `chef.after`, `chef.every` or `chef.spread` is now learned like one in `update`: suspected the first
  time, skipped if the next launch ends in it too. It goes by where the callback's code sits, so a skip takes that place
  alone and the mod stays on. A skipped timer stops, and a skipped spread ends with `done(false)`.
- The same for the unit lookup: a game that dies twice in a row in the lookup by resource loses only the lookup, and the
  full unit scan carries on. The crash guard no longer hides a job that opened before the drawing did.
- The hang watchdog catches loops it used to miss: a mod that keeps calling the loader's helpers, a loop that spends nearly
  all its time in a listener or `on_change` it fires, a loop in a module's `__index` as the loader reads it, an option label
  made with `loadstring`, and an error object with an endless `__tostring`, boot-style mods' too. A function handler given
  to `xpcall` isn't run for the watchdog's error, so it can't loop there or retry what hung.
- An options file with an endless loop no longer freezes the launch: the log says why and the mod starts without it.
- A boot script's update hooks are now covered by the hang watchdog and end when the script stops. A slow shutdown hook is
  still left to finish.
- A unit kept from an earlier world stays refused in every later world, even if nothing asked about it in between, or the
  mod only ever made other calls on it: by the `chef` helpers, by `chef.call` on the `Unit` calls and on destroying,
  linking, dismembering or mending a unit, and by HD2 Lua Runtime mods' engine calls. A unit from `chef.watch` or a
  `World.units` list counts as seen when it's listed. (thanks sscoolqaz)
- If a game update changes unit names, mods' unit calls are refused instead of risking a crash, and a notice says so once
  a launch. A refused unit call now says why: no unit, no world yet, or a unit whose name can't be read.

**New for mods**
- A late start. A mod switched on in the options menu, or tried again from CRASH RECOVERY, starts in the same launch, once
  a world that's loading has settled. It's the same start as at launch, and it gets what a launch gives a mod once, to that
  mod alone: its `after_startup` callbacks, `startup`, a boot-style mod's `init()`, then `world` and `mission_start` if a
  mission is under way. A late start gets a call's 3 s from the hang watchdog, not the 10 s of a start at launch.
- A mod with no `on_stop` and no `handle.on('stop')` that ran in this launch isn't started again: it's paused, and resumed
  as the same copy, so it can't take what it left behind for the game's own. Add `on_stop` to get a full stop and a fresh
  restart instead. See "Starting late" in `docs/MODDING.md`.
- `chef.watch` hands back a small handle: `w.items`, `w.generation`, `w.active` (now documented: false while paused or
  stopped), `w.pause()`, `w.resume()`, `w.refresh()` and `w.stop()`. The loader's own fields are gone from it, so `w.a`,
  `w.next` and `w.kinds` are nil. Keep your own `kinds` table: change it in place and call `w.refresh()`. It's read raw, so
  a metatable on it isn't asked. Kinds work in any case, and a stopped watch stays empty.
- Option specs are copied when you register a row, lists included, so editing a label or a list afterward doesn't change
  the row, and one table can be reused for the next row. A label or choice given as a function stays live. A label or
  choice that's a table or userdata shows `?`. `chef.texture_sizes` copies its lists too.
- `chef.share`: a mod's values go when the loader stops it, so nil means it isn't running, and a mod started again shares
  them anew.
- A `chef` helper handed a unit from a world that's gone now says so in the log, once per mod for each helper:
  `[mod] refused chef.unit_position: a unit from a world that is gone`. Its answer doesn't change, and `chef.unit_alive`
  stays quiet, so checking a unit first is still the clean way. (thanks sscoolqaz)
- `chef.mods()` and `chef_loader_health.txt` have `skipped` (how many of a mod's calls the crash guard skips) and
  `timer_errors`: errors in timers and spread jobs now count in the mod list, the health file and the status line.
- `mod_stopped` also comes for a mod stopped to be tried again from CRASH RECOVERY, and for a dev-mode reload.
- A requirement that another loader really runs counts as met, and so does a running `HD2-Boot` mod. A versioned
  `HD2-Requires` reads a mod's header `-- @version`, so it works on HD2 Lua Runtime mods too. A mod waiting for one that
  runs below this loader is tried again after that loader has run. The log tells `(not installed)` from `(deployed, but off)`.
- A `chef.call` or `chef.call_kind` name that isn't a string answers `nil, 'missing'`.
- `handle.missing()` names an engine call this game build lacks.
- `package.loaded` and `require` see a running `HD2-Boot` mod.

**Changes**
- Switching a mod in F9 works in the same launch. A mod with no `on_stop` that you switch off is paused: it stops running,
  what it changed or spawned stays, and switched back on, the same copy carries on when the menu closes. A mod with
  `on_stop`, or one that was off at launch, starts when the menu closes, when it can. A mod stopped in this launch by
  errors, a hang or itself starts at the next launch.
- CRASH RECOVERY's **Try again now** restarts a mod in the same launch: its crash lines go at once, a running mod is stopped
  first (its `on_stop` runs), and it starts when the menu closes with its skipped calls tried again. A row that can't do
  that stays **Try again next launch**, a mod with no `on_stop` that ran in this launch among them, and one with nothing
  left against it reads **Nothing held back**.
- A crash-guarded mod shows CRASH GUARD in the menu: one the crash guard holds off, with the reason, or one running with
  calls skipped, with how many.
- Rat's Shared Loader:
  - Works in either deploy order. With Chef Shared Loader on top it runs as one of this loader's boot scripts and still
    runs its mods on its own runtime, and its loading screen shows READY WITH WARNINGS because it asks to be on top.
  - Only the mods marked for it (`-- @loader rat`) are left to it. A mod that only says `@requires` or `@after`
    `mods/hd2rt/core` runs on this loader's look-alike in both orders. If its core never comes up, the look-alike runs the
    marked mods too.
  - The mods it runs show a read-only row in F9, "Run by Rat's Shared Loader", with no switch and no reset. Mods from one
    patch file share a row named for the main mod; the log, the health file and `chef.mods()` still name each of them. The
    core itself isn't listed.
  - With it on top, a crash in a mod's start no longer gets this loader blocked by it: this loader starts its mods at its
    first `init` call, once Rat's Shared Loader has finished loading it, so the crash guard settles that crash.
- A stopped mod lets go of its memory: its environment, its module and its hooks aren't kept for the session.
- The performance monitor folds mods past 12 into a +N MORE line.
- The status line's loader time no longer includes the mods' time.
- One log line is 64 KB at most.
- A mission with none of the kinds a mod watches no longer walks every unit all mission. The lookup by resource answers, a
  full scan still runs every 30 s for each watch, and anything found goes back to normal right away.

**Fixes**
- The HD2 Lua Runtime look-alike kept the id of a material a mod replaced, to put it back when the mod stopped, and using
  that id later could end the game. It now keeps the id's text and makes a fresh id to put back.
- A long-running mod swapping one text label no longer hits the primitive limit.
- Options menu and monitor:
  - Holding the D-pad no longer flips a mod's switch or a two-way option.
  - A touchpad / View hold started while the menu was open no longer reopens it after it closes.
  - A mouse button held when the mouse comes back to the menu no longer counts as a click or grabs a slider.
  - A hand-set menu key in capitals or with a stray space works, and a key the menu uses falls back to the default.
  - Unlabeled options show their id instead of the mod's whole path, very small slider steps show correctly (0.0001,
    0.0625), and button rows no longer offer DEL DEFAULT.
  - Mods with a hyphen in their name keep their whole name as their heading, and a mod in nested generic folders, such as
    `mods/foo/src/main`, shows as "foo".
  - A part's reset shows when its first toggle comes after its button, and two mods with look-alike names no longer share
    a saved fold.
  - Long-named mods get their update notice.
  - A mod's status keeps its room on a long-named row: the title is cut with dots, not the reason the mod is off.
  - A D-pad Right held on a closed fold opens it and stops there, rather than stepping in and changing its first row.
  - The monitor keeps its spot when a drag is cut off by the pause screen closing or the full menu opening.
- Languages: the word SEARCH is translated, typed searches stay out of the missing-texts file, a hint no longer stays in
  English after a busy frame, and a gone language file no longer shows as held back.
- Boot-style mods and boot scripts:
  - One that stops after errors is named on screen and in the log.
  - A boot-style mod's error shows as LAST ERROR, its budget check, status line and health times work, and its
    `handle.on` callbacks run. What it needs and lacks shows in `chef.mods()` and the health file.
  - A boot callback that returns nil and a message no longer counts as an error.
- Logs and notices:
  - A failing guard shows in the log, and the log names why an options file couldn't be read.
  - The "overridden" notice names only the mod that said HD2-Exclusive.
  - Start-up notices last their real seconds when a mod speeds up the game's time.
- A mod's options from an older copy left installed no longer come back.
- A header line crossing byte 1200 is read to its end, one too far down is named in the log, and HD2-Keep-On-Crash is read
  as far as HD2-Requires.
- For mod authors:
  - `chef.screen()` is right from the first frame, `chef.key_down(nil)` answers false, `chef.typed()` gives each mod its own
    raw list, `chef.setting` gives each mod its own copy, and `chef.sprite` notices rows changed in place.
  - `chef.ray_box` takes a direction of any length.
  - Spread jobs stop where you cancel them, and call `done(false)` after 20 errors.
  - Key reads through `chef.call` stay quiet while the options menu is open.
  - Controller bindings work by either pad family's name for every button, and a missing button is logged. Dead zones set
    by several runtime mods go back as the first found them, in any stop order.
  - A mod can read back its own `chef.own_log` and `open_log` files, and `io.lines` finds a mod's old files in
    `%LOCALAPPDATA%`, as `io.open` does.
  - `return getfenv()` works as a mod's last call, and a boot script's `rawget(_G, 'stingray')` finds the game's globals.
- Tools:
  - The packing tools stop on a `--header-from` file that isn't a patch.
  - A clone of the repo with Git's Windows line endings on builds: Lua and Python files stay LF.
  - `pack_addon` reads mod.json as UTF-8 on every system, accepts a text editor's mark, and says so when the file is saved
    as ANSI. It no longer warns about that mark or an options header, and it notes a mod name the loader would skip, an empty
    or cut name, and an option aimed at no packed mod.
- Docs: corrected what a first line allows, language files, `chef.world_id`, `chef.sprite`, what `chef.mouse_held()` sees of
  another mod's dead zone, and the crash count (4 launches in a row). New: what string patterns can't be stopped, and how a
  function added to `string` is called.

## 1.4.1

**Safety**
- A single launch that ends without a clean shutdown no longer blames a mod. Closing the game from outside (Task
  Manager, Steam's Stop) leaves the same trace as a crash, so a call or per-frame job that was open is only suspected
  the first time: nothing is skipped, counted or refused for every mod, and the log says so. If the next launch ends
  in the same call too, it's a crash: the call is skipped and both launches count against the mod. A mod's start code
  and `game_object_field_batched` follow the same rule. So a mod that crashes the game in a new call every launch is
  now turned off at its 4th crash in a row, not its 3rd.

**New for mods**
- Works beside a loader that bundles the HD2 Lua Runtime. When that loader handed off to this one and the runtime's
  own core (`mods/hd2rt/core`) is installed, the core and every mod that announces `-- @requires mods/hd2rt/core` or
  `-- @after mods/hd2rt/core` are left to the loader that bundles it, which runs them on the real runtime. The log names
  each one, and `chef.mods()` and `chef_loader_health.txt` show them as `left to its loader`. With no handoff (this
  loader deployed above that one), the look-alike runs those mods and the core shows as `not started`; without that
  core, the look-alike runs them as before.
- `chef.hold_mouse(true)` from a shutdown hook is refused (`the game is closing`), so nothing can keep the mouse held
  as the game quits.
- For mod authors: put `-- HD2-Requires: chef-shared-loader` in every addon that uses `chef`. Without it, another
  loader deployed above this one may start the addon itself and list it as failed on its own screen. The example mod
  and `docs/TESTING.md` carry it now.

**Changes**
- Run by another loader that handed off to it, the loader names that loader in the log and in
  `chef_loader_health.txt` for the mods it already started (before: the revision or table name it found).
- The hang watchdog stays on under a loader that handed off to it and sets its own debug hook: the watchdog's hook
  takes the host's place during the loader's own calls and gives it back after.
- Older log sessions are kept. Before `chef_loader.log` starts fresh (past 1 MB), its launches move to the end of
  `chef_loader.old.log`, which keeps the newest whole launches within 4 MB. If that file can't be written, the log
  starts fresh as before and says why.
- The log has a line when the mouse goes back to the game (the options menu closed, or the game closing), with the
  dead zone it put back, in release builds too (before, only test builds logged it). A mod that holds and lets go every
  frame logs it once, until the options menu has the mouse again.
- Lower cost a frame:
  - `chef.text`: an unchanged text costs much less, and a text that changes every frame (a counter, a timer) is
    measured faster and makes far less garbage.
  - `chef.call` goes through one layer instead of two; `chef.camera`'s engine calls go through one protected call once
    they're proven; lines and sprite sheets have fast paths like rects; triangles and arcs take rects' shortcuts.
  - HD2 Lua Runtime mods' Unit reads check each unit once a frame.
  - The options menu keeps its hint line and each row's label and value between frames, mods' key binds no longer ask
    whether the menu is open on every read, and the full screen look asks about the game's pause screen every 0.25 s.
  - The performance monitor reuses its tables, and when Adjustable it asks for the game's cursor every 0.25 s unless
    you're dragging it.
  - The color cache is emptied only when a color was added.
- The game's settings file (for the Render Scale and `chef.setting`) is read again at most every 90 s, not 30 s. A
  world change or a new screen size still reads it at once.
- Start-up writes the crash state once, and only when something in it changed.
- Removed from the HD2 Lua Runtime look-alike: the live palette and cape calls (`Material.private_aliases`,
  `Material.set_private_texture`, `Material.reinitialize_shader`, `Mesh.refresh_instance_hash`,
  `Unit.paint_private_cape`, `Unit.restore_private_cape`), the read-only views and inboxes a mod could offer
  the other mods, and the shared globals it could take from a named mod. `handle.request('files')` and
  `handle.request('patches')` are always refused; `spec.needs` still takes those names, so `handle.missing()` lists
  them. A mod built on these calls runs on its own runtime's loader.

**Fixes**
- A unit kept from an earlier world could pass as usable again two worlds later, and a call on it ended the game. It
  now stays refused in every later world as long as a mod keeps asking about it. (thanks sscoolqaz)
- Two colors could share one cached color when a mod passed channels that weren't whole numbers 0-255 (`(0.5, 0, 0)`
  was drawn as `(0, 128, 0)`). Each color now reaches the engine as given.
- One mod's bad color in `chef.bitmap` sent every mod's bitmaps down the slow path for the session, and one in a
  triangle or arc made every mod's shapes draw with rects. Now only that call fails.

## 1.4.0

**Safety**
- A hang watchdog: a mod's call that runs on for more than 3 s (an endless loop; 10 s for its start) is stopped and the
  mod switched off for the session, so a stuck mod no longer freezes the game for good. It reaches a mod's own
  coroutines too, and other mods' boot scripts while they load and run (not their shutdown, where a file-mod
  installer may take its time); it can't stop a stuck engine call.
- CRASH RECOVERY (F9 > Chef Shared Loader) lists the mods (and other mods' boot scripts) the crash guard holds back, each with a "Try again next
  launch" button, so deleting `chef_loader_state.txt` by hand is no longer the only way.
- Every mod has an on/off switch at the top of its options, showing the mod's name and version (mods without options
  are listed now too). Off stops the mod at once and it stays off; on again, it starts again the next time you
  launch the game. Mods that come in one package (one patch file, like a mod and the helper it bundles) are one entry with
  one switch, the bundled parts listed under INCLUDED.
- Each mod's title bar in the menu says how the mod is doing, at the right of its name: running, off, kept off,
  stopped or not started (and why), how long its start took and how much memory it added, and its last error. The
  compact menu shows it in dark ink on its yellow bar with a small square in the state's color; the full screen look
  in color on the mod's title; a search on each mod's title line. A screenshot of it makes a good bug report.
- A "Reset every option to its default" button at the end of every mod's options (press it twice).
- When a mod was updated since the last launch, the loader says so on screen and in the log (old and new version).
- No loader mod can make the game write files, change or save its settings, open a browser or run console commands
  any more: Application's file and settings writes and the engine's Console, CommandWindow, SaveSystem and Cloud tables
  are gone from every mod's view, and `chef.call` says why when it refuses one. A blocked call can't be reached
  through a metatable or under another name any more either.
- No loader mod can read other mods' saved data (`chef_data_*`), the loader's own files or logs it didn't write.
- A loader mod can't load code under the loader's chunk name or another mod's, so its errors, crashes and hangs are
  always its own.

**New for mods**
- New option rows: buttons (`chef.button`) and colors (a palette with a swatch, `chef.rgb`), and any row can have a
  heading above it and a hint, shown while it's selected. A Mod Options Menu option's description is its hint.
- `chef.bind` takes key combos (`'ctrl+shift+f6'`) and controller buttons (`'pad:cross'`), and the options menu
  captures both. The ModBindingsMenu look-alike keeps defaults that have modifiers.
- `chef.hold_mouse(on)` keeps the game's camera from turning with the mouse (a free camera's mouse look). It's the
  loader's own hold, shared with the options menu, and the mouse goes back to the game when the last mod lets go, when
  a mod holding it stops and when the game closes, so the camera never stays frozen. `chef.mouse_held()` says whether
  it's held, and `chef.mouse_delta()` gives the mouse's movement each frame, held or not.
- Events: `menu` (the options menu opened or closed; `chef.menu_open()` too), `mod_stopped` (name, why: so mods using
  its exports can let them go) and `players` (someone starts joining, is in, or leaves; `chef.joining()` says how many
  are still joining).
- HD2 Lua Runtime mods: `Unit.paint_private_cape` also paints the shock-trooper cape (the one FS-05, B-27 and other
  armors bring), next to the medium cape. By RatInPlat.
- `chef.ray_box(from, dir, box, extents)`: where a ray meets a box you give (or a unit's own box). It's not a world
  raycast: the game has none for Lua since 7.2.0. `chef.has('ray_box')`.
- `chef.capture()`: a screenshot, for a trusted mod whose permission includes it. The loader makes the engine call
  itself and saves the picture in its own folder (one a second at most, 50 per mod, the oldest written over); every
  other mod gets `nil, 'not available to this mod'`.
- For mod authors: type stubs for editor autocomplete (`docs/types/chef.lua`), a simulator that runs a mod without the
  game (`tools/modsim/`), and `docs/TESTING.md` on both.

**Changes**
- Each mod's start (its compile and first run) is measured: the time in ms and how much Lua memory it added, on its
  `started` line in the log, in `chef_loader_health.txt` (two new columns at the end) and in `chef.mods()`.
- The "Game patch files" switch is gone: a trusted mod that builds game patch files can't work without them, so it's
  now part of its permission. Every file it writes is still checked as before.
- The options menu, reworked:
  - The arrow keys do everything: Right opens a mod, changes a setting, presses a button or starts a key capture;
    Left steps a setting back, and on < Back, a key or a button it goes back; Down or Up ends a search on what it
    found. Enter isn't needed any more (the game also reads it and opens its chat, which sent a search's text to the
    chat).
  - Long mods' options fold under their headings; a search keeps each result under its heading.
  - The compact menu's hint line follows what you used last (keys, mouse or controller), as the full screen one does.
  - Hints get their own line above the key hints; a scroll bar shows when there's more; sub-headings are indented;
    a thin rule sets a mod's switch apart from its options, and its reset button too; the reset button counts down
    in orange; the full screen look has a value column and real slider bars, and shows each mod's version in its
    list.
  - The menu's colors now look as designed in game.
  - The menu's mouse cursor hides while you use a controller, and comes back when you move the mouse or press a key.
  - Mods are named as they name themselves (no more "CORE" for a mod whose file is called core), in the menu, the
    performance monitor and the loader's messages.
  - The compact menu no longer sits behind the performance monitor: where they'd overlap, it moves below the monitor
    (or ends above it), and the full screen menu hides the monitor.
  - The menu draws with less work a frame than before.
- While the options menu is open, mods' hotkeys stay quiet: `chef.key_pressed`, `chef.key_down` and
  `chef.mouse_down` answer false and `chef.wheel` 0, so typing a search never fires one.
- `chef.save` refuses keys starting with `opt.` (the options menu saves its rows under them, so a mod could overwrite
  its own option values).
- `chef.own_log`: 8 log names a launch per mod at most, and 4 MB a launch for all of them together.
- The loader's messages (a crash guard note, a mod updated) sit on a dark plate below the game's logo, and their time
  only starts running once the game shows the ship or a mission (60 s at most), so they're no longer gone during the
  loading screens.
- When a mod with a file-mod installer is still deployed while Medic File Mod Merger manages the game's settings
  files, the log names it and the file mods it would apply, and a notice says so once. The installer still runs as
  before.
- Docs: how a mod gets on the trusted list (`docs/MODDING.md`), and a continuation clause in the LICENSE (what happens
  if the loader goes 3 months without a release).

**Fixes**
- `chef.players()` counted the game's peer list by its length, so a list keyed by peer id counted as 1 player. It now
  counts every entry.
- A `chef.bitmap` drawn after another mod drew many things in the same frame could flicker into a white square: the
  material id it used was made earlier in the frame and could be stale by then. It's now made for each bitmap, and
  each mod starts with its own color cache. Thanks to luka189 for the report and the analysis.
- World lines (`chef.line`) stayed on screen, frozen, after a mod stopped drawing them, until a line was drawn again.
  They now go the next frame. Thanks to luka189.
- A `chef.notify` with a color that isn't a number broke every notice for the session, the loader's own included.
  A bad color now gives the default; a long notice is no longer cut in the middle of a character.
- A menu key set to a letter closed the menu when you typed that letter in a search.
- Sliders with a step of 1 or more showed their value rounded (a 2.5 step showed 7.5 as 8).
- A saved choice a mod no longer has fell back to the first choice instead of the row's default.
- `chef.bind(nil, ...)` raised an error in the mod instead of returning nil, and its warning for a key name the game
  doesn't know never showed.
- `chef.wheel`, `chef.cursor` and `chef.mouse_down` stayed dead for the session when a mod asked in the first frames;
  they ask again now, as keys do.
- The crash guard could blame the wrong job after a long session, or take a half-written last trace line for a
  crash.
- A mod whose requirements go round in a circle is now logged as that, not as "not installed".
- After an update, the loader kept reading the old version from `chef_loader_state.txt` at every launch, so a crash in
  a Unit call on one kind of unit was never refused for every mod. The state now takes the new version on its first
  launch.

## 1.3.1

**Fixes**
- Mods were cut off when the game ran below the monitor's resolution in Borderless (Resolution 1920x1080 on a
  2560x1440 monitor, say): the loader took it for native and drew in the game's world, which shows only the top-left
  1920x1080 of the window. It now compares the render size with the window's and draws in the UI world, as for a
  Render Scale below native.
- A mod's update installed after it crashed the game but before the next launch was blamed for that crash, so a fixed
  build could stay off (or keep its call skipped, or not be started). The crash is now counted against the file that
  was running: the trace names each mod's fingerprint, and an update installed before relaunching counts as a change
  (for crashes from 1.3.1 on).

**Changes**
- The log names the options menu's key at every start, with how to change it without the menu, and the status lines
  repeat it until the menu has opened once that launch. A key the PC keeps for itself (a laptop's F row without Fn) left no trace
  in the log before. The README says how to pick another key in `chef_loader_settings.txt`.

## 1.3.0

**Crash safety**
- A mod that crashes the game is no longer turned off at once: the call that crashed is skipped and the mod stays on.
  Only when it ends 3 launches in a row is it turned off. A launch it doesn't end starts the count over, and an update
  of the mod tries its skipped calls again. `chef_loader_state.txt` has a new line for it, `strikes:`. A mod whose own
  start code ends the game is still not started from the next launch on, until it's updated.
- A mod turned off after a crash still comes back on when it's updated, and now the calls of its that crashed are
  tried again too (they stayed skipped for good). So are those of a mod kept on with `-- HD2-Keep-On-Crash: yes`.
- A call on one kind of unit (`chef.call_kind` or the `chef.unit_*` helpers) that ended the game, made with only the
  unit, is now refused for every mod on that kind: the other mods get `nil, 'skipped'`. A call with arguments of the
  mod's own isn't shared, and neither is a crash from before an update of the loader or of the game. A shared refusal
  is tried again after an update of the loader or of the game.

**Game patch files**
- A trusted mod's built patch over 262,144 rows was refused as "not a patch file", so a big build failed. The cap is
  now 2,097,152 rows; the other checks are the same.
- A patch file over 200,000 rows still isn't read for mods, and the log now says why ("too big to hold a mod")
  instead of counting it among the files "not laid out the way I read them".
- `chef.index()` covers patches up to 2,097,152 rows (it left out those over 200,000).

**Mods made for the HD2 Lua Runtime**
- A mod can list what it needs (`spec.needs`: engine calls, and `lobby`, `files` or `patches`). What the loader lacks
  is in `handle.missing()`, the log, a notice, `chef.mods()` (`missing`) and a new last column of
  `chef_loader_health.txt`, `missing`. The mod still starts.
- A mod can ask for access before the work that needs it: `handle.request(what, why)` answers `'granted'`, `'asked'`
  (the player has to turn on its row in F9; when the mod gives a reason, the player is told so, with the reason in the
  log) or `nil, 'not given to this mod'` (the log and a notice say so once).
- Live palette materials: that runtime's private-material calls (`Material.private_aliases`,
  `Material.set_private_texture`, `Material.reinitialize_shader`, `Mesh.refresh_instance_hash`,
  `Unit.paint_private_cape` and `Unit.restore_private_cape`), so a mod recolors its own copies, and the game's medium
  cape, during play without a restart. Each call is checked before it reaches the engine, and a painted cape is put
  back when the mod stops.
- Inboxes: a trusted mod's place on the list can name a view that takes data. Any mod, a runtime mod or not, hands it
  one table of plain data a call, copied all the way down. With the trusted mod installed, every mod that isn't trusted
  has the inbox from the start: a call made before the trusted mod is up, or before it has filled in that call, is held
  (16 at most per mod and call) and made once it has. Another trusted mod gets the inbox once the trusted mod is up. A
  trusted mod that won't start (kept off after a crash, stopped, or not started) holds nothing: the call answers
  `nil, 'not running'`.

**Trusted mods**
- A trusted mod gets the other trusted mods' read-only views whichever starts first (before, only when it started
  first).
- A trusted mod can have more than one view, each its own global.

**For language file makers**
- Two new notices start with a mod's name, so a pattern translates them: `... NEEDS MORE THAN THIS LOADER HAS (SEE
  LOG)` and `... NEEDS ACCESS THIS LOADER DOESN'T GIVE (SEE LOG)`.

**Credits**
- RatInPlat: what an HD2 Lua Runtime mod needs and asks for (`spec.needs`, `handle.missing()`, `handle.request`),
  the live palette material calls and the trusted mods' inbox views (pull request #8).

## 1.2.4

- New row "Monitor opacity (%)": the performance monitor, text included, from fully solid (100, the default) down to
  10.
- "Monitor on pause screen only" is now Off, Missions or Always. Always keeps the monitor off the screen on the ship
  too, until the pause screen is up. It replaces "Missions: monitor on pause screen only" (a saved On is Missions).
- New row "Menu opacity % (Compact look)": the compact F9 panel, text included, from 100 (the default) down to 30. The
  full screen look stays solid.
- The loader's own options are easier to scan: Menu, with the subheadings Compact look and Controls under it, and
  Performance, with Monitor look under it.
- The "Game font" row is gone: the menu, the monitor and notices always use the game's font once it's loaded. The
  loader's pixel font is still there as the fallback.
- For language file makers: new texts COMPACT LOOK, CONTROLS, MONITOR LOOK, MENU OPACITY % (COMPACT LOOK), MONITOR
  OPACITY (%), MONITOR ON PAUSE SCREEN ONLY and MISSIONS; GAME FONT and MISSIONS: MONITOR ON PAUSE SCREEN ONLY are gone.

## 1.2.3

- Small missions count as missions: the loader now tells a mission from the ship by the world's level count (the ship
  has one or two, a mission hundreds) instead of its size. Some missions (bots on Trivial, for example) are smaller than
  a well-upgraded ship, so mods that only run in missions never started in them, unless a mod that names mission loot
  (Treasure Radar) was installed too.
- The F9 menu tells the ship the same way, so a big ship no longer counts as a mission for its mouse and full-screen
  layout.
- For mod authors: `chef.mission_kinds` is only used if the engine can't count levels.

## 1.2.2

**The options menu**
- The hint line at the bottom shows each key (arrows, Enter, `/`, F9, Esc, Delete, Backspace, and the mouse's click,
  `<` `>`, right click and wheel) as a light key chip, like the option rows' keys, followed by what it does (ARROWS
  MOVE, ENTER OPEN, / SEARCH ...), in white instead of gray. The compact panel's line now ends with ESC CLOSE too;
  when a line is short of room, whole pairs are left out (the arrows' first), never a key without its word. Language
  files translate its keys and words one by one (docs/MODDING.md).
- In the compact panel, opening a mod (or going back) draws the new screen in the same frame: the hint line no longer
  jumps a frame late.
- On the pause screen, the menu's mouse cursor follows the real mouse (it moved only with the mouse's movement
  there, so it drifted off the game's cursor).
- Chef Shared Loader's own entry is always first in the list of mods; the mods follow in alphabetical order.
- Mods' hotkeys no longer fire while the menu is open: typing a search (an L, say) doesn't switch a mod's light on
  and off. Mods read no key presses, mouse clicks or typed text while it's open.
- Search: the hints say ENTER SEARCH, BKSP ERASE and / ESC EXIT; `/` again leaves a search, like Escape. Delete
  erases too.

**Performance monitor**
- "Monitor position" has two more choices: Adjustable (first in the list) and Center. Adjustable: drag the monitor by
  its yellow title bar on the pause screen, or on the ship with the F9 menu's cursor; it stays where you let it go,
  across launches.
- New row "Missions: monitor on pause screen only": in a mission the monitor shows only while the pause screen is up,
  so nothing sits over the HUD while you play; on the ship it shows as always.

**Mods made for other loaders**
- More mods run: `GameSession.game_object_field_batched` (every field of a game object at once) is now allowed, so
  mods like DRIVER HUD find your vehicle. It once crashed the game on other players' objects, so the loader asks
  only about objects that exist and learns from a crash in it: a game that ends there skips that call for that mod
  and keeps the mod off until it updates (with a notice), so it can't crash every launch.

## 1.2.1

**The options menu**
- On the ship, while the full screen menu has the mouse, the camera no longer turns with it: the mouse only moves the
  menu's cursor, and the camera gets the mouse back the moment the menu closes (or the mouse is turned off for it, or
  at shutdown). With Mouse in this menu set to Always, the same goes for the compact panel in a mission. A mod that
  already holds the mouse that way is left alone.
- Going back a step (right click, Backspace, circle/B) no longer flashes the menu for a frame.

**Performance monitor**
- "Budget warning (ms)" is now "Budget (ms)", 1 ms by default (it was 2). A mod over it (or over its own
  `chef.budget`) is still named in the log, and is now marked orange in the monitor.
- New row: Hide mods under N ms, N following the Budget row (off by default). On, the mods running under their
  budget share one line, MODS UNDER N MS (their sum and the worst call among them), so the heavy ones stand out. A
  mod that's off keeps its line.

**Mods made for other loaders**
- Lua's own base functions (`unpack`, `pairs`, `pcall` ...) are a mod's own globals, so mods that check
  `rawget(_G, 'unpack')` before they hook the game start their update. The game's `update`, `render` and `shutdown`
  aren't among them.
- Mods may call `GameSession.other_peers` and `GameSession.unit_synchronizer` (teammates' objects, a unit's game
  object). `UnitSynchronizer` keeps only its lookups (`game_object_id_to_unit`, `unit_to_game_object_id`); its spawns
  and destroys, which every player sees, are left out.
- `.marker` and `.fatal` files are allowed next to `.log .txt .json .csv .dat .ini` (a mod's own crash notes; kept in
  the loader's folder like the others).

**Fixes**
- Lockdown: a mod that set one of its own names (`io`, `os`, `debug`, `require`, `loadstring`, `getfenv`, `_G`, a
  library ...) to nil found the game's own behind it. It now finds nothing there.
- Lockdown: the game's other lower case globals were shared, so a mod could change a table of the game's for the
  game and every other mod. Each mod now gets its own (a table as its own copy), taken when the loader starts and
  listed in the log; lower case globals set later, and the game's `init`, `update`, `render` and `shutdown`, aren't
  reached.

## 1.2.0

**The load-order stub**
- The loader's `boot` is now a small, frozen start-up stub that starts the loader itself (the Lua resource
  `mods/chef_shared_loader/core_1`) with the game's `require`. Any mod may ship the stub, unchanged, as its own `boot`:
  whichever copy the game runs, every loader mod keeps running, whatever the load order (docs/MODDING.md, "Carrying
  the stub"). The stub's own license lets anyone ship it byte for byte, free and with no credit needed.
- Without the loader installed, the stub does just what the game's own boot does. If the loader is there but can't
  load, the stub writes one line to `chef_loader_stub.txt` and the game carries on; the next launch logs that line.
- The log says which boot the game ran and how the loader started, names the loader's own boots it didn't run (other
  copies of the stub, a changed copy, a copy of the loader built into a mod), and lists the copies of the loader when
  more than one mod carries it.
- Another mod's boot that starts the loader itself isn't run a second time; the callbacks it set run as that boot's.
- A trusted mod's game patch file can't carry a copy of the loader, and its exports aren't handed to other mods. A
  trusted mod may offer the other HD2 Lua Runtime mods a read-only view of one global of its own (the calls its place
  on the list names; every answer a copy, nothing that changes the mod). Of what the other mods share, it gets only the
  globals its place on the list names, each from the one mod named.
- Each mod gets its own copy of every engine table (`stingray`, `Unit`, `World` ...): a mod that replaces an engine
  function or adds a field changes only its own copy, never the game's, the loader's or another mod's.

**Fixes**
- The options menu key (F9) could stay dead for the whole session when the game wasn't ready to report the key in the
  first frames. A key with no answer yet is asked about again every 2 seconds, and the log says so.
- When the game's HUD font wasn't loaded yet at start-up, the loader used its backup font for the whole session. It
  now switches to the HUD font as soon as it's loaded.
- A world that restarted in place (as the title screen can) kept the loader's last texts on screen. They're now
  removed once that world has settled.

**The options menu**
- A full screen look on the ship: the mods on the left, the picked mod's options on the right, a title picture at the
  top. In a mission the menu is the compact panel (the game keeps running under it). F9 > Chef Shared Loader > Menu
  look picks Full screen or Compact.
- A controller works in the menu: the D-pad moves, cross/A picks, circle/B goes back (and closes at the list of mods),
  square/X puts the default back, L1/R1 a page. On the ship, holding the touchpad / View button for two seconds opens
  it. Row: Controller in this menu.
- The mouse works in the menu (on the ship by default, since moving it still turns the camera): hover, click, right
  click to go back, the wheel, and dragging a slider. Row: Mouse in this menu.
- New rows: Menu position (left, center, right; the compact look) and Monitor position (top, middle or bottom, left
  or right).
- A key two options use: with that row selected, the hint line names the other options on the key, in yellow.
- The "OTHER LOADER NOT RUN" notice goes after 10 seconds.
- The loader's own options are grouped under headings: Menu, Performance and Permissions.
- The options menu, the performance monitor and the loader's notices draw over the game's HUD, map, terminals and Esc
  menu (all but the menus' top bar and button prompts). For mods, layers `chef.TOP` to `chef.TOP + 999` do the same
  (docs/MODDING.md). A mod that drew at `chef.TOP + N` under the game's menus in 1.1.0 adds 1000 to keep that.

**Language files**
- A language file translates the loader's menu, monitor and notices and every mod's text at once: a Lua resource
  starting `-- HD2-Lang: mods/<author>/<name>` that returns only data (a name, exact texts, optional patterns). Pick it
  in F9 > Chef Shared Loader > Language (shown once one is installed; kept by name, so adding another never changes it).
  Files with the same name are one language, so a mod can ship its own texts for it (docs/MODDING.md, "Language
  files").
- While a language is on, the texts it has no entry for are listed in `chef_loader_lang_missing.txt`, ready to copy
  into the file: the texts drawn, and every mod's option texts in the menu, scrolled to or not.
- For mods: `chef.lang()` (the language's name and code) and `chef.tr(s)`.
- A language file is read as data before it runs (no loops, calls or operators), with limits on its size and on how
  long its patterns may take; a file that ends the game is skipped from the next launch until it changes.

**Other mod loaders**
- Boot Mod Loader's and Bingus Shared Loader v21's boot scripts in a lower patch are named in the log and on screen
  (they're still not run).
- A mod another loader already started (in `package.loaded`, Boot Mod Loader's list, or the `modules` table of another
  loader's `CowboyBingusModLoader`) isn't started again; the log and `chef.mods()` name that loader. A mod made for
  Chef Shared Loader (`-- HD2-Requires: chef-shared-loader`) is always started. Every mod the loader starts is marked in
  `package.loaded`, so a loader that starts mods with `require` skips it.
- Another loader can hand the game to Chef Shared Loader with a few lines at the top of its `boot`; the callbacks it set
  first keep running after the loader's (docs/MODDING.md, "For other loaders"). A public, read-only
  `ChefSharedLoader` value says it's running, and it runs once per Lua state.
- The start-up log names an `ffi` written in Lua (another loader's stand-in) as one, not as the real `ffi`.

**Mods written for Bingus Shared Loader, Boot Mod Loader and Mod Options Menu**
- `CowboyBingusModLoader` (also `HD2ModLoader`) has those loaders' calls: `on_update(id, fn)`, `on_shutdown` in both
  forms, `modules`, `game`, `version` 17. Every callback is timed in the performance monitor and crash-guarded.
- `ModOptionsMenu` version 3: headings by `mod_id`, and an option with no value saved yet starts from the value it had
  before (`mom_<mod>_settings.txt`, else `ModOptionsMenu.values`).
- New: `ModBindingsMenu` (each binding a key row in the options menu) and `BingusRuntime`.
- `package.loaded` and `require` give another running mod's module.
- `ffi` and `jit` read as `false` for every mod, even when another loader left a stand-in for them.
- A mod that keeps its log or settings straight in `%LOCALAPPDATA%` (as mods for those loaders often do) has those
  files kept in the loader's folder instead, under the same names; settings it saved there before are still read.
  `.ini` files are allowed too.
- `open_log` starts a fresh file the first time each name is opened in a launch (it added to the old one).
- `ModOptionsMenu`: up to 32 options a heading and 112 headings; `set` and `register_option` check what they're given.

**For mod authors**
- A mod the loader stops (too many errors, a start that failed half-way, a dev reload) first gets `on_stop()` (in its
  table) or `handle.on('stop', fn)` (an HD2 Lua Runtime mod), to put back what only it knows, such as textures it set
  on the game's materials. Breadcrumbed: one that ends the game is skipped from then on.
- Mod names may have more parts (`mods/<author>/<group>/<name>`).
- A mod file that returns `false`, a number or a string runs, as one that returns nothing does.
- Patch files are found across up to 64 missing numbers in a row (was 40), as Boot Mod Loader does.
- With the game's render scale below native, a mod's plain layers stay under the game's menus.
- UTF-8 text in the game's font (`chef.text`, the menu, the monitor): each character is kept whole, measured whole and
  never cut in the middle; one the font has no glyph for shows as `?`. The pixel font shows a non-ASCII character as one
  `?` (it showed one per byte). The log says whether the game's font has CJK glyphs.
- File names Windows keeps for devices are refused in more spellings (`COM0`, `LPT0`, any case, spaces before the dot).
- Three more read-only network calls for mods: `GameSession.objects_owned_by`, `GameSession.game_object_is_type` (the
  check before reading a field) and `Network.object_info`.

**Credits**
- MCTimeRL: the report on what kept UTF-8 (Chinese) text out of the game's font, with a working translated build,
  and the idea for language files.
- Rosensterner: the full screen menu look, its title picture, and the controller and mouse support in the options menu.

## 1.1.0

**License**
- A compatibility grant: other mod authors may copy and adapt parts of the loader's code into their own mods to call
  its functions, detect it, or work with it and the mods it runs, with a credit line. The examples and the code in
  docs/MODDING.md are free to use. Reuploading the loader, or releasing it as another loader, still needs asking.

**Mods made for the HD2 Lua Runtime**
- Mods written for the HD2 Lua Runtime run on a look-alike of it:
  `HD2Runtime` and `require('hd2rt')`, `mod(spec)` handles with `on`, `log` and that runtime's engine calls, each one
  crash-guarded for the mod and undone when it stops. Its own boot script, which those mods carry, isn't needed (the
  log says so).
- A mod's own `require` serves its `package.preload` (mods bundled as modules).
- A mod file may return `true`, as those mods do.
- Lua resources in envelope 1 (plain text too) are read as well as envelope 2.

**Boot scripts, the mod list and the resource index**
- Boot scripts and `-- HD2-Boot:` mods that wrap the game's `update` (`local old = update ...`) no longer run the
  loader again from inside it every frame (it ran out of stack); code a boot script loads with `require` can't replace
  the loader's callbacks any more (they're put back, and the replaced one runs as that boot's).
- `chef.mods()` gives each mod's state (running, off, kept off, not started, stopped) and why, its errors and its time a
  frame; the same list is written to `chef_loader_health.txt`.
- `chef.index()`: which mod's copy of each resource the game loads (`winner`, `providers`, `patches`, `conflicts`),
  built a little each frame on first use. `-- HD2-Exclusive:` and `-- HD2-Fallback:` header lines say which resources
  must win (reported in the log and on screen when another mod's copy wins) and which may be overridden.

**Text**
- The options menu, the performance monitor, notices and `chef.text` are drawn in the game's own font (FSSinclair
  Medium, the HUD's; Regular or the locale's font where Medium isn't loaded), in capitals as before. Text is kept
  between frames and only changed when it changes (the monitor costs about a tenth of what it did), laid out by
  measured width, and long notices wrap. The pixel font stays as the fallback, and "Game font" in the loader's
  options switches to it by hand.
- New for mods: `chef.text_fit` and `chef.text_wrap`; `chef.text_width` measures in the font in use.

**Mods written for Bingus Shared Loader**
- Mods that find the engine with `rawget(_G, 'stingray')` and hook in by replacing the game's `update` (keeping the
  one they found) now start and run; before, they looked started but did nothing.
- A mod that asks for `ffi` or `jit` gets a log line saying the game has neither since 7.2.0, so what in it needs them
  won't work with any loader, even when the mod carries on without them.

**Trusted mods**
- A short list in the loader gives a named mod more than the locked-down space, only what it needs: the Steam lobby
  (its own key, the lobby the game reports), its own files in %LOCALAPPDATA%, or game patch files once the player turns
  on that mod's "Game patch files" row in the options menu (F9).
- A game patch file is checked before it takes a patch's name: its table of contents must read as the layout the
  loader knows, it must not replace the game's boot script, and any Lua in it must be comments only. A file still open
  for writing is never renamed or removed.

**Lockdown**
- Engine tables that aren't for mods are out of their reach in `stingray` and the globals too, not only through
  `chef.call`: native code (PluginManager), Http and WebSocket, the Localizer, every lobby table, and GameSession's
  writes to what other players see. Network and GameSession keep only their reads (`peer_id`, `game_session`,
  `in_session`, `peers`, `game_object_field`, `is_*`, `has_*`, `get_*`, `num_*` and the like), without the lobby and connection
  ones, so a call a game update adds stays out until it's known to be a read; an engine object's metatable gives the
  same trimmed table.

## 1.0.1

**Crash safety**
- A mod whose own update, render, shutdown or options file ends the game is now blamed and kept off at the next launch
  (before, only its start was traced, so it could crash the game on every launch).
- One mod's error can no longer stop the other mods: start-up, render, the boot scripts' update, timers, events and
  shutdown each run every mod on its own, and an error that can't be turned into text is still logged.
- Shutdown always writes the clean marker and saves settings, even when a mod's shutdown fails, and runs only once.
- A mod's bad number (NaN or infinity) in a drawing call is refused instead of being able to switch off the loader's own
  menu; a call the loader skipped after a crash gets another try after a loader update, with a notice while it's skipped.
- Shapes (triangles, arcs) are clipped to the screen and capped, so a huge or infinite shape can't freeze the game.
- A mod's fingerprint now covers its whole source, so a same-size hotfix turns a crashed mod back on. What 1.0.0
  learned carries over: mods it kept off stay off until they're updated, and other mods' boot scripts keep their
  skipped calls.
- A crash during a mission can no longer be blamed on the loader's drawing (two such launches switched drawing off for
  good).
- A mod can set or replace its `update`, `render` or `shutdown` after it started, and the new one runs.

**Lockdown**
- File handles, other mods' boot environments, and the `CowboyBingusModLoader` and `ModOptionsMenu` look-alikes are
  sealed: each mod gets its own look-alikes, and a stopped mod's `on_change` and `after_startup` no longer run.
- Saved-table files have one name per mod and table, so two mods can't share one (old files are moved over once).
- Device names (`con.log`, `clock$` ...) are refused, and `string.dump` is gone.
- `chef.call` also finds engine tables the game keeps among its globals, and never anything the locked-down space takes
  away.

**Saved data**
- Settings, the crash state and saved tables are written to a `.tmp` file first and only then replace the old one, so a
  full or locked disk no longer wipes them; a failed settings write is tried again. Saved tables from 1.0.0 move to
  their new names the first time the mod loads them.
- Saved strings with `\n` or `\t` after a backslash (`C:\new\tab`) come back intact.
- `save_table`: reserved-word keys (`end`) and large numbers (3e9) save correctly, and it returns false when the write
  fails.

**Fixes**
- A `-- HD2-Requires:` line without a version no longer swallows the next line.
- No more stray mission end and start in the middle of a mission.
- Sliders snap within their range, and a slider with no default and a bad value no longer stops the mod.
- The menu key can't be set to none or to a navigation key, and the menu hint shows the real key.
- `chef.title` works after `chef.option`; `chef.bind` accepts upper-case key names.
- The performance monitor counts boot-style mods' timers and spread work, events, `on_change` and `after_startup` time
  to the mod, not the loader.
- More log lines when something is skipped (a missing world, a file over 4 MB, a byte-order mark, a bad name).

**Performance**
- Faster drawing, unit scans, guarded calls and `world_to_screen`; the menu costs less than half as much, and the
  performance monitor about a third, with almost no garbage.
- Less idle work: trace time stamps only while they matter, fewer clock calls for spread work, no garbage from `bit`
  calls with three or more values, and a unit watch scans at most twice a second.

## 1.0.0

The first release on its own (Treasure Radar 0.5.x carried an earlier copy built in).

- Open to every mod author: any mod with a
  `-- HD2-Addon: mods/<author>/<name>` or `-- HD2-Boot: mods/<author>/<name>` file runs, side by side and crash-guarded.
- Shared services (api 2): `after_startup`, capabilities, saved settings per mod, shared values and events between
  mods, `require` of another mod's exports with version checks, a log of its own for any mod, and look-alikes of
  `CowboyBingusModLoader` and `ModOptionsMenu`.
- An in-game options menu (F9) with every mod's options and key bindings, saved between launches: the mods in
  alphabetical order, each mod's options under a < Back row, doubled keys marked, a search (/) across every mod, and the
  loader's own settings (Budget warning, Performance monitor).
- A performance monitor: each mod's milliseconds a frame, share of the frame and worst call, once a second.
- Utilities (api 3): safe unit access (calls known to end the game refused centrally), spawning, linking, particles
  and lights cleaned up when a world ends or a mod stops, timers and work spread over frames with a budget per mod,
  the game's settings file, host and player count, shapes, sprite sheets, on-screen messages, typed text, key labels,
  saved tables and the mod list.
- Mods run locked down: no programs, no native code or bytecode, and files only in the game's own folders (reads in
  the game's settings folder and `data\`; writes of `.log .txt .json .csv .dat` in the loader's folder). Other mods'
  own boot scripts keep full access, in their own space.
- Another mod loader's boot script isn't run (it would start every mod twice); the log and the screen say so.
- Two copies of one mod: the one deployed last runs.
- Logs and files sit in %APPDATA%\Arrowhead\Helldivers2, the game's own folder (moved once from %LOCALAPPDATA%).
