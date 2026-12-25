-- tools/sim_economy.lua
-- Coin economy simulation on the game's own modules: the war map (strategic_campaign), battle
-- rewards and crates (progression), daily supplies and rewarded coins (daily_rewards), upgrade
-- prices (meta_progression) and hats (player_profile). Only the player's behaviour is made up here.
-- Run from the project root:
--
--   luajit tools/sim_economy.lua [--rows=30] [--seeds=60] [--meta=<other meta_progression.lua>] [--no-tiers]
--
-- --meta and --no-tiers give a "before" picture: old prices, every campaign at tier 0.

package.path = "./?.lua;" .. package.path
require("tools.engine_stubs")

local opt = { rows = 30, seeds = 60 }
for _, a in ipairs(arg) do
	local k, v = a:match("^%-%-([%w%-]+)=?(.*)$")
	if k then opt[k] = (v ~= "" and v) or true end
end
opt.rows, opt.seeds = tonumber(opt.rows), tonumber(opt.seeds)

local out = print
print = function() end -- module logs

if opt.meta then
	package.loaded["lua_modules.meta_progression"] = assert(loadfile(opt.meta))()
end

local constants = require("lua_modules.constants")
local player_profile = require("lua_modules.player_profile")
local progression = require("lua_modules.progression")
local meta = require("lua_modules.meta_progression")
local daily = require("lua_modules.daily_rewards")
local achievements = require("lua_modules.achievements")
local campaign_tiers = require("lua_modules.campaign_tiers")
local territory_map = require("lua_modules.territory_map")
local strategic = require("lua_modules.strategic_campaign")

-- ---------- player types (assumptions) ----------
local TYPES = {
	{ name = "casual", win = 0.70, flawless = 0.20, per_day = 4, x2_loot = 0, x2_daily = false, ad_coins = 0 },
	{ name = "regular", win = 0.80, flawless = 0.30, per_day = 7, x2_loot = 0, x2_daily = false, ad_coins = 0 },
	{ name = "ad-watcher", win = 0.80, flawless = 0.30, per_day = 7, x2_loot = 0.6, x2_daily = true, ad_coins = 3 },
}
local WIN_DROP_PER_TIER = 0.04 -- tougher tiers are lost a bit more often
local ACHIEVEMENT_CHANCE = { long_shot = 0.20, one_shot = 0.06, water_kill = 0.10, double_kill = 0.04, clutch = 0.05 }
local BARREL_CHANCE, BARREL_COINS = 0.25, 25 -- main/entities/barrel/barrel.script
local ONBOARDING = { 100, 150 } -- SEAMLESS_REWARDS in match_results.lua
local MAX_CAMPAIGNS = 7
local UPGRADES = { meta.UPGRADE_MAX_HP, meta.UPGRADE_STARTING_WEAPON, meta.UPGRADE_HP_REGEN }
local SHORT = { max_hp = "HP", starting_weapon = "arsenal", hp_regen = "regen" }

local function chance(p)
	return math.random() < p
end

-- ---------- coin bookkeeping ----------
local ledger -- coins by source
local real_add_points = player_profile.add_points
player_profile.add_points = function(amount, reason)
	if ledger and (amount or 0) > 0 then
		ledger[reason or "other"] = (ledger[reason or "other"] or 0) + amount
	end
	return real_add_points(amount, reason)
end

local function earned()
	local sum = 0
	for _, v in pairs(ledger) do sum = sum + v end
	return sum
end

-- ---------- spending ----------
local function cheapest_meta()
	local best, cost
	for _, id in ipairs(UPGRADES) do
		local c = meta.get_upgrade_cost(id)
		if c > 0 and (not cost or c < cost) then
			best, cost = id, c
		end
	end
	return best, cost
end

local function meta_levels()
	local sum = 0
	for _, id in ipairs(UPGRADES) do sum = sum + meta.get_level(id) end
	return sum
end

local function meta_maxed()
	return cheapest_meta() == nil
end

-- A sensible player: the cheapest permanent upgrade first; a weapon level when it costs little next
-- to the upgrade being saved for; a hat now and then from spare coins
local function spend(bought)
	while true do
		local id, cost = cheapest_meta()
		if not id or player_profile.get_points() < cost then break end
		meta.buy_upgrade(id)
		bought[#bought + 1] = SHORT[id] .. meta.get_level(id) .. " " .. cost
	end
	local _, goal = cheapest_meta()
	for _, w in ipairs(require("lua_modules.weapons").PLAYER_LIST) do
		if progression.can_upgrade(w.id) then
			local c = progression.upgrade_cost(w.id).coins
			if not goal or c <= goal * 0.25 then
				progression.upgrade_weapon(w.id)
				bought[#bought + 1] = w.id .. " lv" .. progression.weapon_level(w.id) .. " " .. c
				break
			end
		end
	end
	for _, h in ipairs(player_profile.SKINS) do
		if h.price > 0 and not player_profile.is_skin_unlocked(h.id) and player_profile.get_points() >= 4 * h.price then
			player_profile.buy_skin(h.id)
			bought[#bought + 1] = "hat " .. h.id .. " " .. h.price
			break
		end
	end
	while player_profile.get_next_potato_unlock_cost() and player_profile.get_stars() >= player_profile.get_next_potato_unlock_cost() do
		player_profile.unlock_next_potato()
	end
end

-- ---------- battles ----------
local function potatoes(won)
	local list = {}
	for i = 1, #player_profile.get_squad() do
		list[i] = { team = constants.TEAM_BLUE, squad_slot = i,
			stats = { damage = math.random(20, 140), kills = (won and chance(0.45)) and 1 or 0 } }
	end
	return list
end

local function achievement_coins(won, flawless)
	local coins = 0
	for id, p in pairs(ACHIEVEMENT_CHANCE) do
		if (won or id ~= "clutch") and chance(p) then
			coins = coins + achievements.DEFINITIONS[id].points
		end
	end
	if won and flawless then
		coins = coins + achievements.DEFINITIONS.flawless.points
	end
	return coins
end

local function next_sector()
	for id, s in pairs(territory_map.get_sectors()) do
		if s.owner == "blue" and s.under_attack then
			return id
		end
	end
	return strategic.get_available_targets()[1].id
end

local function claim_daily(kind, day)
	player_profile.data.daily = { last_day = math.floor(os.time() / 86400) - 1, streak = day - 1 }
	local loot = daily.claim()
	if loot and kind.x2_daily then
		daily.double(loot)
	end
	player_profile.data.ad_coins = nil
	for _ = 1, kind.ad_coins do
		daily.grant_ad_coins()
	end
end

-- One battle, the way match_results pays it. Returns true when it won the campaign.
local function play(kind, number)
	if number <= 2 then -- the training ground and the guided island battle
		player_profile.add_points(ONBOARDING[number], "onboarding")
		player_profile.unlock_hat(number == 1 and "cap" or "bandana")
		progression.finish_battle({ player_team = constants.TEAM_BLUE, potatoes = potatoes(true), won = true,
			flawless = true, is_tutorial = (number == 1) })
		return false
	end
	local sid = next_sector()
	strategic.prepare_battle(sid)
	local won = chance(kind.win - WIN_DROP_PER_TIER * math.min(3, campaign_tiers.tier()))
	local flawless = won and chance(kind.flawless)
	local extra = achievement_coins(won, flawless) + (chance(BARREL_CHANCE) and BARREL_COINS or 0)
	if extra > 0 then
		player_profile.add_points(extra, "achievement")
	end
	if won then
		player_profile.add_stars(flawless and 2 or 1, "battle")
	end
	local outcome = strategic.resolve_battle(won and constants.TEAM_BLUE or constants.TEAM_RED, 0)
	local report = progression.finish_battle({ player_team = constants.TEAM_BLUE, potatoes = potatoes(won), won = won,
		flawless = flawless, uses_squad = true, sector_level = sid })
	if report.loot and chance(kind.x2_loot) then
		progression.apply_loot(progression.double_loot(report.loot), { extra_copy = true })
	end
	return outcome.campaign_won == true, outcome.campaign_lost == true
end

local function new_campaign()
	strategic.start_new_campaign()
	if opt["no-tiers"] then
		player_profile.data.campaign_tier = 0
		player_profile.data.campaign_wins_paid = 0
	end
end

local function run(kind, seed)
	math.randomseed(seed * 7919)
	player_profile.load()
	ledger = {}
	new_campaign()
	local r = { rows = {}, gaps = {}, campaigns = {} }
	local campaign, last_buy, day, start_earned, start_battle = 1, 0, 0, 0, 0
	local last_meta = 0
	r.meta_gaps = {}
	for n = 1, 600 do
		local before = earned()
		if (n - 1) % kind.per_day == 0 then
			day = day + 1
			claim_daily(kind, day)
		end
		local won, lost = play(kind, n)
		local bought = {}
		local levels = meta_levels()
		spend(bought)
		if meta_levels() > levels then
			if campaign == 1 then
				if last_meta > 0 then r.meta_gaps[#r.meta_gaps + 1] = n - last_meta end
			end
			last_meta = n
		end
		if campaign == 1 then r.meta_c1 = meta_levels() end
		if #bought > 0 then
			if campaign == 1 then
				r.first = r.first or n
				if last_buy > 0 then r.gaps[#r.gaps + 1] = n - last_buy end
			end
			last_buy = n
		end
		r.rows[n] = { coins = earned() - before, total = earned(), wallet = player_profile.get_points(), bought = bought,
			campaign = campaign }
		if not r.maxed and meta_maxed() then
			local owned = 0
			for _, s in pairs(territory_map.get_sectors()) do
				if s.owner == "blue" then owned = owned + 1 end
			end
			-- campaigns played, counting the current one by the share of the island taken
			r.maxed = (campaign - 1) + (won and 1 or math.max(0, owned - 2) / 16)
			r.maxed_battle = n
		end
		if won or lost then
			if won then
				r.campaigns[campaign] = { battles = n - start_battle, coins = earned() - start_earned }
				campaign, start_earned, start_battle = campaign + 1, earned(), n
			end
			new_campaign()
		end
		if campaign > MAX_CAMPAIGNS or (r.maxed and campaign > 3) then break end
	end
	r.ledger = ledger
	return r
end

local function median(list)
	if #list == 0 then return nil end
	table.sort(list)
	return list[math.floor((#list + 1) / 2)]
end

local total_cost = 0
for _, id in ipairs(UPGRADES) do
	for _, c in ipairs(meta.UPGRADES[id].costs) do total_cost = total_cost + c end
end
out(string.format("Permanent upgrades cost %d coins%s", total_cost, opt["no-tiers"] and " (no Campaign+ tiers)" or ""))

for _, kind in ipairs(TYPES) do
	local results = {}
	for s = 1, opt.seeds do results[s] = run(kind, s) end
	local function med(f)
		local list = {}
		for _, r in ipairs(results) do
			local v = f(r)
			if v then list[#list + 1] = v end
		end
		return median(list), #list
	end

	out("")
	out("== " .. kind.name .. " ==")
	out("battle  coins  earned  wallet  bought (coins/earned: median of " .. opt.seeds .. " runs; purchases: run 1)")
	for n = 1, opt.rows do
		local row = results[1].rows[n]
		if row then
			out(string.format("%5d  %5d  %6d  %6d  %s", n,
				med(function(r) return r.rows[n] and r.rows[n].coins end),
				med(function(r) return r.rows[n] and r.rows[n].total end),
				med(function(r) return r.rows[n] and r.rows[n].wallet end),
				table.concat(row.bought, ", ")))
		end
	end
	local gaps = {}
	for _, r in ipairs(results) do
		for _, g in ipairs(r.gaps) do gaps[#gaps + 1] = g end
	end
	table.sort(gaps)
	local sum = 0
	for _, g in ipairs(gaps) do sum = sum + g end
	out(string.format("first purchase: battle %d; campaign 1 gap between purchases: mean %.1f, 90th percentile %d battles",
		med(function(r) return r.first end), sum / math.max(1, #gaps), gaps[math.max(1, math.floor(#gaps * 0.9))] or 0))
	local mg = {}
	for _, r in ipairs(results) do
		for _, g in ipairs(r.meta_gaps) do mg[#mg + 1] = g end
	end
	table.sort(mg)
	sum = 0
	for _, g in ipairs(mg) do sum = sum + g end
	out(string.format("campaign 1: %d of 15 permanent levels bought, one every %.1f battles (90th percentile %d)",
		med(function(r) return r.meta_c1 end), sum / math.max(1, #mg), mg[math.max(1, math.floor(#mg * 0.9))] or 0))
	for c = 1, 3 do
		local coins, n = med(function(r) return r.campaigns[c] and r.campaigns[c].coins end)
		if coins then
			out(string.format("campaign %d: %d battles, %d coins earned", c,
				med(function(r) return r.campaigns[c] and r.campaigns[c].battles end), coins))
		end
	end
	local maxed, n = med(function(r) return r.maxed end)
	if maxed then
		out(string.format("all permanent upgrades: after %.1f campaigns (battle %d), %d/%d runs got there", maxed,
			med(function(r) return r.maxed_battle end), n, opt.seeds))
	else
		out("all permanent upgrades: never within " .. MAX_CAMPAIGNS .. " campaigns")
	end
	local parts = {}
	for reason, v in pairs(results[1].ledger) do parts[#parts + 1] = reason .. " " .. v end
	table.sort(parts)
	out("coin sources, run 1: " .. table.concat(parts, ", "))
end
