-- tools/test_campaign_plus.lua
-- Campaign+: the tier grows only after a win, battle setups stay valid for tiers 0..10, tier 0 is the
-- hand-made campaign and saves from before Campaign+ load. Run from the project root:
--
--   luajit tools/test_campaign_plus.lua

package.path = "./?.lua;" .. package.path
local stubs = require("tools.engine_stubs")
local print_ = print
print = function() end -- module logs

local constants = require("lua_modules.constants")
local classes = require("lua_modules.classes")
local i18n = require("lua_modules.i18n")
local level_config = require("lua_modules.level_config")
local player_profile = require("lua_modules.player_profile")
local campaign_tiers = require("lua_modules.campaign_tiers")
local territory_map = require("lua_modules.territory_map")
local strategic = require("lua_modules.strategic_campaign")

local failures, checks = 0, 0
local function check(cond, what)
	checks = checks + 1
	if not cond then
		failures = failures + 1
		print_("FAIL: " .. what)
	end
end

local function set_owners(owner, except)
	for id, s in pairs(territory_map.get_sectors()) do
		s.owner = (except and except[id]) or owner
		s.under_attack = false
	end
	territory_map.save_to_profile()
end

local function same_list(a, b, n)
	for i = 1, n do
		if a[i] ~= b[i] then return false end
	end
	return true
end

-- ---------- old saves ----------
stubs.save_table = { unlocked_skins = { classic = true }, points = 500, campaign_turn = 7 }
player_profile.load()
check(player_profile.data.campaign_tier == 0, "old save: tier 0")
check(player_profile.data.campaign_wins_paid == 0, "old save: no prize paid yet")
player_profile.data.campaign_tier = 2
player_profile.apply_profile_data({ points = 100 })
check(player_profile.data.campaign_tier == 2, "old cloud copy keeps the local tier")
player_profile.apply_profile_data({ campaign_tier = "3", campaign_wins_paid = 3 })
check(player_profile.data.campaign_tier == 3, "cloud tier is applied")
stubs.save_table = { unlocked_skins = { classic = true }, campaign_tier = 4, campaign_wins_paid = 4 }
player_profile.load()
check(campaign_tiers.tier() == 4, "saved tier survives a load")

-- ---------- tier 0 is today's campaign ----------
stubs.save_table = nil
player_profile.load()
territory_map.reset_map()
for id = 1, level_config.count() do
	local s = territory_map.get_sector(id)
	local lvl = level_config.get(id)
	local cfg = strategic.build_battle_config(s, "assault")
	local what = "tier 0, sector " .. id
	check(cfg.enemy_count == lvl.enemy_count and cfg.red_count == lvl.enemy_count, what .. ": count")
	check(same_list(cfg.enemy_classes, lvl.enemy_classes, lvl.enemy_count), what .. ": classes")
	check(same_list(cfg.enemy_hp, lvl.enemy_hp, lvl.enemy_count), what .. ": hp")
	check(cfg.enemy_skill == lvl.enemy_skill, what .. ": skill")
	check(cfg.terrain_preset == lvl.terrain_type and cfg.biome == lvl.biome, what .. ": arena")
	check(cfg.enemy_weapon_level == 1 + math.floor((id - 1) / 6), what .. ": weapon level")
	check(cfg.income_reward == s.income, what .. ": income")
	local def = strategic.build_battle_config(s, "defense")
	check(def.enemy_count == 2 and #def.enemy_classes == 2 and #def.enemy_hp == 2, what .. ": defense has two defined enemies")
end

-- ---------- tiers 0..10 ----------
local SKILL = { easy = 1, normal = 2, hard = 3 }
local BIOME = { grass = true, desert = true, arctic = true, volcano = true, alien = true }
local previous = {}
for tier = 0, 10 do
	player_profile.data.campaign_tier = tier
	for id = 1, level_config.count() do
		local s = territory_map.get_sector(id)
		for _, kind in ipairs({ "assault", "defense" }) do
			local cfg = strategic.build_battle_config(s, kind)
			local what = string.format("tier %d, sector %d, %s", tier, id, kind)
			local n = cfg.enemy_count
			check(n >= 1 and n <= 4, what .. ": count " .. n)
			check(#cfg.enemy_classes == n and #cfg.enemy_hp == n, what .. ": full enemy lists")
			for i = 1, n do
				check(classes.CLASSES[cfg.enemy_classes[i]] ~= nil, what .. ": class " .. tostring(cfg.enemy_classes[i]))
				check(cfg.enemy_hp[i] >= 40 and cfg.enemy_hp[i] <= 340, what .. ": hp " .. cfg.enemy_hp[i])
			end
			check(SKILL[cfg.enemy_skill] ~= nil, what .. ": skill")
			check(cfg.enemy_weapon_level >= 1 and cfg.enemy_weapon_level <= 5, what .. ": weapon level")
			check(BIOME[cfg.biome] == true, what .. ": biome")
			check(i18n.t("ter_" .. cfg.terrain_preset) ~= "ter_" .. cfg.terrain_preset, what .. ": terrain " .. cfg.terrain_preset)
			local again = strategic.build_battle_config(s, kind)
			check(again.terrain_preset == cfg.terrain_preset and again.biome == cfg.biome
				and same_list(again.enemy_classes, cfg.enemy_classes, n), what .. ": deterministic")
			local key = kind .. id
			local p = previous[key]
			if p then
				check(cfg.enemy_hp[1] >= p.enemy_hp[1], what .. ": hp never drops")
				check(SKILL[cfg.enemy_skill] >= SKILL[p.enemy_skill], what .. ": skill never drops")
				check(cfg.enemy_weapon_level >= p.enemy_weapon_level, what .. ": weapons never drop")
				check(cfg.terrain_preset ~= p.terrain_preset, what .. ": arena changes between tiers")
			end
			previous[key] = cfg
		end
	end
end

-- ---------- the tier grows only after a win ----------
player_profile.load()
strategic.start_new_campaign()
check(campaign_tiers.tier() == 0, "restart of an unfinished campaign: no tier")
set_owners("red")
check(strategic.claim_win_reward() == nil, "no prize for a lost campaign")
strategic.start_new_campaign()
check(campaign_tiers.tier() == 0, "after a defeat: no tier")

-- win through the real battle result: everything is ours but sector 18
set_owners("blue", { [18] = "red" })
territory_map.set_under_attack(17, true)
strategic.prepare_battle(18)
local coins, stars = player_profile.get_points(), player_profile.get_stars()
local outcome = strategic.resolve_battle(constants.TEAM_BLUE, 0)
check(outcome.campaign_won == true, "last sector wins the campaign")
check(outcome.tier_reward and player_profile.get_points() == coins + outcome.tier_reward.coins
	and player_profile.get_stars() == stars + outcome.tier_reward.stars, "victory prize paid")
check(territory_map.get_sector(17).under_attack == false, "no alarm left on a won map")
check(strategic.claim_win_reward() == nil, "prize is paid once")
check(campaign_tiers.tier() == 0, "tier waits for the new campaign")
strategic.start_new_campaign()
check(campaign_tiers.tier() == 1, "new campaign after a win: tier 1")
strategic.start_new_campaign()
check(campaign_tiers.tier() == 1, "second restart: still tier 1")

-- a map won before Campaign+ existed pays on the next start
set_owners("blue")
coins = player_profile.get_points()
strategic.start_new_campaign()
check(campaign_tiers.tier() == 2 and player_profile.get_points() > coins + 1500, "old won map: prize and tier")

-- ---------- income ----------
player_profile.load()
strategic.start_new_campaign()
coins = player_profile.get_points()
strategic.prepare_battle(3)
outcome = strategic.resolve_battle(constants.TEAM_RED, 0)
check(outcome.income == 0 and player_profile.get_points() == coins, "a lost battle pays no income")
strategic.prepare_battle(3)
outcome = strategic.resolve_battle(constants.TEAM_BLUE, 0)
check(outcome.income > 0 and player_profile.get_points() == coins + outcome.income, "a won battle pays income once")
player_profile.data.campaign_tier = 2
check(territory_map.get_income("blue") > campaign_tiers.income(territory_map.get_income("blue"), 0) * 0.99, "income with tier")
check(campaign_tiers.battle_coins(100, 0) == 100 and campaign_tiers.battle_coins(100, 9) == 180, "battle coins per tier")
check(campaign_tiers.crate("steel", 0) == "steel" and campaign_tiers.crate("steel", 2) == "gold", "crate per tier")

-- ---------- map graph ----------
for id, s in pairs(territory_map.DEFAULT_SECTORS) do
	for _, nid in ipairs(s.neighbors) do
		local back = false
		for _, m in ipairs(territory_map.DEFAULT_SECTORS[nid].neighbors) do
			back = back or (m == id)
		end
		check(back, "road " .. id .. "-" .. nid .. " is two-way")
	end
end

print_(string.format("%d checks, %d failures", checks, failures))
os.exit(failures == 0 and 0 or 1)
