-- Chef Shared Loader: the locked-down space every loader mod runs in
-- Every "-- HD2-Addon:" and "-- HD2-Boot:" mod gets an environment of its own built here. What it can't do from it:
--   * start programs, delete or rename files, quit the game through Lua (os.execute, io.popen, os.remove/rename/exit)
--   * load native code (package.loadlib, C modules through require) or compiled Lua (bytecode can be made to read and
--     write any memory, so loadstring and load take text only)
--   * reach past its own space: no debug library beyond traceback and getinfo, getfenv/setfenv only on its own
--     functions, _G is its own environment, no require of the game's modules (require('_G') would hand out everything),
--     no module() (package.seeall), and the metatables of its environment are locked
--   * open files outside a short list: it reads the game's settings folder, the game's data folder and its own files,
--     and writes only .log .txt .json .csv .dat .ini .marker .fatal files in the loader's folder, never the loader's
--     own files or another mod's saved tables
-- It still can use: everything the engine's script API offers (stingray, Unit, World ...), the chef helpers,
-- os.clock/time/date/getenv, reading and writing its own files.
-- Each mod gets its own copies of string, table, math, coroutine, bit, os and debug, and of every engine table
-- (stingray, Unit, World ...), so one mod changing a library or engine function changes it only for itself. The checks
-- below use functions taken before any mod runs, so no mod can bend them.
-- Engine tables that aren't for mods are out of its view too (stingray and the globals alike): native code
-- (PluginManager), other network routes (Http, WebSocket), the Localizer (it ends the game), the lobby (joining one and
-- writing what other players read: every *Lobby* table, SteamClient's lobby browser and Network's lobby calls),
-- GameSession's writes, the engine's console and save files (Console, CommandWindow, ConsoleHelp, SaveSystem, Cloud,
-- CloudToken), Application's calls that write files, change the player's saved settings or open a browser
-- (save_render_target, set_user_setting, open_url_in_browser ...), Steam's overlay and the player's Steam id
-- (Steam.open_url, Steam.user_id ...), the friend list and its invites (Friends), Steam's voice chat (SteamVoip,
-- SteamVoipClient, SteamVoipRoom), the engine's network messages (RPC), the LAN lobby browser (LanClient), and what
-- writes to the player's Steam account or what friends see (Leaderboard, LeaderboardTransactionToken, Presence, and
-- Achievement and Stats but for their reads), and AI.find_intersecting_units (it ends the game). A function left out
-- stays out by identity too: reached through another table, a metatable or a function __index, a mod finds nothing
-- there (and chef.call refuses it by any name).
-- A mod the loader trusts by name (loader.lua, TRUSTED) is marked through sb.grant: chef.capture's pictures (which the
-- loader saves itself), never a file of its own the others can't write. The lobby, for those mods, goes through the
-- HD2Runtime look-alike (runtime.lua), whose Steam.user_id and Friends.playing_game are the loader's own calls (the
-- game's functions by name), never the mod's view of the engine.
-- A mod that replaces the game's boot script itself isn't a loader mod: the game hands it everything, with or without
-- me. Those run unrestricted (see loader.lua, "other mods' boot scripts").
-- Plain Lua 5.1 (no goto, no bit ops), like the rest of the loader.

local M = { version = '1.5.4' }

local type, pairs, ipairs, error, tostring, select, rawget, pcall = type, pairs, ipairs, error, tostring, select, rawget, pcall
local rawset, tonumber = rawset, tonumber
local collectgarbage = collectgarbage
local setmetatable, getmetatable = setmetatable, getmetatable
local s_find, s_match, s_gsub, s_sub, s_lower, s_byte, s_gmatch, s_rep = string.find, string.match, string.gsub,
  string.sub, string.lower, string.byte, string.gmatch, string.rep
local s_format = string.format
local t_concat = table.concat
local real_loadstring, real_setfenv, real_getfenv = loadstring, setfenv, getfenv

-- Patterns. Lua 5.1's matcher (match in lstrlib.c) has no depth limit of its own: each ?, *, + and - item recurses in C,
-- so a long enough pattern runs the thread out of stack past any pcall, and the hang watchdog can't stop C. The depth
-- can't pass the pattern's item count (plain characters loop, and a gsub callback runs after match has returned), so a
-- cap on the length caps the stack. The worst case is a row of a* or .*, two C frames for two bytes: 96 to 100 bytes an
-- item in x64 Linux's lua5.1, about 100 KB at this cap. Windows x64 adds a 32-byte shadow space to each call, and the
-- game's own frames and stack size aren't known to me, so this is the power of two that stays under 256 KB with frames
-- up to 2.5 times what I measured.
local MAX_PATTERN = 2048
M.MAX_PATTERN = MAX_PATTERN
-- The capped find, match, gmatch, gsub and gfind, one set built here: each mod's string copy holds them (sb.env), and so
-- do string methods (M.install). They read upvalues only, so the environment of these functions is never looked at, and
-- a mod can't change it anyway (setfenv refuses, getfenv answers the mod's own: they're the loader's functions).
-- Each takes ... and passes ... on, so C sees the arguments as the mod gave them (a missing one stays missing, an explicit
-- nil stays nil).
-- Why the pcall: a Lua tail call of a C function isn't a real one in 5.1, so my frame sits under C and C's errors (a
-- malformed pattern, a bad argument) would name my line, and the log would blame the loader for a mod's mistake. Called
-- from pcall C has no Lua caller, so no position at all, and back adds the mod's. The mods' errors go up through pcall
-- places of mine that keep no stack, so this can't be mended where they're caught.
do
  -- the first word of each error of C's in these calls (lstrlib.c, and luaL_argerror's bad argument)
  local C_WORDS = { bad = true, malformed = true, unbalanced = true, missing = true, invalid = true, too = true,
                    unfinished = true }
  -- What came out of pcall. C's own error goes out at the mod's line (1 is me, 2 the wrapper's tail call, 3 its caller),
  -- with the name C couldn't see. Anything else comes from a gsub callback or a table's __index, and goes out as it came,
  -- whatever it is: its own position stays, and the hang watchdog's stop is text with no position, so it isn't mistaken
  -- for C's (the dog reads its error by text, and error(e, 0) hands back the same value).
  local function back(name, ok, ...)
    if ok then return ... end
    local e = ...
    if type(e) == 'string' and C_WORDS[s_match(e, '^%a+')] then
      error((s_gsub(e, "'%?'", "'" .. name .. "'", 1)), 3)
    end
    error(e, 0)
  end
  local function too_long(name)
    return s_format('string.%s: a pattern over %d bytes is off limits to Chef Shared Loader mods', name, MAX_PATTERN)
  end
  local function capped(name, real)
    return function(...)
      local _, p = ...
      if type(p) == 'string' and #p > MAX_PATTERN then error(too_long(name), 2) end
      return back(name, pcall(real, ...))
    end
  end
  local find = string.find
  M.capped = {
    find = function(...)
      local s, p, i, plain = ...
      -- (a plain find of a string in a string, from a number or the start, has nothing C could raise, so it goes
      -- straight to C, with no pcall: most finds a mod makes, s:find('x', 1, true))
      if plain and type(s) == 'string' and type(p) == 'string' and (i == nil or type(i) == 'number') then return find(...) end
      if type(p) == 'string' and #p > MAX_PATTERN and not plain then error(too_long('find'), 2) end   -- (plain never reaches match)
      return back('find', pcall(find, ...))
    end,
    match = capped('match', string.match), gmatch = capped('gmatch', string.gmatch), gsub = capped('gsub', string.gsub),
  }
  if string.gfind then M.capped.gfind = capped('gfind', string.gfind) end   -- (stock 5.1's old name for gmatch)
end

-- the file kinds a mod may write, and the Windows device names no file may be called
local MOD_EXT = { log = true, txt = true, json = true, csv = true, dat = true, ini = true,
                  marker = true, fatal = true }   -- (.marker and .fatal: a mod's own crash notes)
local DEVICES = { con = true, prn = true, aux = true, nul = true, ['conin$'] = true, ['conout$'] = true, ['clock$'] = true }
-- (0 to 9, and the superscripts 1 2 3 Windows also counts as their digits, in the ANSI code page)
for _, n in ipairs({ '0', '1', '2', '3', '4', '5', '6', '7', '8', '9', '\185', '\178', '\179' }) do
  DEVICES['com' .. n] = true; DEVICES['lpt' .. n] = true
end
local LIBS = { 'string', 'table', 'math', 'coroutine', 'bit' }
local OS_KEEP = { 'clock', 'time', 'date', 'difftime', 'getenv' }
local REQUIRE_OK = { bit = 'bit', string = 'string', table = 'table', math = 'math', coroutine = 'coroutine' }
-- engine tables that aren't for mods (M.engine_off), and calls left out of engine tables mods otherwise keep
-- (M.CALLS_OFF): Network, GameSession and UnitSynchronizer keep only their reads (no lobby, connection or writes to
-- what other players see); Application loses what reaches the disk or past the game; Steam keeps only what it says
-- about this game and this client; Achievement and Stats keep only their reads; AI loses the one call that ends the
-- game.
-- (utilities.lua refuses the same through chef.call.) engine_off answers why (a text) or false; a CALLS_OFF rule
-- answers true, or a text saying why, for a call that's left out.
-- Whole tables: Console, CommandWindow and ConsoleHelp run the engine's own commands (and CommandWindow opens a window
-- of its own, which can crash the game); SaveSystem, Cloud and CloudToken keep save files that outlast the game. No mod
-- I know of uses any of them. Friends is the friend list (other people's Steam ids, names, what they play) and the
-- invites sent from it; SteamClient and LanClient have only lobby_browser, the way into other lobbies
-- (SteamLobbyBrowser is off by the Lobby rule already). SteamVoip, SteamVoipClient and SteamVoipRoom are Steam's voice
-- chat: their calls create, join and leave rooms, select the client's voice in and out, and add or remove other players
-- in a room. RPC has no calls of its own: a C __index makes one for any name, so stock Stingray's network messages to
-- other players can only go with the whole table. Leaderboard and LeaderboardTransactionToken post scores to the
-- player's Steam account, and Presence sets what friends see. What they have besides is no plain read of the player's
-- own data (Leaderboard.ranking_for_friends, Presence.presence), so nothing of them is kept. (Achievement and Stats
-- have clear reads: ACCOUNT_KEEP, below.)
M.TABLES_OFF = { PluginManager = 'native code', Http = 'the network', WebSocket = 'the network',
  Localizer = 'it ends the game', Console = "the engine's commands", CommandWindow = "the engine's commands",
  ConsoleHelp = "the engine's commands", SaveSystem = 'files on disk', Cloud = 'files on disk', CloudToken = 'files on disk',
  Friends = "other players' Steam data", SteamClient = 'the lobby', SteamVoip = 'voice chat with other players',
  SteamVoipClient = 'voice chat with other players', SteamVoipRoom = 'voice chat with other players',
  RPC = "other players' game", LanClient = 'the lobby', Leaderboard = "the player's Steam account",
  LeaderboardTransactionToken = "the player's Steam account", Presence = 'what friends see on Steam' }
-- The real functions left out (below and in CALLS_OFF), by identity: function -> why. Filled as I install (the tables
-- are the game's), so chef.call refuses one whatever table it's reached through (utilities.lua asks engine_off with
-- the function a name resolves to). Weak keys: a function the game drops isn't kept alive here.
M.OFF_FNS = setmetatable({}, { __mode = 'k' })
function M.engine_off(k)
  if type(k) ~= 'string' then return M.OFF_FNS[k] or false end
  local why = M.TABLES_OFF[k]
  if why then return why end
  if s_find(k, 'Lobby', 1, true) or s_find(k, 'GameServer', 1, true) then return 'the lobby' end
  return false
end
-- Application keeps everything but what leaves the game: files the engine writes (a render target saved as a picture,
-- a mesh exported, its own log restarted), the player's settings changed, applied or saved (user_settings.config), a
-- browser opened, and the performance HUD's command line. The names are the game's (my engine probe listed all 70);
-- the pattern (M.writes) catches one a game update adds that saves, writes, dumps, exports or captures. A deny
-- list, not an allow list like Network's: Application is mostly reads and in-memory calls mods use (worlds,
-- resolution, can_get, main_world, user_setting ...), and a read a game update renames mustn't vanish from mods.
-- (chef.capture, utilities.lua, is how a mod with the grant saves a picture: the loader picks the file.)
M.APP_OFF = { save_render_target = true, save_user_settings = true, save_win32_user_settings = true,
  set_user_setting = true, set_win32_user_setting = true, apply_user_settings = true, apply_win32_user_settings = true,
  open_url_in_browser = true, export_mesh_geometry = true, restart_file_log = true, performance_hud_command = true }
M.WRITES = "files on disk, the game's saved settings or programs outside the game"
function M.writes(f)
  f = s_lower(f)
  return (s_find(f, 'save', 1, true) or s_find(f, 'write', 1, true) or s_find(f, 'dump', 1, true)
    or s_find(f, 'export', 1, true) or s_find(f, 'capture', 1, true) or s_find(f, 'screenshot', 1, true)
    or s_find(f, 'url', 1, true) or s_find(f, 'browser', 1, true) or s_match(f, '^set_.*user_setting')
    or s_match(f, '^apply_.*user_setting')) ~= nil
end
-- Steam keeps what it says about this game and this client: the app id, whether Steam runs and is online, whether a
-- game is installed or owned, Steam's language, whether the overlay is up, and the player's own name (the game shows
-- it anyway). Left out: open_url (a page in the Steam overlay, as Application's browser call), install_event, user_id
-- (an id that names the person outside the game) and any call a game update adds, until it's known to be a read: an
-- allow list, like Network's.
M.STEAM_KEEP = { app_id = true, client_running = true, connected = true, is_installed = true, language = true,
  overlay_active = true, owns_app = true, user_name = true }
M.STEAM_WHY = 'the Steam overlay or the player\'s Steam id'
-- Achievement and Stats keep what plainly reads the player's own account, and nothing else: an unlock can't be taken
-- back, and set and reset change the account. progress and close stay out with them: neither name says it's a read.
-- An allow list like Steam's, so a call a game update adds stays out until it's known to be a read.
M.ACCOUNT_KEEP = { Achievement = { unlocked = true }, Stats = { get = true } }
M.ACCOUNT_WHY = "the player's Steam account"
-- AI keeps everything but the call that ends the game (world, position, 5 did; other arguments are unknown). chef.call
-- refuses it behind its crash guard, but a mod's own AI and the look-alike's handle.raw have no such guard, so the name
-- goes from the view too. A deny list like Application's: the rest of AI stays, and so does a call a game update adds.
M.AI_OFF = { find_intersecting_units = 'it ends the game' }
M.CALLS_OFF = {
  Application = function(f) return (M.APP_OFF[s_lower(f)] or M.writes(f)) and M.WRITES or false end,
  Steam = function(f) return not M.STEAM_KEEP[s_lower(f)] and M.STEAM_WHY or false end,
  Achievement = function(f) return not M.ACCOUNT_KEEP.Achievement[s_lower(f)] and M.ACCOUNT_WHY or false end,
  Stats = function(f) return not M.ACCOUNT_KEEP.Stats[s_lower(f)] and M.ACCOUNT_WHY or false end,
  AI = function(f) return M.AI_OFF[s_lower(f)] or false end,
  -- Network keeps only what reads like a read (peer_id, game_session, is_ / has_ / get_ / num_ ...), and never a name
  -- that mentions the lobby or a connection: a new call in a game update is left out until it's known to be a read
  Network = function(f)
    f = s_lower(f)
    local read = f == 'peer_id' or f == 'game_session' or f == 'object_info' or s_match(f, '^is_') or s_match(f, '^has_')
      or s_match(f, '^get_') or s_match(f, '^num_')
    if not read then return true end
    return (s_find(f, 'lobby', 1, true) or s_find(f, 'server', 1, true) or s_find(f, 'join', 1, true)
      or s_find(f, 'connect', 1, true) or s_find(f, 'create', 1, true) or s_find(f, 'leave', 1, true)
      or s_find(f, 'send', 1, true) or s_find(f, 'dump', 1, true)) ~= nil
  end,
  -- GameSession the same way: its reads stay (in_session, peers, game_session_host, game_object_field / _exists /
  -- _owner / _is_type, objects_owned_by, other_peers, synchronizing_peers (the players still joining),
  -- unit_synchronizer, is_ / has_ / get_ / num_), every write to what
  -- other players see is left out, and so is a call a game update adds. (Network.object_info, a game object type's
  -- field list, is a read too.) unit_synchronizer hands out the session's unit <-> game object map (UnitSynchronizer
  -- below keeps only its lookups). game_object_field_batched (every field of an object at once) is a read too; it has
  -- crashed the game on other players' objects, so each mod's copy is wrapped (sb.guard_engine): the object must
  -- exist, and the loader learns from a crash in it (ctx.guard_read), so it can end the game once, not every launch.
  GameSession = function(f)
    f = s_lower(f)
    local read = f == 'in_session' or f == 'peers' or f == 'other_peers' or f == 'synchronizing_peers'
      or f == 'unit_synchronizer'
      or f == 'game_session_host' or f == 'game_object_field' or f == 'game_object_field_batched'
      or f == 'game_object_exists' or f == 'game_object_owner' or f == 'game_object_is_type' or f == 'objects_owned_by'
      or s_match(f, '^is_') or s_match(f, '^has_') or s_match(f, '^get_') or s_match(f, '^num_')
    if not read then return true end
    return (s_find(f, 'send', 1, true) or s_find(f, 'set', 1, true) or s_find(f, 'create', 1, true)
      or s_find(f, 'destroy', 1, true) or s_find(f, 'migrate', 1, true)) ~= nil
  end,
  -- UnitSynchronizer keeps its lookups (unit <-> game object id, is_ / has_ / get_ / num_); its spawns and destroys
  -- make game objects every player sees
  UnitSynchronizer = function(f)
    f = s_lower(f)
    local read = f == 'game_object_id_to_unit' or f == 'unit_to_game_object_id' or s_match(f, '^is_')
      or s_match(f, '^has_') or s_match(f, '^get_') or s_match(f, '^num_')
    if not read then return true end
    return (s_find(f, 'spawn', 1, true) or s_find(f, 'destroy', 1, true) or s_find(f, 'set', 1, true)
      or s_find(f, 'create', 1, true) or s_find(f, 'send', 1, true)) ~= nil
  end,
}

-- what a mod's key and mouse-button reads answer while the loader's options menu is open (sb.guard_engine; chef.call
-- answers the same, from this table: utilities.lua)
local QUIET_READS = { pressed = false, released = false, any_pressed = false, any_released = false, button = 0,
                      keystrokes = true }
M.QUIET_READS = QUIET_READS

local function copy(t)
  local c = {}
  for k, v in pairs(t) do c[k] = v end
  return c
end

-- The part of a path after one of my roots, one name at a time. Refused: "..", empty names, names Windows treats as
-- another file (a trailing dot or space is dropped by Windows, "~" makes 8.3 short names like CHEF_L~1.LOG, ":" opens
-- an alternate data stream), wildcards and control characters, and device names.
local function names_of(rest)
  local names = {}
  if s_find(rest, ':', 1, true) then return nil, 'a ":" in a file name is off limits' end
  for name in s_gmatch(rest, '[^\\]+') do
    if name == '..' then return nil, '".." is off limits' end
    if name ~= '.' then
      if s_find(name, '[<>"|%?%*~%c]') then return nil, 'that file name is off limits' end
      if s_find(name, '[%. ]$') then return nil, 'a name ending in a dot or a space is off limits' end
      -- (the part before the first dot, spaces after it dropped: Windows still opens "nul .txt" as the device)
      if DEVICES[s_lower((s_gsub(s_match(name, '^([^%.]*)'), ' +$', '')))] then return nil, 'device names are off limits' end
      names[#names + 1] = name
    end
  end
  if #names == 0 then return nil, 'not a file' end
  return names
end

-- ctx: G, io, os, debug, log, DIR (the loader's folder, with a trailing \), GAME_DIR (the game's settings folder,
-- %APPDATA%\Arrowhead\Helldivers2\, or nil), OLD_DIR (%LOCALAPPDATA%\, my files' old folder, or nil),
-- FILES ('chef_loader'), overrides (compat's xpcall and load)
function M.install(ctx)
  local G, io_, os_, dbg = ctx.G, ctx.io, ctx.os, ctx.debug
  local real_open = type(io_) == 'table' and io_.open or nil
  local io_type = type(io_) == 'table' and io_.type or function() return nil end
  local overrides = ctx.overrides or {}
  -- (the loader sets sb.module_of and sb.on_global once I'm installed; sb.claims: each .log in my folder that's held
  -- this launch, by its lower case name -> the mod that holds it and may read it back (sb.log_mode), or false for one
  -- held that no mod reads. chef.own_log and the look-alike's open_log fill it too: one registry for the three.
  -- sb.writer: a log held with no reader -> the one mod that may still take it (sb.takes). sb.set_envs: a mod's
  -- environment -> the custom ones it set (own_envs in sb.env), for sb.set_env)
  local sb = { denied = 0, claims = {}, writer = {}, set_envs = setmetatable({}, { __mode = 'k' }) }
  -- sb.chunk: my own chunk name. Spliced into loader.lua it's the loader's, the name its hang watchdog never stops code
  -- in (starter.dog.me), so a mod's loadstring and load can't give its code that name.
  if type(dbg) == 'table' and type(dbg.getinfo) == 'function' then
    local ok, info = pcall(dbg.getinfo, M.install, 'S')
    if ok and type(info) == 'table' and type(info.source) == 'string' then sb.chunk = info.source end
  end
  -- An argument error for a function of mine that stands in for one of Lua's C functions, worded as Lua's own check
  -- words it: at the mod's line, by the name the mod called the function by, and for a call with a colon the object
  -- isn't counted (a bad one is "calling 'x' on bad self (...)"). narg: the argument's place, the object included.
  -- own, colon: the function's own name and whether it's a method, for a call that leaves me nothing to read: a tail
  -- call ('return os.date(f)'), where Lua's C function would still see the name. A call with no name at all (through
  -- pcall, say) is '?', as it is for Lua.
  local d_getinfo = type(dbg) == 'table' and type(dbg.getinfo) == 'function' and dbg.getinfo
  local function bad_arg(narg, what, own, colon)
    local name, method = own, colon
    -- (level 3: the pcall, then me, then the function that called me; level 4 is what called that)
    local ok, ar = pcall(d_getinfo, 3, 'n')
    if ok and type(ar) == 'table' then
      if ar.name then
        name, method = ar.name, ar.namewhat == 'method'
      else
        local ok2, up = pcall(d_getinfo, 4, 'S')
        if not (ok2 and type(up) == 'table' and up.what == 'tail') then name, method = '?', false end
      end
    end
    if method then
      narg = narg - 1
      if narg == 0 then error('calling \'' .. name .. '\' on bad self (' .. what .. ')', 3) end
    end
    error('bad argument #' .. narg .. ' to \'' .. name .. '\' (' .. what .. ')', 3)
  end
  -- A load reader's pieces, drained in code of its own: the watchdog leaves code under my chunk name running, and a
  -- reader from C (os.date, say) has no Lua frame for it to stop, so an endless one would spin in my code past it.
  -- -> the pieces, or nil when one isn't a string. (type comes in as an argument: this chunk has no globals of mine.)
  sb.drain = real_loadstring([[
    local chunk, type = ...
    local parts, n = {}, 0
    while true do
      local piece = chunk()
      if piece == nil or piece == '' then return parts end
      if type(piece) ~= 'string' then return nil end
      n = n + 1
      parts[n] = piece
    end
  ]], '=load reader')
  local envs = setmetatable({}, { __mode = 'k' })        -- every mod environment I made -> its mod's name
  local full = setmetatable({}, { __mode = 'k' })        -- environments with the game's whole Lua (other boot scripts)

  -- The file handles' methods are one table every handle shares (f.__index hands it out), so a mod could replace
  -- f.write and have my own writes (the crash state, the trace, the settings) run its function. The handles get a
  -- locked copy instead, taken before any mod runs: f:write, f:lines and io.type work as usual, and f.__index is
  -- nil. Done on the first handle I see (io.stdout, else the first file a mod opens).
  local files_locked = false
  local function lock_files(f)
    if files_locked or f == nil then return end
    local mt = getmetatable(f)
    if type(mt) ~= 'table' or type(rawget(mt, '__index')) ~= 'table' then return end
    -- already locked (a second install in the same Lua state): the methods sit behind the proxy, not in it
    if getmetatable(rawget(mt, '__index')) == 'locked' then files_locked = true; return end
    local methods = {}
    for k, v in pairs(rawget(mt, '__index')) do
      if type(k) ~= 'string' or s_sub(k, 1, 2) ~= '__' then methods[k] = v end
    end
    -- (the game's C runtime ends the game on the spot, past any pcall, my watchdog and my crash guard, on a buffer size
    -- it won't take: 'full' and 'line' need 2 to 2^31 - 1 bytes. Lua hands it whatever it's given.)
    local real_setvbuf = methods.setvbuf
    if type(real_setvbuf) == 'function' then
      -- (the errors Lua's own checks would raise are raised here first, in the order it checks and in its words, so they
      -- name the mod's line and the call it made, not mine: the handle, then the mode, read as C reads it, up to its
      -- first zero byte, then the size, whose whole part is what C takes)
      methods.setvbuf = function(...)
        local fh, mode, size = ...
        local kind = io_type(fh)
        if kind == nil then bad_arg(1, 'FILE* expected, got ' .. (select('#', ...) == 0 and 'no value' or type(fh)), 'setvbuf', true) end
        if kind == 'closed file' then error('attempt to use a closed file', 2) end
        local mty = type(mode)
        if mty ~= 'string' and mty ~= 'number' then
          bad_arg(2, 'string expected, got ' .. (select('#', ...) < 2 and 'no value' or mty), 'setvbuf', true)
        end
        local m = s_match(tostring(mode), '^%Z*')
        if m ~= 'no' and m ~= 'full' and m ~= 'line' then bad_arg(2, 'invalid option \'' .. m .. '\'', 'setvbuf', true) end
        if size ~= nil and tonumber(size) == nil then bad_arg(3, 'number expected, got ' .. type(size), 'setvbuf', true) end
        if m ~= 'no' and size ~= nil then
          local n = tonumber(size)
          if not (n >= 2 and n < 2147483648) then
            bad_arg(3, 'the game\'s C runtime takes a buffer size from 2 to 2147483647', 'setvbuf', true)
          end
        end
        return real_setvbuf(fh, mode, size)
      end
    end
    mt.__index = setmetatable({}, { __index = methods, __metatable = 'locked',
      __newindex = function() error('the file methods are off limits to Chef Shared Loader mods', 2) end })
    files_locked = true
  end
  if type(io_) == 'table' then pcall(lock_files, rawget(io_, 'stdout') or rawget(io_, 'stderr')) end
  -- os.date and os.getenv as mods get them. Lua 5.1 hands both straight to the game's C runtime, which checks them and,
  -- on a value it won't take, ends the game on the spot (no error any pcall, my watchdog or my crash guard could catch):
  -- an os.date conversion its strftime doesn't have (%-d, %s, %l, a lone %E or %O or %#: Lua hands it two characters at a
  -- time), a time before 1970 (a negative one, NaN, one too big for the runtime's own number), or an os.getenv name of
  -- 32767 bytes or more. So a conversion has to be one of C89's or C99's (a Microsoft runtime from VS2015 on has them
  -- all, and mods handed them to it before I checked anything, so they stay as they were), else it's an error at the
  -- mod's line; a time outside 0 to the year 3000 gives nil, as the real os.date does for a
  -- date it can't make; and so does a name that long for os.getenv. The errors Lua's own checks would raise are raised
  -- here first, in its order and its words, so they name the mod's line and the function it called, not mine. C reads
  -- a format or a name up to its first zero byte and a time by its whole part, and so do I: anything it takes, I take.
  local real_date, real_getenv = type(os_) == 'table' and os_.date, type(os_) == 'table' and os_.getenv
  local function safe_date(f, t)
    local ft = type(f)
    if ft ~= 'string' and ft ~= 'number' and f ~= nil then bad_arg(1, 'string expected, got ' .. ft, 'date') end
    if t ~= nil then
      local n = tonumber(t)
      if n == nil then bad_arg(2, 'number expected, got ' .. type(t), 'date') end
      if not (n > -1 and n < 32535216000) then return nil end
    end
    -- (%% pairs out first, as the C loop takes them, then every % left must lead a conversion the runtime has)
    if ft == 'string' and s_find((s_gsub(s_match(f, '^%Z*'), '%%%%', '')), '%%[^aAbBcCdDeFgGhHIjmMnprRStTuUVwWxXyYzZ]') then
      bad_arg(1, 'a conversion the game\'s C runtime doesn\'t have', 'date')
    end
    return real_date(f, t)
  end
  local function safe_getenv(...)
    local name = ...
    local nt = type(name)
    if nt ~= 'string' and nt ~= 'number' then
      bad_arg(1, 'string expected, got ' .. (select('#', ...) == 0 and 'no value' or nt), 'getenv')
    end
    if nt == 'string' and #s_match(name, '^%Z*') >= 32767 then return nil end
    return real_getenv(name)
  end

  local function low(p) return s_lower((s_gsub(p, '/', '\\'))) end
  local WDIR = ctx.DIR and ctx.DIR ~= '' and low(ctx.DIR) or nil
  local GDIR = ctx.GAME_DIR and low(ctx.GAME_DIR) or nil
  local ODIR = ctx.OLD_DIR and low(ctx.OLD_DIR) or nil
  -- (sb.old: %LOCALAPPDATA% in any role. With the game's folder not writable it's my folder too, and ODIR goes nil, but
  -- it's still everyone's programs' folder: sb.check holds it to the same rule either way)
  sb.old = ODIR
  if ODIR == WDIR then ODIR = nil end
  -- the roots a mod's path may start with, in the order sb.check tries them: the loader's folder, the game's settings
  -- folder, my old folder, the game's data folder (false for one I don't have)
  sb.roots = { WDIR or false, GDIR or false, ODIR or false, 'data\\' }
  local OWN = s_lower(ctx.FILES or 'chef_loader')

  -- for the log: the player's folders as %APPDATA% / %LOCALAPPDATA%, so a log someone attaches to a bug report
  -- doesn't carry their user name
  local shown = {}
  do
    local ok, a = pcall(os_.getenv, 'APPDATA')
    if ok and type(a) == 'string' and a ~= '' then shown[#shown + 1] = { low(a), '%APPDATA%' } end
    local okl, l = pcall(os_.getenv, 'LOCALAPPDATA')
    if okl and type(l) == 'string' and l ~= '' then shown[#shown + 1] = { low(l), '%LOCALAPPDATA%' } end
  end
  local function show(path)
    if type(path) ~= 'string' then return tostring(path) end
    local p = low(path)
    for _, s in ipairs(shown) do
      if s_sub(p, 1, #s[1]) == s[1] then return s[2] .. s_sub(path, #s[1] + 1) end
    end
    if s_match(p, '^%a:\\users\\') then return '<user folder>' .. s_gsub(s_sub(path, 10), '^[^\\/]*', '') end
    return path
  end
  sb.show = show

  -- May a mod (owner: its name; nil reads as no mod's) open this path in this mode? Returns true, or nil and why.
  function sb.check(path, mode, owner)
    if mode == nil then mode = 'r' end
    if type(path) ~= 'string' or path == '' or #path > 400 or s_find(path, '%z') then return nil, 'not a file path' end
    if type(mode) ~= 'string' or not (s_match(mode, '^[rwa]%+?b?$') or s_match(mode, '^[rwa]b%+$')) then
      return nil, 'not a file mode'
    end
    local p = low(path)
    if s_sub(p, 1, 2) == '\\\\' then return nil, 'network and device paths are off limits' end
    local writes = s_find(mode, '[wa%+]') ~= nil
    -- which root (sb.roots)
    local root, rest
    for _, r in ipairs(sb.roots) do
      if r and s_sub(p, 1, #r) == r and #p > #r then root, rest = r, s_sub(p, #r + 1); break end
    end
    if not root then
      return nil, writes and 'mods write only in the loader\'s folder'
        or 'mods read only the game\'s settings and data folders and the loader\'s folder'
    end
    local names, why = names_of(rest)
    if not names then return nil, why end
    local file = names[#names]
    local ext = s_match(file, '%.(%w+)$')
    if root == sb.old and not (#names == 1 and ext and MOD_EXT[ext]) then
      return nil, 'from the old %LOCALAPPDATA% folder mods read only their own .log .txt .json .csv .dat .ini .marker '
        .. '.fatal files'
    end
    if not writes then
      -- My folder is the game's settings folder, shared by every mod: a read there (or in my old folder) never gets the
      -- loader's own files (the settings, the crash state, the trace), another mod's saved tables or another mod's
      -- log. A mod's own saved tables start chef_data_<its name, as M.data_name writes it>__ (no other mod's can: "__"
      -- only ever stands after the name), and its own logs are the ones it holds this launch (sb.log_mode). Below the
      -- game's folder (crash reports, dumps) a mod reads only the game's own settings, saves\<id>_user_settings.config.
      if root ~= 'data\\' then
        if #names == 1 then
          if s_sub(file, 1, #OWN) == OWN or s_sub(file, 1, 11) == 'chef_loader' then
            return nil, 'the loader\'s own files are off limits'
          end
          if s_sub(file, 1, 10) == 'chef_data_' then
            local mine = type(owner) == 'string' and s_sub(owner, 1, 5) == 'mods/' and #owner > 5 and 'chef_data_'
              .. s_gsub(s_sub(owner, 6), '[^a-z0-9%-]', function(ch) return s_format('_%02x', s_byte(ch)) end) .. '__'
            if not (mine and s_sub(file, 1, #mine) == mine) then
              return nil, 'another mod\'s saved tables are off limits (chef.load_table reads a mod\'s own)'
            end
          end
          if ext == 'log' and not (type(owner) == 'string' and sb.claims[file] == owner) then
            return nil, 'mods read only the logs they write themselves'
          end
        elseif GDIR and s_sub(p, 1, #GDIR) == GDIR
          and not (#names == 2 and names[1] == 'saves' and s_find(file, '_user_settings%.config$')) then
          return nil, 'below the game\'s settings folder mods read only saves\\<id>_user_settings.config'
        end
      end
      return true, root, names, ext
    end
    if root ~= WDIR then return nil, 'mods write only in the loader\'s folder' end
    if #names ~= 1 then return nil, 'mods write only straight into the loader\'s folder, not below it' end
    if not (ext and MOD_EXT[ext]) then
      return nil, 'mods write only .log .txt .json .csv .dat .ini .marker .fatal files'
    end
    if not s_match(file, '^[%w_%-%.]+$') then return nil, 'file names are letters, digits, _ - and .' end
    if s_sub(file, 1, #OWN) == OWN or s_sub(file, 1, 11) == 'chef_loader' or s_sub(file, 1, 10) == 'chef_data_' then
      return nil, 'the loader\'s own files and saved tables are off limits (chef.save_table saves a table)'
    end
    return true, root, names, ext
  end
  -- Whether owner's open takes a log's name: nobody holds it, or it's held with no reader and owner is its one writer
  -- (sb.writer: the first to hold it so). Any other mod writing there ends that for good: the log is shared from then on,
  -- and nobody empties it to read what the others write next.
  function sb.takes(file, owner)
    local who = sb.claims[file]
    if who == nil then return true end
    if who ~= false then return false end
    if sb.writer[file] == owner then return true end
    sb.writer[file] = nil
    return false
  end
  -- How a mod opens a .log (path, file: its name as sb.check gave it) to write: -> the mode to use, and what the open
  -- does once it worked: true makes the log its own for this launch, 'hold' holds it with no reader; nil and why when
  -- it's refused. A log a mod may read back is one that
  -- holds only what it wrote itself: a new file, or one it emptied with 'w', and the first to do either holds the name
  -- (sb.claims). Without that, appending nothing to another mod's log would hand over all of it. So for a log it
  -- doesn't hold: r+ is a read, refused; a and a+ write on as 'a', with no read on the handle and no claim, so a logger's
  -- second launch keeps working. The first of those holds the log for that launch with no reader, or another mod's w or
  -- open_log would empty a live log to read what comes next; its own w still takes the name (sb.takes). w on a log
  -- another mod holds appends instead.
  function sb.log_mode(path, file, mode, owner)
    local who = sb.claims[file]
    if who == owner then return mode, false end
    local how = s_sub(mode, 1, 1)
    if who == nil then
      if how == 'w' then return mode, true end
      local f = real_open(path, 'r')
      if not f then return mode, true end
      f:close()
    end
    if how == 'r' then return nil, 'mods read only the logs they write themselves' end
    if who == false and sb.takes(file, owner) and how == 'w' then return mode, true end
    return s_find(mode, 'b', 1, true) and 'ab' or 'a', who == nil and 'hold'
  end

  local function blocked(name, instead)
    return function() error(name .. ' is off limits to Chef Shared Loader mods' .. (instead or ''), 2) end
  end

  -- what every environment falls back on: the few names I take away or replace, then the game's globals
  local base = {
    dofile = blocked('dofile'), loadfile = blocked('loadfile'), module = blocked('module'),
    collectgarbage = function(opt, arg)
      if opt == nil or opt == 'collect' or opt == 'count' or opt == 'step' then return collectgarbage(opt, arg) end
      return 0
    end,
    -- ffi and jit read as false, never as the game's: the game has neither since 7.2.0, so one in its globals is
    -- another loader's stand-in, which makes memory reads look like they work while they return nothing
    ffi = false, jit = false,
    -- the loaders' own tables in the game's globals (another loader's, or mine) read as false: each mod gets my
    -- look-alikes as its own (services.bind_lookalikes) and the chef table, and another loader's tables hand out
    -- what this space takes away (its open_log writes any path)
    __boot_mod_loader = false, CowboyBingusModLoader = false, HD2ModLoader = false, ModOptionsMenu = false,
    ModBindingsMenu = false, BingusRuntime = false, ChefSharedLoaderHandoff = false,   -- (ChefSharedLoader: read-only, kept)
    -- (a loader that bundles the HD2 Lua Runtime sets these two, in either deploy order, and a mod handle of its gives the
    -- real stingray: a mod's own look-alike HD2Runtime goes on top of this, and nothing reaches the real ones)
    HD2Runtime = false, SharedLoader = false,
    -- (and another loader that keeps its API, its runtime, its game data and its hand-off note in the game's globals:
    -- those are its own mods' and its own reach, past this space. Set before I install or after, they read as false
    -- here; a boot script with full access still sees them)
    MDL3 = false, HD2Data = false, MDL3Handoff = false, MDL = false,
  }
  local string_mt = getmetatable('')
  -- s:find(...) never sees a mod's string copy: the VM reads the one metatable all strings share, whose __index is the
  -- game's string table (a mod's getmetatable('') only shows it string_view, below). Nothing there can tell mods apart, so
  -- the capped five go in front of that table for all the Lua in this state, and every other name still falls through
  -- to the real one. My patterns are far under the cap. No mod holds this table: its only way in is the metatable.
  if type(string_mt) == 'table' and rawget(string_mt, '__index') ~= M.capped then
    setmetatable(M.capped, { __index = rawget(string_mt, '__index') })
    rawset(string_mt, '__index', M.capped)
  end
  -- the engine as mods see it: stingray and the globals without the tables (and calls) that aren't for them. A table
  -- left out reads as false in a mod's globals (nil would fall through to the game's).
  local engine_off = M.engine_off
  local function trimmed(k, t)
    local off = M.CALLS_OFF[k]
    if not off or type(t) ~= 'table' then return t end
    local c = {}
    for f, fn in pairs(t) do if type(f) ~= 'string' or not off(f) then c[f] = fn end end
    -- (an __index that's another table, not the table itself, would hand the calls left out straight back: the copy's
    -- own __index is the copy. One that's the table itself reaches the copy anyway: as_seen, below)
    if type(c.__index) == 'table' and c.__index ~= t then c.__index = c end
    return c
  end
  local S = rawget(G, 'stingray')
  if type(S) == 'table' then
    local view = {}
    for k, v in pairs(S) do
      if not (type(k) == 'string' and engine_off(k)) then view[k] = type(k) == 'string' and trimmed(k, v) or v end
    end
    base.stingray = view
  end
  for k, v in pairs(G) do
    if type(k) == 'string' and s_match(k, '^%u') then
      if engine_off(k) then base[k] = false
      elseif M.CALLS_OFF[k] then base[k] = (type(S) == 'table' and S[k] == v and base.stingray[k]) or trimmed(k, v) end
    end
  end
  local base_mt = { __index = G, __metatable = 'locked' }     -- (its __index narrowed below, once base is filled)
  setmetatable(base, base_mt)
  -- an engine object's metatable whose __index is one of those tables: a mod gets the table as it sees it
  -- (trimmed, or nothing), so the calls left out aren't a method call away
  -- (and so is a table of the real one's own __index that isn't the table itself: an object whose methods are there)
  local as_seen = {}
  for k, v in pairs(G) do
    if type(k) == 'string' and type(v) == 'table' and s_match(k, '^%u') and (engine_off(k) or M.CALLS_OFF[k]) then
      as_seen[v] = base[k]
      local i = rawget(v, '__index')
      if type(i) == 'table' and i ~= v and i ~= G and as_seen[i] == nil then as_seen[i] = base[k] end
    end
  end
  if type(S) == 'table' then
    for k, v in pairs(S) do
      if type(k) == 'string' and type(v) == 'table' and (engine_off(k) or M.CALLS_OFF[k]) then
        as_seen[v] = base.stingray[k] or false
        local i = rawget(v, '__index')
        if type(i) == 'table' and i ~= v and i ~= G and as_seen[i] == nil then as_seen[i] = base.stingray[k] or false end
      end
    end
  end
  -- the engine's names as each mod's environment holds them as its own keys: stingray and every capitalized global,
  -- as the mod sees it (trimmed, or false when off). Mods written for the old loaders find the engine with
  -- rawget(_G, 'stingray') and the like, which never reaches __index. (Game names are never shared by on_global.)
  -- Taken once, here: a later change to a game global (a full-access boot script's) doesn't reach mods.
  local engine_names = {}
  for k in pairs(G) do
    if type(k) == 'string' and s_match(k, '^%u') then engine_names[k] = base[k] end
  end
  if base.stingray ~= nil then engine_names.stingray = base.stingray end
  -- Every engine table (stingray's tables, a capitalized global holding the engine's own functions, and the trimmed
  -- ones above): each mod gets its own copy of each (sb.env), with a copy of its metatable (Vector3 and the like are
  -- called), so what a mod writes into one (a replaced engine function, a field of its own) stays in its copy, never
  -- reaching the game, the loader or another mod. Other capitalized globals (a boot script's tables) aren't copied.
  local is_engine = {}
  local s_dump = string.dump
  local function native_fns(t)                    -- (a table with a C function in it: string.dump refuses those)
    for _, f in pairs(t) do if type(f) == 'function' and not pcall(s_dump, f) then return true end end
    return false
  end
  if type(S) == 'table' then for _, v in pairs(S) do if type(v) == 'table' then is_engine[v] = true end end end
  for _, v in pairs(engine_names) do if type(v) == 'table' and not is_engine[v] and native_fns(v) then is_engine[v] = true end end
  -- (the real stingray reached from an engine table: the mod's own stingray)
  if type(S) == 'table' and base.stingray then as_seen[S] = base.stingray end
  for real, seen in pairs(as_seen) do is_engine[real] = true; if seen then is_engine[seen] = true end end
  if engine_names.stingray then is_engine[engine_names.stingray] = true end
  local raw_mt = type(dbg) == 'table' and type(dbg.getmetatable) == 'function' and dbg.getmetatable or getmetatable
  -- (and every table inside them and their metatables, however deep: a mod's copy holds its own copies of those too.
  -- The game's globals, its libraries and package are never copied (is_engine false): reached from an engine table,
  -- a mod finds its own (its environment, its library copies), or nothing)
  do
    is_engine[G], is_engine[base], is_engine[string_mt or G] = false, false, false
    for _, n in ipairs({ 'string', 'table', 'math', 'coroutine', 'bit', 'os', 'io', 'debug', 'package' }) do
      local lib = rawget(G, n)
      if type(lib) == 'table' then is_engine[lib] = false end
      if n == 'package' and type(lib) == 'table' and type(rawget(lib, 'loaded')) == 'table' then is_engine[lib.loaded] = false end
    end
    -- (another loader's own tables, hidden by name in base, are nothing under any other name too: a lower case global,
    -- a field of a table a mod gets a copy of, or a capitalized global that's the same one. Only a value with an
    -- identity goes this way (a table, a function, a userdata): a plain one there (true, 2, a string) is hidden by its
    -- name alone, or every field and global holding that same value would read false or nothing in every mod)
    for _, k in ipairs({ 'MDL3', 'HD2Data', 'MDL3Handoff', 'MDL' }) do
      local v = rawget(G, k)
      if type(v) == 'table' then is_engine[v] = false
      elseif type(v) == 'function' or type(v) == 'userdata' then as_seen[v] = false
      else v = nil end
      if v ~= nil then for n, e in pairs(engine_names) do if rawequal(e, v) then base[n] = false end end end
    end
    local level = {}
    for t, e in pairs(is_engine) do if e then level[#level + 1] = t end end
    while level[1] do
      local nextl = {}
      for _, t in ipairs(level) do
        for _, v in pairs(t) do
          if type(v) == 'table' and is_engine[v] == nil then is_engine[v] = true; nextl[#nextl + 1] = v end
        end
        local mt = raw_mt(t)
        if type(mt) == 'table' and is_engine[mt] == nil then is_engine[mt] = true; nextl[#nextl + 1] = mt end
      end
      level = nextl
    end
  end
  -- The real functions left out, by identity (a call off in a table mods keep, or any call of a table that's off):
  -- as_seen[fn] = false, so a mod's copy of anything that holds one (another engine table, a metatable, what a function
  -- __index answers: own, in sb.env) has nothing there, and M.OFF_FNS for chef.call. Never one mods also have under a
  -- name that's theirs (a function two tables share stays where it's allowed), and never a metamethod (engine tables
  -- may share one).
  do
    local off, kept = {}, {}
    for _, src in ipairs({ G, S }) do                -- (S may be nil: ipairs stops there)
      if type(src) == 'table' then
        for k, t in pairs(src) do
          -- (a table that's off or trimmed under another name too, an alias, counts by its real name only)
          if type(k) == 'string' and type(t) == 'table' and (src == S or s_match(k, '^%u'))
            and (as_seen[t] == nil or engine_off(k) or M.CALLS_OFF[k]) then
            local whole, rule = engine_off(k), M.CALLS_OFF[k]
            -- (and the methods behind a table __index of its own, as as_seen takes them above)
            local i = rawget(t, '__index')
            for _, part in ipairs({ t, type(i) == 'table' and i ~= t and i ~= G and i or nil }) do
              for f, fn in pairs(part) do
                if type(fn) == 'function' and type(f) == 'string' and s_sub(f, 1, 2) ~= '__' then
                  local why = whole or (rule and rule(f))
                  if why then off[fn] = type(why) == 'string' and why or "the lobby or other players' game"
                  else kept[fn] = true end
                end
              end
            end
          end
        end
      end
    end
    for fn, why in pairs(off) do
      if not kept[fn] then M.OFF_FNS[fn] = why; as_seen[fn] = false end
    end
  end
  -- (the engine's names in base read as false from now on: a mod that sets its stingray or Unit to nil finds nothing
  -- behind it, not the shared tables; each environment holds its own copies as its own keys)
  for k, v in pairs(engine_names) do if is_engine[v] then base[k] = false end end
  -- Lua's own base functions as each mod's own keys too: mods written for the old loaders check
  -- rawget(_G, 'unpack') and the like before hooking anything. Never the game's update, render and shutdown, so a mod
  -- chaining rawget(_G, 'update') never finds (and calls) the game's own.
  local plain = {}
  for _, k in ipairs({ 'assert', 'collectgarbage', 'dofile', 'error', 'gcinfo', 'ipairs', 'loadfile', 'module', 'next',
    'pairs', 'pcall', 'print', 'rawequal', 'rawget', 'rawset', 'select', 'setmetatable', 'tonumber', 'tostring',
    'type', 'unpack', 'xpcall', '_VERSION' }) do
    local v = base[k]                                -- (base's own, else the game's)
    if type(v) == 'function' or type(v) == 'string' then plain[k] = v end
  end
  -- what sb.env makes each mod's own reads as false behind it: a mod that sets one of them to nil finds nothing there,
  -- never the game's own (its io, os, debug, require, loadstring, getfenv / setfenv, _G, or the shared libraries)
  for _, k in ipairs(LIBS) do if rawget(base, k) == nil then rawset(base, k, false) end end
  for _, k in ipairs({ 'os', 'io', 'debug', 'package', 'require', 'load', 'loadstring', 'getfenv', 'setfenv',
    'getmetatable', 'newproxy', 'xpcall', '_G' }) do
    if rawget(base, k) == nil then rawset(base, k, false) end
  end
  -- The game's other lower case globals (whatever its engine adds next to Lua's own), taken once, here: each mod gets
  -- a value as it is and a table as its own copy (sb.env), so nothing a mod writes into one reaches the game or another
  -- mod. From here on a lower case name behind base is nothing: the game's callbacks (init, update, render, shutdown:
  -- mine) and whatever is set later (a boot script's) aren't reached. Capitalized names still read the game's.
  local CALLBACKS = { init = true, update = true, render = true, shutdown = true }
  local extra = {}
  for k, v in pairs(G) do
    if type(k) == 'string' and not s_match(k, '^%u') and not CALLBACKS[k] and rawget(base, k) == nil and plain[k] == nil then
      plain[k] = v
      local n = 0
      if type(v) == 'table' then
        -- (what a mod's copy holds: the entries of every table reached from it and their metatables, counted up to
        -- 10,000; the game's globals, the libraries and the engine's tables aren't copied with it, so not counted)
        local seen, todo = { [v] = true }, { v }
        local function reach(x)
          if type(x) == 'table' and not seen[x] and is_engine[x] == nil and as_seen[x] == nil and x ~= string_mt then
            seen[x] = true; todo[#todo + 1] = x
          end
        end
        while todo[1] and n < 10000 do
          local t = table.remove(todo)
          reach(raw_mt(t))
          for _, x in pairs(t) do
            n = n + 1
            if n >= 10000 then break end
            reach(x)
          end
        end
      end
      extra[#extra + 1] = k .. (type(v) == 'table' and (' (table, ' .. (n >= 10000 and '10,000+' or n) .. ' entries)') or '')
    end
  end
  if extra[1] and ctx.log then
    table.sort(extra)
    ctx.log('the game\'s other lower case globals, each mod its own: ' .. t_concat(extra, ', '))
  end
  base_mt.__index = function(_, k)
    if type(k) == 'string' then
      local b = s_byte(k, 1)                         -- (a byte test: this runs on every miss past base)
      if not (b and b >= 65 and b <= 90) then return nil end
    end
    return G[k]
  end
  -- sb.on_global(env, key, value): told of each new global a mod sets (the runtime look-alike shares some between its
  -- mods); the assignment itself always happens first
  local env_mt = { __index = base, __metatable = 'locked', __newindex = function(t, k, v)
    rawset(t, k, v)
    local f = sb.on_global
    if f then pcall(f, t, k, v) end
  end }

  -- ---------------------------------------------------------------- what a trusted mod gets beyond that
  -- grants[owner] = { capture = true (chef.capture's pictures, which the loader saves itself: the mod's own
  -- Application still has no save_render_target) }. Set before the mod's environment is made. A grant opens no file:
  -- a trusted mod's io and os are every mod's (no os.remove or os.rename, no write in data\).
  local grants = {}
  function sb.grant(owner, g) if type(owner) == 'string' and type(g) == 'table' then grants[owner] = g end end
  -- is this mod one the loader trusts (granted more)?
  function sb.trusted(owner) return grants[owner] ~= nil end
  -- does its grant carry this flag (capture: chef.capture's pictures)? Being trusted for something else isn't enough.
  function sb.granted(owner, what) local g = grants[owner]; return g ~= nil and g[what] == true end
  -- One mod's environment. owner: its name, for the log.
  -- The engine reads mods may make that have ended the game in some cases, in this mod's own copy of their table:
  -- GameSession.game_object_field_batched answers only for an object that exists (a whole number id), and goes
  -- through the loader's guard (ctx.guard_read: skipped once it crashed a launch for this mod, learned from
  -- otherwise). Without the guard it stays out.
  -- (the game has GameSession only inside stingray, s3d being the same table; a capitalized global of that name, where
  -- there is one, is the same copy)
  function sb.guard_engine(owner, env)
    local st = rawget(env, 'stingray')
    local gs = (type(st) == 'table' and rawget(st, 'GameSession')) or rawget(env, 'GameSession')
    local real = type(gs) == 'table' and rawget(gs, 'game_object_field_batched')
    if type(real) == 'function' then
      local guard = ctx.guard_read
      if type(guard) ~= 'function' then rawset(gs, 'game_object_field_batched', nil)
      else
        local exists = rawget(gs, 'game_object_exists')
        rawset(gs, 'game_object_field_batched', function(session, id, ...)
          if type(id) ~= 'number' or id ~= id or id < 0 or id % 1 ~= 0 then return nil end
          if type(exists) ~= 'function' then return nil end
          local ok, e = pcall(exists, session, id)
          if not ok or e ~= true then return nil end
          return guard(owner, 'GameSession.game_object_field_batched', id, real, session, id, ...)
        end)
      end
    end
    -- While my options menu is open (ctx.menu_open), the keys and mouse buttons are the menu's: this mod's Keyboard
    -- and Mouse reads of them answer nothing pressed (and no keystrokes), so typing a search or picking a row doesn't
    -- fire a mod's hotkey. The axes (the cursor, the mouse's movement) answer as always.
    local quiet = ctx.menu_open
    if type(quiet) ~= 'function' or type(st) ~= 'table' then return end
    for _, dev in ipairs({ 'Keyboard', 'Mouse' }) do
      local t = rawget(st, dev)
      if type(t) == 'table' then
        for name, none in pairs(QUIET_READS) do
          local f = rawget(t, name)
          if type(f) == 'function' and (name ~= 'keystrokes' or dev == 'Keyboard') then
            if name == 'keystrokes' then
              rawset(t, name, function(...) if quiet() then return {} end return f(...) end)
            else
              rawset(t, name, function(...) if quiet() then return none end return f(...) end)
            end
          end
        end
      end
    end
  end
  function sb.env(owner)
    local env = setmetatable({}, env_mt)
    envs[env] = owner
    env._G = env
    for _, n in ipairs(LIBS) do
      local lib = rawget(G, n)
      if type(lib) == 'table' then env[n] = copy(lib) end
    end
    -- (string.dump only makes bytecode, which load and loadstring refuse anyway)
    if env.string then
      env.string.dump = nil
      for k, f in pairs(M.capped) do if env.string[k] then env.string[k] = f end end
    end
    local string_view = { __index = env.string }     -- getmetatable('') gives this, not the game's
    -- this mod's copies of the engine tables (one per table: its Unit and its stingray.Unit are the same copy), and
    -- what the game's own globals and libraries are for it (its environment, its copies)
    local mine, real_by_copy, fwd, later = { [G] = env }, setmetatable({}, { __mode = 'k' }), {}, {}
    for _, n in ipairs(LIBS) do local lib = rawget(G, n); if type(lib) == 'table' then mine[lib] = env[n] end end
    if string_mt then mine[string_mt] = string_view end
    -- own(t): this mod's copy of an engine table; any = true: of any table (a metatable, its __index / __newindex,
    -- an engine object's methods). Every table reached through a copy is copied too (one copy per table, cycles
    -- included: mine is filled before the fields), so nothing reached through a copy is the real one; a real table
    -- trimmed for mods gives its trimmed view (or nothing); the game's globals and libraries give the mod's own (or
    -- nothing). d: how deep; past 200 tables down a chain, a copy is made empty and filled after the outermost call,
    -- so a long chain never runs out of stack.
    local own
    -- (c gets a copy of t's metatable: called as the real one, the real table of the copy called gets its __call, or
    -- the metatable's own __call when the real table's metatable has changed since; one forwarder per metatable, shared
    -- by the tables that share it; a locked metatable gets one too)
    local function own_mt(t, c, d)
      local mt = raw_mt(t)
      if mt == nil then return end
      local m = type(mt) == 'table' and own(mt, true, d + 1) or {}
      if type(mt) ~= 'table' then
        -- (a locked metatable: read as the real one, what it reads copied)
        m.__index = function(_, k) return own(t[k], true) end
      end
      if type(m) == 'table' and not fwd[m] and (type(mt) ~= 'table' or rawget(mt, '__call') ~= nil) then
        local orig = type(mt) == 'table' and rawget(mt, '__call') or nil
        fwd[m] = true
        rawset(m, '__call', function(self, ...)
          local r = real_by_copy[self]
          if r and raw_mt(r) == mt then return r(...) end
          if orig then return orig(self, ...) end
          error('attempt to call a table value', 2)
        end)
      end
      if type(m) == 'table' then setmetatable(c, m) end
    end
    -- (a function __index in a table I copy: called with the real table of a copy, and what it answers goes through own,
    -- so a call left out, or a table that's off, isn't one __index(nil, name) away)
    local function screened(fn)
      return function(s, k) return own((fn(real_by_copy[s] or s, k))) end
    end
    function own(t, any, d)
      if type(t) ~= 'table' then
        if as_seen[t] == false then return nil end   -- (a real function left out, by identity)
        return t
      end
      local c = mine[t]
      if c ~= nil then return c end
      if is_engine[t] == false then return nil end
      if as_seen[t] ~= nil then
        if not as_seen[t] then return nil end
        return own(as_seen[t], true, d)
      end
      if not (any or is_engine[t]) then return t end
      c = {}
      mine[t], real_by_copy[c] = c, t
      if d and d > 200 then later[#later + 1] = t; return c end
      for k, v in pairs(t) do
        if k == '__index' and type(v) == 'function' then c[k] = screened(v) else c[k] = own(v, true, (d or 0) + 1) end
      end
      own_mt(t, c, d or 0)
      if not d then
        -- (the copies left empty down a long chain, filled now, each from the top again)
        while later[1] do
          local q = table.remove(later)
          local cq = mine[q]
          for k, v in pairs(q) do
            if k == '__index' and type(v) == 'function' then cq[k] = screened(v)
            elseif not (k == '__call' and fwd[cq]) then cq[k] = own(v, true, 1) end
          end
          own_mt(q, cq, 0)
        end
      end
      return c
    end
    for k, v in pairs(engine_names) do rawset(env, k, own(v)) end
    sb.guard_engine(owner, env)
    -- the metatables of this mod's own newproxy(true) userdata: its own, handed back as they are. All but __gc: Lua
    -- runs a finalizer with hooks off and no pcall around it, so one that loops freezes the game past the watchdog, one
    -- that raises comes out of some other pcall, and it still runs after the mod stopped. The real metatable stays (a
    -- stand-in per userdata is a leak, and the real one is reachable), with a locked one on it that drops the name.
    local made, np = setmetatable({}, { __mode = 'k' }), G.newproxy
    local gc_said = false
    local function no_gc()
      if not gc_said and ctx.log then
        gc_said = true
        ctx.log(s_format('[%s] a __gc on its newproxy is dropped: a finalizer runs past the hang watchdog',
          tostring(owner)))
      end
    end
    local gc_guard = { __metatable = 'locked', __newindex = function(t, k, v)
      if k == '__gc' then no_gc() else rawset(t, k, v) end
    end }
    if type(np) == 'function' then
      env.newproxy = function(x)
        local u = np(x)
        if x == true then
          local mt = getmetatable(u)
          made[mt] = true
          setmetatable(mt, gc_guard)
        end
        return u
      end
    end
    env.rawset = function(t, k, v)
      if k == '__gc' and made[t] then no_gc(); return t end
      return rawset(t, k, v)
    end
    local seen_mt = setmetatable({}, { __mode = 'k' }) -- an engine metatable -> this mod's copy of it
    local asked_native = false                       -- this mod's first require('ffi'/'jit') is logged
    env.getmetatable = function(o)
      local mt = getmetatable(o)
      if mt ~= nil and mt == string_mt then return string_view end
      if type(o) == 'userdata' and io_type(o) then return nil end   -- file handles: their methods are shared
      -- an engine object's metatable (any userdata's, or one whose __index is an engine table): a copy, its __index
      -- this mod's copy of the engine table (trimmed, or nothing), so the calls left out aren't a method call away and
      -- nothing written there reaches the real one
      local idx = type(mt) == 'table' and rawget(mt, '__index')
      if type(mt) == 'table' and not made[mt] and (type(o) == 'userdata' or (idx and (as_seen[idx] ~= nil or is_engine[idx]))) then
        local c = seen_mt[mt]                        -- one copy per metatable (objects of a kind share it)
        if not c then
          if idx and as_seen[idx] ~= nil then
            c = {}
            seen_mt[mt] = c
            for k, v in pairs(mt) do if k ~= '__index' then c[k] = own(v, true) end end
            c.__index = own(as_seen[idx]) or nil
          else
            c = own(mt, true)                        -- (its __index / __newindex, and mt.__index = mt, copied with it)
            seen_mt[mt] = c
          end
        end
        return c
      end
      return mt
    end
    local os_c = {}
    if type(os_) == 'table' then for _, k in ipairs(OS_KEEP) do os_c[k] = os_[k] end end
    if type(real_date) == 'function' then os_c.date = safe_date end
    if type(real_getenv) == 'function' then os_c.getenv = safe_getenv end
    env.os = os_c
    -- package.loaded: the mod's own entries, and behind them (read only) the other addons' modules, from the loader
    -- (sb.module_of: a module, true while it starts or when it returned nothing, nil when it isn't running), so an
    -- "is that mod installed?" check and require('mods/<author>/<name>') find a running mod
    local loaded = setmetatable({}, { __metatable = 'locked', __index = function(_, name)
      local f = sb.module_of
      if type(f) ~= 'function' or type(name) ~= 'string' then return nil end
      local ok, v = pcall(f, name)
      if ok then return v end
    end })
    env.package = { loaded = loaded, preload = {}, path = '', cpath = '' }

    -- files: through my check, and the first denials of each mod go to the log
    local said = 0
    local function deny(what, path, mode, why)
      sb.denied = sb.denied + 1
      -- (a read of ..\something is a mod looking for a folder relative to where the game runs, as it tries the next
      -- spelling: refused, but not worth a log line)
      if what == 'open' and type(path) == 'string' and s_match(low(path), '^%.%.\\')
        and (mode == nil or not s_find(tostring(mode), '[wa%+]')) then return nil, why end
      said = said + 1
      if said <= 10 and ctx.log then
        ctx.log(s_format('blocked: %s tried to %s %s (%s): %s', owner, what, show(path), tostring(mode), why))
      end
      return nil, why
    end
    -- A mod's own file straight in %LOCALAPPDATA% (where mods for other loaders keep their logs and settings): kept in
    -- my folder instead, under the same name, said once per mod. A read finds it there, else in %LOCALAPPDATA% (the
    -- fallback below), so settings saved before carry over.
    local moved = false
    -- (the path to open, and the file's name when it's one moved to my folder)
    local function redirect(path)
      if not (ODIR and ctx.DIR and type(path) == 'string') then return path end
      local p = low(path)
      if s_sub(p, 1, #ODIR) ~= ODIR then return path end
      local name = s_sub(path, #ODIR + 1)
      local ext = s_match(s_lower(name), '%.(%w+)$')
      if name == '' or s_find(name, '[\\/]') or not (ext and MOD_EXT[ext]) then return path end
      return ctx.DIR .. name, name
    end
    -- (said once per mod, when the first such file passes my check)
    local function said_moved(name)
      if name and not moved and ctx.log then
        moved = true
        ctx.log(s_format('[%s] its files in %%LOCALAPPDATA%% are kept in my folder instead (%s first)', owner, name))
      end
    end
    local io_c = {
      open = function(path, mode)
        local asked, moved_name = path, nil
        path, moved_name = redirect(path)
        local ok, root, names, ext = sb.check(path, mode, owner)
        if ok then said_moved(moved_name) end
        if not ok then return deny('open', asked, mode, root) end
        if not real_open then return nil, 'no io' end
        -- (a log it writes: sb.log_mode says how, and whether it may read it back)
        local how, claim = mode, false
        if ext == 'log' and mode and s_find(mode, '[wa%+]') and type(owner) == 'string' then
          how, claim = sb.log_mode(path, names[1], mode, owner)
          if not how then return deny('open', asked, mode, claim) end
        end
        local f, err, code = real_open(path, how or 'r')
        if f and claim == 'hold' then sb.claims[names[1]], sb.writer[names[1]] = false, owner
        elseif f and claim then sb.claims[names[1]] = owner end
        if f and not files_locked then lock_files(f) end
        -- a mod's own file read from the loader's folder that isn't there yet comes from the old folder
        -- (%LOCALAPPDATA%) if it's there: a mod's saved settings carry over,
        -- and its next write lands in the new place
        if not f and root == WDIR and ODIR and ctx.OLD_DIR and type(names) == 'table' and #names == 1 and ext
          and MOD_EXT[ext] and (mode == nil or mode == 'r' or mode == 'rb') then
          local g = real_open(ctx.OLD_DIR .. names[1], mode or 'r')
          if g then lock_files(g); return g end
        end
        return f, err, code
      end,
      -- (no path is refused like any other that isn't a file: io.lines() would read the game's console input, a C read
      -- the hang watchdog can't stop)
      lines = function(path)
        local asked, moved_name = path, nil
        path, moved_name = redirect(path)
        if moved_name then
          -- (not in my folder yet: read where it was; only a path my check passes is ever opened)
          local f = sb.check(path, 'r', owner) and real_open and real_open(path, 'r')
          if f then f:close(); said_moved(moved_name) else path = asked end
        end
        local ok, root, names, ext = sb.check(path, 'r', owner)
        if not ok then deny('read', path, 'r', root); error(root, 2) end
        -- (a mod's own file not here yet: from the old folder, as io.open has it)
        if root == WDIR and ODIR and ctx.OLD_DIR and real_open and #names == 1 and ext and MOD_EXT[ext] then
          local f = real_open(path, 'r')
          if f then f:close()
          else
            local g = real_open(ctx.OLD_DIR .. names[1], 'r')
            if g then g:close(); path = ctx.OLD_DIR .. names[1] end
          end
        end
        return io_.lines(path)
      end,
      type = io_type,
      close = function(f) if f ~= nil then return f:close() end end,
      write = function(...) return io_.write(...) end,
      popen = blocked('io.popen'), tmpfile = blocked('io.tmpfile'), input = blocked('io.input'),
      output = blocked('io.output'),
    }
    env.io = io_c
    -- code it loads: text only, and it lands in this environment (or one the mod hands load); never under my own chunk
    -- name (sb.chunk: the loader's, whose code the hang watchdog leaves running)
    local NAMED = 'that chunk name is the loader\'s own (off limits to Chef Shared Loader mods)'
    local own_envs = setmetatable({}, { __mode = 'k' })   -- the custom environments this mod set: foreign, below
    sb.set_envs[env] = own_envs
    -- Nor under another mod's: my menu finds the mod a label function belongs to by its chunk name minus the first
    -- character (text_of in services.lua: '@mods/<author>/<name>', and '=' or any other first character reads the
    -- same), runs it under the watchdog as that mod and skips it once that mod is off. So a name whose rest starts
    -- with mods/ or boot: (my owner keys) is this mod's only when the rest is its own name, or its name followed by
    -- a character no mod name goes on with ('/' for a piece of its own, ' (part)', ':part'); anything else (plain
    -- names, '=piece') stays open. Mod names nest (mods/<author>/<name>/<more> is one too), so a piece under its own
    -- name can only stand for a mod under that name in its own author's folder, never someone else's.
    local function named(n)
      if type(n) ~= 'string' then return nil end
      n = s_match(n, '^[^%z]*')                 -- (Lua cuts a chunk name at its first zero byte: I check what it keeps)
      if sb.chunk and n == sb.chunk then return NAMED end
      local tail = s_sub(n, 2)
      if not (s_find(tail, '^mods/') or s_find(tail, '^boot:')) then return nil end
      if type(owner) == 'string' and s_sub(tail, 1, #owner) == owner and not s_find(tail, '^[%w_%-]', #owner + 1) then
        return nil
      end
      return 'that chunk name is another mod\'s (a mod names its code after itself only)'
    end
    env.loadstring = function(s, name)
      if type(s) == 'string' and s_byte(s, 1) == 27 then return nil, 'compiled Lua (bytecode) is off limits' end
      local bad = named(name == nil and s or name)
      if bad then return nil, bad end
      local f, err = real_loadstring(s, name)
      if f then real_setfenv(f, env) end
      return f, err
    end
    env.load = function(chunk, name, mode, e)
      if type(chunk) == 'function' then
        local parts = sb.drain(chunk, type)
        if not parts then return nil, 'reader function must return a string' end
        chunk = t_concat(parts)
      end
      if type(chunk) ~= 'string' then return nil, 'bad argument #1 to \'load\' (string or function expected)' end
      if mode == 'b' then return nil, 'attempt to load a text chunk (mode is \'b\')' end
      if s_byte(chunk, 1) == 27 then return nil, 'compiled Lua (bytecode) is off limits' end
      local bad = named(name == nil and chunk or name)
      if bad then return nil, bad end
      if e ~= nil and type(e) ~= 'table' then return nil, 'bad argument #4 to \'load\' (table expected)' end
      local f, err = real_loadstring(chunk, name)
      if f then
        if e then own_envs[e] = true end
        real_setfenv(f, e or env)
      end
      return f, err
    end
    if overrides.xpcall then env.xpcall = overrides.xpcall end

    -- getfenv/setfenv: a function of the game's, the loader's or another mod's reads as this mod's own environment,
    -- and can't be changed. Levels count one more here (this wrapper is a level of its own). A custom environment is
    -- this mod's only if it set it (own_envs: load and setfenv); the refusals stay first, so naming another mod's
    -- environment there doesn't make it this mod's. Otherwise another mod's custom one, with its __index to that mod's
    -- own environment, would be one getfenv away.
    local function foreign(e)
      return e ~= env and (e == G or full[e] ~= nil or envs[e] ~= nil or not own_envs[e])
    end
    env.getfenv = function(f)
      if f == nil then f = 1 end
      if type(f) == 'number' then
        if f == 0 then return env end
        if f < 0 then error('bad argument #1 to \'getfenv\' (level must be non-negative)', 2) end
        local e
        if f == 1 then
          -- (`return getfenv()` is a real tail call of this wrapper, as it never is of the C function: no level is left
          -- to ask, so it's this mod's own. Through pcall the caller is two levels up, past pcall and me.)
          local ok
          ok, e = pcall(real_getfenv, 3)
          if not ok then return env end
        else
          e = real_getfenv(f + 1)
        end
        if foreign(e) then return env end
        return e
      end
      if type(f) ~= 'function' then error('bad argument #1 to \'getfenv\' (number or function expected)', 2) end
      local e = real_getfenv(f)
      if foreign(e) then return env end
      return e
    end
    env.setfenv = function(f, t)
      if type(t) ~= 'table' then error('bad argument #2 to \'setfenv\' (table expected)', 2) end
      if type(f) == 'number' then
        if f <= 0 then error('setfenv on the whole game is off limits to Chef Shared Loader mods', 2) end
        if foreign(real_getfenv(f + 1)) then error('that function isn\'t this mod\'s (off limits)', 2) end
        own_envs[t] = true
        return real_setfenv(f + 1, t)
      end
      if type(f) ~= 'function' then error('bad argument #1 to \'setfenv\' (number or function expected)', 2) end
      if foreign(real_getfenv(f)) then error('that function isn\'t this mod\'s (off limits)', 2) end
      own_envs[t] = true
      return real_setfenv(f, t)
    end

    -- debug: the traceback and getinfo (without the function itself), nothing that reaches locals or upvalues
    local d = {}
    if type(dbg) == 'table' then
      -- (the C function itself: a wrapper of mine would be its first frame, and a mod's level one off, as a Lua call of a
      -- C function is never a real tail call in 5.1)
      if dbg.traceback then d.traceback = dbg.traceback end
      if dbg.getinfo then
        d.getinfo = function(f, what)
          -- (a leading '>' makes lua_getinfo take a function off the stack top; given a level, that's the option string
          -- itself read as a closure, which crashes past pcall or reads any memory. Given a function, Lua's own debug
          -- library answers 'invalid option' to the same string.)
          if type(what) == 'string' and s_byte(what, 1) == 62 then error('invalid option', 2) end
          if type(f) == 'number' then f = f + 1 end
          local info = (what ~= nil) and dbg.getinfo(f, what) or dbg.getinfo(f)
          if type(info) == 'table' then info.func = nil end
          return info
        end
      end
    end
    env.debug = d

    -- require: the mod's own package.loaded and package.preload first (a mod bundled as modules), then the libraries
    local LOADING = {}
    env.require = function(name)
      local pkg = rawget(env, 'package')
      local loaded = type(pkg) == 'table' and rawget(pkg, 'loaded')
      local preload = type(pkg) == 'table' and rawget(pkg, 'preload')
      if type(name) == 'string' and type(loaded) == 'table' then
        local v = loaded[name]
        if v == LOADING then error('require(\'' .. name .. '\'): a loop (it requires itself)', 2) end
        if v ~= nil then return v end
        local f = type(preload) == 'table' and preload[name]
        if f then
          if type(f) ~= 'function' then error('package.preload[\'' .. name .. '\'] is not a function', 2) end
          loaded[name] = LOADING
          local ok, r = pcall(f, name)
          if not ok then loaded[name] = nil; error(r, 0) end
          if r == nil then r = loaded[name] ~= LOADING and loaded[name] or true end
          loaded[name] = r
          return r
        end
      end
      local lib = REQUIRE_OK[name]
      local own_lib = lib and rawget(env, lib)                -- (its own copy: one it cleared isn't looked for behind it)
      if type(own_lib) == 'table' then return own_lib end
      if name == 'table.new' or name == 'table.clear' then
        local fn = env.table and env.table[s_sub(name, 7)]
        if fn then return fn end
      end
      -- ffi and jit aren't the loader's to give: the game runs plain Lua 5.1 since 7.2.0, so a mod that needs them
      -- (memory access) can't run with any loader. The message says so, instead of reading as a lockdown refusal.
      if name == 'ffi' or name == 'jit' then
        -- logged once even when the mod catches the error: a mod that quietly does without would otherwise look
        -- started and fine while what needs it never works
        if not asked_native and ctx.log then
          asked_native = true
          ctx.log(s_format('%s asked for %s, which the game hasn\'t had since its 7.2.0 update: whatever in it needs %s '
            .. '(game memory reads) won\'t work, with this loader or any other', owner, name, name))
        end
        error('require(\'' .. name .. '\'): the game has no ' .. name .. ' since its 7.2.0 update (plain Lua 5.1), so '
          .. 'a mod that needs it (game memory access) can\'t run with any loader', 2)
      end
      error('require(\'' .. tostring(name) .. '\') is off limits to Chef Shared Loader mods (another mod\'s exports: chef.require)', 2)
    end
    -- (the game's os, io, debug and package reached from an engine table: this mod's own)
    for _, n in ipairs({ 'os', 'io', 'debug', 'package' }) do
      local lib = rawget(G, n)
      if type(lib) == 'table' and type(rawget(env, n)) == 'table' then mine[lib] = rawget(env, n) end
    end
    -- (the base functions this environment doesn't replace above, and the game's other lower case globals: a table as
    -- this mod's own copy)
    for k, v in pairs(plain) do
      if rawget(env, k) == nil then rawset(env, k, own(v, true)) end
    end
    return env
  end

  -- is this table a mod environment of mine? (the loader's own checks)
  function sb.owner_of(t) return envs[t] end
  -- e is a custom environment env's mod set itself, as env.setfenv's foreign has it: no mod's own, and not the game's
  function sb.set_env(env, e)
    local own = sb.set_envs[env]
    return own ~= nil and own[e] == true and not (rawequal(e, G) or full[e] ~= nil or envs[e] ~= nil)
  end
  -- an environment with the game's whole Lua (another mod's boot script): to every loader mod it's someone else's, so
  -- getfenv on one of its functions gives the mod its own environment and setfenv refuses
  function sb.register_full(e, owner) if type(e) == 'table' then full[e] = owner or true end end
  return sb
end

return M
