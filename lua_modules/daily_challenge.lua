-- lua_modules/daily_challenge.lua
-- One battle per calendar day, the same for everybody: the date picks the arena, the squads
-- (mirrored) and one modifier. The first win of the day pays a bonus and keeps a win streak
-- (profile field "challenge"). The modifier hooks return their input when no daily battle runs.

local player_profile = require("lua_modules.player_profile")
local i18n = require("lua_modules.i18n")
local quick_play = require("lua_modules.quick_play")
local classes = require("lua_modules.classes")

local M = {}

M.MODIFIERS = { "storm", "grenades", "half_hp", "double_damage", "crates", "big_blasts" }
-- On top of nothing but the normal win: coins and a steel crate instead of the wooden one
M.REWARD = { coins = 80, crate = "steel" }

local CLASSES = { "assault", "sniper", "sapper", "commando", "artillery", "rocketeer", "medic", "tank" }
local CRATE_INTERVAL = 8
local STORM_WIND = { 30, 45 }
local BLAST_SCALE = 1.5

-- ---------- date and seeded random ----------

-- Days since 1970-01-01 of a calendar date (no clocks or time zones involved)
function M.day_of(year, month, day)
	if month <= 2 then
		year = year - 1
	end
	local era = math.floor(year / 400)
	local yoe = year - era * 400
	local doy = math.floor((153 * ((month + 9) % 12) + 2) / 5) + day - 1
	local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
	return era * 146097 + doe - 719468
end

function M.today()
	local t = os.date("*t")
	return M.day_of(t.year, t.month, t.day)
end

-- Same calls as math.random, same sequence on every platform (Park-Miller)
local function make_rng(seed)
	local s = seed % 2147483646 + 1
	local function step()
		s = (s * 16807) % 2147483647
		return (s - 1) / 2147483646
	end
	for _ = 1, 8 do
		step()
	end
	return function(m, n)
		local r = step()
		if not m then
			return r
		end
		if not n then
			m, n = 1, m
		end
		return math.min(n, m + math.floor(r * (n - m + 1)))
	end
end

local real_random = nil

-- Everything that calls math.random between these two (spawn points, barrels) repeats for a seed;
-- the game's own random stream is put back untouched
function M.seed_begin(seed)
	real_random = real_random or math.random
	math.random = make_rng(seed)
end

function M.seed_end()
	if real_random then
		math.random = real_random
		real_random = nil
	end
end

-- ---------- today's battle ----------

function M.info(day)
	day = day or M.today()
	local rng = make_rng(day * 7919 + 104729)
	-- the modifiers take turns, so two days in a row never share one
	local modifier = M.MODIFIERS[day % #M.MODIFIERS + 1]
	local biome = quick_play.BIOMES[rng(#quick_play.BIOMES)]
	local reliefs = {}
	for _, r in ipairs(quick_play.RELIEFS) do
		-- no airdrops fall into caverns (world_events)
		if not (modifier == "crates" and r == "cavern") then
			table.insert(reliefs, r)
		end
	end
	local relief = reliefs[rng(#reliefs)]
	local classes = {}
	for i = 1, rng(2, 3) do
		classes[i] = CLASSES[rng(#CLASSES)]
	end
	return { day = day, modifier = modifier, biome = biome, relief = relief, classes = classes, seed = rng(1, 99999) }
end

function M.build_config(day)
	local d = M.info(day)
	local n = #d.classes
	return {
		daily = d.day,
		daily_mod = d.modifier,
		daily_seed = d.seed,
		no_meta = true, -- equal footing: no profile bonuses, weapon levels 1
		opponent_type = "bot",
		potato_count = n,
		blue_count = n,
		red_count = n,
		skin_blue = player_profile.get_equipped_skin().id,
		biome = d.biome,
		terrain_type = d.relief,
		blue_classes = d.classes,
		red_classes = d.classes,
		enemy_skill = "normal",
		bot_difficulty = "normal",
	}
end

function M.modifier_name(id)
	return i18n.t("daily_mod_" .. id)
end

function M.modifier_desc(id)
	return i18n.t("daily_mod_" .. id .. "_desc")
end

-- "Today's fighters: Sniper, Tank"
function M.fighters_text(class_ids)
	local names = {}
	for _, id in ipairs(class_ids or {}) do
		names[#names + 1] = i18n.field(classes.get(id), "name")
	end
	return i18n.t("flow_daily_fighters", table.concat(names, ", "))
end

-- Loading screen title and subtitle
function M.briefing(config)
	return i18n.t("daily_title"), M.modifier_name(config.daily_mod) .. ": " .. M.modifier_desc(config.daily_mod)
end

-- ---------- reward and streak ----------

local function state()
	local d = player_profile.data
	if type(d.challenge) ~= "table" then
		d.challenge = {}
	end
	local s = d.challenge
	s.win_day = tonumber(s.win_day) or 0
	s.streak = tonumber(s.streak) or 0
	return s
end

function M.won_today(day)
	return state().win_day >= (day or M.today())
end

-- Days in a row with a win; 0 once a day was missed
function M.streak(day)
	local s = state()
	return (s.win_day >= (day or M.today()) - 1) and s.streak or 0
end

-- Returns the bonus for the first win of the battle's day, otherwise nil
function M.record(config, won)
	if not (config and config.daily and won) then
		return nil
	end
	local s = state()
	if config.daily <= s.win_day then
		return nil
	end
	s.streak = (s.win_day == config.daily - 1) and s.streak + 1 or 1
	s.win_day = config.daily
	player_profile.save()
	return M.REWARD
end

-- ---------- modifiers in battle ----------

local active = nil

-- Called at every match start; nil for anything but a daily battle
function M.activate(config)
	active = config and config.daily_mod or nil
end

function M.active()
	return active
end

function M.tune_wind(wind_x)
	if active == "storm" then
		return (wind_x < 0 and -1 or 1) * math.random(STORM_WIND[1], STORM_WIND[2])
	end
	return wind_x
end

-- inventory_manager ammo overrides of one fighter
function M.tune_ammo(overrides)
	if active == "grenades" then
		return { only_grenade = true }
	end
	return overrides
end

function M.tune_hp(hp, max_hp)
	if active == "half_hp" then
		return math.ceil(hp / 2), math.ceil(max_hp / 2)
	end
	return hp, max_hp
end

-- A per-shot view of a weapon (weapons.get table or a levelled view of it)
function M.tune_weapon(weapon)
	local fields = nil
	if active == "double_damage" then
		fields = { "max_damage", "napalm_dps", "pepper_dps" }
	elseif active == "big_blasts" then
		fields = { "blast_radius", "crater_radius" }
	else
		return weapon
	end
	local scale = (active == "double_damage") and 2 or BLAST_SCALE
	local view = {}
	for _, key in ipairs(fields) do
		if weapon[key] then
			view[key] = weapon[key] * scale
		end
	end
	return setmetatable(view, { __index = weapon })
end

-- world_events: seconds between airdrops
function M.crate_interval(default)
	return (active == "crates") and CRATE_INTERVAL or default
end

-- Airdrops must not hand out weapons in a grenade-only battle
function M.medkits_only()
	return active == "grenades"
end

return M
