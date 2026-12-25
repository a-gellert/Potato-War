-- tools/test_objectives.lua
-- Unit test of lua_modules/objectives.lua and lua_modules/cards.lua outside Defold, driven through
-- the real game_state.next_turn win check and strategic_campaign.resolve_battle. Engine calls,
-- sound, SDK, profile and terrain are stubbed. Run from the project root with LuaJIT (or Lua 5.1):
--
--   luajit tools/test_objectives.lua
--
-- Exit code 1 on a failed check.

package.path = "./?.lua;" .. package.path

-- ---------- stubs ----------
local function vec(x, y, z, w)
	return setmetatable({ x = x or 0, y = y or 0, z = z or 0, w = w or 0 }, nil)
end
vmath = {
	vector3 = function(x, y, z)
		if type(x) == "table" then return vec(x.x, x.y, x.z) end
		return vec(x, y, z)
	end,
	vector4 = vec,
}
hash = function(s) return "#" .. s end
socket = { gettime = function() return 0 end }
sys = {
	get_engine_info = function() return { is_debug = false } end,
	get_config_int = function(_, d) return d end,
	get_sys_info = function() return { language = "en", device_language = "en", system_name = "test" } end,
}

local posted, scaled, moved = {}, {}, {}
msg = { post = function(url, id, m) posted[#posted + 1] = { url = url, id = id, m = m } end }
go = {
	set_scale = function(s, url) scaled[url] = s end,
	set_position = function(p, url) moved[url] = p end,
}
factory = { create = function(url) return url .. ":object" end }

local silent = setmetatable({}, { __index = function() return function() end end })
package.loaded["lua_modules.sound_manager"] = silent
package.loaded["main.sdk"] = silent
package.loaded["lua_modules.meta_progression"] = setmetatable({ get_max_hp_bonus = function() return 0 end }, getmetatable(silent))
package.loaded["lua_modules.terrain_grid"] = { get_smooth_ground_y = function() return 200 end, is_solid = function() return false end }

local profile = { data = {}, stats = { battles_won = 1, battles_lost = 0 }, squad = { { class_id = "recruit" }, { class_id = "recruit" } } }
function profile.get_campaign_stats() return profile.stats end
function profile.get_squad() return profile.squad end
function profile.get_points() return 0 end
function profile.get_campaign_turn() return 1 end
function profile.set_campaign_map(map) profile.data.campaign_map = map end
setmetatable(profile, { __index = function() return function() end end })
package.loaded["lua_modules.player_profile"] = profile

local _print = print
print = function() end -- silence the module logs

local constants = require("lua_modules.constants")
local objectives = require("lua_modules.objectives")
local game_state = require("lua_modules.game_state")
local cards = require("lua_modules.cards")
local weapons = require("lua_modules.weapons")
local level_config = require("lua_modules.level_config")
local territory_map = require("lua_modules.territory_map")
local strategic_campaign = require("lua_modules.strategic_campaign")

local BLUE, RED = constants.TEAM_BLUE, constants.TEAM_RED

-- ---------- tiny runner ----------
local failures, checks = 0, 0
local function check(cond, what)
	checks = checks + 1
	if not cond then
		failures = failures + 1
		_print("FAIL: " .. what)
	end
end
local function case(name, fn)
	posted, scaled, moved = {}, {}, {}
	objectives.reset()
	local ok, err = pcall(fn)
	if not ok then
		failures = failures + 1
		_print("FAIL: " .. name .. ": " .. tostring(err))
	end
end

-- ---------- helpers ----------
local function potato(id, team, x, hp)
	return { id = id, team = team, pos = vmath.vector3(x, 250, 0.1), vel = vmath.vector3(0, 0, 0), hp = hp, max_hp = hp,
		is_alive = true, is_grounded = true, statuses = {}, url = "p" .. id }
end

local function sector_cfg(sector, battle_type)
	return strategic_campaign.build_battle_config(territory_map.get_sector(sector), battle_type or "assault")
end

-- A sector battle up to the first turn: 2 blue potatoes against the roster objectives.setup returns
local result
local function battle(sector, battle_type)
	local cfg = sector_cfg(sector, battle_type)
	game_state.net = nil
	game_state.on_game_over = function(winner) result = winner end
	result = nil
	game_state.start_battle(cfg)
	local spawn = objectives.setup(cfg)
	local self = { spawned_potatoes = {}, spawned_barrels = {} }
	local list = { potato(1, BLUE, 300, 100), potato(2, BLUE, 420, 100) }
	for i = 1, spawn.red_count do
		list[#list + 1] = potato(2 + i, RED, 900 + 120 * i, spawn.enemy_hp[i])
	end
	game_state.potatoes = list
	objectives.after_spawn(self, game_state.potatoes, nil, require("lua_modules.match_spawner").spawn_potato)
	game_state.state = constants.STATE_TURN_ACTIVE
	game_state.active_team = BLUE
	game_state.active_potato = list[1]
	return spawn, self
end

local function die(p)
	p.hp, p.is_alive, p.is_dying = 0, false, false
end

local function kill(team)
	for _, p in ipairs(game_state.potatoes) do
		if p.team == team and not p.is_depot then die(p) end
	end
end

-- Ends the running turn the way the settling step does
local function turn()
	if game_state.state ~= constants.STATE_GAME_OVER then
		game_state.state = constants.STATE_SETTLING
		game_state.next_turn()
	end
end

local function turns(n)
	for _ = 1, n do turn() end
end

local function reds()
	local out = {}
	for _, p in ipairs(game_state.potatoes) do
		if p.team == RED then out[#out + 1] = p end
	end
	return out
end

-- ---------- level data ----------
case("spread over the map", function()
	local secs = territory_map.get_sectors()
	local counts = {}
	for id, s in pairs(secs) do
		local t = objectives.type_of(id, "assault")
		counts[t] = (counts[t] or 0) + 1
		for _, n in ipairs(s.neighbors) do
			-- 3 and 5 are the two opening sectors and both stay plain
			if not ((id == 3 and n == 5) or (id == 5 and n == 3)) then
				check(t ~= objectives.type_of(n, "assault"), "sectors " .. id .. " and " .. n .. " share " .. t)
			end
		end
		check(objectives.type_of(id, "defense") == "survive", "defence of " .. id .. " is survive")
	end
	check(objectives.type_of(3) == "eliminate" and objectives.type_of(5) == "eliminate", "first targets eliminate")
	for _, id in ipairs({ 4, 9, 13, 18 }) do
		check(objectives.type_of(id) == "boss", "region final " .. id .. " is a boss")
	end
	for _, t in ipairs({ "eliminate", "survive", "turn_limit", "destroy", "boss" }) do
		check((counts[t] or 0) >= 3, "type used at least 3 times: " .. t)
	end
	check(#level_config.LEVELS == 18, "18 levels")
end)

case("no objective outside sector battles", function()
	local quick = { opponent_type = "bot", red_count = 3 }
	check(objectives.setup(quick) == quick and objectives.state == nil, "quick battle untouched")
	objectives.setup({ sector_id = 4, is_net = true })
	check(objectives.state == nil, "net duel untouched")
	check(objectives.judge(1, 1) == nil, "goes on")
	check(objectives.judge(1, 0) == BLUE and objectives.judge(0, 1) == RED and objectives.judge(0, 0) == 0, "plain rules")
	check(objectives.damage_mult({ is_boss = true }) == 1 and objectives.info({}) == nil, "no extras")
end)

-- ---------- eliminate ----------
case("eliminate: win, loss, draw", function()
	battle(3)
	turns(20) -- before the overtime drain
	check(result == nil, "no turn limit")
	kill(RED)
	turn()
	check(result == BLUE, "win by wiping them out")
	battle(3)
	kill(BLUE)
	turn()
	check(result == RED, "loss")
	battle(3)
	kill(BLUE)
	kill(RED)
	turn()
	check(result == 0, "mutual kill is a draw")
end)

-- ---------- survive ----------
case("survive: rounds", function()
	local spawn = battle(8)
	local base = sector_cfg(8).red_count
	check(spawn.red_count == base + 1, "one more enemy")
	check(sector_cfg(8).red_count == base, "the war map config is not changed")
	local n = objectives.state.rounds
	turns(2 * n - 1) -- blue moves first: the last enemy turn is still to come
	check(result == nil, "not before the last enemy turn")
	check(objectives.info(game_state.potatoes).counter == "1", "one round left")
	turn()
	check(result == BLUE, "held out")
end)

case("survive: killing everyone, dying, dying on the last turn", function()
	battle(8)
	kill(RED)
	turn()
	check(result == nil and #reds() > 0, "the first wave is not the end")
	kill(RED)
	turn()
	check(result == BLUE, "wiping the reinforcements out also wins")
	battle(8)
	kill(BLUE)
	turn()
	check(result == RED, "wiped out")
	battle(8)
	turns(2 * objectives.state.rounds - 1)
	kill(BLUE)
	turn()
	check(result == RED, "last unit dies on the deciding turn")
	battle(8)
	turns(2 * objectives.state.rounds - 1)
	kill(BLUE)
	kill(RED)
	turn()
	check(result == 0, "everyone dies on the deciding turn")
	battle(8)
	turns(2 * objectives.state.rounds - 1)
	local last = game_state.potatoes[2]
	die(game_state.potatoes[1])
	last.is_dying = true -- still tumbling: not a survivor
	turn()
	check(result == RED, "a dying unit does not count")
end)

case("survive: defence", function()
	local spawn = battle(2, "defense")
	check(objectives.state.type == "survive" and objectives.state.rounds == objectives.DEFENSE_ROUNDS, "defence rounds")
	check(spawn.red_count == 3, "2 attackers + 1")
	local fortified = sector_cfg(2, "defense")
	fortified.defense_level = 3
	objectives.setup(fortified)
	check(objectives.state.rounds == objectives.FORTIFIED_ROUNDS, "fortifications shorten the siege")
	battle(2, "defense")
	turns(2 * objectives.state.rounds)
	check(result == BLUE, "defended")
	check(territory_map.get_sector(2).owner == "blue", "still ours")
end)

case("survive: full enemy force gets tougher instead of bigger", function()
	local cfg = sector_cfg(16)
	cfg.red_count, cfg.enemy_hp = 4, { 100, 100, 100, 100 }
	local out = objectives.setup(cfg)
	check(out.red_count == 4 and out.enemy_hp[4] == 125, "no fifth enemy, +25% HP")
end)

-- ---------- reinforcements ----------
local function standing(team)
	local n = 0
	for _, p in ipairs(game_state.potatoes) do
		if p.team == team and p.is_alive then n = n + 1 end
	end
	return n
end

case("survive: reinforcements arrive halfway, once", function()
	battle(8)
	local before, count = #game_state.potatoes, standing(RED)
	local at = objectives.state.wave.at
	turns(2 * at - 1)
	check(standing(RED) == count, "not before their turn")
	objectives.take_announcement() -- the objective itself
	turn()
	check(standing(RED) == count + objectives.ASSAULT_WAVE, "the wave is in")
	local ids = {}
	for _, p in ipairs(game_state.potatoes) do
		check(not ids[p.id], "unique fighter id " .. p.id)
		ids[p.id] = true
	end
	local new = game_state.potatoes[before + 1]
	check(new.team == RED and new.url and new.hp > 0 and not new.no_turn, "a normal enemy")
	local a = objectives.take_announcement()
	check(a and a.title and a.sub, "announced")
	check(objectives.take_announcement() == nil, "once")
	turns(2)
	check(standing(RED) == count + objectives.ASSAULT_WAVE, "no second wave")
	-- they take turns like the others
	local seen = {}
	for _ = 1, 2 * standing(RED) do
		if game_state.active_team == RED then seen[game_state.active_potato.id] = true end
		turn()
	end
	check(result ~= nil or seen[new.id], "the newcomer gets a turn")
end)

case("survive: an early wipe brings the wave forward, never after the siege", function()
	battle(2, "defense")
	kill(RED)
	turn()
	check(result == nil and standing(RED) == objectives.DEFENSE_WAVE, "the wave replaces the fallen")
	check(game_state.active_team == RED, "and moves next")
	battle(2, "defense")
	objectives.state.red_turns = objectives.state.rounds - 1
	objectives.state.wave.at = objectives.state.rounds + 1
	game_state.active_team = RED
	turn()
	check(result == BLUE and standing(RED) == 3, "held out: nobody else comes")
end)

case("overtime: the drain ends a battle where nobody can hit", function()
	battle(3)
	local overtime = require("lua_modules.overtime")
	turns(2 * overtime.DRAIN_ROUND - 1)
	check(game_state.potatoes[1].hp == 100, "no drain yet")
	turn()
	check(game_state.potatoes[1].hp == 100 - overtime.DRAIN, "first drain")
	turns(20)
	check(result ~= nil, "it ends")
end)

case("enemy damage: sector bonus and Campaign+ do not stack, the player is never raised", function()
	battle(17)
	local bonus = level_config.LEVELS[17].damage
	check(objectives.damage_mult(reds()[1]) == bonus, "sector bonus")
	check(objectives.damage_mult(game_state.potatoes[1]) == 1, "not for the player")
	local tiers = require("lua_modules.campaign_tiers")
	local late = objectives.enemy_damage({ sector_id = 17, campaign_tier = 4 })
	check(late == math.max(bonus, tiers.damage_mult(4, 17)), "the larger of the two")
	check(tiers.damage_mult(4, 3) > tiers.damage_mult(4, 17), "weighted by sector")
	check(tiers.damage_mult(0, 3) == 1, "tier 0 is the hand-made campaign")
end)

-- ---------- turn limit ----------
case("turn limit", function()
	battle(7)
	local n = objectives.state.limit
	check(n >= 5 and n <= 20, "limit in range")
	check(objectives.info(game_state.potatoes).counter == tostring(n), "countdown starts full")
	turns(2 * n - 2) -- n - 1 own turns and n - 1 enemy turns
	check(result == nil and objectives.info(game_state.potatoes).counter == "1", "last turn")
	check(objectives.info(game_state.potatoes).warn, "warns at the end")
	turn()
	check(result == RED, "out of turns")
	check(objectives.defeat_note() ~= nil, "the results say why")

	battle(7)
	turns(2 * objectives.state.limit - 2)
	kill(RED)
	turn()
	check(result == BLUE, "win on the very last turn")

	battle(7)
	turns(2 * objectives.state.limit - 2)
	kill(RED)
	kill(BLUE)
	turn()
	check(result == 0, "mutual kill on the last turn is a draw")

	battle(7)
	kill(BLUE)
	turn()
	check(result == RED and objectives.defeat_note() == nil, "plain wipe has no time-out note")
end)

-- ---------- destroy ----------
case("destroy: the depot", function()
	local _, self = battle(6)
	local depot = objectives.state.depot
	check(depot ~= nil and depot.is_depot and depot.hp >= 80, "depot spawned")
	check(self.spawned_potatoes[1] == depot, "cleared with the other units")
	check(depot.pos.x >= 640, "away from the squad")
	for _ = 1, 12 do
		turn()
		check(game_state.active_potato ~= depot, "the depot takes no turns")
	end
	check(result == nil, "goes on while it stands")
	die(depot)
	turn()
	check(result == BLUE, "blowing it up wins with defenders alive")
end)

case("destroy: other endings", function()
	battle(6)
	kill(RED)
	turn()
	check(result == BLUE, "no defenders left")
	battle(6)
	kill(BLUE)
	turn()
	check(result == RED, "squad lost")
	battle(6)
	kill(BLUE)
	die(objectives.state.depot)
	turn()
	check(result == BLUE, "the last attacker takes the depot with them")
	battle(6)
	objectives.state.depot.is_alive = false
	objectives.state.depot.is_dying = true
	turn()
	check(result == BLUE, "a depot still exploding counts")
	battle(6)
	game_state.active_team = RED
	die(objectives.state.depot)
	turn()
	check(result == BLUE, "the enemy blowing it up counts too")
end)

-- ---------- boss ----------
case("boss: setup and endings", function()
	local spawn = battle(4)
	local boss = objectives.state.boss
	check(spawn.red_count == 1 and boss and boss.is_boss and boss.name, "a lone boss with a name")
	check(boss.hp >= 150 and boss.hp <= 220, "sector 4 boss beatable: " .. boss.hp)
	check(spawn.enemy_classes[1] == "recruit", "no sniper against a starting squad")
	check(scaled[boss.url] ~= nil, "bigger sprite")
	turns(20)
	check(result == nil, "no time limit")
	die(boss)
	turn()
	check(result == BLUE, "boss down")
	battle(4)
	kill(BLUE)
	turn()
	check(result == RED, "squad lost")
	battle(4)
	kill(BLUE)
	die(objectives.state.boss)
	turn()
	check(result == 0, "trading the last fighter is a draw")

	local big = battle(18)
	check(big.red_count == 3, "final boss keeps two escorts")
	die(objectives.state.boss)
	turn()
	check(result == BLUE, "the boss is the win, escorts or not")
	battle(18)
	for _, p in ipairs(reds()) do
		if not p.is_boss then die(p) end
	end
	turn()
	check(result == nil, "escorts alone do not end it")
end)

case("boss: enrage", function()
	battle(9)
	local boss = objectives.state.boss
	objectives.update()
	check(objectives.damage_mult(boss) == 1 and not objectives.boss().enraged, "calm at full health")
	check(moved[boss.url].y > boss.pos.y, "drawn above its body")
	boss.hp = boss.max_hp * 0.5
	objectives.update()
	check(objectives.boss().enraged and objectives.damage_mult(boss) == 1.5, "enraged at half health")
	check(objectives.damage_mult(game_state.potatoes[1]) == 1, "only the boss")
	boss.hp = boss.max_hp
	objectives.update()
	check(objectives.damage_mult(boss) == 1.5, "stays enraged")
	die(boss)
	check(objectives.boss() == nil, "bar goes away")
end)

case("announcement", function()
	battle(3)
	check(objectives.take_announcement() == nil, "plain battle: the usual banner")
	battle(8)
	local a = objectives.take_announcement()
	check(a and a.title and a.sub:find(tostring(objectives.state.rounds), 1, true), "survive announced with rounds")
	check(objectives.take_announcement() == nil, "once")
end)

-- ---------- the war map agrees ----------
case("war map result matches the winner", function()
	territory_map.reset_map()
	for _, winner in ipairs({ BLUE, RED, 0 }) do
		territory_map.reset_map()
		strategic_campaign.active_battle_sector_id = 6
		strategic_campaign.active_battle_type = "assault"
		local outcome = strategic_campaign.resolve_battle(winner, 0)
		check(outcome.is_victory == (winner == BLUE), "resolve_battle for winner " .. winner)
		check((territory_map.get_sector(6).owner == "blue") == (winner == BLUE), "sector owner for winner " .. winner)
	end
end)

-- ---------- bonus cards ----------
case("cards: who gets them", function()
	check(cards.eligible(sector_cfg(3)), "a sector battle")
	check(not cards.eligible({ opponent_type = "bot" }), "not a quick battle")
	check(not cards.eligible({ sector_id = 3, is_net = true }), "not a duel")
	profile.stats = { battles_won = 0, battles_lost = 0 }
	check(not cards.eligible(sector_cfg(3)), "not the first sector battle")
	game_state.start_battle(sector_cfg(3))
	check(game_state.state == constants.STATE_INTRO, "first battle starts at once")
	profile.stats = { battles_won = 0, battles_lost = 1 }
	game_state.start_battle(sector_cfg(3))
	check(game_state.state == constants.STATE_CARD_SELECT, "cards offered")
	local timer_before = game_state.turn_timer
	game_state.update(60, 0)
	check(game_state.state == constants.STATE_CARD_SELECT and game_state.turn_timer == timer_before, "no timer on cards")
end)

case("cards: texts come from the weapon data", function()
	check(cards.damage_text("grenade") == tostring(weapons.get("grenade").max_damage), "grenade")
	check(cards.damage_text("bazooka") == weapons.get("bazooka").max_damage .. " + glue", "damage and status")
	local sg = weapons.get("shotgun")
	check(cards.damage_text("shotgun") == string.format("%d (%dx%d)", sg.max_damage * sg.shot_count, sg.shot_count, sg.max_damage), "shotgun")
	local minion = weapons.get("beetle_minion").max_damage
	check(cards.damage_text("beetle") == string.format("%d (3x%d)", 3 * minion, minion), "beetles")
	for _, card in ipairs(cards.ALL_CARDS) do
		local c = cards.describe(card)
		check(c.title and c.stat_str and c.target_str and c.icon and c.rarity, "complete card " .. card.id)
	end
	for _ = 1, 200 do
		local a, b = cards.draw("sniper")
		check(a.id ~= b.id, "two different cards")
	end
end)

case("cards: picking", function()
	profile.stats = { battles_won = 1, battles_lost = 0 }
	battle(3)
	game_state.state = constants.STATE_CARD_SELECT
	local hp_card, weapon
	for _, c in ipairs(cards.ALL_CARDS) do
		if c.type == "hp" then hp_card = cards.describe(c) end
		if c.id == "rifle" then weapon = cards.describe(c) end
	end
	game_state.current_cards = { hp_card, weapon }
	game_state.select_card(1)
	local p1, p2, enemy = game_state.potatoes[1], game_state.potatoes[2], game_state.potatoes[3]
	check(p1.max_hp == 100 + cards.HP_BONUS and p1.hp == p1.max_hp and p2.hp == p1.hp, "+HP for the whole squad")
	check(enemy.max_hp == enemy.hp and enemy.max_hp < 100, "not for the enemy")
	check(game_state.state == constants.STATE_INTRO and game_state.current_cards == nil, "on to the intro")
	game_state.select_card(1)
	check(p1.max_hp == 100 + cards.HP_BONUS, "one card only")

	local inventory = require("lua_modules.inventory_manager")
	inventory.register_potato(1, "recruit")
	inventory.register_potato(2, "recruit")
	game_state.state = constants.STATE_CARD_SELECT
	game_state.current_cards = { hp_card, weapon }
	game_state.active_potato = p1
	game_state.select_card(2)
	check(inventory.get_ammo(1, "rifle") == weapon.ammo and inventory.get_ammo(2, "rifle") == 0, "shots go to the first fighter")
	check(game_state.selected_weapon_id == "rifle", "and are equipped")
end)

print = _print
if failures > 0 then
	print(string.format("%d of %d checks FAILED", failures, checks))
	os.exit(1)
end
print(string.format("all %d checks passed", checks))
