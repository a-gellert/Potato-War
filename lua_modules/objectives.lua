-- lua_modules/objectives.lua
-- Win conditions of war-map sector battles: who won is decided here (judge), and the extras they
-- need (ammo depot, region boss) are set up here. Quick battles, duels and the training ground have
-- no state and keep the plain "last side standing" rule.
-- go.* calls (after_spawn, update) run only from main.script; the rest is pure logic.

local constants = require("lua_modules.constants")
local i18n = require("lua_modules.i18n")
local level_config = require("lua_modules.level_config")
local campaign_tiers = require("lua_modules.campaign_tiers")
local terrain_grid = require("lua_modules.terrain_grid")

local M = {}

M.ELIMINATE = "eliminate"
M.SURVIVE = "survive"
M.TURN_LIMIT = "turn_limit"
M.DESTROY = "destroy"
M.BOSS = "boss"

M.SURVIVE_ROUNDS = 5     -- enemy turns to hold out on an assault
M.DEFENSE_ROUNDS = 6     -- ... when defending a sector
M.FORTIFIED_ROUNDS = 5   -- ... behind level 3 fortifications
M.ASSAULT_WAVE = 2       -- fighters of the reinforcement wave of a survive assault (level.wave overrides)
M.DEFENSE_WAVE = 2       -- ... and of a defence
M.DEFENSE_DAMAGE = 1.7   -- shot damage of the attackers in a defence (a level may set its own: level.damage)
local WAVE_DROP = 180    -- they fall in from this high above their spot
M.MAX_ENEMIES = 4
M.ENRAGE_BONUS = 0.5     -- boss damage bonus below half health
M.BOSS_SCALE = 1.45

-- Boss HP as a share of the level's total enemy HP, by the number of escorts left
local BOSS_HP_SHARE = { [0] = 1.25, [1] = 1.0, [2] = 0.85 }
-- The sniper of sector 4 would two-shot a starting squad: that boss uses the recruit's arsenal
local BOSS_CLASS = { [4] = "recruit" }
local BOSS_NAMES = {
	[4] = { ru = "Адмирал Пюре", en = "Admiral Mash", pt = "Almirante Purê", fr = "Amiral Purée", es = "Almirante Puré", tr = "Amiral Püre" },
	[9] = { ru = "Барон Фритюр", en = "Baron Fryer", pt = "Barão Fritura", fr = "Baron Friture", es = "Barón Fritura", tr = "Baron Fritöz" },
	[13] = { ru = "Полковник Стужа", en = "Colonel Frost", pt = "Coronel Geada", fr = "Colonel Givre", es = "Coronel Escarcha", tr = "Albay Ayaz" },
	[18] = { ru = "Генерал Клубень", en = "General Tuber", pt = "General Tubérculo", fr = "Général Tubercule", es = "General Tubérculo", tr = "General Yumru" },
}

local TEXT = {
	eliminate = {
		icon = "ic_skull",
		short = { ru = "Зачистка", en = "Eliminate", pt = "Eliminar", fr = "Éliminer", es = "Eliminar", tr = "Yok et" },
		panel = { ru = "Уничтожь всех", en = "Eliminate all", pt = "Elimine todos", fr = "Éliminez tous", es = "Elimina a todos", tr = "Hepsini yok et" },
	},
	survive = {
		icon = "ic_heart",
		short = { ru = "Выживание", en = "Survive", pt = "Sobreviver", fr = "Survivre", es = "Sobrevivir", tr = "Hayatta kal" },
		panel = { ru = "Продержись", en = "Hold out", pt = "Resista", fr = "Tenez bon", es = "Resiste", tr = "Dayan" },
		title = { ru = "ПРОДЕРЖИСЬ!", en = "HOLD OUT!", pt = "RESISTA!", fr = "TENEZ BON !", es = "¡RESISTE!", tr = "DAYAN!" },
		sub = { ru = "Переживи ходы врага (%d) или уничтожь всех с подкреплением", en = "Outlast %d enemy turns, or wipe them out, reinforcements too", pt = "Aguente %d turnos inimigos, ou elimine todos, com os reforços", fr = "Tenez %d tours ennemis, ou éliminez tout le monde, renforts compris", es = "Aguanta %d turnos enemigos, o elimina a todos, refuerzos incluidos", tr = "%d düşman turuna dayan ya da takviyeyle birlikte hepsini yok et" },
	},
	turn_limit = {
		icon = "ic_flag",
		short = { ru = "Лимит ходов", en = "Turn limit", pt = "Limite", fr = "Chrono", es = "Límite", tr = "Tur sınırı" },
		panel = { ru = "Ходов осталось", en = "Turns left", pt = "Turnos restantes", fr = "Tours restants", es = "Turnos restantes", tr = "Kalan tur" },
		title = { ru = "БЫСТРЫЙ ШТУРМ!", en = "BLITZ!", pt = "ATAQUE RELÂMPAGO!", fr = "ASSAUT ÉCLAIR !", es = "¡ASALTO RELÁMPAGO!", tr = "YILDIRIM HÜCUMU!" },
		sub = { ru = "Победи за свои ходы (%d), иначе штурм провален", en = "Win within %d of your turns or the assault fails", pt = "Vença em %d turnos seus ou o assalto falha", fr = "Gagnez en %d de vos tours, sinon l'assaut échoue", es = "Gana en %d de tus turnos o el asalto fracasa", tr = "%d sıranda kazan, yoksa hücum başarısız olur" },
	},
	destroy = {
		icon = "ic_damage",
		short = { ru = "Диверсия", en = "Sabotage", pt = "Sabotagem", fr = "Sabotage", es = "Sabotaje", tr = "Sabotaj" },
		panel = { ru = "Взорви склад", en = "Blow the depot", pt = "Exploda o depósito", fr = "Détruisez le dépôt", es = "Vuela el depósito", tr = "Depoyu patlat" },
		title = { ru = "ДИВЕРСИЯ!", en = "SABOTAGE!", pt = "SABOTAGEM!", fr = "SABOTAGE !", es = "¡SABOTAJE!", tr = "SABOTAJ!" },
		sub = { ru = "Взорви вражеский склад боеприпасов - и победа твоя", en = "Blow up the enemy ammo depot to win at once", pt = "Exploda o depósito de munição para vencer na hora", fr = "Faites sauter le dépôt de munitions pour gagner aussitôt", es = "Vuela el depósito de munición y ganas al instante", tr = "Düşman cephaneliğini patlat, anında kazan" },
	},
	boss = {
		icon = "ic_skull",
		short = { ru = "Босс", en = "Boss", pt = "Chefe", fr = "Boss", es = "Jefe", tr = "Patron" },
		panel = { ru = "Победи босса", en = "Defeat the boss", pt = "Derrote o chefe", fr = "Battez le boss", es = "Derrota al jefe", tr = "Patronu yen" },
		sub = { ru = "Ниже половины здоровья впадает в ярость: урон +50%", en = "Below half health it goes berserk: +50% damage", pt = "Abaixo da metade da vida entra em fúria: +50% de dano", fr = "Sous la moitié de ses PV, il enrage : +50 % de dégâts", es = "Con menos de media vida enfurece: +50 % de daño", tr = "Canı yarıya inince öfkelenir: hasar +%50" },
	},
}

local GOAL_LABEL = { ru = "Задача", en = "Objective", pt = "Objetivo", fr = "Objectif", es = "Objetivo", tr = "Görev" }
local DEPOT_NAME = { ru = "Склад", en = "Depot", pt = "Depósito", fr = "Dépôt", es = "Depósito", tr = "Depo" }
local ENRAGED = { ru = "%s в ярости! Урон +50%%", en = "%s goes berserk! +50%% damage", pt = "%s entrou em fúria! +50%% de dano", fr = "%s enrage ! +50 %% de dégâts", es = "¡%s enfurece! +50 %% de daño", tr = "%s öfkelendi! Hasar +%%50" }
local TIME_OUT = { ru = "ХОДЫ ЗАКОНЧИЛИСЬ! Штурм провален.", en = "OUT OF TURNS! The assault failed.", pt = "SEM TURNOS! O assalto falhou.", fr = "PLUS DE TOURS ! L'assaut a échoué.", es = "¡SIN TURNOS! El asalto fracasó.", tr = "TUR KALMADI! Hücum başarısız." }
local WAVE = {
	title = { ru = "ПОДКРЕПЛЕНИЕ!", en = "REINFORCEMENTS!", pt = "REFORÇOS!", fr = "RENFORTS !", es = "¡REFUERZOS!", tr = "TAKVİYE!" },
	sub = { ru = "Враг высадил свежих бойцов", en = "The enemy drops in fresh fighters", pt = "O inimigo manda lutadores descansados", fr = "L'ennemi largue des combattants frais", es = "El enemigo lanza combatientes de refresco", tr = "Düşman taze savaşçılar indiriyor" },
}

M.state = nil

function M.reset()
	M.state = nil
end

-- Defending is always "hold the line"; an assault takes the type written in the level
function M.type_of(sector_id, battle_type)
	if battle_type == "defense" then
		return M.SURVIVE
	end
	local level = level_config.LEVELS[sector_id]
	local t = level and level.objective
	return TEXT[t] and t or M.ELIMINATE
end

-- How much harder the enemy shots of this sector battle hit (1 = normal). The war map shows it.
function M.enemy_damage(cfg)
	local level = level_config.LEVELS[cfg.sector_id]
	local mult = (cfg.battle_type == "defense") and M.DEFENSE_DAMAGE or (level and level.damage) or 1
	-- the sector's own bonus and the Campaign+ one do not stack: together they were unbeatable
	return math.max(mult, campaign_tiers.damage_mult(cfg.campaign_tier or 0, cfg.sector_id))
end

local function round10(v)
	return math.floor(v / 10 + 0.5) * 10
end

local function pick_at(list, i)
	if type(list) == "table" then
		return list[i] or list[#list]
	end
	return list
end

-- The enemy force of the battle config as lists: classes, HP and their sum
local function roster(cfg)
	local count = cfg.red_count or cfg.enemy_count or cfg.potato_count or 1
	local classes, hp, total = {}, {}, 0
	for i = 1, count do
		classes[i] = pick_at(cfg.red_classes or cfg.enemy_classes, i) or "recruit"
		hp[i] = pick_at(cfg.enemy_hp, i) or 100
		total = total + hp[i]
	end
	return classes, hp, total
end

-- The enemies that will really take the field under the objective: classes, HP, and the HP sum of
-- the original force. The war map shows this list, so it always matches the battle.
function M.force(cfg)
	local kind = M.type_of(cfg.sector_id, cfg.battle_type)
	local classes, hp, total = roster(cfg)
	local count = #classes
	if kind == M.SURVIVE then
		-- The force to hold out against is stronger: one more fighter, or tougher ones at the cap
		if count < M.MAX_ENEMIES then
			classes[count + 1] = classes[1]
			hp[count + 1] = math.floor(total / count + 0.5)
		else
			for i = 1, count do
				hp[i] = math.floor(hp[i] * 1.25 + 0.5)
			end
		end
	elseif kind == M.BOSS then
		local escorts = math.max(0, math.min(2, count - 2))
		local c, h = { BOSS_CLASS[cfg.sector_id] or classes[1] }, { round10(total * BOSS_HP_SHARE[escorts]) }
		for i = 1, escorts do
			c[i + 1], h[i + 1] = classes[i + 1], hp[i + 1]
		end
		classes, hp = c, h
	end
	return classes, hp, total, count
end

-- Sets the objective of the battle about to spawn and returns the config to spawn it with
-- (a copy when the enemy force changes: match_config must stay as the war map built it)
function M.setup(cfg)
	M.reset()
	if not (cfg and cfg.sector_id) or cfg.is_net or cfg.opponent_type == "human" then
		return cfg
	end
	local kind = M.type_of(cfg.sector_id, cfg.battle_type)
	local s = { type = kind, sector_id = cfg.sector_id, blue_turns = 0, red_turns = 0, announce = true,
		red_damage = M.enemy_damage(cfg) }
	M.state = s

	local classes, hp, total, count = M.force(cfg)
	if kind == M.SURVIVE then
		if cfg.battle_type == "defense" then
			s.rounds = ((cfg.defense_level or 1) >= 3) and M.FORTIFIED_ROUNDS or M.DEFENSE_ROUNDS
		else
			local level = level_config.LEVELS[cfg.sector_id]
			s.rounds = (level and level.rounds) or M.SURVIVE_ROUNDS
		end
		-- A second wave drops in halfway, or as soon as the first one is gone
		local level = level_config.LEVELS[cfg.sector_id]
		local size = (cfg.battle_type == "defense") and M.DEFENSE_WAVE or (level and level.wave) or M.ASSAULT_WAVE
		if size > 0 then
			local wave = { at = math.ceil(s.rounds / 2), classes = {}, hp = {} }
			for i = 1, size do
				wave.classes[i] = classes[(i - 1) % count + 1]
				wave.hp[i] = math.floor(total / count + 0.5)
			end
			s.wave = wave
		end
	elseif kind == M.TURN_LIMIT then
		s.limit = math.max(5, math.min(20, math.ceil(total / 30) + 3))
	elseif kind == M.DESTROY then
		s.depot_hp = math.max(80, round10(total / count * 2.5))
	end

	local out = {}
	for k, v in pairs(cfg) do
		out[k] = v
	end
	out.red_count, out.enemy_count = #classes, #classes
	out.red_classes, out.enemy_classes = classes, classes
	out.enemy_hp = hp
	return out
end

-- ---------- spawning (main.script) ----------

-- Dry, level spot for the depot: well away from the player's squad but within a lob
local function depot_spot(potatoes, barrels, from_wy)
	local best_x, best_y, best_score = 1600, nil, -math.huge
	for x = 240, constants.WORLD_WIDTH - 240, 40 do
		local gy = terrain_grid.get_smooth_ground_y(x, 6.0, from_wy)
		local left = terrain_grid.get_smooth_ground_y(x - 30, 6.0, from_wy)
		local right = terrain_grid.get_smooth_ground_y(x + 34, 6.0, from_wy)
		if math.min(gy, left, right) >= constants.WATER_LEVEL + 30 then
			local near_blue, near_any = math.huge, math.huge
			for _, p in ipairs(potatoes) do
				local d = math.abs(p.pos.x - x)
				near_any = math.min(near_any, d)
				if p.team == constants.TEAM_BLUE then
					near_blue = math.min(near_blue, d)
				end
			end
			for _, b in ipairs(barrels or {}) do
				near_any = math.min(near_any, math.abs(b.x - x))
			end
			local score = math.min(near_blue, 520) - math.max(0, near_blue - 700) * 0.5
				- math.max(0, 80 - near_any) * 8
				- (math.abs(left - gy) + math.abs(right - gy)) * 3
			if score > best_score then
				best_x, best_y, best_score = x, gy, score
			end
		end
	end
	return best_x, best_y or terrain_grid.get_smooth_ground_y(best_x, 6.0, from_wy)
end

local function spawn_depot(self, potatoes, from_wy, s)
	local x, gy = depot_spot(potatoes, self.spawned_barrels, from_wy)
	local pos = vmath.vector3(x, math.max(gy, constants.WATER_LEVEL + 25) + constants.POTATO_RADIUS + 2, 0.1)
	local url = factory.create("#depot_factory", pos, nil, { hp = s.depot_hp, max_hp = s.depot_hp })
	-- Lives in the potato list so that every weapon and blast reaches it; is_depot / no_turn keep
	-- it out of the turn order and out of the fighter count
	local record = {
		id = #potatoes + 1,
		team = constants.TEAM_RED,
		is_depot = true,
		no_turn = true,
		name = i18n.pick(DEPOT_NAME),
		class_id = "recruit",
		mass = 100,
		hit_pad = 11,
		statuses = {},
		pos = vmath.vector3(pos),
		vel = vmath.vector3(0, 0, 0),
		hp = s.depot_hp,
		max_hp = s.depot_hp,
		radius = constants.POTATO_RADIUS,
		facing = -1,
		is_alive = true,
		is_grounded = false,
		url = url,
		stats = { damage = 0, kills = 0 },
	}
	table.insert(self.spawned_potatoes, record)
	table.insert(potatoes, record)
	s.depot = record
end

local function make_boss(potatoes, s)
	for _, p in ipairs(potatoes) do
		if p.team == constants.TEAM_RED then
			p.is_boss = true
			p.name = i18n.pick(BOSS_NAMES[s.sector_id] or TEXT.boss.short)
			p.mass = math.max(p.mass or 1, 2.2) -- harder to knock into the water
			p.hit_pad = 7
			s.boss = p
			s.lift = (M.BOSS_SCALE - 1) * constants.POTATO_RADIUS
			go.set_scale(vmath.vector3(M.BOSS_SCALE, M.BOSS_SCALE, 1), p.url)
			msg.post(p.url, "set_hat", { hat = "hat_crown" })
			return
		end
	end
end

-- A dry, level spot for a reinforcement: away from the squad, not on top of anyone
local function wave_spot(potatoes, barrels, from_wy)
	local best_x, best_y, best_score = nil, nil, -math.huge
	for x = 120, constants.WORLD_WIDTH - 120, 30 do
		local gy = terrain_grid.get_smooth_ground_y(x, 6.0, from_wy)
		local left = terrain_grid.get_smooth_ground_y(x - 24, 6.0, from_wy)
		local right = terrain_grid.get_smooth_ground_y(x + 24, 6.0, from_wy)
		if math.min(gy, left, right) >= constants.WATER_LEVEL + 30 then
			local near_blue, near_any = math.huge, math.huge
			for _, p in ipairs(potatoes) do
				if p.is_alive then
					local d = math.abs(p.pos.x - x)
					near_any = math.min(near_any, d)
					if p.team == constants.TEAM_BLUE then
						near_blue = math.min(near_blue, d)
					end
				end
			end
			for _, b in ipairs(barrels or {}) do
				near_any = math.min(near_any, math.abs(b.x - x))
			end
			local score = math.min(near_blue, 480) - math.max(0, 60 - near_any) * 8
				- (math.abs(left - gy) + math.abs(right - gy)) * 3 + math.random() * 60
			if score > best_score then
				best_x, best_y, best_score = x, gy, score
			end
		end
	end
	return best_x, best_y
end

-- Spawns the wave like any enemy (turn order, HUD and ids follow from the potato list) and lets it
-- fall from above when the sky over the spot is free. Returns how many arrived.
local function send_wave(s)
	local wave = s.wave
	s.wave = nil
	local arrived = 0
	for i = 1, #wave.classes do
		local x, gy = wave_spot(s.potatoes, s.spawner.spawned_barrels, s.from_wy)
		if x then
			local id = 0
			for _, p in ipairs(s.potatoes) do
				id = math.max(id, p.id)
			end
			local hp = wave.hp[i]
			local p = s.spawn_potato(s.spawner, x, constants.TEAM_RED, id + 1, hp, hp, s.from_wy, wave.classes[i], 1)
			local top = math.min(p.pos.y + WAVE_DROP, constants.WORLD_HEIGHT - 40)
			local free = true
			for y = p.pos.y + constants.POTATO_RADIUS, top + constants.POTATO_RADIUS, 8 do
				free = free and not terrain_grid.is_solid(p.pos.x, y)
			end
			if free then
				p.pos.y = top
				go.set_position(p.pos, p.url)
			end
			arrived = arrived + 1
		end
	end
	if arrived > 0 then
		s.announce_wave = true
		require("lua_modules.sound_manager").play("alarm")
	end
	return arrived
end

-- spawn_potato: match_spawner.spawn_potato, passed in because match_spawner and game_state require
-- this module (bob rejects circular requires, even lazy ones)
function M.after_spawn(self, potatoes, from_wy, spawn_potato)
	local s = M.state
	if not s then
		return
	end
	s.spawner, s.from_wy, s.potatoes, s.spawn_potato = self, from_wy, potatoes, spawn_potato
	if s.type == M.DESTROY then
		spawn_depot(self, potatoes, from_wy, s)
	elseif s.type == M.BOSS then
		make_boss(potatoes, s)
	end
end

-- ---------- rules ----------

local function standing(p)
	return p.is_alive and not p.is_dying
end

-- blue_alive / red_alive: standing fighters after the turn. Returns how many enemies arrived, so
-- the caller can count them before judging
function M.on_turn_end(team, blue_alive, red_alive)
	local s = M.state
	if not s then
		return 0
	end
	if team == constants.TEAM_BLUE then
		s.blue_turns = s.blue_turns + 1
	else
		s.red_turns = s.red_turns + 1
	end
	if s.wave and s.spawner and s.red_turns < s.rounds and (blue_alive or 0) > 0 and (red_alive == 0 or s.red_turns >= s.wave.at) then
		return send_wave(s)
	end
	return 0
end

-- Winner after a turn, or nil while the battle goes on; 0 is a draw.
-- blue_alive / red_alive count standing fighters (the depot is not one).
function M.judge(blue_alive, red_alive)
	local s = M.state
	local kind = s and s.type
	local blue, red = constants.TEAM_BLUE, constants.TEAM_RED

	-- The depot going up is the mission, even when it takes the last attacker with it
	if kind == M.DESTROY and s.depot and not standing(s.depot) then
		return blue
	end
	-- The boss falling wins the sector, escorts or not; trading the last fighter for it is a draw
	if kind == M.BOSS and s.boss and not standing(s.boss) then
		return (blue_alive > 0) and blue or 0
	end

	if blue_alive == 0 then
		return (red_alive > 0) and red or 0
	end
	if red_alive == 0 then
		return blue
	end
	if kind == M.SURVIVE and s.red_turns >= s.rounds then
		return blue
	end
	if kind == M.TURN_LIMIT and s.blue_turns >= s.limit then
		return red
	end
	return nil
end

-- Extra damage of a shooter: the enemy's sector and Campaign+ bonus, the enraged boss
function M.damage_mult(owner)
	local s = M.state
	if not (s and owner) then
		return 1
	end
	local mult = (owner.team == constants.TEAM_RED) and s.red_damage or 1
	if owner.is_boss and s.enraged then
		mult = mult * (1 + M.ENRAGE_BONUS)
	end
	return mult
end

-- Per frame from main.script, after everything that moves potatoes
function M.update()
	local s = M.state
	local boss = s and s.boss
	if not (boss and boss.url and standing(boss)) then
		return
	end
	-- The scaled-up sprite would sink into the ground: draw it higher than its physics body
	go.set_position(vmath.vector3(boss.pos.x, boss.pos.y + s.lift, boss.pos.z), boss.url)
	if not s.enraged and boss.hp <= boss.max_hp * 0.5 then
		s.enraged = true
		msg.post(boss.url, "set_skin", { tint = { 1.35, 0.7, 0.65, 1 } })
		msg.post("/gui_hud#gui", "show_achievement_toast", {
			icon = "ic_skull",
			title = string.format(i18n.pick(ENRAGED), boss.name),
			points = 0,
		})
		require("lua_modules.sound_manager").play("alarm")
	end
end

-- ---------- texts for the HUD, results and war map ----------

-- What the HUD panel shows: { icon, text, counter, warn }, nil outside sector battles
function M.info(potatoes)
	local s = M.state
	if not s then
		return nil
	end
	local t = TEXT[s.type]
	local counter, warn = "", false
	if s.type == M.ELIMINATE then
		local n = 0
		for _, p in ipairs(potatoes or {}) do
			if p.team == constants.TEAM_RED and p.is_alive then
				n = n + 1
			end
		end
		counter = tostring(n)
	elseif s.type == M.SURVIVE then
		counter = tostring(math.max(0, s.rounds - s.red_turns))
	elseif s.type == M.TURN_LIMIT then
		local left = math.max(0, s.limit - s.blue_turns)
		counter, warn = tostring(left), left <= 2
	elseif s.type == M.DESTROY and s.depot then
		counter = tostring(math.max(0, math.ceil(s.depot.hp)))
	end
	return { icon = t.icon, text = i18n.pick(t.panel), counter = counter, warn = warn }
end

-- { name, hp, max_hp, enraged } while the boss lives
function M.boss()
	local s = M.state
	local boss = s and s.boss
	if not (boss and boss.is_alive) then
		return nil
	end
	return { name = boss.name, hp = boss.hp, max_hp = boss.max_hp, enraged = s.enraged == true }
end

-- Battle-start announcement, handed out once: { title, sub }
function M.take_announcement()
	local s = M.state
	if s and s.announce_wave then
		s.announce_wave = false
		return { title = i18n.pick(WAVE.title), sub = i18n.pick(WAVE.sub) }
	end
	if not s or not s.announce or s.type == M.ELIMINATE then
		return nil
	end
	s.announce = false
	local t = TEXT[s.type]
	if s.type == M.BOSS then
		return { title = s.boss and s.boss.name or i18n.pick(t.short), sub = i18n.pick(t.sub) }
	end
	local sub = i18n.pick(t.sub)
	if s.type == M.SURVIVE then
		sub = string.format(sub, s.rounds)
	elseif s.type == M.TURN_LIMIT then
		sub = string.format(sub, s.limit)
	end
	return { title = i18n.pick(t.title), sub = sub }
end

-- Why the battle was lost, when "squad wiped out" is not the reason
function M.defeat_note()
	local s = M.state
	if s and s.type == M.TURN_LIMIT and s.blue_turns >= s.limit then
		return i18n.pick(TIME_OUT)
	end
	return nil
end

-- War map inspector row
function M.label(sector_id, battle_type)
	return i18n.pick(GOAL_LABEL), i18n.pick(TEXT[M.type_of(sector_id, battle_type)].short)
end

return M
