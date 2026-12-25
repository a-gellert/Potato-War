-- tools/test_skills.lua
-- Unit test of lua_modules/skills.lua outside Defold: every class skill has a working effect,
-- cooldowns count the unit's own turns, temporary effects end when they should. Engine, sound,
-- HUD and terrain are stubbed (flat ground at y = 200, water to the right of x = 1500).
--
--   luajit tools/test_skills.lua
--
-- Exit code 1 on a failed check.

package.path = "./?.lua;" .. package.path

-- ---------- stubs ----------
vmath = {
	vector3 = function(x, y, z) return { x = x or 0, y = y or 0, z = z or 0 } end,
	vector4 = function(x, y, z, w) return { x = x or 0, y = y or 0, z = z or 0, w = w or 0 } end,
}
hash = function(s) return "#" .. s end
socket = { gettime = function() return 0 end }
sys = {
	get_engine_info = function() return { is_debug = false } end,
	get_config_string = function(_, default) return default end,
}
local posts = {}
msg = { post = function(to, id, data) posts[#posts + 1] = { to = to, id = id, data = data or {} } end }

local game_state = { potatoes = {}, mode = "quick_bot", state = "turn_active", is_local_turn = function() return true end }
function game_state.select_weapon(id) game_state.selected_weapon_id = id end
function game_state.poki_gameplay_start() end
package.loaded["lua_modules.game_state"] = game_state

local training, frozen = false, false
package.loaded["lua_modules.tutorial"] = { is_active = function() return training end }
package.loaded["lua_modules.pause"] = { is_frozen = function() return frozen end }
package.loaded["lua_modules.sound_manager"] = { play = function() end, play_heal = function() end }
package.loaded["lua_modules.i18n"] = {
	current_lang = "en",
	field = function(t, base) return t[base .. "_en"] or t[base] end,
	pick = function(map) return map.en end,
	t = function(key) return key end,
}
package.loaded["lua_modules.terrain_grid"] = {
	is_solid = function(x, y) return x < 1500 and y <= 200 end,
	get_smooth_ground_y = function(x) return (x < 1500) and 200 or 0 end,
}

local constants = require("lua_modules.constants")
local classes = require("lua_modules.classes")
local weapons = require("lua_modules.weapons")
local inventory_manager = require("lua_modules.inventory_manager")
local physics_sim = require("lua_modules.physics_sim")
local skills = require("lua_modules.skills")

-- ---------- tiny runner ----------
local failures, checks = 0, 0
local function check(cond, what)
	checks = checks + 1
	if not cond then
		failures = failures + 1
		print("FAIL: " .. what)
	end
end

local next_id = 0
local function unit(class_id, team, x)
	next_id = next_id + 1
	local c = classes.get(class_id)
	local u = {
		id = next_id, team = team or 1, class_id = class_id, url = "unit" .. next_id,
		hp = c.stats.max_hp, max_hp = c.stats.max_hp, mass = c.stats.mass,
		walk_speed_mult = c.stats.walk_speed_mult, jump_mult = c.stats.jump_mult,
		pos = vmath.vector3(x or 400, 200 + constants.POTATO_RADIUS), vel = vmath.vector3(),
		facing = 1, is_alive = true, is_grounded = true, statuses = {},
	}
	inventory_manager.register_potato(u.id, class_id)
	table.insert(game_state.potatoes, u)
	return u
end

local function case(name, fn)
	posts, training, frozen = {}, false, false
	game_state.potatoes, game_state.net, game_state.mode, game_state.state = {}, nil, "quick_bot", "turn_active"
	inventory_manager.reset()
	local ok, err = pcall(fn)
	if not ok then
		failures = failures + 1
		print("FAIL: " .. name .. " raised: " .. tostring(err))
	end
end

local function posted(id)
	local n = 0
	for _, p in ipairs(posts) do
		if p.id == id then n = n + 1 end
	end
	return n
end

local function start_turn(u)
	game_state.active_potato = u
	inventory_manager.update_turn(u.id)
	skills.on_turn_start(u)
end

local all_ids = { "recruit" }
for _, id in ipairs(classes.NON_RECRUIT_CLASS_IDS) do
	all_ids[#all_ids + 1] = id
end

-- What a use must visibly change, per skill
local EXPECT = {
	sprint = function(u) return u.walk_speed_mult > 1.3 and u.jump_mult > 1.3 end,
	rapid_fire = function(u) return skills.shot_weapon(weapons.get("burst"), u).shot_count == 4 and inventory_manager.get_ammo(u.id, "burst") == 5 end,
	tactical_breach = function(u) return u.damage_mult == 0.5 and u.vel.x > 0 and not u.is_grounded end,
	eagle_eye = function(u) local w = skills.shot_weapon(weapons.get("rifle"), u); return w.wind_sensitivity == 0 and w.max_damage == 72 end,
	trench_dig = function(u) return u.damage_mult == 0.65 and posted("carve_crater") == 1 and not u.is_grounded end,
	cluster_trap = function() return posted("skill_shell") == 1 end,
	smoke_screen = function(u) return u.damage_mult == 0.75 and u.vel.y > 0 and next(u.statuses) == nil end,
	siege_stance = function(u) local w = skills.shot_weapon(weapons.get("bazooka"), u); return w.blast_radius > 60 and w.max_power > 900 and w.max_damage == 46 end,
	carpet_salvo = function(u) return u.skill_fx.salvo == true end,
	rocket_jump = function(u) return u.vel.y == skills.TUNING.rocket_jump.y and not u.is_grounded end,
	first_aid = function(u) return u.hp == u.max_hp - 25 and u.statuses.burning == nil end,
	biogel_surge = function(u) return u.hp == u.max_hp - 25 and u.statuses.glued == nil and u.regen_turns == 2 end,
	iron_bastion = function(u) return u.damage_mult == 0.6 and u.knockback_immune == true end,
}

case("every class has a working skill", function()
	for _, class_id in ipairs(all_ids) do
		local def = classes.get(class_id).active_skill
		check(def and skills.EFFECTS[def.id] and EXPECT[def.id], class_id .. ": no handler")
		for _, lang in ipairs({ "", "_en", "_pt", "_fr", "_es", "_tr" }) do
			check(def["name" .. lang] and def["desc" .. lang], class_id .. ": text" .. lang)
		end
		game_state.potatoes = {}
		posts = {}
		local u = unit(class_id)
		u.hp = u.max_hp - 50
		u.statuses = { burning = { duration = 2 }, glued = { duration = 1 } }
		start_turn(u)
		local ok, why = skills.use(u)
		check(ok, class_id .. ": use failed " .. tostring(why))
		check(EXPECT[def.id](u), class_id .. ": effect of " .. def.id)
		check(inventory_manager.get(u.id).skill.cooldown == def.cooldown_turns, class_id .. ": cooldown set")
		check(posted("show_damage") >= 1, class_id .. ": floating word")
		check(skills.use(u) == false, class_id .. ": no second use")
	end
end)

case("cooldown counts the unit's own turns", function()
	for _, class_id in ipairs(all_ids) do
		local n = classes.get(class_id).active_skill.cooldown_turns
		local u = unit(class_id)
		check(inventory_manager.can_use_skill(u.id), class_id .. ": ready on the first turn")
		inventory_manager.use_skill(u.id)
		for turn = 1, n - 1 do
			inventory_manager.update_turn(u.id)
			check(not inventory_manager.can_use_skill(u.id), class_id .. ": still recharging on turn " .. turn)
			check(skills.info(u).cooldown == n - turn, class_id .. ": counter on turn " .. turn)
		end
		inventory_manager.update_turn(u.id)
		check(inventory_manager.can_use_skill(u.id), class_id .. ": ready after " .. n)
	end
end)

case("turn buffs end with the turn", function()
	local u = unit("recruit")
	start_turn(u)
	skills.use(u)
	skills.on_turn_end(u)
	check(u.walk_speed_mult == 1.0 and u.jump_mult == 1.0 and u.skill_fx == nil, "sprint restored")
	local s = unit("sniper")
	start_turn(s)
	skills.use(s)
	skills.on_turn_end(s)
	check(skills.shot_weapon(weapons.get("rifle"), s) == weapons.get("rifle"), "eagle eye gone")
end)

case("a guard lasts through the enemy turn only", function()
	local tank, mate, enemy = unit("tank", 1), unit("recruit", 1), unit("recruit", 2)
	start_turn(tank)
	skills.use(tank)
	skills.on_turn_end(tank)
	start_turn(enemy)
	check(tank.damage_mult == 0.6, "guard holds in the enemy turn")
	skills.on_turn_end(enemy)
	start_turn(mate) -- the team's next turn, another unit
	check(tank.damage_mult == nil and tank.knockback_immune == nil, "guard gone at the team's next turn")
end)

case("death ends every effect", function()
	local u = unit("surgeon")
	u.hp = 40
	start_turn(u)
	skills.use(u)
	local t = unit("tank")
	start_turn(t)
	skills.use(t)
	u.is_alive, t.is_alive = false, false
	skills.update()
	check(u.regen_turns == nil and t.damage_mult == nil and t.guard == nil, "cleared on death")
end)

case("regeneration ticks twice", function()
	local u = unit("surgeon")
	u.hp = 40
	start_turn(u)
	skills.use(u)
	check(u.hp == 65, "immediate heal")
	start_turn(u)
	start_turn(u)
	start_turn(u)
	check(u.hp == 81, "two ticks of 8, got " .. u.hp)
end)

case("a heal with nobody to heal keeps the charge", function()
	local u = unit("medic")
	start_turn(u)
	local ok, why = skills.use(u)
	check(not ok and why == "useless" and inventory_manager.can_use_skill(u.id), "not spent")
	local mate = unit("recruit", 1, 600)
	mate.hp = 10
	check(skills.use(u) and mate.hp == 35, "heals the wounded ally")
end)

case("blocked in duels, training, pause and out of turn", function()
	local u, other = unit("recruit"), unit("recruit")
	start_turn(u)
	game_state.net = {}
	check(skills.use(u) == false, "net match")
	game_state.net = nil
	game_state.mode = constants.MODE_TUTORIAL
	check(skills.use(u) == false, "tutorial")
	game_state.mode = "quick_bot"
	training = true
	check(skills.use(u) == false, "second lesson")
	training = false
	game_state.match_config = { is_seamless_battle = true }
	check(skills.use(u) == false, "island battle of the first training")
	game_state.match_config, frozen = nil, true
	check(skills.use(u) == false, "pause")
	frozen = false
	check(skills.use(other) == false, "not the active unit")
	game_state.state = "action"
	check(skills.use(u) == false, "after the shot")
	game_state.state = "turn_active"
	check(skills.use(u) == true, "and works otherwise")
end)

case("guards cut blast damage and knockback", function()
	local plain, shielded = unit("recruit"), unit("tank")
	shielded.damage_mult, shielded.knockback_immune = 0.6, true
	local a = physics_sim.apply_blast(plain, 400, 215, 40, 200, 40)
	local b = physics_sim.apply_blast(shielded, 400, 215, 40, 200, 40)
	check(a == 40 and b == 24, "damage " .. a .. " / " .. b)
	check(shielded.vel.x == 0 and shielded.vel.y == 0 and shielded.is_grounded, "not thrown")
	check(plain.vel.y ~= 0, "others still are")
end)

case("leaps do not end in the water", function()
	local u = unit("rocketeer", 1, 1420)
	check(skills.lands_safely(u, 0, 500), "straight up is fine")
	check(not skills.lands_safely(u, 400, 500), "over the edge is not")
	start_turn(u)
	skills.use(u)
	check(u.vel.x == 0 and u.vel.y > 0, "jumps straight up instead")
end)

case("a dash that would end in the water is skipped and says so", function()
	local classes_with = nil
	for _, id in ipairs(all_ids) do
		local c = classes.get(id)
		if c.active_skill and c.active_skill.id == "tactical_breach" then
			classes_with = id
		end
	end
	local u = unit(classes_with, 1, 1470)
	u.facing = 1
	start_turn(u)
	posts = {}
	check(skills.use(u) == true, "the guard still works")
	check(u.vel.x == 0 and u.damage_mult == 0.5, "no dash")
	check(posted("show_damage") == 2, "skill name and the reason")
end)

case("salvo drops one bomb where the shell burst", function()
	local u = unit("artillery_2")
	start_turn(u)
	skills.use(u)
	posts = {}
	skills.on_shell_burst(weapons.get("bazooka"), u, 700, 200)
	skills.on_shell_burst(weapons.get("bazooka"), u, 800, 200)
	check(posted("skill_shell") == 1, "exactly one bomb")
	local shell = posts[1].data
	check(shell.weapon_id == "salvo_bomb" and shell.x == 700 and shell.y > 300, "above the spot")
end)

print(string.format("%d checks, %d failed", checks, failures))
os.exit(failures == 0 and 0 or 1)
