-- lua_modules/quick_play.lua
-- One-tap battle against bots: a fresh arena every time and a difficulty that follows a hidden
-- rating (profile field "quick"): easy at first, up after wins, down after losses.

local player_profile = require("lua_modules.player_profile")
local i18n = require("lua_modules.i18n")
local menu_data = require("gui.main_menu.menu_data")

local M = {}

M.MIN_RATING = 0
M.MAX_RATING = 10

-- `from` is the lowest rating of a tier; recruits: the bots field plain recruits
M.TIERS = {
	{ from = 0, id = "easy", skill = "easy", hp = 70, recruits = true },
	{ from = 3, id = "normal", skill = "normal", hp = 95, recruits = true },
	{ from = 5, id = "normal", skill = "normal", hp = 105 },
	{ from = 8, id = "hard", skill = "hard", hp = 135 },
}

M.BIOMES = {}
for _, b in ipairs(menu_data.BIOMES) do
	table.insert(M.BIOMES, b.id)
end
M.RELIEFS = {}
for _, r in ipairs(menu_data.RELIEFS) do
	-- the flat field is the training ground: no cover, not a battle map
	if r.id ~= "flat" then
		table.insert(M.RELIEFS, r.id)
	end
end

local function clamp(r)
	return math.max(M.MIN_RATING, math.min(M.MAX_RATING, r))
end

local function state()
	local d = player_profile.data
	if type(d.quick) ~= "table" then
		d.quick = {}
	end
	local s = d.quick
	s.rating = clamp(tonumber(s.rating) or 0)
	s.losses = tonumber(s.losses) or 0
	return s
end

function M.rating()
	return state().rating
end

function M.tier()
	local rating = M.rating()
	local tier = M.TIERS[1]
	for _, t in ipairs(M.TIERS) do
		if rating >= t.from then
			tier = t
		end
	end
	return tier
end

-- "Difficulty: easy, 2v2"
function M.difficulty_text()
	local t = M.tier()
	local size = #player_profile.get_squad()
	return i18n.t("quick_diff_fmt", i18n.t("quick_diff_" .. t.id), size, size)
end

-- A random entry other than `last`
local function pick(list, last)
	local pool = {}
	for _, v in ipairs(list) do
		if v ~= last then
			table.insert(pool, v)
		end
	end
	return pool[math.random(1, #pool)]
end

-- Every fighter of the player gets one of these on top of the class arsenal, so that a squad of
-- recruits has something to play with
M.BONUS_SHOTS = 2
M.BONUS_WEAPONS = { "bazooka", "shotgun", "rifle", "burst", "molotov", "pepper", "garlic", "drill", "beetle", "dynamite", "cluster", "homing" }

-- A custom battle once more on another arena ("Next battle" on its results)
function M.other_arena(config)
	local out = {}
	for k, v in pairs(config) do
		out[k] = v
	end
	out.biome = pick(M.BIOMES, config.biome)
	out.terrain_type = pick(M.RELIEFS, config.terrain_type)
	out.terrain_preset = nil
	return out
end

-- A lobby config (game_state.start_battle) for the next quick battle: the player's own squad
-- against as many bots
function M.build_config()
	local s = state()
	local t = M.tier()
	s.biome = pick(M.BIOMES, s.biome)
	s.relief = pick(M.RELIEFS, s.relief)
	player_profile.save()
	local size = #player_profile.get_squad()
	local bonus = {}
	for i = 1, size do
		bonus[i] = M.BONUS_WEAPONS[math.random(1, #M.BONUS_WEAPONS)]
	end
	local config = {
		quick_play = true,
		-- the squad as in sector battles (match_spawner), for the reduced training XP (progression)
		use_squad = true,
		squad_training = true,
		bonus_weapons = bonus,
		opponent_type = "bot",
		potato_count = size,
		blue_count = size,
		red_count = size,
		skin_blue = player_profile.get_equipped_skin().id,
		biome = s.biome,
		terrain_type = s.relief,
		enemy_skill = t.skill,
		bot_difficulty = t.skill,
		enemy_hp = t.hp,
	}
	if t.recruits then
		config.red_classes = {}
		for i = 1, size do
			config.red_classes[i] = "recruit"
		end
	end
	return config
end

local last_result = nil

-- Moves the rating by the result of a quick battle. A second result of the same battle (after a
-- rewarded revive) replaces the first one instead of counting twice.
function M.record(config, won)
	if not (config and config.quick_play) then
		return
	end
	local s = state()
	if last_result and last_result.config == config then
		s.rating, s.losses = last_result.rating, last_result.losses
	end
	last_result = { config = config, rating = s.rating, losses = s.losses }
	if won then
		s.losses = 0
		s.rating = clamp(s.rating + 1)
	else
		-- one loss costs a step, a second one in a row two
		s.losses = s.losses + 1
		s.rating = clamp(s.rating - (s.losses >= 2 and 2 or 1))
	end
	player_profile.save()
end

return M
