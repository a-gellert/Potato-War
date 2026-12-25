-- lua_modules/campaign_tiers.lua
-- Campaign+: every won campaign raises profile.campaign_tier. Higher tiers field tougher enemies on
-- reshuffled terrain and pay more. Tier 0 is the hand-made campaign of level_config, untouched.
-- The enemy setup of a sector battle is computed only here (strategic_campaign.build_battle_config
-- feeds both the battle and the war map), so the map can never promise a different fight.

local player_profile = require("lua_modules.player_profile")
local level_config = require("lua_modules.level_config")

local M = {}

-- ---------- difficulty ----------

-- Enemy HP per tier; flat from tier 5 on, so late tiers stay winnable with maxed upgrades
local HP_MULT = { [0] = 1.0, 1.35, 1.45, 1.55, 1.65, 1.7 }
-- Enemy shot damage per tier: tougher enemies without longer battles. Kept low enough that a
-- developed fighter survives two hits: a one-shot kill feels unfair whatever the win rate says
local DAMAGE_MULT = { [0] = 1.0, 1.6, 1.8, 2.0, 2.2, 2.3 }
local SKILLS = { "easy", "normal", "hard" }
local SKILL_RANK = { easy = 1, normal = 2, hard = 3 }
local MAX_ENEMIES = 4
local MAX_WEAPON_BONUS = 3
M.TIER_MIN_HP = 90

local EARLY_CLASSES = { "recruit", "assault", "sapper", "sniper", "medic" }
local MID_CLASSES = { "assault", "sniper", "sapper_2", "artillery", "medic", "assault_2", "commando" }

-- Both lists are walked with a tier-dependent step, so a sector looks new on every tier
local PRESETS = {
	"hills", "floating_islands", "canyon_bridge", "cavern", "swiss_cheese", "islands",
	"bunkers", "pyramid_temple", "twin_peaks", "valley_caves", "crater_field", "mushroom_grove",
}
local BIOMES = { "grass", "desert", "arctic", "volcano", "alien" }

-- ---------- rewards ----------

local INCOME_PER_TIER = 0.10
local COINS_PER_TIER = 0.20
local REWARD_TIER_CAP = 4 -- rewards stop growing here
local GOLD_CRATE_TIER = 2 -- from this tier every sector victory drops a gold crate
local WIN_COINS = 1500
local WIN_COINS_PER_TIER = 500
local WIN_STARS = 3

function M.tier()
	local d = player_profile.data
	return math.max(0, math.floor(tonumber(d and d.campaign_tier) or 0))
end

-- Called once per won campaign, when the next one starts
function M.advance()
	player_profile.data.campaign_tier = M.tier() + 1
	player_profile.save()
	return M.tier()
end

local function reward_step(tier)
	return math.min(REWARD_TIER_CAP, tier or M.tier())
end

function M.income(base, tier)
	return math.floor((base or 0) * (1 + INCOME_PER_TIER * reward_step(tier)) + 0.5)
end

function M.battle_coins(base, tier)
	return math.floor((base or 0) * (1 + COINS_PER_TIER * reward_step(tier)) + 0.5)
end

function M.crate(crate_tier, tier)
	if (tier or M.tier()) >= GOLD_CRATE_TIER then
		return "gold"
	end
	return crate_tier
end

-- One-off prize for winning the campaign of this tier
function M.win_reward(tier)
	return { coins = WIN_COINS + WIN_COINS_PER_TIER * reward_step(tier), stars = WIN_STARS }
end

-- Pays the prize of the current tier once; nil when it was already paid. The caller checks that the
-- campaign is actually won.
function M.claim_win_reward()
	local d = player_profile.data
	local tier = M.tier()
	if (tonumber(d.campaign_wins_paid) or 0) > tier then
		return nil
	end
	d.campaign_wins_paid = tier + 1
	local reward = M.win_reward(tier)
	player_profile.add_points(reward.coins, "campaign") -- saves
	player_profile.add_stars(reward.stars, "battle")
	return reward
end

function M.hp_mult(tier)
	return HP_MULT[math.min(tier or M.tier(), #HP_MULT)]
end

-- Sectors 12+ are already the hardest: the bonus is weighted so
-- that no sector of a later campaign is either a walkover or a wall
function M.damage_mult(tier, sector_id)
	local bonus = DAMAGE_MULT[math.min(tier or M.tier(), #DAMAGE_MULT)] - 1
	local weight = (sector_id == 18 and 0.1) or (sector_id <= 11 and 1) or 0.5 -- 18: the final boss is a wall already
	return 1 + bonus * weight
end

function M.weapon_level(sector_id, tier)
	local base = 1 + math.floor((sector_id - 1) / 6)
	return math.min(5, base + math.min(MAX_WEAPON_BONUS, tier or M.tier()))
end

local function class_pool(sector_id)
	if sector_id <= 4 then
		return EARLY_CLASSES
	elseif sector_id <= 11 then
		return MID_CLASSES
	end
	return level_config.ELITE_CLASSES
end

local function terrain_for(sector_id, tier, original)
	local i = ((sector_id - 1) * 5 + tier * 7) % #PRESETS + 1
	if PRESETS[i] == original then
		i = i % #PRESETS + 1
	end
	return PRESETS[i]
end

-- Enemies and arena of one sector battle. battle_type: "assault" | "defense"
function M.setup(sector, battle_type, tier)
	tier = tier or M.tier()
	local id = sector.id
	local cfg = level_config.get(id)
	local count = (battle_type == "assault") and (cfg.enemy_count or sector.garrison or 2) or 2
	-- A veteran squad is met in numbers: one enemy more, two from tier 2
	if tier > 0 then
		count = math.min(MAX_ENEMIES, count + math.min(tier, 2))
	end

	local base_hp = cfg.enemy_hp
	local pool = class_pool(id)
	local mult = M.hp_mult(tier)
	local classes, hp = {}, {}
	for i = 1, count do
		local h = base_hp
		if type(base_hp) == "table" then
			h = base_hp[i] or base_hp[#base_hp]
		end
		h = h or 100
		if tier > 0 then
			h = math.max(h, M.TIER_MIN_HP) -- the first sectors must still stand up to a veteran squad
		end
		hp[i] = math.floor(h * mult + 0.5)
		if tier > 0 then
			classes[i] = pool[(id + tier * 3 + i) % #pool + 1]
		else
			-- A defense of a one-enemy sector still needs a second attacker the map can show
			classes[i] = cfg.enemy_classes[i] or "recruit"
		end
	end

	local skill = level_config.normalize_skill(cfg.enemy_skill)
	-- A counter-attack is led by better shots than the garrison
	local bump = math.min(tier, 2) + ((battle_type == "defense") and 1 or 0)
	skill = SKILLS[math.min(#SKILLS, SKILL_RANK[skill] + bump)]

	local terrain = cfg.terrain_type or sector.terrain_preset
	local biome = cfg.biome or sector.biome
	if tier > 0 then
		terrain = terrain_for(id, tier, terrain)
		biome = BIOMES[((sector.region or 1) - 1 + tier) % #BIOMES + 1]
	end

	return {
		enemy_count = count,
		enemy_classes = classes,
		enemy_hp = hp,
		enemy_skill = skill,
		enemy_weapon_level = M.weapon_level(id, tier),
		terrain = terrain,
		biome = biome,
	}
end

-- Debug builds only (main.script): potato_war.campaign_tier=N, potato_war.campaign_won=1
function M.debug_setup(territory_map) -- passed in: territory_map requires this module
	local tier = sys.get_config_int("potato_war.campaign_tier", -1)
	if tier >= 0 then
		player_profile.data.campaign_tier = tier
		player_profile.data.campaign_wins_paid = tier
	end
	if sys.get_config_int("potato_war.campaign_won", 0) == 1 then
		for _, s in pairs(territory_map.get_sectors()) do
			s.owner = "blue"
			s.under_attack = false
		end
		territory_map.save_to_profile()
	end
end

return M
