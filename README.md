# Chef Shared Loader

![Chef Shared Loader](media/gallery.png)

**Download:** `Chef-Shared-Loader-1.5.4.zip` from the [latest release](https://github.com/Th3chef/Chef-Shared-Loader/releases/latest) (not the source code). **Mod makers:** [docs/MODDING.md](docs/MODDING.md).

**Install:** add the zip in your mod manager and enable it, **give it the highest priority** so it wins over every other
mod (in Arsenal with "First mod highest priority", put it at the top of the list; with "Last mod highest priority", at
the bottom), then Purge and Deploy. If a mod that replaces the game's `boot` script has a higher priority, it takes the
loader's place and no loader mod runs, unless that mod's `boot` is the loader's start-up stub (see
[Other mods' boot scripts](#other-mods-boot-scripts)).

**Update:** replace the old zip with the new one in your mod manager, keep it at the highest priority, then Purge and Deploy.

**With Rat's Shared Loader** (HD2 Transmog Foundation 1.1.2 and its Cache and Style Library need it): keep Rat's Shared
Loader above Chef Shared Loader, as Transmog asks. Rat's Shared Loader then runs Transmog and the other mods marked for
it on its own runtime, and Chef Shared Loader runs below it with every Chef Shared Loader mod. Those mods then run
without this loader's lockdown and trusted-mod permissions. Either order works: with Chef Shared Loader on top it runs
Rat's Shared Loader as one of its boot scripts, Rat's Shared Loader still runs those mods on its own runtime, and its
loading screen shows READY WITH WARNINGS because it asks to be on top. A mod made for the HD2 Lua Runtime that isn't
marked for Rat's Shared Loader (no `-- @loader rat` line) runs on this loader's look-alike in both orders, locked down
like its other mods. In both orders each mod Rat's Shared Loader runs is listed in F9 as a read-only row, "Run by Rat's
Shared Loader", with no switch and no reset (its own HD2 Lua Runtime core is part of it, so that isn't listed), and mods it runs from one patch file share one row, the main mod's. While Rat's Shared Loader is deployed any addon can choose this by adding the
`-- @loader rat` header line: it then runs under that loader, outside this loader's lockdown, F9 switch and crash guard.
With Rat's Shared Loader on top, this loader starts its mods at its first `init` call, once Rat's Shared Loader has finished
loading it (see [How it starts](#how-it-starts)), so a mod whose start ends the game goes to this loader's crash guard and
isn't counted against this loader by Rat's Shared Loader. If Rat's Shared Loader already blocked this loader (`blocked: the
game crashed while it loaded`), add the line its message gives, `allow boot@patch_N`, to `SharedLoader-choices.txt` in
`%LOCALAPPDATA%\CowboyBingus\Helldivers2\Logs`, or redeploy so this loader's patch number changes.

**Mods that need memory access won't work:** since the October 20, 2026 update (7.2.0) the game runs plain Lua 5.1, with
no `ffi`, so no Lua mod can read or write game memory. No loader can bring that back.

A Lua mod loader for Helldivers 2 on the Lua 5.1 game build (PUC Lua 5.1, no LuaJIT, no `ffi`, Easy Anti-Cheat on).
It replaces the game's `boot` script, finds every loader mod in the deployed patch archives, and runs each one in its
own locked-down environment with crash guarding, shared services and drawing helpers. Any mod author can target it.
The guide for mod makers is [docs/MODDING.md](docs/MODDING.md).

- **Version:** 1.5.4
- **Game:** Steam build 25988413 (2026-10-20) and later, while the game keeps loading `boot` from a patch as source
  and its `require` finds Lua resources in the deployed patches (the start-up stub's way in)
- **Runtime:** Lua 5.1 only (`goto`, `\x` escapes and `LL` literals are not used anywhere)
- **Files on the player's computer:** `%APPDATA%\Arrowhead\Helldivers2\` (see [Files](#files-on-the-players-computer))

## Contents

1. [How it starts](#how-it-starts)
2. [Discovery](#discovery)
3. [Running mods](#running-mods)
4. [Security model](#security-model)
5. [Crash guard](#crash-guard)
6. [Other mods' boot scripts](#other-mods-boot-scripts)
7. [Services and helpers](#services-and-helpers)
8. [Compat layer](#compat-layer)
9. [Files on the player's computer](#files-on-the-players-computer)
10. [Log reference](#log-reference)
11. [Cost](#cost)
12. [Source layout and build](#source-layout-and-build)
13. [Known limits](#known-limits)

## How it starts

1. **Two Lua resources.** The engine runs the Lua resource named `boot` (resource id `murmur64("boot")` =
   `0xf476df93691895fa`) from the highest-numbered patch that carries one, then calls its global `init`, `update(dt)`,
   `render` and `shutdown`. Since 1.2.0 the loader's patch carries two Lua resources, both as Lua source (resource
   flag 2):
   - `boot`: the **start-up stub** (`src/stub.lua`, 28 lines, frozen). It does what the game's own boot does, then,
     when `stingray.Application.can_get('lua', 'mods/chef_shared_loader/core_1')` is true, loads the core with
     `require` inside a `pcall`.
   - `mods/chef_shared_loader/core_1` (id `0xc27789387e64579a`): the **core**, the loader itself (`src/loader.lua`).
2. **Why a stub.** The game runs only one `boot`. Before 1.2.0, a mod deployed after the loader with a `boot` of its
   own (or with a copy of a loader built in) quietly turned every loader mod off. Any mod may ship the stub, unchanged,
   as its `boot` (see "Carrying the stub" in [docs/MODDING.md](docs/MODDING.md)): whichever copy the game runs, it
   starts the one installed core. The game's `require` takes the core from the highest patch that carries one.
3. **The game's own boot.** On this build it only defines four empty callbacks and loads `debug` on non-release builds
   (decoded from build 25988413's bytecode; its `jit.off()` line never runs, the game's Lua has no `jit`). The stub
   does the same, so with the loader not installed nothing changes: no files, no log. When the core is there but fails
   to load (it doesn't compile, or raises), the stub writes one line to
   `%APPDATA%\Arrowhead\Helldivers2\chef_loader_stub.txt` and the game carries on without mods; the next launch whose
   core starts logs that line and removes the file.
4. **Copies of the loader as `boot`.** A boot carrying the loader's `--@@LOADER@@` marker (the stub, a changed copy of
   it, or a full copy of the loader built into a mod) is the loader's own and is never run as another mod's boot
   script. The log says which boot the game ran and how the loader started (`start-up: ...`). A full copy of an older
   loader deployed above the stub runs instead of it (the game runs that boot), and since every version skips boots
   with the marker, nothing starts twice. Started as the core, the loader still works as it did as `boot`: it sets the
   same four globals, which replace the stub's.
5. **One `pcall` around everything.** The whole loader runs inside one protected call, so a loader bug logs and
   prints `[Chef Shared Loader] failed to start` instead of taking the game down. The four engine callbacks are
   defined first, as empty functions, so the engine always finds them.
6. **Order at start-up:**
   1. The file folder is picked, and older files are moved once.
   2. The crash state and the last launch's breadcrumbs are read.
   3. The Lua probe runs and the compat parts are added.
   4. The patches are scanned; the boot the game ran, the loader's own boots and the core's copies are logged, with
      the stub's line from a failed launch.
   5. Dev-mode files are added (test builds only).
   6. The Bingus look-alikes and the locked-down space are set up.
   7. Addons start, then `HD2-Boot` scripts, then other mods' boot scripts.
   8. `after_startup` callbacks run.
7. **Under a hand-off** (another loader on top: see "Handing off to it" in [docs/MODDING.md](docs/MODDING.md)) steps 7
   and 8 above wait for the loader's first `init` call, or its first `update` with a host that never calls `init`; steps
   1 to 6 still run while the host loads it. Rat's Shared Loader counts a launch that ended while a boot loaded and refuses
   that boot after two in a row, so with the mods started during the load a mod's start would count against this loader,
   and block it, before the crash guard's second launch came. From `init` on that load is over, and the crash guard
   settles it as it does with the loader on top. With the loader as the game's boot nothing waits.

## Discovery

The loader reads the deployed archives itself with `io`, from the game folder (the working directory):
`data/9ba626afa44a3aa3.patch_0` upward to `patch_4095`, stopping once more than 64 numbers in a row are missing.

**Archive layout:**
- A 72-byte header: magic `0xF0000011`, type count, entry count, then engine metadata.
- 32-byte type rows.
- 80-byte entry rows: id, type, offset, stream offset, GPU offset and 2 unused fields (all u64); then size and the
  remaining fields (u32).

**What it looks for:** Lua resources only (type `0xa14e8dfa2cd117e2`). Each one's data is `u32 length`, `u32 flag`
(2 for source text; 1 is taken too), then the text, which has to be source text. A resource is a loader mod when its
first line starts with one of these (a text editor's mark in front of it, more text after the name and a Windows line
end are all taken):

| Header | Kind |
|---|---|
| `-- HD2-Addon: mods/<author>/<name>` | A module that returns a table of hooks |
| `-- HD2-Boot: mods/<author>/<name>` | A boot-style script with global `init`/`update`/`render`/`shutdown` |
| `-- HD2-Options: mods/<author>/<name>` | An options table for that mod (one per ticked Arsenal option folder; one deployed in the same patch as a left-out older copy of the mod is left out with it) |
| `-- HD2-Lang: mods/<author>/<name>` | A language file (data only) |

- **Names:** `<author>` matches `[%w_%-]+`; `<name>` is made of the same characters and may go on in more
  `/`-separated parts (`mods/<author>/<name>/core`), never ending in `/`.
- **Sanity limits:** at most 200,000 entries and 4,096 types per archive, and 4 MB per Lua resource. An archive that
  is cut short or doesn't fit is skipped, never read past.
- **Order:** `mods/chef/...` first, then by name. `HD2-Requires:` dependencies are started before the mods that
  need them.
- **Duplicates:** two copies of the same name (an old version left installed): the one in the highest patch number
  runs, the same rule the game uses for its own files.
- **Scan cost:** about 1 ms for a typical mod list in the simulator, once per launch.

## Running mods

- **Addon:** the chunk is compiled with `loadstring(src, '@mods/<author>/<name>')`, given its own environment, and
  called with `chef` (the helper table) as its argument. A returned table's `update(dt)`, `render()` and
  `shutdown()` are called each frame and at exit. Returning nothing is allowed (the Bingus style): that mod simply has
  no hooks.
- **HD2-Boot script:** compiled the same way. `chef` is a global in its environment, and its global
  `init`/`update`/`render`/`shutdown` are called after the loader's own.
- **Errors:** every hook runs in `pcall`. The first 3 errors of a mod are logged. At 20 errors the mod is switched
  off for the session and named on screen.
- **Timing:** each mod's time per frame (average and worst, its timers and spread work included, over all of the
  loader's frames) goes into a status line when the numbers move, at most every 60 s, else every 10 minutes. A mod
  over its budget is named in the log (at most every 10 minutes).
- **Performance monitor** (the loader's own options, off by default): a panel with the game's frame time and every
  mod's average milliseconds a frame, share of the frame and worst call, once a second, plus the loader's own share
  and the panel's own cost. "Monitor position" puts it in a corner, at the middle of either side, in the center, or
  Adjustable (drag it by its yellow title bar on the pause screen, or on the ship with the compact F9 menu's cursor;
  the full screen menu hides it);
  "Monitor opacity (%)" fades its background, the text stays solid (10 to 100, 100 by default); "Monitor on pause
  screen only" keeps it off
  the HUD while you play: Missions (on the ship it shows as always) or Always (the ship too). "Budget (ms)"
  (1 ms by default) marks the mods over it in orange (and names them in the log); "Hide mods under N ms" (N follows the
  Budget row) puts the rest on one line. Past 12 rows the cheapest (and any that are off) share a +N MORE line.
- **Options menu (F9):** the loader's own entry first (under a divider), then the mods in alphabetical order; Right
  opens one mod's options, under a < Back row (Left or Right on it goes back); Left/Right change an option, and on a
  key or a button Right sets the key or presses it and Left goes back to the list; Delete puts an option's default
  back; F9 closes the menu. **Enter** searches, from anywhere in the menu: the game opens its chat on that press, and
  the chat is the search box (it keeps the letters from the game). Type, and the list follows; Backspace erases;
  Escape or a click closes the chat unsent and keeps what it found (a click works with the menu's mouse off too, and
  presses no row), and the arrows take it from there. **Enter with letters in the box sends them to the other
  players**: the loader can't stop that, so the typing hints show only ESC DONE and BKSP ERASE, never Enter. With
  nothing typed, Enter just closes the box. Where no chat opens the search
  works the same and the letters reach the game too. The menu's key does nothing while you type a search, so the chat
  is never left open behind a closed menu: end the typing first.
  The game itself still sees every key (while it's open, mods read no key presses, mouse buttons, wheel or typed text,
  so a search never fires a mod's hotkey), and it opens its pause screen on Escape with no chat open (Backspace too,
  at times): the hint line offers only keys the game ignores, except the search's keys and Escape to cancel a key
  capture. Backspace goes back to the list (in a search being typed it erases); Escape closes the menu (in a search
  being typed it ends the typing, in a key capture it cancels). The hint line shows each key as a chip with what it does (`<` and `>`: Left and Right); in
  both looks it follows what you used last, the keys, the mouse or the controller, and shows that one's hints. On
  the ship it's a full screen look (the mods on the left, the picked mod's options on the right, a title picture at the
  top); in a mission, or with "Menu look" set to Compact, a panel ("Menu position": left, center or right; "Menu
  opacity (%)" fades its background, the text stays solid, 30 to 100, 100 by default). The
  loader's own options are grouped under Menu (with Compact look and Controls under it), Performance (with Monitor
  look under it) and Crash recovery. A key two options use is marked `!`; with
  that row selected, the hint line names the other options on the key. A mod's headings fold: `+` and the count of its
  rows while closed, `-` while open; Right opens one (or steps into it), Left closes it (on a closed one: back to the
  list), cross/A or a click opens and closes it, and Left on a key or button row inside closes it. A mod with
  more than 20 options opens with them all closed; what you open or close is remembered, the next launch too. The
  search always shows everything.
  - **Controller:** the D-pad moves, cross/A picks, circle/B goes back (and closes at the list of mods), square/X
    puts the default back, L1/R1 a page. On the ship, holding the touchpad / View button for two seconds opens it.
    A button already down when the menu opens does nothing until it's let go. Row: "Controller in this menu".
    While the controller is what you used last, the menu's mouse cursor is hidden; moving the mouse brings it back.
    With the row on Off, the cursor and the keyboard's hints show at once.
  - **If F9 does nothing:** something else has the key before the game sees it. On many laptops the F row does
    volume, brightness and the like unless Fn is held (or Fn-lock is on), so try Fn+F9; an app with a global F9
    hotkey takes it too. The log says which key opens the menu at every start (`options menu: F9 ...`), and the status
    lines repeat it until the menu has opened once that launch. To pick another key without the menu, close the game
    and put this line (tabs between the four parts) in `%APPDATA%\Arrowhead\Helldivers2\chef_loader_settings.txt`
    (make the file if it isn't there), replacing an `opt.menu_key` line if there is one: `_loader	opt.menu_key	s	f8`.
    If `chef_loader_settings.txt.tmp` is there too, delete it: a whole one is read ahead of the file. Type the tabs
    with the Tab key; a copy from this page turns them into spaces. The key is its name in the game in
    lower case (`f7`, `f8`, ...); Escape, Enter (either one), Backspace, Delete, the arrows and Page Up/Down are the
    menu's own keys and give F9 back. A controller opens it too (the touchpad / View held two seconds on the ship).
    Once it's open, the row is Chef Shared Loader > Open this menu: Right, then the new key.
  - **Mouse:** hover, click, right click to go back, the wheel (one row a notch), and dragging a slider. On the ship
    by default. While the menu has the mouse the camera stays still: the mouse's delta axis gets a dead zone no
    movement reaches (the one it had is put back when the menu closes, and at shutdown), and the menu's cursor follows
    the engine's cursor axis. Row: "Mouse in this menu".
  - **Over the game's screens:** the menu, the monitor and the notices draw in the top world (see `chef.TOP` in
    [docs/MODDING.md](docs/MODDING.md)), over the game's HUD, map, terminals and Esc menu, all but the menus' top bar
    and button prompts. While the full screen look is open, other texts of the top world aren't drawn (the game's
    font would show through it).
- **Language files:** an `HD2-Lang` Lua resource (data only) translates the loader's menu, monitor and notices and
  every mod's text drawn through `chef.text` and option in the menu; picked in F9 > Chef Shared Loader > Language
  (kept by name). Texts it has no entry for, every mod's option texts included, go to `chef_loader_lang_missing.txt`. Format and limits: [docs/MODDING.md](docs/MODDING.md),
  "Language files".
- **Text in the game's font:** the menu, the monitor, notices and mods' `chef.text` use FSSinclair Medium (the HUD's
  font) once the game has it loaded, laid out by measured width, long notices wrapped. Each text is kept and only
  changed when it changes, so an open menu or monitor costs a few rects a frame, not hundreds. The pixel font is the
  fallback (before the font is loaded, if text calls fail, after a crash in one).
  - **Bold CJK text** (always on, nothing to set): the game's Chinese, Japanese and Korean glyphs are thin, so every
    text in the game's font with CJK characters in it (the loader's own and mods' `chef.text`, as translated) is drawn
    twice more, 1 pixel right and 1 pixel down, for thicker strokes. Other texts, and the pixel font, are drawn once. HD2 Lua Runtime mods'
    own `Gui.text` texts are drawn as they are.
- **Notices:** the loader's messages on screen (a mod stopped, mods updated, a mod that starts when the menu closes) and
  mods' `chef.notify` ones are drawn centered on a dark plate under the game's logo, the first plate's top 18% down
  the screen, the next ones under it. A notice's time only starts once the game shows the ship or a mission (60 s at
  most after it could first be seen, if neither comes), so one made at start-up isn't spent on the loading screens.
- **Worlds:** engine handles (units, GUIs, cameras) are dropped whenever the main world changes, and nothing made in
  one world is used in the next.
  - **Settled:** a world counts as settled after 3 s.
  - **Mission:** it counts as a mission when it has more than 10 levels (the ship has one or two, a mission hundreds),
    whatever its size. Only if the engine can't count levels: above 5,000 units, or when mods' mission loot kinds are
    found in it.
  - **Unit scan:** spread over frames at 1,500 units a frame. It runs only while a mod watches unit kinds. Once the
    lookup by resource is trusted it's used instead, and while a mission has none of the watched kinds it answers too,
    with a full scan every 30 s for each watch. A game that dies twice in a row in that lookup (`loader|lookup`)
    loses only the lookup and the full scan carries on.
  - **Scan crashes:** the scan's job (`loader|scan`) is held for every frame a scan takes, so a crash from anything
    else that lands mid-scan looks the same as one in the scan. It's counted the way a mod's crashes are: the scan
    stops only after 4 launches in a row end while it runs, and a launch it doesn't end starts the count over. An
    update of the loader drops the count and any suspicion of the scan, and tries a stopped scan again.

## Security model

**Scope:** what a loader mod (`HD2-Addon` or `HD2-Boot`) can reach on the player's computer and inside the game's Lua.
Source: `src/chef_loader/sandbox.lua`.

**Environment chain:**
- **Lookups:** `mod env` → `base` (replaced and refused names) → the game's capitalized globals. Lua's own base
  functions (`pairs`, `unpack` ...) are the environment's own keys too (`rawget(_G, 'unpack')` finds them). The
  game's other lower case globals, taken at start-up (listed in the log), are each mod's own: a value as it is, a
  table as the mod's own copy. A lower case name behind `base` is nothing: the game's `init`/`update`/`render`/
  `shutdown` and lower case globals set later aren't reached. A name the environment makes its own (`io`, `os`,
  `debug`, `require`, `loadstring`, `getfenv`, `_G`, the libraries ...) reads as `false` behind it, so a mod that sets
  one to nil never finds the game's. Both metatables carry
  `__metatable = 'locked'`, so `getmetatable` can't climb the chain and `setmetatable` on them fails.
- **`_G`:** the mod's own environment, so assignments never reach the game's globals.
- **Own copies:** each mod gets its own copies of `string`, `table`, `math`, `coroutine`, `bit`, `os` and `debug`,
  and of every engine table (`stingray` and each table in it, `Unit`, `World` ..., one copy per table: a mod's `Unit`
  and its `stingray.Unit` are the same). A mod that replaces a library or engine function changes it only for itself;
  an engine object's metatable it reads is a copy too.
- **The string metatable:** `getmetatable('')` returns a view whose `__index` is the mod's own `string` copy, never
  the shared string metatable. So `s:fn()` always reaches the game's own `string`: a function a mod adds to its copy
  is called as `string.fn(s)` (`s:fn()` raises), and one it replaces there applies to `string.fn(s)` only.
- **File handles:** `getmetatable(file)` returns `nil` (file methods are shared).
- **Checks can't be bent:** the policy checks use functions captured before any mod runs.

**Refused or replaced:**

| Name | What a mod gets |
|---|---|
| `os` | Only `clock`, `time`, `date`, `difftime`, `getenv`. No `execute`, `exit`, `remove`, `rename`, `tmpname`, `setlocale`. |
| `io` | `open` and `lines` through the file policy below; `type`, `write` (stdout), `close`. `popen`, `tmpfile`, `input`, `output` raise errors. |
| `loadstring`, `load` | Text only (a chunk starting with byte 27 is refused). Loaded code gets the mod's environment, or the table passed to `load`. |
| `dofile`, `loadfile`, `module` | Raise errors (`module(..., package.seeall)` would hand out the game's globals). |
| `require` | The mod's own `package.loaded`, then its own `package.preload` (a loop is an error), then only `bit`, `string`, `table`, `math`, `coroutine`, `table.new`, `table.clear` (the mod's own copies). Everything else raises an error: no C modules, and no `require('_G')`, `('debug')` or `('io')`. Another mod's exports go through `chef.require`; `require('mods/<author>/<name>')` and `package.loaded` give another running mod's module too (a trusted mod's never). |
| `package` | A per-mod table (`loaded`, `preload`, empty `path`/`cpath`). No `loadlib`. |
| Engine tables | `stingray` and the globals without `PluginManager`, `Http`, `WebSocket`, `Localizer`, every `*Lobby*` / `*GameServer*` table and, from 1.4.0, `Console`, `CommandWindow`, `ConsoleHelp`, `SaveSystem`, `Cloud` and `CloudToken`, and from 1.4.1 `Friends` (the friend list and invites), `SteamClient` (the lobby browser) and `SteamVoip`, `SteamVoipClient` and `SteamVoipRoom` (Steam voice chat), and from 1.5.0 `RPC` (the engine's network messages), `LanClient` (the LAN lobby browser), and `Leaderboard`, `LeaderboardTransactionToken` and `Presence` (the player's Steam account and what friends see) (each reads as `false` in the globals and `nil` in `stingray`). From 1.5.0 `Achievement` keeps only `unlocked`, `Stats` only `get`, and `AI` all but `find_intersecting_units`. `Steam` (from 1.4.1) keeps only `app_id`, `client_running`, `connected`, `is_installed`, `language`, `overlay_active`, `owns_app` and `user_name`: no `open_url` (the Steam overlay), `install_event` or `user_id`. `Application` (from 1.4.0) keeps everything but the calls that write files, change or save the player's settings or open a browser (`save_render_target`, `set_user_setting`, `open_url_in_browser` ..., and any name with save, write, dump, export, capture, screenshot, url or browser in it). `Network` keeps only its reads (`peer_id`, `game_session`, `is_*`, `has_*`, `get_*`, `num_*`), without names with lobby, server, join, connect, create, leave, send or dump; `GameSession` keeps only its reads (`in_session`, `peers`, `other_peers`, `synchronizing_peers`, `game_session_host`, `game_object_field`, `game_object_exists`, `game_object_owner`, `game_object_is_type`, `objects_owned_by`, `unit_synchronizer`, `game_object_field_batched`, `is_*`, `has_*`, `get_*`, `num_*`; `game_object_field_batched` answers only for an object that exists, and a game that ends in it two launches in a row skips that call for that mod, which stays on as after any crash of its own: it's turned off only after it ends at least 4 launches in a row) and `Network.object_info`; `UnitSynchronizer` only its lookups (`game_object_id_to_unit`, `unit_to_game_object_id`, `is_*`, `has_*`, `get_*`, `num_*`). A call a game update adds stays out until it's known to be a read. An engine object's metatable gives the trimmed table. `chef.call` refuses the same. |
| `debug` | `traceback` and `getinfo` (levels shifted past the wrapper, `func` removed, an option string starting `>` raises `invalid option`). No `getlocal`, `getupvalue`, `setupvalue`, `getregistry`, `sethook`, `getmetatable`, `setfenv`. |
| `getfenv` / `setfenv` | A function of the game, of the loader or of another mod, or one in a custom environment the mod didn't set itself (`setfenv`, or the table passed to `load`), reads as the caller's own environment and can't be changed. Level 0 (the thread) reads as the mod's own and can't be set. |
| `newproxy` | The mod's own metatable, with a locked one on it: a `__gc` written there is dropped (logged once), since a finalizer runs with no hooks and no `pcall`, past the hang watchdog and past the mod's stop. |
| `collectgarbage` | `count`, `step` and `collect` only. Other options (`stop`, ...) do nothing. |

**File policy** (`sb.check`, applied to `io.open` and `io.lines`):
- **Reads are allowed** directly in the loader's folder, which is also the game's settings folder
  (`%APPDATA%\Arrowhead\Helldivers2\`), for a mod's own files: never the loader's files (`chef_loader*`), another
  mod's saved tables (`chef_data_*`) or a `.log` the mod doesn't hold this launch; below that folder only
  `saves\<id>_user_settings.config`. Reads are allowed under the game's `data\` too, and for
  `.log .txt .json .csv .dat .ini .marker .fatal` files directly in the old `%LOCALAPPDATA%\` folder (a `.log` only
  one the mod holds), so a mod can pick up its own old files. When the loader's folder is `%LOCALAPPDATA%\` itself
  (the game's folder can't be written), the same rule holds there.
- **Who holds a `.log`:** the first mod this launch to make it new or start it with `w`, or to open it with
  `chef.own_log` or the look-alike's `open_log`; only that mod reads it back. A log from an earlier launch that it
  doesn't hold is written on with `a` (`a+` acts as `a`, with no read on the handle), `r+` is refused, and `w` on a log
  another mod holds appends instead of emptying it. The first `a` on such a log holds the name for no reader: other
  mods' `w` and `open_log` append, and its own `w` still takes it, until another mod has written there this launch.
  `chef.own_log` on a log from an earlier launch holds it for
  reading only when the file's first line, written by `chef.own_log`, names that mod, and only then starts it fresh
  past 1 MB; a mod's own log that lost that line comes back with `w`, the same way. Mods share one registry of these
  names, case folded. No owner is kept across launches, so a mod that starts a log with `w` first takes that name for
  the launch, though the old text is gone by then.
- **A mod's own files in `%LOCALAPPDATA%\`:** a file opened directly there (one name, an allowed type) is opened in
  the loader's folder instead, under the same name (said once per mod in the log). A read of one not there yet falls
  back to `%LOCALAPPDATA%\`.
- **Writes are allowed** only directly in the loader's folder, only as `.log .txt .json .csv .dat .ini .marker .fatal`, with names made
  of `[%w_%-%.]`, and never `chef_loader*` or `chef_data_*`. Saved tables go through `chef.save_table`.
- **Refused always:** `..`, a `:` after the drive (alternate data streams), `~` (8.3 short names such as
  `CHEF_L~1.LOG`), names ending in a dot or a space (Windows drops them, which would alias a protected file),
  wildcards, control characters and NUL, device names (`CON`, `NUL`, `COM1`, ...), UNC and `\\?\` paths, and paths
  over 400 characters.
- **Case and slashes:** comparisons are case-insensitive, and `/` counts as `\`.
- **Old files carry over:** a read of a missing file directly in the loader's folder falls back to the same name in
  the old `%LOCALAPPDATA%\` folder.
- **Denials are logged:** the first 10 file refusals per mod go to `chef_loader.log` as `blocked: <mod> tried to open
  <path> (<mode>): <reason>` (`tried to read` for `io.lines`), with the player's folders shown as `%APPDATA%` /
  `%LOCALAPPDATA%`. An `io.open` read of a path starting `..\` is refused with no line: it's a mod looking for a folder.
  Nor is any other refusal logged: `dofile`, `io.popen` and the rest write nothing.

**Trusted mods** (`TRUSTED` in `loader.lua`, by HD2-Addon name; granted through `sb.grant`):
- **Only installed ones get grants.** The log says `trusted: <mod> (...)` at start-up.
- **The Steam lobby:** through the HD2 Lua Runtime look-alike only (`runtime.lua`), on the lobby key the list gives
  the mod, in the lobby this player is in (never a friend's).
- **No files:** a trusted mod's files are every mod's (above): nothing in `data\`, no `os.remove` or `os.rename`.
- **Screenshots** (`capture` in the entry, from 1.4.0): `chef.capture()`. The loader makes the engine call
  itself and saves the picture in its own folder as `<author>_2f<mod>_capture_01.dds` to `_50` (the oldest
  written over), one a second at most. `chef.capture('depth')`, under the same grant, saves the scene's depth as
  `<author>_2f<mod>_depth_01.dds` or `_02` (its render target isn't confirmed in game); see Trusted mods in
  [docs/MODDING.md](docs/MODDING.md).
- **Getting on the list:** see [How a mod gets on the list](docs/MODDING.md#how-a-mod-gets-on-the-list) in
  docs/MODDING.md.

**Fail closed:** if the locked-down space can't be built, no loader mod starts. The log and the screen say so.

**Verified in the simulator** (an escape test mod, 107 checks):
- **90 attempts refused:** everything in the tables above, plus `setfenv` on the loader's frames, bytecode through
  a `load` reader, `getmetatable('').__index` edits, taking over the game's own `update`/`init` through `_G`, and the path tricks
  listed above.
- **17 intended uses still work.**
- **The game's globals were untouched after the run:** no new globals, and `string.format` and `render` intact.

## Crash guard

Some engine calls end the game with a native fault (a null read on a stale handle or the wrong kind of unit), which
`pcall` can't catch. So the loader learns from the crash instead.

- **Breadcrumbs** go to `chef_loader_trace.txt`, flushed as they are written:
  - `> owner|call` / `< owner|call`: the first time each engine call is made, and its return. A mod's start code and
    its own hooks count too (`<mod>|start`, `|update`, `|render`, `|shutdown`, `|options`), so a mod whose own code
    ends the game is blamed.
  - The same for a mod's callbacks, keyed by where the callback's code sits so each place is learned on its own:
    `<mod>|<kind>:<line>:<file>`, kind `after_startup`, `event`, `on_change` or `button` on its first run, `after`,
    `every`, `spread` or `spread done` until one run from that place has finished (a spread: every batch, until a job
    from there has finished).
  - `>> owner|job @<s>` / `<< owner|job`: a per-frame job starting and ending.
  - `f <mod> <fingerprint>`: the file of each mod (and boot script) this launch runs, so a crash is counted against
    that file.
  - `#### clean shutdown`: written when the game reaches `shutdown()`.
- **Next launch (rule 3):**
  - **A launch that didn't reach `shutdown()`** is said in the log as having ended without a clean shutdown: a crash,
    or the game closed from outside (Task Manager, Steam's Stop). The trace can't tell those apart: a kill that lands
    while a call is open leaves it open just as a crash in it would. (The game's crash dumps can't settle it either:
    their names carry a random part, and the loader can't list a folder.)
  - **A first call that never returned, or a per-frame job that was open** (and started within 60 s), is only
    suspected the first time (`suspect:` in the state): nothing is skipped, no crash is counted against the mod and
    nothing is refused for every mod. The log names it and says so. The suspicion goes after a launch that doesn't end
    in it. A suspicion of the loader's own call or job (`loader|...`) also goes when the loader changes, as its skips do.
  - **The next launch ending in the same call or job** is a crash: it is skipped from then on, and both launches count
    against the mod that made it. The mod stays on until the count reaches 4, so at least 4 launches in a row; then it
    is turned off. Launches only ever count in those twos, so a mod that crashes the game in one call after another is
    turned off at its 4th crash in a row (2 calls, each suspected once, then skipped), one launch later than if a single
    crash were enough. A launch it doesn't end starts the count over; a launch only suspected of ending in its call
    keeps the count as it was. The loader's unit scan (`loader|scan`) is counted the same way, as if it were a mod, and
    skipped only when its count reaches 4.
  - **A mod whose start code ends the game** (`<mod>|start`) twice in a row isn't started from then on, until its file
    changes. It doesn't wait for 4 in a row.
  - **A launch that reached `shutdown()`** is never blamed. The game often crashes by itself after a menu quit.
- **State** (`chef_loader_state.txt`):
  - `rule: 3`
  - `version: <loader version>`, `build: <game build>`
  - `test: <n>` (a Test build's number: a different one drops the loader's own skips, suspicions and scan count, as a
    new version does)
  - `trace: stale` (the crash trace wouldn't open, so its lines aren't read again until it does)
  - `skip: <owner|call>`
  - `suspect: <key>`
  - `off: <mod> <fingerprint> <reason>`
  - `strikes: <mod> <launches in a row> <fingerprint>` (kept at 0 while the mod has skipped calls, so an update of it
    tries them again); `strikes: loader|scan <launches in a row> <loader version>` is the unit scan's count
  - `end`, the last line. A `.tmp` that ends in it is a whole save that couldn't be put in place, and is read ahead of
    the state file; any other `.tmp` is read only when there's no state file.
- **Coming back on:** a mod turned off comes back on by itself when its source changes (an update: the fingerprint
  differs), and the calls of its that crashed are retried. `-- HD2-Keep-On-Crash: yes` in a mod's first lines
  keeps it on, with only the crashing call skipped. It keeps its skipped calls, and they're retried when it's
  updated. The crash is counted against the file that was running (the trace names each mod's fingerprint), so an
  update installed after the crash but before the next launch counts as a change too.
- **Retrying a mod from the menu** (from 1.4.0): F9 > Chef Shared Loader > **CRASH RECOVERY** lists every mod
  the crash state holds back (kept off, crashes counted in a row, skipped calls, suspected calls; the row's hint says
  which), each row the mod's name with a **RETRY** button. Pressed, its lines leave the state file at once, and the
  button says what comes of it. A mod held off, or running with calls skipped and an `on_stop`, runs again when the
  menu closes, in the same launch, its skipped calls with it (a running mod is stopped first, its `on_stop` runs, and
  it starts fresh): **AFTER MENU CLOSES**, then **RUNNING** once it runs. A mod in the game now with no `on_stop`, or
  with only a suspected call, carries on where it is and gets its skipped calls back right away: **RUNNING** (a call
  that can't come back in this launch, such as one only its start makes or a language or options file, waits for the
  next launch, and the row's hint says how many). If it ends the game again it's blamed at the next launch as any mod,
  its count starting over. With the mod's switch off its lines go and it doesn't start: **WHEN SWITCHED ON**, and
  switching it on starts it (or resumes a paused one). Pressed while a world is still loading, the row of a mod in the
  game now reads **SHORTLY**, and the press is done once the world settles. The other rows' press is for the next
  launch, **NEXT LAUNCH**: another mod's boot script that the loader runs (each named by the patch file it's in, by
  its fingerprint when that file isn't deployed), a mod left to another loader, one whose file isn't found, one
  stopped in this launch (by errors, a hang or itself), one that didn't start for another reason (a missing
  requirement, say), a part of a package whose main mod is down with no way back in this launch, or a mod in the game
  now whose skipped calls can only come back at the next launch. After the press the button follows the mod: switched
  off it reads WHEN SWITCHED ON, and a start that doesn't come after all reads NEXT LAUNCH: at once for a mod stopped
  meanwhile (by errors, a hang or itself), with the menu still open, and as the menu closes for one left to another
  loader. The notice and the log say why. A row whose mod started in this launch with nothing left against it (its
  file changed, say) reads **Nothing held back** and does nothing. Pressed, a next-launch row's lines leave the state
  file: the next launch starts it if nothing else stops it and tries its skipped calls again, a call only suspected of
  the last crash is a first suspicion again (skipped only if two launches in a row end in it), and nothing changes in
  the launch you press it in.
- **Retrying a mod by hand:** delete `chef_loader_state.txt` (and `chef_loader_state.txt.tmp` if it's there)
  with the game closed. It clears every mod's skipped calls and crash counts. Use it if the last launch before 1.3.1
  crashed and a fixed update of the mod was installed before relaunching (that launch's trace names no files).
- **Switching a mod off** (from 1.4.0): every mod's options in F9 start with its on/off switch, which shows the
  mod's name and, dimmer, its version (once the mod has started). Off stops the mod at once (it puts back what it
  can, as when the loader stops a mod) and it stays off; on, it starts when the menu closes, with no relaunch (once a
  world that's loading has settled). A mod that ran in this launch and has no `on_stop` can't put back what it changed,
  and a new copy on top of that can break things, so off only pauses it: it stops running, what it changed or spawned
  stays until you switch it back on, and on, the same copy carries on when the menu closes. A mod left not
  started by a requirement or a start that failed is retried the same way: off, then on, and it starts when the menu
  closes if it can by then. A mod that can't start now says what comes of it: one stopped in this launch by errors, a
  hang or itself starts at the next launch; one the crash guard holds says it's held and points to CRASH RECOVERY
  (**RETRY** there brings it back, the switch doesn't, and neither does a next launch); one left to another
  loader says so, and nothing here starts it. A part of a package waits for its main mod: while that's stopped the
  part doesn't start alone, and the log says so.
  Mods with no options of their own are listed for this row too. Searching for a mod's name finds it. A mod another
  loader runs is listed too, with one read-only row and no switch or reset: `Run by <that loader>`, or
  `Left to <that loader>, not running` when that loader blocked it or never started it. The HD2 Lua Runtime core such
  a loader bundles (`mods/hd2rt/core`) is part of that loader, so it isn't listed. Mods another loader runs from one
  patch file share one such row, named for the main mod (one whose name isn't a generic one such as `core`, one with
  an `@name` first, else the first by name); the log, the health file and `chef.mods()` still name each of them.
  Mods deployed in one patch file (a mod and the helpers it ships) are one package: one entry with one switch, the
  main mod's (the one with options or a title of its own, else the one whose name isn't a generic one such as `core`
  or `main`, else the first by name); its other parts are listed under INCLUDED with their state, their options
  under their names, and the switch and Reset cover them all. Any of the file's mods saved off keeps the whole package
  off, also when an update adds a mod to the file. The entry's title bar shows how the mod is doing, at
  the right of its name (running, off, CRASH GUARD, stopped or not started, and why; CRASH GUARD is a mod the crash
  guard holds off, with the reason, or one running with calls skipped, with how many), its start's
  cost and its last error (red, dim gray once five minutes pass without a new one; on the compact panel's yellow bar
  in a dark ink with a small square of the state's color before it, the error in a dark red), what doesn't fit
  dropped first (the memory, then the time, then the error is cut): a screenshot of the bar is a good start for a bug
  report. A search shows each mod's status at the right of its title line, in its colors.
- **Resetting a mod's options** (from 1.4.0): the last row of every mod that has options is **Reset every option to
  its default**. The first press asks (SURE?, for 3 s), the second sets every option and key of that mod back to its
  default; its on/off switch stays as it is. The log says `options reset to defaults: <mod> (<n> row(s))`.
- **Mod updates** (from 1.4.0): when a mod's version differs from the one it had at the last launch, the log says
  `updated <mod>: <old> -> <new>` and the screen shows it for 8 s (`TREASURE RADAR UPDATED: 0.6.0 -> 0.7.0`, or how
  many mods were updated). The versions are kept in `chef_loader_settings.txt` (`_loader` lines `ver.<author>.<mod>`);
  a mod seen for the first time, one that's off this launch, one with no version and one whose version is over 64
  characters say nothing.
- **Shared with every mod:** a call on one kind of unit that took only the unit (`chef.call_kind(call, kind, unit)`,
  or `chef.lights`) and ended the game is refused for every mod, not only the one that found it
  (`skip: shared|Unit.<call>:<unit kind>`). Other mods get `nil, 'skipped'` for that same call on that kind and stay
  on. It is retried when the loader or the game's build changes. This covers `chef.call_kind` and `chef.lights`
  only: `chef.call`, a mod's own `stingray` and the HD2 Lua Runtime look-alike's calls don't ask about it, and a crash
  in one of those isn't shared.
- **Refused centrally:** engine calls known to end the game are refused before they reach the engine.

## Other mods' boot scripts

A mod that ships its own `boot` (instead of `HD2-Boot`) would normally replace the loader or be replaced by it.

- **When it deploys before the loader:** the loader runs it too.
  - **Its own space:** it gets an environment whose `_G` is itself, with `loadstring`/`load`/`dofile` sealed to that
    environment. A boot that loads code can't overwrite the loader's callbacks: that was a bug with another mod's
    loader in older builds. `rawget(_G, name)` reads the game's global for a name it hasn't set (never the four game
    callbacks), so a boot gated on `rawget(_G, 'stingray')` runs. `pairs(_G)` still lists only what it set itself.
  - **Full access:** it otherwise keeps everything, as the game would give it. Locking it down would only break it
    (the file-mod installer swaps game files at exit), and a boot deployed after the loader gets everything anyway.
    The log line says `with full access`.
  - **Its first run** (the boot script's own code as it loads) is watched by the hang watchdog with the 10 s a mod's
    start gets: one that runs on past that is stopped, logged as `the boot script in <patch> failed to run: stopped by
    the hang watchdog ...` (Rat's boot stub as `Rat's Shared Loader failed to run: ...`), and not started this session,
    so an endless loop there no longer freezes the game.
  - **Callbacks:** each of its callbacks is called after the loader's own, crash-guarded, and switched off after 20
    errors. The hang watchdog covers them too (one that runs on past 3 s is stopped and the boot script switched off
    for the session; its `init` at launch gets a start's 10 s), except its `shutdown`, which may take its time: the
    file-mod installer swaps game files there.
  - **Identical copies** (fingerprint) run once.
  - **Rat's Shared Loader's boot stub** (its first line starts `-- HD2 Shared Loader boot stub`) is one of these, on
    purpose: it starts Rat's Shared Loader under this one. The log, CRASH RECOVERY, the health file and the performance
    monitor call it Rat's Shared Loader. The mods marked for it (`-- @loader rat`) and the HD2 Lua Runtime's core are
    then left to it. If the crash guard holds the stub back, or skips its first run or one of its own callbacks, the
    stub doesn't run, the core isn't started and this loader's look-alike runs those mods. A callback a mod it runs left
    in the game's globals has a crash key of its own: a skip takes that callback alone (CRASH RECOVERY and the health
    file still count it on the stub's row), and the stub and its mods go on. Its crashes still count toward the stub's
    crashes in a row, so enough of them hold the stub back too.
  - **The sweep after the boot scripts:** the stub runs everything in a pcall of its own, so a core that's missing or
    fails raises nothing here. Rat's Shared Loader puts an entry in `package.loaded` for every marked mod it starts or
    blocks, so once the boot scripts have run, a left mod with no entry was never touched, and it starts on this
    loader's look-alike, with a log line and a notice. That's every left mod when its core never came up (the log and
    the stub's `why` in the health file say so, and the HD2 Lua Runtime's core isn't started), or one mod its own
    reading doesn't take while this loader's does: a name with a `-` in it, more text after the name on the first line,
    a text editor's mark in front of that line, a resource not named what its first line says, or a dev mode file. A
    mod it blocked, or one that failed under it, has its entry and stays left. With Rat's Shared Loader on top it has
    run before this loader starts, and nothing is swept.
  - **MDL3's boot stub** (its first line starts `-- MDL3 boot stub`) is one of these too, a plain one in every way (crash
    guard, watchdog, callbacks). The log, CRASH RECOVERY, the health file and the performance monitor call it MDL3.
    While it runs, the mods marked for it (`-- @loader mdl3`) are left to it and its `init` starts them; F9 lists each
    as "Run by MDL3" once that `init` gave it a `package.loaded` entry, else "Left to MDL3, not running". If the crash
    guard holds the stub back, or skips its first run or its `init`, or its first run fails, this loader starts those
    mods. A mod that requires one of them waits for that `init` and is asked again right after it. Nothing else is
    swept: a mod with no entry after that `init` stays left.
- **When it deploys after the loader:** the game runs only that mod's `boot`, and no loader mod runs, unless that
  `boot` is the loader's start-up stub. A mod author fixes it for good by shipping the stub as the mod's `boot` (or by
  porting the mod to `-- HD2-Boot:`); see "Carrying the stub" in [docs/MODDING.md](docs/MODDING.md).
- **A boot that starts the core itself** (with `require`, without being the stub): the game already ran it, so the
  loader doesn't run it again. The callbacks it set before the core replaced them run as that boot's, after the
  loader's own, crash-guarded like any other boot script's.
- **Skipped:**
  - Boots that are copies of this loader: the start-up stub, a changed copy of it, or the loader built into a mod
    (they carry the `--@@LOADER@@` marker). The log lists them (`boot scripts of mine, not run: ...`).
  - The HD2 Lua Runtime's own boot (its first line starts `-- HD2 Lua Runtime`): its mods run on the loader's
    look-alike of it (`src/chef_loader/runtime.lua`). When a loader that bundles that runtime runs here, in either
    order, the mods marked for it (`-- @loader rat`) are left to that loader instead.
  - Other mod loaders: a boot whose source mentions both `HD2-Addon` and `9ba626afa44a3aa3`, or carries
    `__boot_mod_loader`, such as Boot Mod Loader. Running one would start every addon a second time. The log and the
    screen name it.
- **Works with Medic File Mod Merger** (the warning from 1.4.0): that program installs settings-file mods (vaulting, water, movement,
  stratagems...) straight into the game's files, with the game closed, so those mods need no boot script. Untick in
  your mod manager any mod it installed. If one is still deployed while the merger's `MedicFileModMerger` folder is in
  the game folder, the loader still runs that mod's file-mod installer boot, as before, but the log names the boot's
  patch file and the file mods it would apply, and the screen says
  `A FILE-MOD INSTALLER MOD IS STILL DEPLOYED: MEDIC FILE MOD MERGER MANAGES THOSE FILES (SEE CHEF_LOADER.LOG)`
  once. The merger's own
  "Merged Pack" (a mod-manager zip it builds) only gets a log line. Nothing else to do.

## Services and helpers

The `chef` table each mod receives, by api level. The full list with signatures is in docs/MODDING.md.

| api | Adds |
|---|---|
| 1 | Logging (`chef.log`, `chef.own_log`), options (`chef.options`), world and mission state, the camera, keys, guarded engine calls (`chef.call`), drawing (`rect`, `text`, `bitmap`, colors), unit kinds and loot scans. |
| 2 | `after_startup`, read-only `capabilities` / `has`, saved settings, shared values and events, `chef.require` with `-- HD2-Requires:` version checks, the in-game options menu (F9), key bindings, the `CowboyBingusModLoader` (also `HD2ModLoader`) / `ModOptionsMenu` / `ModBindingsMenu` / `BingusRuntime` / `HD2Runtime` look-alikes (`ffi` and `jit` read as `false`), dev mode (F11 reload; test builds only). |
| 3 | Safe unit access (`units_near` over the shared scan), a ray against a box you name or a unit's own box (`ray_box`, from 1.4.0; the game has no world raycast for Lua), spawning, linking, particles and lights cleaned up at world changes, timers and work spread over frames with a frame budget per mod, the game's settings file, host and player count, shapes (triangles, circles, rings, arcs), sprite sheets, on-screen messages, typed text, key labels, `save_table`/`load_table`, the mod list (with each mod's state and why, also in `chef_loader_health.txt`), the index (which mod's copy of each resource the game loads, `HD2-Exclusive` / `HD2-Fallback`). |

**Below native:** when the game renders smaller than its window (a Render Scale below native, or in Borderless a
Resolution below the monitor's), the game's world shows only the top-left part of the window, so the loader draws in
the UI world, which covers all of it.

**Colors below native:** the loader draws in the UI world, which shows colors differently from the
game's world. Every color a mod hands it is converted with per-channel curves measured in game
(stored = U⁻¹(N(c))). A see-through color gets the alpha and color that fit best over three backgrounds.

## Compat layer

Filled in only where the game lacks it. Nothing of the game's is replaced.

- **Added to the globals:**
  - `bit`: the full LuaJIT API with identical results, checked against native LuaJIT on 19,850 vectors.
  - `table.new`, `table.clear` and `table.unpack`.
  - `require('bit')`, `require('table.new')` and `require('table.clear')`.
- **In each mod's environment:** an `xpcall` that passes extra arguments (a function handler isn't run for the hang
  watchdog's error), and a `load` that takes a string or a reader (text only).
- **Not possible from a script:** `ffi`, the JIT and LuaJIT bytecode.

## Files on the player's computer

All in `%APPDATA%\Arrowhead\Helldivers2\`.
- **Why there:** the game keeps its own settings there, so every player has the folder, and the game's Lua can't create
  folders.
- **Fallback:** if the folder can't be written, the loader uses `%LOCALAPPDATA%\`. If only the log can't open there
  (another program holds it), only the log goes to `%LOCALAPPDATA%\` for that launch.
- **Mods find the folder** in `chef.log_directory`.

| File | Holds |
|---|---|
| `chef_loader.log` | The log. Appended each launch, started fresh once it passes 1 MB; at most 4 MB written per launch. Before it starts fresh, what was in it moves to `chef_loader.old.log`. |
| `chef_loader.old.log` | The launches from before the log last started fresh, oldest first: the newest whole launches (each from its `==== Chef Shared Loader ... starting` line) within 4 MB; one launch over 4 MB on its own is kept whole. If it can't be written (in use, disk full), the log starts fresh as before and its second line says why. `.tmp` and `.bak` files next to it exist only while it's being replaced. |
| `chef_loader_state.txt` | The crash state (see Crash guard). |
| `chef_loader_trace.txt` | This launch's breadcrumbs (written again with only what's open whenever it passes 200 KB). |
| `chef_loader_settings.txt` | Saved settings and options-menu values: `<mod>\t<key>\t<b\|n\|s>\t<value>` per line. In a string, `\\`, `\n` and `\t` stand for those bytes and `\xHH` for any other control byte. The last line is `end`: a `chef_loader_settings.txt.tmp` that ends in it is a whole save that couldn't be put in place (a read-only or locked file), and is read ahead of the file; any other `.tmp` is read only when there's no file. A file that's there but can't be read at launch (locked) isn't replaced: that launch runs without its values and nothing is saved over the file until it reads; the same goes for a `.tmp` that can't be read when there's no file. The loader's own lines are `_loader`'s: its options (`opt.<id>`), each mod's version at the last launch (`ver.<author>.<mod>`, for the update notices) and a mod's headings opened or closed against their default (`fold.<mod>.<heading>`, with characters other than letters, digits and `_ . -` written as `_`: `fold.mods_you_my_mod.Look`). |
| `chef_loader_health.txt` | Every mod found, with its state and why, its time a frame, how long its start took (`start_ms`), how much Lua memory it added then (`start_kb`, approximate: the game shares that memory) and how many of its calls the crash guard skips (`skipped`) and its errors in timers and spread jobs (`timer_errors`) (tab-separated; written after start-up, after changes and at shutdown, only when its text changed: the times are looked at once a minute). |
| `chef_loader_lang_missing.txt` | While a language is on: the texts it has no entry for, as lines ready for its `text` table. |
| `chef_loader_stub.txt` | Only after a launch whose start-up stub couldn't load the core: that one line (removed once it's logged). |
| `chef_loader_dev.txt` | Made by hand: dev mode's file list (`reload = <key>` optional; test builds only). |
| `chef_data_<author>_<mod>__<name>.lua` | A mod's saved table (characters other than `a-z 0-9 -` are written as `_` and two hex digits). It is text only and is loaded with an empty environment. A table saved under an older name is copied to this one the first time the mod loads it; the old file stays. |
| `<name>.log` | A mod's own log (`chef.own_log`). |

**Moving from `%LOCALAPPDATA%`** (where older builds kept these files): on the first launch, the state, settings,
dev list and breadcrumbs are copied, checked and removed from the old place. A file already in the new place wins; an
old one that differs from it is kept in the old place as `<name>.kept`, and an identical one is removed.

The old place keeps a trace:
- **The old `chef_loader.log`** gets a last line pointing to the new place.
- **A mod's old own log** gets the same line the first time the mod opens its log.
- **Saved tables** are read from the old place until the mod saves again.
- **A mod's own files** read through `io.open` fall back to the old place the same way, so settings a mod kept carry
  over.

## Log reference

**At start-up:**
- `==== Chef Shared Loader 1.5.4 starting`
- When the log had passed 1 MB: `the last log passed 1 MB, so this one starts fresh; its launches are now at the end of
  chef_loader.old.log (N KB: ...)`, or `couldn't keep the last log's launches in chef_loader.old.log (<why>); this log
  starts fresh as before`.
- `lua: ...`: the probe's flags and numbers in name order, eight to a line, with `flavor=lua51 / luajit / luajit-like`
  on the first line.
- `added the LuaJIT parts this game lacks: ...` and `each addon gets LuaJIT's load and xpcall`.
- `found N addon(s), N boot-style script(s) and N option file(s) in N patch files (x ms)`.
- `start-up: started by my start-up stub, the boot in <patch>; my core (<version>) is in <patch>`, with
  `, the highest of N copies (...): the game loads that one` when more than one mod carries the core. Or:
  - `start-up: started by the boot in <patch>, a changed copy of my start-up stub: ...` (the mod carrying it should
    ship the stub unchanged);
  - `start-up: started by the boot in <patch> (<its first line>), which isn't my stub: the game already ran it, ...`;
  - `start-up: running as the game's boot script (...)`: a mod with the loader built in, or the simulator.
- `boot scripts of mine, not run: <patch>: my start-up stub, <patch>: a full copy of Chef Shared Loader 1.1.0 ...`
- `the start-up stub could not start me before: <the line from chef_loader_stub.txt>`
- `options menu: F9, or the controller's touchpad / View held 2 s on the ship (to change the key without the menu: ...)`
  (the controller part only while "Controller in this menu" is on its first choice).
- `mods run locked down: ... (sandbox 1.5.4)`, and on the first launch after the move,
  `moved from %LOCALAPPDATA% ...`; `set aside in %LOCALAPPDATA% ...` when a file there differed from the one in the new
  place; `the log could not open in %APPDATA%\Arrowhead\Helldivers2 ...` on a launch that logs in the old place.
- `hang watchdog: on (a mod's call over 3 s, or its start at launch over 10 s, is stopped and the mod switched off)`, or
  `hang watchdog: off (another debug hook is set)` (never for the hook of a loader that handed off to me: mine takes its
  place during my calls).
- `crash recovery: N mod(s) held back by the crash state (options menu > Chef Shared Loader > CRASH RECOVERY)`

**Per mod:**
- `started <mod> <version> (<patch>; N ms, +K KB)`: its start's time and the Lua memory it added (a boot-style
  script: `started <mod> (boot-style, <patch>; N ms, +K KB)`)
- `updated <mod>: <old> -> <new>`
- `two copies of <mod>: running the one deployed last (...)`
- `not started: <mod> <why>`, such as `not started: <mod> (switched off in the options menu)`
- `kept off: <mod> (...)`
- `blocked: <mod> tried to open ...` (`tried to read ...` for `io.lines`)
- `switched off <mod> for this session: it hung (a call ran over 3 s); it was running <file>, the function on line N`
  (another mod's boot script is named `boot:<fingerprint>`; `<file>, its main chunk` for code outside any function;
  the part after `;` is left out when the call ended inside one of the loader's helpers). A test build also logs
  `hang watchdog (test build): <mod> marked|hung at ...` with the call's time, counts, biggest gap and the gaps taken
  off, and at shutdown the biggest gap a mod's call had that session.
- `switched off <mod> for this session after 20 errors` for an addon; `<mod> stopped after 20 errors` for an `HD2-Boot`
  mod by its name, another mod's boot script as `the boot script in <patch file>`; either way a notice names it on screen
- `switched off <mod> in the options menu (and at the next launches)` and
  `<mod> switched on in the options menu: it starts when this menu closes`. For a mod that can't start now the end
  says what comes of it: `it starts at the next launch`, `the crash guard holds it (CRASH RECOVERY in this menu can retry it)`, `it's left to another loader, so I don't start it`, or, for a package's part whose main mod isn't coming,
  `it waits for <main mod>, the main mod of its package, and doesn't start alone`
- `starting <mod> in this launch (switched on)` or `(retried)`, then its usual `started` line
- `resumed <mod> in this launch (switched on): the same copy carries on`: a mod with no `on_stop` that was only paused
- `<mod>: not started in this launch after all (<why>)`: something moved between the switch or the button and the menu
  closing (switched off again, stopped, it stopped itself, left to another loader, its package's main mod didn't start)
- `crash recovery: stopping <mod> to start it again`: a running mod retried, as the menu closes
- `<part> starts with <main>, the main mod of its package, when this menu closes`: RETRY on a main mod brings
  the parts left waiting for it, their switches on
- `<mod> starts with <part>, a part of its package, when this menu closes`: RETRY on a part brings the main mod
  and the other parts that part left waiting. A part whose main mod still isn't coming doesn't start: the `not started in
  this launch after all` line above, the notice `<PART> WAITS FOR <MAIN>`, and RETRY on that main mod brings it
- `crash recovery: <mod> will run again after the menu closes (<what held it back>)`,
  `crash recovery: <mod> is running again (<what held it back>)` for a mod in the game now, then
  `, <n> skipped call(s) allowed again now` for the calls it gets back at once (one paused by its switch and switched
  on again says it will run again after the menu closes),
  `crash recovery: <mod>'s crash record is cleared (<what held it back>), nothing of it was skipped` for a running mod
  held back only by its crash count or a suspected call, with no calls skipped,
  `crash recovery: <mod> will run again when it's switched on (<what held it back>)`, or
  `crash recovery: <mod> will run again at the next launch (<what held it back>)` (a boot script named by its patch
  file, Rat's boot stub as Rat's Shared Loader). Skipped calls that only the next launch brings back are counted too
  (`, 1 skipped call(s) at the next launch`)
- `options reset to defaults: <mod> (<n> row(s))`

**Other boots:**
- `running another mod's boot script too, with full access ...` (for Rat's boot stub, ending in `(Rat's Shared Loader)`),
  or `running MDL3's boot stub too, with full access as the game gives any boot script: <patch>`
- `the boot script in <patch>: <callback> error: ...`, `the boot script in <patch> stopped after <n> errors`, `could not
  compile the boot script in <patch>: ...`, `kept off: the boot script in <patch> (...)` and `running the callbacks the boot
  script in <patch> set before it started me (<n>)`; Rat's boot stub is named `Rat's Shared Loader` in place of `the boot
  script in <patch>` in each, and MDL3's boot stub `MDL3`
- `<mod> (<patch>): marked @loader mdl3, and MDL3's boot stub runs under me: left to it, not started here`, then, when
  that stub's first run fails, `<mod> (<patch>): left to MDL3's boot stub, which didn't run: it's mine to start`
- `kept off: Rat's Shared Loader (a call of it is skipped after a crash)`: the crash guard skips one of its own callbacks,
  so the stub isn't run in this launch
- `<loader>'s boot script is in <patch>, below mine: not run, it would start every addon a second time; ...`, or
  `<loader>'s boot script in <patch> handed off to me: I run its mods`
- `my mods start at my first init, once <loader> has finished loading me`: another loader handed off to this one
- `the HD2 Lua Runtime's boot script in <patch> (...): not needed, its mods run on my look-alike of it`, or, when a
  loader that bundles that runtime's core runs here (it handed off to me, or it runs as one of my boot scripts),
  `... not needed, its mods are left to the loader that bundles its core (in <patch>)`
- The runtime's core that another loader bundles as an addon: `the HD2 Lua Runtime in <patch> (mods/hd2rt/core): left
  to the loader that bundles it, which runs that runtime's mods` when that loader runs here, else
  `the HD2 Lua Runtime in <patch> (mods/hd2rt/core): not needed, the loader that bundles it isn't running here, so its
  mods run on my look-alike of it`. While it runs here, for each mod with a `-- @loader rat` line:
  `<mod> (<patch>): made for the HD2 Lua Runtime, whose own core is in <patch>: left to the loader that bundles it, not
  started on my look-alike`
- `<loader> never came up: nothing left to it has a package.loaded entry, so my look-alike runs those mods`: the
  sweep after the boot scripts found nothing it touched. The real stub raises no error of its own, so this line, not
  a `failed to run`, is what a missing or failing core shows
- `<mod> (<patch>): left to <loader>, which never touched it: it's mine to start`, with a notice that counts the ones
  that run: that core never came up, or it doesn't read this mod as marked (see The sweep after the boot scripts above)
- `<mod>: left to <loader>, which didn't start it: not started here either`: that loader refused the mod, or it failed
  under it (with this loader on top, the line comes once the boot scripts have run)
- `unit names can't be read (...)`, with the notice `GAME UPDATE? UNIT CALLS REFUSED`: no unit name has read this launch,
  so a game update may have changed them. Mods' unit asks stay refused rather than risk ending the game; once a launch
- `<loader>: a mod it runs replaced the game's update: I put mine back and run that one after its own`: a mod that
  loader runs set a game callback the plain way, with this loader on top
- `<loader>: its mods keep replacing the game's callbacks: I put mine back and keep no more of theirs`: after 16 kept
  callbacks; mine still go back
- `<loader>: the <callback> a mod it runs left in the game's globals hung (a call ran over <n> s): I stopped that one`
- `<loader>: the <callback> a mod it runs left in the game's globals stopped after <n> errors`: that callback alone
  stops; the loader and its mods go on
- `<mod>: its requirement is there now, starting it`: it waited for a mod left to a loader that runs after it
- `warning: <mod> has both marks, HD2-Requires: chef-shared-loader and @loader rat: <loader> doesn't read the first and
  started it, so it runs there and not here; it should say only one`
- `the boot script in <patch> (<its first line>) installs file mods from your mod manager, and Medic File Mod Merger
  manages the game's settings files here (...): both write the same files, so untick these in your mod manager and
  deploy (...): <file mod> in <patch>, ...`, or `... installs Medic File Mod Merger's own merged pack (...)`

**Trusted mods and the HD2 Lua Runtime look-alike:**
- `trusted: <mod> (the Steam lobby, screenshots)`
- `[<mod>] HD2 Lua Runtime look-alike: mod <id> (lobby key <key>)` and `[<mod>] <binding> refused: <why>`
- `[<mod>] chef.capture: the first picture this launch is ...` (once a launch), and once each a line on
  the pictures' DDS header (`I set it to <format>`, already right, a layout it doesn't know, or not whole in time)

**The mouse held from the game (the options menu, or a mod through `chef.hold_mouse`):**
- `options menu: the mouse is held from the game while the menu has it (its dead zone was <mode>, <size>)` (once a
  launch)
- `options menu: the mouse given back to the game (its dead zone put back to <mode>, <size>)`, or
  `options menu: the mouse let go (its dead zone was <size>, not mine: left as it is)`. At
  shutdown these two start with `shutdown:`.
- `options menu: the mouse's dead zone was found held after the menu let it go: put back`

**When the numbers move (at most every 60 s, else every 10 minutes):** `status: loader avg/max ms | <mod> on avg/max ms ...`
(the loader's figures are its own, the mods' time taken out; a mod's part ends in `errors N` and `timer errors N` when it has any),
ending with `| options menu not opened yet: F9 ...` from 3 minutes in until the menu has opened once that launch.

**Crash guard:**
- `the last launch ended without a clean shutdown (a crash or the game being closed from outside); ...`
- `the last launch ended inside <owner|call> (a call that never returned): ... nothing is skipped or counted for it yet; ...`
- `the last launch ended while <job> was running; if the next one ends the same way, I skip it ...`
- `the last launch crashed in: <owner|call> (the launch before it ended in it too; that call is skipped from now on)`
- `skipped <mod|kind:line:file> (it crashed the game)`, once a launch: a timer or spread whose callback is skipped
- `[<mod>] event <name>: skipped (it crashed the game)`, once a launch: a listener whose callback is skipped;
  `[<mod>] after_startup: skipped`, `[<mod>] on_change <id>: skipped` and `[<mod>] button <id>: skipped` as they come up

## Cost

- **Start-up:** about 1 ms in the simulator for the patch scan; a test build adds the probe's 200k-step timing loop
  (about 1.7 ms).
- **Per frame with no mods:** about 0.005 ms.
- **Lockdown:** a mod's global lookup takes one more table hop (mod env → base → globals). Simulator timings didn't
  change measurably.
- **`bit` on Lua 5.1, per call:**

| Call | Cost |
|---|---|
| `band` with a low mask (`0xFF`, `0xFFFF`, ...) | 0.19 us |
| Shifts | 0.15 us |
| `band`, `bor`, `bxor` with any other value | about 0.6 us |
| `tohex` | 0.8 us |

## Test builds and release builds

`tools/build.py --test N` sets the loader's `TEST` line to N. Only a test build has dev mode (`chef_loader_dev.txt`)
and the probe's 200k-step Lua timing loop, and its log starts `Chef Shared Loader 1.5.4 Test N starting`. A release
build (no `--test`) leaves `TEST` nil: no dev mode, no timing loop. Everything else is the same code.

## Source layout and build

| Path | What it is |
|---|---|
| `src/loader.lua` | The core (`mods/chef_shared_loader/core_1`), or the boot script of a mod with the loader built in. It carries the modules below inline, because the game runs a Lua resource as one script. |
| `src/stub.lua` | The start-up stub, the patch's `boot` (frozen: `tools/build.py` pins its sha256 and stops when it changes). |
| `src/chef_loader/compat.lua` | The LuaJIT parts. |
| `src/chef_loader/probe.lua` | The once-a-launch Lua probe. |
| `src/chef_loader/services.lua` | The api 2 services, the options menu, the look-alikes and dev mode. |
| `src/chef_loader/utilities.lua` | The api 3 utilities. |
| `src/chef_loader/sandbox.lua` | The locked-down space (Security model). |
| `src/chef_loader/runtime.lua` | The HD2 Lua Runtime look-alike. |
| `src/chef_loader/lang.lua` | Language files. |
| `tools/splice.py` | Copies the seven modules into loader.lua; `--check` exits 1 if they're out of step. |
| `tools/build.py` | `python3 tools/build.py <out> --header-from <a Lua patch that works on the current game> [--test N]`. Byte-identical output, and it refuses to build when loader.lua is out of step or the stub changed. Next to the zip: `chef_loader_boot.lua` (the core, which the simulator can also run as a boot) and `chef_loader_stub.lua` (the stub, for mods that ship it). |
| `tools/pack_addon.py` | Packs a loader mod from a `mod.json` into an Arsenal zip. |
| `tools/hd2_patch.py` | The patch archive format. |
| `art/` | The release art (`make_art.py`: thumbnail, gallery, GitHub and AyakaMods pictures). |
| `examples/` | `hello_addon`, `hello_boot`, `lang_example` and `utilities_test`. |
| `docs/MODDING.md` | The guide for mod makers. |
| `docs/TESTING.md` | Editor autocomplete and testing a mod without the game. |
| `docs/types/chef.lua` | LuaLS type stubs for every `chef` helper (point your editor's Lua language server at `docs/types`). |
| `tools/modsim/` | `python3 tools/modsim/modsim.py <your mod.lua or mod.json>` runs a mod in a simulated game and prints its log lines and health row (see its README). |

**Edit, then splice.** Edit a module in `src/chef_loader/`, then run `tools/splice.py`. The modules after `services.lua`
are spliced in as fields (`services.utilities`, `services.sandbox`, `services.runtime`, `services.lang`), not locals: the loader's main function sits near
Lua 5.1's limit of 200 active locals (about a dozen free), so new start-up code goes in `do ... end` blocks or table fields.

## Known limits

- **A mod that replaces `boot` itself** gets the game's whole Lua whatever any loader does. The lockdown covers loader
  mods only.
- **The engine's script API** (`stingray`, `Unit`, `World`, ...) is reachable by design. Each mod gets its own copy of
  every engine table (and of the tables inside them, three levels down), so a function a mod replaces there is
  replaced for that mod only.
- **Time and memory:** the hang watchdog (from 1.4.0) stops a mod's call that runs on past 3 s (10 s for its
  start at launch, its `init` and its `after_startup` callbacks then) and switches the mod off for the session. Time
  no Lua ran in (an engine call, a stall of the game: a gap of over 0.5 s between two of its checks) isn't counted: the
  first such gap whole, the rest up to twice the limit (6 s, 20 s at launch), one budget shared by a call and every
  call inside it (a listener's gaps come out of its sender's), so a loop around a slow engine call still stops. It
  can't stop a stuck engine call, and it's off for the session when another script has set a Lua debug hook. A mod can
  still allocate without limit.
- **String patterns** run in C, where no hook runs: one that backtracks hard (`('a?'):rep(32) .. ('a'):rep(32)`) freezes
  the game past the watchdog, and the crash guard doesn't help.
- **Bingus-style hooks:** a mod that hooks the frame by replacing `update` in its globals (keeping the one it found)
  has its function run as that mod's hook, guarded and timed. It never replaces the game's own `update`.
- **HD2 Lua Runtime mods** get that runtime's API, not its programs or Desktop writes: a runtime mod's buttons that
  export logs or open a web page do nothing here.

## Credits

- **RatInPlat** (HD2 Transmog): the boot-script callback fixes, the mod list and health file, `chef.index()`, and what
  an HD2 Lua Runtime mod needs (`spec.needs`) (pull requests #2, #3 and #8).
- **luka189** (NarrowHUD): the reports and analysis behind the `chef.bitmap` flicker and lingering world lines fixes.
- **Rosensterner:** the full screen menu look, its title picture, and the controller and mouse support in the options
  menu.
- **MCTimeRL:** the report on what kept UTF-8 (Chinese) text out of the game's font, with a working translated build,
  the idea for language files, and the report on the game's thin CJK text.

## Support

If you like my mods, you can support me on [Patreon](https://www.patreon.com/c/Chefboiardee).

## License

All rights reserved, with a compatibility grant: your own mods written for it are yours, and you may copy and adapt
parts of the loader's code into your mods to call its functions, detect it, or make your mod work with it or the mods
it runs, keeping the credit line "Parts adapted from Chef Shared Loader by Th3chef". The code in `examples/` and in
docs/MODDING.md is free to use with no credit. Reuploading the loader, or releasing it (or most of it) as your own
loader, needs asking first. If no new version has been released here on GitHub for 3 months, you may ask in an issue
to continue it: if within 30 days I haven't released one or said there that I'm still working on it, you may carry it
on under a different name, credited as a continuation of Chef Shared Loader by Th3chef, not as the original. See
[LICENSE](LICENSE) for the full terms.
