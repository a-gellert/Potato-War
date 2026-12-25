-- lua_modules/skills.lua
-- Class active skills: what each one does in a battle, how long it lasts and its feedback.
--
-- A skill is used in the unit's own turn before the shot and does not end the turn. Two lifetimes:
--   turn buffs (unit.skill_fx)  movement and shot changes, gone when the unit's turn ends
--   guards (unit.guard)         less damage, kept through the enemy turn, gone at the team's next turn
-- Cooldowns live in inventory_manager (counted in the unit's own turns).
-- use() runs in go scripts only; the HUD just reads info() and shot_weapon().

local constants = require("lua_modules.constants")
local classes = require("lua_modules.classes")
local inventory_manager = require("lua_modules.inventory_manager")
local physics_sim = require("lua_modules.physics_sim")
local terrain_grid = require("lua_modules.terrain_grid")
local game_state = require("lua_modules.game_state")
local tutorial = require("lua_modules.tutorial")
local pause = require("lua_modules.pause")
local daily_challenge = require("lua_modules.daily_challenge")
local sound_manager = require("lua_modules.sound_manager")
local i18n = require("lua_modules.i18n")

local M = {}

-- All numbers in one place: a skill should be worth about a third of a good shot.
-- Descriptions in classes.lua quote these, keep them in step.
M.TUNING = {
	sprint = { mult = 1.4 },
	rapid_fire = { ammo = 1, extra_rounds = 1 },
	tactical_breach = { damage_taken = 0.5, dash_x = 220, dash_y = 240 },
	eagle_eye = { damage = 1.3 },
	trench_dig = { damage_taken = 0.65, radius = 18 },
	smoke_screen = { damage_taken = 0.75, leap_x = 150, leap_y = 400 },
	siege_stance = { blast = 1.35, power = 1.35, damage = 1.15 },
	rocket_jump = { x = 230, y = 520 },
	first_aid = { heal = 25 },
	biogel_surge = { heal = 25, regen = 8, regen_turns = 2 },
	iron_bastion = { damage_taken = 0.6 },
}
local T = M.TUNING

local FIRE_STATUSES = { "burning", "poisoned" }
local ALL_STATUSES = { "burning", "poisoned", "glued", "concussed" }

local COLORS = {
	guard = { 0.45, 0.80, 1.80 },
	shot = { 2.00, 1.00, 0.25 },
	mobility = { 0.40, 1.80, 1.50 },
	heal = { 0.40, 1.90, 0.55 },
	charge = { 2.00, 0.45, 0.25 },
}

local function color(kind, alpha)
	local c = COLORS[kind] or COLORS.shot
	return vmath.vector4(c[1], c[2], c[3], alpha or 1.0)
end

----------------------------------------------------------------------------------------------
-- State queries
----------------------------------------------------------------------------------------------

-- Skills are off in nearby duels (both devices must simulate the same shots) and for the whole
-- first training: the sandbox, then the island battle (its hints end after the first shot)
function M.enabled()
	local match = game_state.match_config
	return not game_state.net and game_state.mode ~= constants.MODE_TUTORIAL and not tutorial.is_active()
		and not (match and match.is_seamless_battle)
end

function M.def_of(unit)
	local c = unit and classes.get(unit.class_id)
	return c and c.active_skill
end

-- { def, cooldown, ready } for the HUD and bots, nil when the unit has no usable skill
function M.info(unit)
	local def = M.def_of(unit)
	local inv = unit and inventory_manager.inventories[unit.id]
	if not (def and inv and inv.skill and M.EFFECTS[def.id]) then
		return nil
	end
	local cooldown = math.max(0, inv.skill.cooldown or 0)
	return { def = def, cooldown = cooldown, ready = cooldown == 0 }
end

----------------------------------------------------------------------------------------------
-- Small effects
----------------------------------------------------------------------------------------------

local function float_text(x, y, text, message)
	message = message or {}
	message.x, message.y, message.label = x, y, text
	message.amount = message.amount or 0
	msg.post("/gui_hud#gui", "show_damage", message)
end

local function heal(unit, amount)
	local got = math.min(unit.max_hp - unit.hp, amount)
	if got <= 0 then
		return
	end
	unit.hp = unit.hp + got
	if unit.url then
		msg.post(unit.url, "apply_heal", { amount = got })
	end
	msg.post("/gui_hud#gui", "show_damage", { x = unit.pos.x, y = unit.pos.y, amount = got, is_heal = true })
end

local function has_status(unit, list)
	for _, st in ipairs(list) do
		if unit.statuses and unit.statuses[st] then
			return true
		end
	end
	return false
end

local function cleanse(unit, list)
	for _, st in ipairs(list) do
		if unit.statuses and unit.statuses[st] then
			unit.statuses[st] = nil
			if unit.url then
				msg.post(unit.url, "remove_status", { status = st })
			end
		end
	end
end

-- The most wounded living ally (the caster included); nil when nobody needs help
local function patient(unit, statuses)
	local best, best_score = nil, 0
	for _, p in ipairs(game_state.potatoes) do
		if p.is_alive and p.team == unit.team and not p.is_depot then
			local score = (p.max_hp - p.hp) + (has_status(p, statuses) and 20 or 0)
			if score > best_score or (score == best_score and score > 0 and p == unit) then
				best, best_score = p, score
			end
		end
	end
	return best
end

local function set_aura(unit, kind)
	if unit.url then
		msg.post(unit.url, "skill_aura", { color = kind and color(kind) })
	end
end

local function guard(unit, damage_taken, knockback_immune)
	unit.guard = true
	unit.damage_mult = damage_taken
	unit.knockback_immune = knockback_immune or nil
	set_aura(unit, "guard")
end

local function end_guard(unit)
	if not unit.guard then
		return
	end
	unit.guard, unit.damage_mult, unit.knockback_immune = nil, nil, nil
	set_aura(unit, nil)
end

local function buffs(unit, kind)
	unit.skill_fx = unit.skill_fx or {}
	set_aura(unit, kind)
	return unit.skill_fx
end

local function end_buffs(unit)
	local fx = unit.skill_fx
	if not fx then
		return
	end
	if fx.walk then
		unit.walk_speed_mult, unit.jump_mult = fx.walk, fx.jump
	end
	unit.skill_fx = nil
	if not unit.guard then
		set_aura(unit, nil)
	end
end

----------------------------------------------------------------------------------------------
-- Movement
----------------------------------------------------------------------------------------------

-- Flies the launch roughly (gravity, air drag, ground, ceiling): false when it ends in water
function M.lands_safely(unit, vx, vy)
	local r = constants.POTATO_RADIUS
	local x, y = unit.pos.x, unit.pos.y
	local dt = 1 / 30
	for _ = 1, 240 do
		vy = math.max(-constants.MAX_FALL_SPEED, vy - constants.GRAVITY * dt)
		vx = vx * math.exp(-2.0 * dt)
		local nx = math.max(r, math.min(constants.WORLD_WIDTH - r, x + vx * dt))
		if terrain_grid.is_solid(nx, y + vy * dt) then
			nx, vx = x, 0
		end
		x, y = nx, y + vy * dt
		if y <= constants.WATER_LEVEL + 4 then
			return false
		end
		if vy > 0 and terrain_grid.is_solid(x, y + r) then
			vy = 0
		elseif vy < 0 and terrain_grid.is_solid(x, y - r) then
			return y - r > constants.WATER_LEVEL + 8
		end
	end
	return false
end

local function launch(unit, vx, vy)
	unit.vel.x, unit.vel.y = vx, vy
	unit.is_grounded = false
	if unit.url then
		msg.post(unit.url, "on_jump")
	end
end

-- Jump in the facing direction; straight up when the sideways arc would end in the water
local function leap(unit, speed_x, speed_y)
	local vx = (unit.facing or 1) * speed_x
	if not M.lands_safely(unit, vx, speed_y) then
		vx = 0
		float_text(unit.pos.x, unit.pos.y + 58, i18n.t("hud_leap_up"), { status = "skill" })
	end
	launch(unit, vx, speed_y)
end

-- A shallow trench under the feet, only where enough ground stays below it
local function dig(unit, radius)
	if not unit.is_grounded then
		return
	end
	local x = unit.pos.x
	local feet = unit.pos.y - constants.POTATO_RADIUS
	local floor_y = feet - radius - 14
	if floor_y <= constants.WATER_LEVEL + 8 then
		return
	end
	for dx = -12, 12, 12 do
		if not terrain_grid.is_solid(x + dx, floor_y) then
			return
		end
	end
	msg.post("/terrain#terrain", "carve_crater", { x = x, y = feet - 2, radius = radius })
	for i = 1, 12 do
		local side = (i % 2 == 0) and 1 or -1
		msg.post("/main#main", "spawn_puff", {
			x = x + side * math.random(6, 18), y = feet, vx = side * math.random(20, 90), vy = math.random(90, 210),
			life = 0.7, grav = 1.0, size = 0.9, grow = 1.0, drag = 0.5,
			anim = "dirt_particle", tint = vmath.vector4(0.62, 0.42, 0.24, 1.0),
		})
	end
	unit.is_grounded = false
	unit.vel.x, unit.vel.y = 0, 0
end

----------------------------------------------------------------------------------------------
-- The skills. kind: feedback colour and sound; useful(unit): false = keep the charge;
-- apply(unit): the effect itself
----------------------------------------------------------------------------------------------

M.EFFECTS = {
	sprint = { kind = "mobility", apply = function(u)
		local fx = buffs(u, "mobility")
		fx.walk, fx.jump = u.walk_speed_mult or 1.0, u.jump_mult or 1.0
		u.walk_speed_mult = fx.walk * T.sprint.mult
		u.jump_mult = fx.jump * T.sprint.mult
	end },

	rapid_fire = { kind = "shot", apply = function(u)
		buffs(u, "shot").burst_extra = T.rapid_fire.extra_rounds
		inventory_manager.add_ammo(u.id, "burst", T.rapid_fire.ammo)
		if game_state.is_local_turn() then
			game_state.select_weapon("burst")
		end
	end,
		-- no rifles on a grenades-only day
		useful = function() return daily_challenge.active() ~= "grenades" end },

	tactical_breach = { kind = "guard", apply = function(u)
		local t = T.tactical_breach
		guard(u, t.damage_taken)
		local vx = (u.facing or 1) * t.dash_x
		if M.lands_safely(u, vx, t.dash_y) then
			launch(u, vx, t.dash_y)
		else
			float_text(u.pos.x, u.pos.y + 58, i18n.t("hud_no_dash"), { status = "skill" })
		end
	end },

	eagle_eye = { kind = "shot", apply = function(u)
		local fx = buffs(u, "shot")
		fx.wind_immune = true
		fx.damage = T.eagle_eye.damage
	end },

	trench_dig = { kind = "guard", apply = function(u)
		guard(u, T.trench_dig.damage_taken)
		dig(u, T.trench_dig.radius)
	end },

	-- A timed charge: the projectile does the rest (weapons.planted_charge, owner-safe)
	cluster_trap = { kind = "charge", apply = function(u)
		-- A step behind the sapper so it can be seen (unless that spot is inside the ground)
		local x = u.pos.x - (u.facing or 1) * 18
		if terrain_grid.is_solid(x, u.pos.y - 6) then
			x = u.pos.x
		end
		msg.post("/main#main", "skill_shell", {
			weapon_id = "planted_charge", x = x, y = u.pos.y - 6, vx = 0, vy = 0, owner_id = u.id,
		})
	end },

	smoke_screen = { kind = "guard", apply = function(u)
		local t = T.smoke_screen
		cleanse(u, ALL_STATUSES)
		guard(u, t.damage_taken)
		for _ = 1, 14 do
			msg.post("/main#main", "spawn_puff", {
				x = u.pos.x + (math.random() - 0.5) * 50, y = u.pos.y + (math.random() - 0.5) * 30,
				vx = (math.random() - 0.5) * 50, vy = 8 + math.random() * 22,
				life = 1.0 + math.random() * 0.6, grav = -0.04, size = 0.9 + math.random() * 0.6,
				grow = 2.4, drag = 2.0, anim = "smoke", tint = vmath.vector4(0.72, 0.74, 0.78, 0.8),
			})
		end
		leap(u, t.leap_x, t.leap_y)
	end },

	siege_stance = { kind = "shot", apply = function(u)
		local fx = buffs(u, "shot")
		fx.blast, fx.power, fx.damage = T.siege_stance.blast, T.siege_stance.power, T.siege_stance.damage
	end },

	-- The bomb is dropped when this turn's shell bursts (on_shell_burst)
	carpet_salvo = { kind = "shot", apply = function(u)
		buffs(u, "shot").salvo = true
	end },

	rocket_jump = { kind = "mobility", apply = function(u)
		leap(u, T.rocket_jump.x, T.rocket_jump.y)
	end },

	first_aid = { kind = "heal",
		useful = function(u) return patient(u, FIRE_STATUSES) ~= nil end,
		apply = function(u)
			local p = patient(u, FIRE_STATUSES)
			cleanse(p, FIRE_STATUSES)
			heal(p, T.first_aid.heal)
		end },

	biogel_surge = { kind = "heal",
		useful = function(u) return patient(u, ALL_STATUSES) ~= nil end,
		apply = function(u)
			local p = patient(u, ALL_STATUSES)
			cleanse(p, ALL_STATUSES)
			heal(p, T.biogel_surge.heal)
			p.regen_turns, p.regen_amount = T.biogel_surge.regen_turns, T.biogel_surge.regen
		end },

	iron_bastion = { kind = "guard", apply = function(u)
		guard(u, T.iron_bastion.damage_taken, true)
	end },
}

----------------------------------------------------------------------------------------------
-- Using a skill
----------------------------------------------------------------------------------------------

local SOUNDS = { guard = "unlock", shot = "radio", mobility = "whoosh", heal = "heal", charge = "crate" }

local function announce(unit, def, kind)
	sound_manager.play(SOUNDS[kind] or "pickup")
	float_text(unit.pos.x, unit.pos.y + 34, i18n.field(def, "name"), { status = "skill" })
	for i = 1, 14 do
		local a = i / 14 * math.pi * 2
		msg.post("/main#main", "spawn_puff", {
			x = unit.pos.x + math.cos(a) * 14, y = unit.pos.y + math.sin(a) * 14,
			vx = math.cos(a) * 80, vy = math.sin(a) * 80 + 25,
			life = 0.6, grav = -0.02, size = 0.7, grow = 1.4, drag = 3.0,
			anim = "spark", tint = color(kind),
		})
	end
	if unit.url then
		msg.post(unit.url, "skill_flash", { color = color(kind) })
	end
end

-- The active unit (player or bot) uses its skill. Returns true, or false and the reason
function M.use(unit)
	if not (M.enabled() and unit and unit.is_alive and unit == game_state.active_potato) then
		return false, "off"
	end
	if pause.is_frozen() or game_state.state ~= constants.STATE_TURN_ACTIVE then
		return false, "off"
	end
	local def = M.def_of(unit)
	local effect = def and M.EFFECTS[def.id]
	if not effect then
		return false, "off"
	end
	if not inventory_manager.can_use_skill(unit.id) then
		return false, "cooldown"
	end
	if effect.useful and not effect.useful(unit) then
		float_text(unit.pos.x, unit.pos.y + 34, i18n.t("skill_useless"), { status = "skill" })
		sound_manager.play("tick")
		return false, "useless"
	end
	constants.log(">>> SKILL:", def.id, "by unit", unit.id, "team", unit.team)
	inventory_manager.use_skill(unit.id)
	effect.apply(unit)
	announce(unit, def, effect.kind)
	return true
end

-- The player's button or key (sent by the HUD)
function M.use_active()
	if not game_state.is_local_turn() then
		return false
	end
	game_state.poki_gameplay_start()
	return M.use(game_state.active_potato)
end

----------------------------------------------------------------------------------------------
-- Turn flow and shots
----------------------------------------------------------------------------------------------

-- Called by game_state when `active` starts its turn (after its cooldown ticked)
function M.on_turn_start(active)
	if not active then
		return
	end
	-- The team's guards have covered the enemy turn they were raised for
	for _, p in ipairs(game_state.potatoes) do
		if p.team == active.team then
			end_buffs(p)
			end_guard(p)
		end
	end
	if active.is_alive and (active.regen_turns or 0) > 0 then
		active.regen_turns = active.regen_turns - 1
		heal(active, active.regen_amount)
	end
end

function M.on_turn_end(active)
	if active then
		end_buffs(active)
	end
end

function M.clear(unit)
	end_buffs(unit)
	end_guard(unit)
	unit.regen_turns = nil
end

-- Nothing outlives its owner
function M.update()
	for _, p in ipairs(game_state.potatoes) do
		if not p.is_alive and (p.skill_fx or p.guard or p.regen_turns) then
			M.clear(p)
		end
	end
end

-- The weapon as this unit fires it right now: a view over the definition with the turn buffs
function M.shot_weapon(weapon, unit)
	local fx = unit and unit.skill_fx
	if not (fx and weapon) then
		return weapon
	end
	local over = {}
	if fx.wind_immune then
		over.wind_sensitivity = 0
	end
	if fx.damage then
		over.max_damage = math.floor(weapon.max_damage * fx.damage + 0.5)
	end
	if fx.blast then
		over.blast_radius = weapon.blast_radius * fx.blast
		if weapon.crater_radius then
			over.crater_radius = weapon.crater_radius * fx.blast
		end
	end
	if fx.power then
		over.max_power = weapon.max_power * fx.power
		over.power_scale = weapon.power_scale * fx.power
	end
	if fx.burst_extra and weapon.id == "burst" then
		over.shot_count = (weapon.shot_count or 3) + fx.burst_extra
	end
	if next(over) == nil then
		return weapon
	end
	return setmetatable(over, { __index = weapon })
end

-- Artillery salvo: one air bomb follows the first shell of the turn that bursts
function M.on_shell_burst(weapon, owner, x, y)
	local fx = owner and owner.skill_fx
	if not (fx and fx.salvo) or weapon.id == "salvo_bomb" then
		return
	end
	fx.salvo = nil
	-- Drop it from as high as the sky above the spot is free
	local top = y + 24
	while top < y + 300 and top < constants.WORLD_HEIGHT - 20 and not terrain_grid.is_solid(x, top + 8) do
		top = top + 8
	end
	msg.post("/main#main", "skill_shell", {
		weapon_id = "salvo_bomb", x = x, y = top, vx = 0, vy = -340, owner_id = owner.id,
	})
end

----------------------------------------------------------------------------------------------
-- Debug builds only: potato_war.classes=medic+tank forces unit classes (smoke runs)
----------------------------------------------------------------------------------------------

function M.debug_classes(lobby_config, squad)
	if not sys.get_engine_info().is_debug then
		return
	end
	local list = {}
	for id in sys.get_config_string("potato_war.classes", ""):gmatch("[%w_]+") do
		list[#list + 1] = id
	end
	if #list == 0 then
		return
	end
	if lobby_config then
		lobby_config.blue_classes, lobby_config.red_classes = {}, {}
		for i = 1, 8 do
			local id = list[(i - 1) % #list + 1]
			lobby_config.blue_classes[i], lobby_config.red_classes[i] = id, id
		end
	end
	for i, member in ipairs(squad or {}) do
		member.class_id = list[(i - 1) % #list + 1]
	end
end

-- game_state keeps no dependency on this module: it calls whoever registered
game_state.on_unit_turn_start = M.on_turn_start
game_state.on_unit_turn_end = M.on_turn_end

return M
