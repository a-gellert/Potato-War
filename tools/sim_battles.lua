-- tools/sim_battles.lua
-- Headless battle simulation for balancing. The real game runs: main.script's start_game_match,
-- update order and message routing, match_spawner, terrain_grid, physics_sim, weapon_fire, the
-- projectile/napalm/barrel/crate/plane/airship scripts, bot_turn + bot_ai, skills, objectives,
-- world_events and the game_state turn machine. Only the engine, sound, camera and GUI are stubbed.
-- Both sides are played by the bot AI: the player's side at "normal" (average) or "easy" (weak) aim.
-- Run from the project root:
--
--   luajit tools/sim_battles.lua                       full campaign report (slow: one process)
--   sh tools/sim_battles.sh [--n=60]                   the same on 4 processes, about 8 minutes
--   luajit tools/sim_battles.lua --check               the simulation against the rules
--   luajit tools/sim_battles.lua --trace=17 [--seed=5] [--tier=2]   one battle shot by shot
--   ... --shots (hit rate per aim profile)  --tweak="objectives.DEFENSE_DAMAGE=1.6; levels[8].damage=1.5"
--   luajit tools/sim_battles.lua --set=campaign|defense|tiers|quick|daily (quick: the real one-tap config)
--                                [--sectors=3,4] [--tiers=0,1] [--players=normal,easy] [--n=40]
--
-- --shard=i/k runs every k-th battle and prints raw rows; --report file... merges such files.
--
-- Simplifications: the player moves and picks weapons like a bot (no "clumsy"/"coward" traits,
-- it does go for the depot and the boss), thinks 6 s before moving, takes the health card when
-- offered; no revive ad, no hit-stop or camera waits; squads by stage are assumed (STAGES).

package.path = "./?.lua;" .. package.path
require("tools.engine_stubs")

local opt = { n = 40, set = "all", players = "normal,easy" }
local files = {}
for _, a in ipairs(arg) do
	local k, v = a:match("^%-%-([%w%-_]+)=?(.*)$")
	if k then
		opt[k] = (v ~= "" and v) or true
	else
		files[#files + 1] = a
	end
end
opt.n = tonumber(opt.n)

local out = function(...) io.write(string.format(...), "\n") end
print = function() end -- module logs

local FRAME = 1 / 30
local HUMAN_DELAY = 6.0 -- seconds the player looks around before acting
local MAX_FRAMES = 30 * 60 * 20 -- 20 minutes of game time: a battle this long counts as stuck

----------------------------------------------------------------------------------------------
-- Engine
----------------------------------------------------------------------------------------------

local function vec(x, y, z, w)
	return { x = x or 0, y = y or 0, z = z or 0, w = w or 0 }
end
vmath = {
	vector3 = function(x, y, z)
		if type(x) == "table" then return vec(x.x, x.y, x.z) end
		return vec(x, y, z)
	end,
	vector4 = function(x, y, z, w) return vec(x, y, z, w) end,
	quat_rotation_z = function() return vec() end,
}
socket = { gettime = function() return 0 end }

local function noop() end
local function silent(extra)
	return setmetatable(extra or {}, { __index = function() return noop end })
end
sprite, label = silent(), silent()

local queue = {} -- posted messages, delivered after the running update as the engine does
local instances, order = {}, {} -- script game objects by id
local next_id = 0

msg = {
	post = function(url, id, message)
		queue[#queue + 1] = { url, id, message or {} }
	end,
	url = function(u) return u end,
}

local SCRIPTS = {
	["#projectile_factory"] = "main/entities/projectile/projectile.script",
	["#napalm_factory"] = "main/entities/napalm/napalm.script",
	["#barrel_factory"] = "main/entities/barrel/barrel.script",
	["#crate_factory"] = "main/entities/crate/crate.script",
	["#plane_factory"] = "main/entities/plane/plane.script",
	["#airship_factory"] = "main/entities/airship/airship.script",
}
local scripts = {} -- factory url -> { env, defaults }
local current = nil -- the instance whose function is running

local function copy(p) return vec(p.x, p.y, p.z, p.w) end

go = silent({
	-- only main.script's modules call these, always with an id
	get_position = function(id)
		local i = instances[id]
		if not i or i.dead then error("no such object") end
		return copy(i.pos)
	end,
	set_position = noop,
	delete = function(id)
		if instances[id] then instances[id].dead = true end
	end,
})

local function load_script(path, script_go)
	local env = setmetatable({ go = script_go }, { __index = _G })
	local chunk = assert(loadfile(path))
	setfenv(chunk, env)
	chunk()
	return env
end

local script_go = silent({
	property = noop, -- replaced while a script loads
	get_position = function(id) return copy((id and instances[id] or current).pos) end,
	set_position = function(p) current.pos = copy(p) end,
	delete = function(id) (id and instances[id] or current).dead = true end,
	get_id = function() return current.id end,
	get = function() return vec(1, 1, 1) end,
})

local function script_of(factory_url)
	local s = scripts[factory_url]
	if not s then
		local defaults = {}
		script_go.property = function(name, value) defaults[name] = value end
		s = { env = load_script(SCRIPTS[factory_url], script_go), defaults = defaults }
		scripts[factory_url] = s
	end
	return s
end

local function call(inst, fn, ...)
	local f = inst.env[fn]
	if not f then return end
	local prev, prev_url = current, msg.url
	current = inst
	msg.url = function(u) return u or inst.id end
	f(inst.self, ...)
	current, msg.url = prev, prev_url
end

factory = {
	create = function(url, pos, _, props)
		next_id = next_id + 1
		local id = "obj" .. next_id
		if SCRIPTS[url] then
			local s = script_of(url)
			local self = {}
			for k, v in pairs(s.defaults) do self[k] = v end
			for k, v in pairs(props or {}) do self[k] = v end
			local inst = { id = id, env = s.env, self = self, pos = copy(pos) }
			instances[id] = inst
			order[#order + 1] = inst
			call(inst, "init")
		end
		return id
	end,
}

----------------------------------------------------------------------------------------------
-- Game modules
----------------------------------------------------------------------------------------------

package.loaded["lua_modules.camera_controller"] = silent()
package.loaded["lua_modules.battle_camera"] = silent({ is_settled = function() return true end })
package.loaded["lua_modules.player_control"] = silent()
package.loaded["lua_modules.net_battle"] = silent()
package.loaded["lua_modules.debug_probe"] = silent()
package.loaded["lua_modules.match_results"] = silent()

local constants = require("lua_modules.constants")
local terrain_grid = require("lua_modules.terrain_grid")
local game_state = require("lua_modules.game_state")
local player_profile = require("lua_modules.player_profile")
local strategic = require("lua_modules.strategic_campaign")
local territory_map = require("lua_modules.territory_map")
local objectives = require("lua_modules.objectives")
local bot_ai = require("lua_modules.bot_ai")
local bot_turn = require("lua_modules.bot_turn")
local quick_play = require("lua_modules.quick_play")
local daily_challenge = require("lua_modules.daily_challenge")
local weapon_fire = require("lua_modules.weapon_fire")
local physics_sim = require("lua_modules.physics_sim")
local weapons = require("lua_modules.weapons")

local BLUE, RED = constants.TEAM_BLUE, constants.TEAM_RED
local main = load_script("main/main.script", go)

----------------------------------------------------------------------------------------------
-- The player's side
----------------------------------------------------------------------------------------------

-- The simulated person aims the same way whatever the bots' difficulty profiles become: average and
-- weak (same fields as bot_ai SKILLS)
local PLAYERS = {
	player_normal = { angle_err = 4.5, power_err = 0.07, zero_in = 0.6, wind = 0.7, weapons = 3, targets = 2,
		travel = 130, drown = true, skill_use = 0.6 },
	player_easy = { angle_err = 9.0, power_err = 0.13, zero_in = 0.35, wind = 0.0, weapons = 2, targets = 1,
		travel = 70, drown = false, skill_use = 0.3 },
}
local real_profile = bot_ai.skill_profile
bot_ai.skill_profile = function(difficulty, is_pvp)
	return PLAYERS[difficulty] or real_profile(difficulty, is_pvp)
end

local player_skill = "normal"
local mirrored = false -- true: the player is one more bot (first-mover fairness of equal squads)

game_state.is_bot_turn = function() return true end

local real_config = game_state.get_current_config
game_state.get_current_config = function()
	local c = real_config()
	if game_state.active_team == BLUE then
		local view = {}
		for k, v in pairs(c) do view[k] = v end
		view.enemy_skill, view.bot_difficulty = "player_" .. player_skill, "player_" .. player_skill
		return view
	end
	return c
end

-- A person reads the objective: the depot and the boss are what they shoot at
local real_rank = bot_ai.rank_targets
bot_ai.rank_targets = function(bot, enemies, terrain)
	local list = real_rank(bot, enemies, terrain)
	local s = objectives.state
	local goal = bot.team == BLUE and s and (s.depot or s.boss)
	if goal then
		for i, p in ipairs(list) do
			if p == goal then
				table.remove(list, i)
				table.insert(list, 1, p)
				break
			end
		end
	end
	return list
end

local real_bot_update = bot_turn.update
bot_turn.update = function(self, dt)
	if not mirrored and game_state.active_team == BLUE and game_state.state == constants.STATE_TURN_ACTIVE
		and game_state.turn_timer > constants.TURN_DURATION - HUMAN_DELAY then
		return
	end
	real_bot_update(self, dt)
end

-- --shots: how often each side's shots hurt the other one, by aim profile
local shot_stats, shot = {}, nil
local miss_streak = { [1] = 0, [2] = 0 }

local function team_hp(team)
	local sum = 0
	for _, p in ipairs(game_state.potatoes) do
		if p.team == team and p.is_alive then sum = sum + p.hp end
	end
	return sum
end

local function close_shot()
	if not shot then return end
	local s = shot_stats[shot.who]
	if not s then
		s = { shots = 0, hits = 0, damage = 0, streak = 0 }
		shot_stats[shot.who] = s
	end
	local dealt = math.max(0, shot.foe - team_hp(3 - shot.team))
	s.shots, s.damage = s.shots + 1, s.damage + dealt
	if dealt > 0 then
		s.hits, miss_streak[shot.team] = s.hits + 1, 0
	else
		miss_streak[shot.team] = miss_streak[shot.team] + 1
		s.streak = math.max(s.streak, miss_streak[shot.team])
	end
	shot = nil
end

if opt.shots then
	local real_fire = weapon_fire.fire
	weapon_fire.fire = function(self, m)
		close_shot()
		local team = game_state.active_team
		local c = game_state.get_current_config()
		shot = { team = team, who = c.enemy_skill or "normal", foe = team_hp(3 - team) }
		real_fire(self, m)
	end
end

----------------------------------------------------------------------------------------------
-- One battle
----------------------------------------------------------------------------------------------

local function flush()
	local i = 1
	while i <= #queue do
		local url, id, m = queue[i][1], queue[i][2], queue[i][3]
		if url == "/main#main" or url == "." then
			main.on_message(main.self, hash(id), m)
		elseif url == "/terrain#terrain" and id == "carve_crater" then
			terrain_grid.carve_circle(m.x or 0, m.y or 0, m.radius or 30)
		elseif instances[url] and not instances[url].dead then
			call(instances[url], "on_message", hash(id), m)
		end
		i = i + 1
	end
	queue = {}
end

local function frame()
	main.update(main.self, FRAME)
	flush()
	local n = #order -- objects created this frame start on the next one
	for i = 1, n do
		local inst = order[i]
		if not inst.dead then
			call(inst, "update", FRAME)
			flush()
		end
	end
	local live = {}
	for _, inst in ipairs(order) do
		if inst.dead then
			instances[inst.id] = nil
		else
			live[#live + 1] = inst
		end
	end
	order = live
end

local function reset_world()
	queue, instances, order = {}, {}, {}
	main.self = { spawned_potatoes = {}, spawned_barrels = {}, spawned_crates = {}, crate_timer = 35.0,
		current_terrain_preset = "hills", airship_timer = 40.0, active_projectiles = {}, burst_queue = {},
		hitstop = 0, seamless_stage = 0 }
end

-- Runs the battle of `config` to the end. Returns the result row.
local function battle(config, trace)
	reset_world()
	local winner
	game_state.on_game_over = function(w) winner = w end
	game_state.on_turn_changed = nil
	game_state.can_settle = nil
	main.on_message(main.self, "start_battle", config)
	flush()
	if not mirrored then
		for _, p in ipairs(game_state.potatoes) do
			if p.team == BLUE then p.bot_archetype = "player" end
		end
	end
	if game_state.state == constants.STATE_CARD_SELECT then
		local pick = (game_state.current_cards[2].type == "hp") and 2 or 1
		main.on_message(main.self, "select_card", { card_index = pick })
		flush()
	end

	local blue_turns, last_state = 0, nil
	miss_streak[BLUE], miss_streak[RED] = 0, 0
	for _ = 1, MAX_FRAMES do
		frame()
		if game_state.state ~= last_state then
			last_state = game_state.state
			if last_state == constants.STATE_TURN_ACTIVE and game_state.active_team == BLUE then
				blue_turns = blue_turns + 1
			end
		end
		if trace then trace() end
		if winner ~= nil then break end
	end
	close_shot()

	local blue_total, blue_alive = 0, 0
	for _, p in ipairs(game_state.potatoes) do
		if p.team == BLUE then
			blue_total = blue_total + 1
			if p.is_alive and not p.is_dying then blue_alive = blue_alive + 1 end
		end
	end
	local s = objectives.state
	local reason
	if winner == nil then
		reason = "stuck"
	elseif winner == BLUE then
		if s and s.depot and not s.depot.is_alive then reason = "depot"
		elseif s and s.boss and not s.boss.is_alive then reason = "boss"
		elseif s and s.type == objectives.SURVIVE and s.red_turns >= s.rounds then reason = "survived"
		else reason = "wipe" end
	elseif winner == RED then
		reason = (blue_alive > 0 and s and s.type == objectives.TURN_LIMIT) and "timeout" or "wiped"
	else
		reason = "draw"
	end
	return { win = winner == BLUE, turns = blue_turns, reason = reason,
		flawless = winner == BLUE and blue_alive == blue_total }
end

----------------------------------------------------------------------------------------------
-- Player strength (assumed from tools/sim_economy.lua: ~80 % wins, cheapest upgrade first,
-- the third slot and the class promotions bought as soon as the stars allow)
----------------------------------------------------------------------------------------------

local STAGES = {
	s1 = { squad = { "recruit", "recruit" }, rank = 1, meta = { 0, 0, 0 }, weapons = 1, commander = 1 },
	s2 = { squad = { "assault", "recruit", "recruit" }, rank = 2, meta = { 1, 0, 1 }, weapons = 2, commander = 3 },
	s3 = { squad = { "assault", "sapper", "medic" }, rank = 3, meta = { 2, 1, 1 }, weapons = 3, commander = 5 },
	s4 = { squad = { "assault_2", "artillery", "medic", "sapper" }, rank = 4, meta = { 3, 1, 2 }, weapons = 3 },
	-- Campaign+ keeps the squad and the upgrades
	t1 = { squad = { "assault_2", "artillery", "medic", "sapper" }, rank = 5, meta = { 4, 2, 3 }, weapons = 4 },
	t2 = { squad = { "assault_2", "artillery_2", "surgeon", "sniper" }, rank = 6, meta = { 4, 3, 4 }, weapons = 4 },
	t4 = { squad = { "assault_2", "artillery_2", "surgeon", "sniper" }, rank = 8, meta = { 5, 5, 5 }, weapons = 5 },
}

local SECTOR_STAGE = { "s2", "s2", "s1", "s1", "s1", "s2", "s2", "s3", "s2", "s1",
	"s2", "s3", "s3", "s3", "s3", "s3", "s4", "s4" }

local RANK_XP = { 0, 100, 250, 450, 700, 1000, 1400, 1900, 2500, 3200 } -- progression.lua

local function setup_profile(stage, tier, battles_before)
	local st = STAGES[stage]
	local d = player_profile.data
	d.squad = {}
	for i, class_id in ipairs(st.squad) do
		d.squad[i] = { id = i, class_id = class_id, xp = RANK_XP[st.rank] }
	end
	d.meta_upgrades = { max_hp = st.meta[1], starting_weapon = st.meta[2], hp_regen = st.meta[3] }
	d.weapon_levels = {}
	for _, w in ipairs(weapons.PLAYER_LIST) do
		d.weapon_levels[w.id] = st.weapons
	end
	local level = st.commander or 8
	d.commander_xp = 0
	for l = 1, level - 1 do d.commander_xp = d.commander_xp + 120 + 60 * (l - 1) end -- progression.lua
	d.campaign_tier = tier
	d.campaign_stats = { battles_won = battles_before, battles_lost = 0 }
end

local function sector_battle(sector, tier, kind)
	local stage = (tier == 0) and SECTOR_STAGE[sector] or ((tier == 1) and "t1" or ((tier < 4) and "t2" or "t4"))
	-- Counter-attacks come only after the first captures
	if kind == "defense" and stage == "s1" then stage = "s2" end
	-- The first sector battle of a new player has no bonus cards
	setup_profile(stage, tier, (stage == "s1") and 0 or 1)
	strategic.active_battle_sector_id = sector
	strategic.active_battle_type = kind
	return battle(strategic.build_battle_config(territory_map.get_sector(sector), kind))
end

-- One-tap battle as the menu starts it (quick_play.build_config: the player's own squad with a bonus
-- weapon per fighter, as many bots). Tiers 1-2 are met with the two starting recruits, tier 3 with
-- three fighters, tier 4 with a promoted squad.
local QUICK_STAGE = { "s1", "s1", "s2", "s3" }

local function quick_battle(index, tier)
	setup_profile(QUICK_STAGE[index] or "s3", 0, 1)
	player_profile.data.quick = { rating = tier.from }
	strategic.clear_active_battle()
	return battle(quick_play.build_config())
end

----------------------------------------------------------------------------------------------
-- Job list: every row is (set, key, player)
----------------------------------------------------------------------------------------------

local function numbers(s, default)
	if not s then return default end
	local list = {}
	for v in s:gmatch("%d+") do list[#list + 1] = tonumber(v) end
	return list
end

local ALL_SECTORS = {}
for i = 1, 18 do ALL_SECTORS[i] = i end

local function jobs()
	local list = {}
	local players = {}
	for p in opt.players:gmatch("%a+") do players[#players + 1] = p end
	local function add(set, key, player, run, n)
		list[#list + 1] = { set = set, key = key, player = player, run = run, n = n or opt.n }
	end
	local function want(set) return opt.set == "all" or opt.set == set end

	if want("campaign") then
		for _, id in ipairs(numbers(opt.sectors, ALL_SECTORS)) do
			for _, player in ipairs(players) do
				add("campaign", string.format("%02d", id), player, function() return sector_battle(id, 0, "assault") end)
			end
		end
	end
	if want("defense") then
		for _, id in ipairs(numbers(opt.sectors, { 1, 2, 3, 5, 6, 7, 10, 13, 17 })) do
			add("defense", string.format("%02d", id), "normal", function() return sector_battle(id, 0, "defense") end)
		end
	end
	if want("tiers") then
		for _, tier in ipairs(numbers(opt.tiers, { 1, 2, 4 })) do
			for _, id in ipairs(numbers(opt.sectors, ALL_SECTORS)) do
				add("tiers", string.format("t%d-%02d", tier, id), "normal",
					function() return sector_battle(id, tier, "assault") end, math.ceil(opt.n / 2))
			end
		end
	end
	if want("quick") then
		for i, t in ipairs(quick_play.TIERS) do
			for _, player in ipairs(players) do
				add("quick", i .. "-" .. t.id, player, function()
					return quick_battle(i, t)
				end)
			end
		end
	end
	if want("daily") then
		for _, mod in ipairs(daily_challenge.MODIFIERS) do
			add("daily", mod, "bot", function(i)
				setup_profile("s1", 0, 1)
				strategic.clear_active_battle()
				-- consecutive days with this modifier: squads, arenas and biomes vary
				local first
				for day = 20000, 20010 do
					if daily_challenge.info(day).modifier == mod then first = day break end
				end
				local config = daily_challenge.build_config(first + i * #daily_challenge.MODIFIERS)
				config.daily_seed = config.daily_seed + i
				return battle(config)
			end, opt.n * 2)
		end
	end
	return list
end

local function seed_of(job)
	local h = 0
	for c in (job.set .. job.key .. job.player):gmatch(".") do
		h = (h * 31 + c:byte()) % 100003
	end
	return h * 1000
end

----------------------------------------------------------------------------------------------
-- Report
----------------------------------------------------------------------------------------------

local REASONS = { "wipe", "survived", "depot", "boss", "timeout", "wiped", "draw", "stuck" }

local function add_row(tot, key, r)
	local t = tot[key]
	if not t then
		t = { n = 0, win = 0, turns = {}, flawless = 0, reasons = {} }
		tot[key] = t
		tot[#tot + 1] = key
	end
	t.n = t.n + 1
	t.win = t.win + (r.win and 1 or 0)
	t.turns[#t.turns + 1] = r.turns
	t.flawless = t.flawless + (r.flawless and 1 or 0)
	t.reasons[r.reason] = (t.reasons[r.reason] or 0) + 1
end

local function report(tot)
	table.sort(tot)
	out("%-30s %4s %5s %6s %6s %9s  %s", "set key player", "n", "win%", "turns", "median", "flawless%", "how it ended, %")
	for _, key in ipairs(tot) do
		local t = tot[key]
		local parts = {}
		for _, k in ipairs(REASONS) do
			if t.reasons[k] then
				parts[#parts + 1] = k .. " " .. math.floor(t.reasons[k] * 100 / t.n + 0.5)
			end
		end
		table.sort(t.turns)
		local sum = 0
		for _, v in ipairs(t.turns) do sum = sum + v end
		out("%-30s %4d %5.0f %6.1f %6d %9.0f  %s", key, t.n, t.win * 100 / t.n, sum / t.n, t.turns[math.floor((t.n + 1) / 2)],
			t.flawless * 100 / t.n, table.concat(parts, ", "))
	end
end

----------------------------------------------------------------------------------------------
-- Checks against the rules
----------------------------------------------------------------------------------------------

-- --trace=<sector> [--tier=] [--players=]: one battle shot by shot
local function trace_battle(id)
	local real_fire = weapon_fire.fire
	local function hp()
		local list = {}
		for _, p in ipairs(game_state.potatoes) do
			list[#list + 1] = string.format("%s%s:%d%s", p.team == BLUE and "B" or "R", p.is_depot and "d" or "", math.floor(p.is_alive and p.hp or 0),
				(opt.pos and p.is_alive) and string.format("(%d,%d)", p.pos.x, p.pos.y) or "")
		end
		return table.concat(list, " ")
	end
	weapon_fire.fire = function(self, m)
		local p = game_state.active_potato
		out("%-4s %-10s %-12s wind %4d | %s", p.team == BLUE and "blue" or "red", p.class_id, m.weapon_id,
			game_state.wind_vector.x, hp())
		real_fire(self, m)
	end
	player_skill = opt.players:match("%a+")
	math.randomseed(tonumber(opt.seed) or 1)
	local r = sector_battle(id, tonumber(opt.tier) or 0, "assault")
	out("%s | %s after %d player turns", hp(), r.reason, r.turns)
end

local function check()
	local failures = 0
	local function expect(cond, what, got)
		out("%s %s (%s)", cond and "ok  " or "FAIL", what, tostring(got))
		if not cond then failures = failures + 1 end
	end

	-- A grenade thrown straight into an enemy: 30 damage at weapon level 1, 35 at level 3 (+8 % a level)
	for _, case in ipairs({ { 1, 30 }, { 3, 35 } }) do
		math.randomseed(1)
		setup_profile("s1", 0, 0)
		player_profile.data.weapon_levels.grenade = case[1]
		reset_world()
		game_state.on_turn_changed, game_state.can_settle = nil, nil
		strategic.active_battle_sector_id, strategic.active_battle_type = 5, "assault"
		main.on_message(main.self, "start_battle", strategic.build_battle_config(territory_map.get_sector(5), "assault"))
		flush()
		local a, b = game_state.potatoes[1], game_state.potatoes[#game_state.potatoes]
		terrain_grid.carve_circle(a.pos.x + 40, a.pos.y + 30, 50) -- clear air between them
		b.pos.x, b.pos.y = a.pos.x + 70, a.pos.y
		local before = b.hp
		game_state.state, game_state.active_potato, game_state.active_team = constants.STATE_TURN_ACTIVE, a, BLUE
		weapon_fire.fire(main.self, { weapon_id = "grenade", owner_id = a.id, origin_x = a.pos.x, origin_y = a.pos.y,
			vel_x = 600, vel_y = 0 })
		for _ = 1, 10 do
			flush()
			for _, inst in ipairs(order) do
				if not inst.dead then call(inst, "update", FRAME) end
			end
		end
		flush()
		expect(before - b.hp == case[2], "direct grenade hit, weapon level " .. case[1], before - b.hp)
	end

	-- The bot solver and the real shell must land on the same spot (one spawn point, one arc)
	do
		math.randomseed(4)
		setup_profile("s1", 0, 0)
		reset_world()
		strategic.active_battle_sector_id, strategic.active_battle_type = 3, "assault"
		main.on_message(main.self, "start_battle", strategic.build_battle_config(territory_map.get_sector(3), "assault"))
		flush()
		local a = game_state.potatoes[1]
		local w = weapons.get("bazooka")
		local ox, oy = a.pos.x, a.pos.y + 8
		local vx, vy = (a.pos.x < 960) and 220 or -220, 320 -- towards the middle of the map
		local wind = { x = 0, y = 0 }
		game_state.wind_vector = wind
		local ix, iy = physics_sim.simulate_shot(ox, oy, vx, vy, w, terrain_grid, game_state.potatoes, a.id, wind)
		game_state.state, game_state.active_potato, game_state.active_team = constants.STATE_TURN_ACTIVE, a, BLUE
		weapon_fire.fire(main.self, { weapon_id = "bazooka", owner_id = a.id, origin_x = ox, origin_y = oy, vel_x = vx, vel_y = vy })
		local hit
		for _ = 1, 400 do
			for _, q in ipairs(queue) do
				if q[2] == "spawn_explosion" then hit = hit or q[3] end
			end
			if hit then break end
			flush()
			for _, inst in ipairs(order) do
				if not inst.dead then call(inst, "update", FRAME) end
			end
		end
		expect(hit and math.abs(hit.x - ix) < 4 and math.abs(hit.y - iy) < 4, "bot solver and real shell agree",
			hit and string.format("%.0f,%.0f vs %.0f,%.0f", hit.x, hit.y, ix, iy) or "no explosion")
		for _, inst in ipairs(order) do inst.dead = true end
	end

	-- Survive sector (assault on 10): an attacker who never fires wins on the 5th enemy turn
	-- Turn limit (assault on 7): the battle is lost once the limit of player turns is spent
	for _, case in ipairs({ { 10, "survived" }, { 7, "timeout" } }) do
		math.randomseed(2)
		local fire, apply = weapon_fire.fire, bot_ai.wants_skill
		weapon_fire.fire = function() game_state.on_action_fired() end -- every shot is a dud
		bot_ai.wants_skill = function() return false end
		local r = sector_battle(case[1], 0, "assault")
		local limit = objectives.state.limit or objectives.state.rounds
		weapon_fire.fire, bot_ai.wants_skill = fire, apply
		expect(r.reason == case[2], "sector " .. case[1] .. " with dud shots ends as " .. case[2], r.reason)
		expect(r.turns == limit, "  after that many player turns (" .. limit .. ")", r.turns)
	end

	-- A real battle ends and both sides shoot
	math.randomseed(3)
	local r = sector_battle(3, 0, "assault")
	expect(r.reason ~= "stuck" and r.turns > 0, "sector 3 battle ends", r.reason .. " in " .. r.turns .. " turns")
	os.exit(failures == 0 and 0 or 1)
end

-- --tweak="objectives.DEFENSE_DAMAGE=1.6; levels[8].damage=1.5": try numbers without editing files
if opt.tweak then
	local chunk = assert(loadstring(opt.tweak))
	setfenv(chunk, setmetatable({ objectives = objectives, levels = require("lua_modules.level_config").LEVELS,
		tiers = require("lua_modules.campaign_tiers"), bot_ai = bot_ai, quick = quick_play,
		overtime = require("lua_modules.overtime") }, { __index = _G }))
	chunk()
end

----------------------------------------------------------------------------------------------
-- Main
----------------------------------------------------------------------------------------------

if opt.check then
	check()
elseif opt.trace then
	trace_battle(tonumber(opt.trace))
elseif opt.report then
	local tot = {}
	for _, path in ipairs(files) do
		for line in io.lines(path) do
			local key, win, turns, flawless, reason = line:match("^(.-)\t(%d)\t(%d+)\t(%d)\t(%a+)$")
			if key then
				add_row(tot, key, { win = win == "1", turns = tonumber(turns), flawless = flawless == "1", reason = reason })
			end
		end
	end
	report(tot)
else
	local shard, shards = 1, 1
	if opt.shard then
		shard, shards = opt.shard:match("(%d+)/(%d+)")
		shard, shards = tonumber(shard), tonumber(shards)
	end
	local tot, count = {}, 0
	for _, job in ipairs(jobs()) do
		player_skill = (job.player == "bot") and "normal" or job.player
		mirrored = job.player == "bot"
		for i = 1, job.n do
			count = count + 1
			if count % shards == shard - 1 then
				-- same seed for the same battle before and after a change of numbers, whatever
				-- else is in the run
				math.randomseed(seed_of(job) + i)
				local ok, r = pcall(job.run, i)
				if not ok then
					io.stderr:write(job.set, " ", job.key, ": ", tostring(r), "\n")
					os.exit(1)
				end
				local key = string.format("%s %s %s", job.set, job.key, job.player)
				if opt.shard then
					out("%s\t%d\t%d\t%d\t%s", key, r.win and 1 or 0, r.turns, r.flawless and 1 or 0, r.reason)
					io.flush()
				else
					add_row(tot, key, r)
				end
			end
		end
	end
	if not opt.shard then
		report(tot)
		for who, s in pairs(shot_stats) do
			out("shots %-14s %6d  hit %3.0f%%  damage per shot %5.1f  longest miss streak %d", who, s.shots,
				s.hits * 100 / s.shots, s.damage / s.shots, s.streak)
		end
	end
end
