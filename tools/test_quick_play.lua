-- tools/test_quick_play.lua
-- Unit test of lua_modules/quick_play.lua, lua_modules/daily_challenge.lua and their profile
-- fields outside Defold. Run from the project root with LuaJIT (or Lua 5.1):
--
--   luajit tools/test_quick_play.lua
--
-- Exit code 1 on a failed check.

package.path = "./?.lua;" .. package.path

-- ---------- stubs ----------
local saved_file = {}
sys = {
	get_save_file = function() return "profile_save" end,
	load = function() return saved_file end,
	save = function() return true end,
}
package.loaded["lua_modules.i18n"] = { current_lang = "en", t = function(key) return key end }
-- what progression and the weapon database touch
hash = function(s) return "#" .. s end
vmath = { vector4 = function(x, y, z, w) return { x = x, y = y, z = z, w = w } end }
local silent = setmetatable({}, { __index = function() return function() end end })
package.loaded["main.gameanalytics"] = silent

local player_profile = require("lua_modules.player_profile")
local quick_play = require("lua_modules.quick_play")
local daily = require("lua_modules.daily_challenge")
local _print = print
print = function() end

-- ---------- tiny runner ----------
local failures, checks = 0, 0
local function check(cond, what)
	checks = checks + 1
	if not cond then
		failures = failures + 1
		_print("FAIL: " .. what)
	end
end

local function fresh_profile()
	saved_file = {}
	player_profile.load()
end

-- ---------- saves ----------
saved_file = { unlocked_skins = { classic = true }, points = 5 } -- a save from before these fields
player_profile.load()
check(quick_play.rating() == 0, "old save starts at rating 0")
check(daily.streak() == 0 and not daily.won_today(), "old save has no daily win")

-- ---------- rating ----------
fresh_profile()
math.randomseed(7)
check(quick_play.tier().id == "easy", "starts easy")
local first = quick_play.build_config()
check(first.quick_play and first.enemy_skill == "easy" and first.bot_difficulty == "easy", "easy bots")
check(first.blue_count == 2 and first.red_count == 2 and first.red_classes[2] == "recruit", "easy squads")

-- the player's own squad fights, at the training XP rate, with a bonus weapon each
check(first.use_squad and first.squad_training, "quick battle fields the squad")
check(#first.bonus_weapons == 2, "a bonus weapon per fighter")
local weapons = require("lua_modules.weapons")
for _, id in ipairs(quick_play.BONUS_WEAPONS) do
	local w = weapons.BY_ID[id]
	check(w and not w.internal and id ~= "grenade" and w.rarity ~= "legendary", "bonus weapon " .. id)
end
local squad = player_profile.get_squad()
squad[3] = { class_id = "recruit", xp = 0 }
local three = quick_play.build_config()
check(three.blue_count == 3 and three.red_count == 3 and #three.bonus_weapons == 3 and #three.red_classes == 3, "enemies match the squad")
squad[3] = nil

-- "Next battle" of a custom game: same settings on another arena
local custom = { opponent_type = "bot", potato_count = 3, biome = "grass", terrain_type = "hills" }
for _ = 1, 50 do
	local moved = quick_play.other_arena(custom)
	check(moved.biome ~= "grass" and moved.terrain_type ~= "hills" and moved.potato_count == 3, "another arena")
end
check(custom.biome == "grass", "the played config is untouched")

-- XP: the fielded squad earns the training rate, not the full one
local progression = require("lua_modules.progression")
local function squad_xp(training)
	fresh_profile()
	local fighters = {}
	for i = 1, 2 do
		fighters[i] = { team = 1, squad_slot = i, stats = { damage = 100, kills = 1 } }
	end
	local report = progression.finish_battle({ player_team = 1, potatoes = fighters, won = true, uses_squad = true, squad_training = training })
	return report.members[1].gained, report
end
local full = squad_xp(false)
local half, report = squad_xp(true)
check(half == math.floor(full * 0.5) and report.uses_squad and report.squad_training, "half XP for a quick battle")
fresh_profile()

local function play(won)
	local cfg = quick_play.build_config()
	quick_play.record(cfg, won)
	return cfg
end
play(true)
check(quick_play.rating() == 1, "a win adds one")
play(false)
check(quick_play.rating() == 0, "a loss costs one")
for _ = 1, 4 do play(true) end
play(false)
play(false)
check(quick_play.rating() == 4 - 1 - 2, "a second loss in a row costs two")
for _ = 1, 30 do play(true) end
check(quick_play.rating() == quick_play.MAX_RATING, "rating stops at the top")
local top = quick_play.build_config()
check(top.enemy_skill == "hard" and top.red_count == 2 and top.enemy_hp > first.enemy_hp and not top.red_classes, "hard at the top, as many as the squad")
for _ = 1, 30 do play(false) end
check(quick_play.rating() == quick_play.MIN_RATING, "rating stops at the bottom")

-- revive: the same battle reports twice, only the last result counts
fresh_profile()
play(true)
play(true)
local revived = quick_play.build_config()
quick_play.record(revived, false)
quick_play.record(revived, true)
check(quick_play.rating() == 3, "revived battle counts once")

-- lobby battles never move the rating
quick_play.record({ opponent_type = "bot" }, true)
quick_play.record(nil, true)
check(quick_play.rating() == 3, "custom battles leave the rating alone")

-- ---------- no immediate repeats ----------
local last_biome, last_relief, seen = nil, nil, {}
local repeats = false
for _ = 1, 500 do
	local cfg = quick_play.build_config()
	if cfg.biome == last_biome or cfg.terrain_type == last_relief then
		repeats = true
	end
	last_biome, last_relief = cfg.biome, cfg.terrain_type
	seen[cfg.terrain_type] = true
end
check(not repeats, "biome and relief never repeat back to back")
check(not seen.flat, "the training field is not a battle map")
local n = 0
for _ in pairs(seen) do n = n + 1 end
check(n == #quick_play.RELIEFS, "every relief comes up")

-- ---------- daily seed ----------
check(daily.day_of(1970, 1, 1) == 0 and daily.day_of(1970, 3, 1) == 59, "day numbers")
check(daily.day_of(2027, 1, 1) == daily.day_of(2026, 12, 31) + 1, "day numbers cross the year")

local function fingerprint(c)
	return table.concat({ c.daily_mod, c.daily_seed, c.biome, c.terrain_type, table.concat(c.blue_classes, "+") }, " ")
end
local d = daily.day_of(2026, 12, 25)
math.randomseed(1)
local a = fingerprint(daily.build_config(d))
math.randomseed(2)
check(a == fingerprint(daily.build_config(d)), "one day, one battle, whatever math.random did")
check(a ~= fingerprint(daily.build_config(d + 1)), "the next day differs")

local mods, cavern_crates, mirrored = {}, false, true
for day = d, d + 400 do
	local c = daily.build_config(day)
	mods[c.daily_mod] = true
	if c.daily_mod == "crates" and c.terrain_type == "cavern" then cavern_crates = true end
	if c.blue_classes ~= c.red_classes or #c.blue_classes ~= c.red_count then mirrored = false end
	if c.daily_mod == daily.info(day + 1).modifier then mirrored = false end
end
local count = 0
for _ in pairs(mods) do count = count + 1 end
check(count == #daily.MODIFIERS, "every modifier comes up")
check(not cavern_crates, "no airdrop day in a cavern")
check(mirrored, "mirrored squads, no modifier two days in a row")

-- seeded section repeats and hands math.random back
local real = math.random
daily.seed_begin(1234)
local x1, x2 = math.random(1, 1000), math.random()
daily.seed_end()
daily.seed_begin(1234)
check(math.random(1, 1000) == x1 and math.random() == x2, "same seed, same rolls")
daily.seed_end()
daily.seed_end()
check(math.random == real, "math.random restored")

-- ---------- reward once a day ----------
fresh_profile()
local today = daily.build_config(d)
check(daily.record(today, false) == nil and not daily.won_today(d), "a defeat pays nothing")
check(daily.record(today, true) == daily.REWARD, "the first win pays")
check(daily.won_today(d) and daily.streak(d) == 1, "won, streak 1")
check(daily.record(daily.build_config(d), true) == nil, "no second payout that day")
check(daily.record(daily.build_config(d - 1), true) == nil, "an older battle pays nothing")
check(daily.record(daily.build_config(d + 1), true) == daily.REWARD and daily.streak(d + 1) == 2, "next day extends the streak")
check(daily.streak(d + 2) == 2 and daily.streak(d + 3) == 0, "a missed day ends the streak")
check(daily.record(daily.build_config(d + 5), true) == daily.REWARD and daily.streak(d + 5) == 1, "and it starts again")
check(daily.record({ quick_play = true }, true) == nil, "other battles pay no daily bonus")

-- a cloud copy from before today's win must not reopen the reward
player_profile.apply_profile_data({ challenge = { win_day = d, streak = 9 } })
check(daily.won_today(d + 5), "older cloud copy ignored")

-- ---------- modifiers ----------
local gun = { max_damage = 40, blast_radius = 30, crater_radius = 20 }
local function with(mod)
	daily.activate({ daily_mod = mod })
end
daily.activate({ quick_play = true })
local hp, max_hp = daily.tune_hp(90, 100)
check(daily.tune_weapon(gun) == gun and daily.tune_wind(5) == 5 and hp == 90 and max_hp == 100
	and daily.tune_ammo(nil) == nil and daily.crate_interval(60) == 60, "no daily battle, no changes")
with("storm")
for _ = 1, 50 do
	local w = daily.tune_wind(-3)
	check(w <= -30 and w >= -45, "storm keeps the direction, blows hard")
end
with("grenades")
check(daily.tune_ammo({ bazooka = 3 }).only_grenade and daily.medkits_only(), "grenades only")
with("half_hp")
hp, max_hp = daily.tune_hp(95, 100)
check(hp == 48 and max_hp == 50, "half HP")
with("double_damage")
check(daily.tune_weapon(gun).max_damage == 80 and daily.tune_weapon(gun).blast_radius == 30, "double damage")
with("big_blasts")
check(daily.tune_weapon(gun).blast_radius == 45 and daily.tune_weapon(gun).crater_radius == 30
	and daily.tune_weapon(gun).max_damage == 40 and gun.blast_radius == 30, "big blasts, the database untouched")
with("crates")
check(daily.crate_interval(60) < 15, "crate rain")

_print(string.format("test_quick_play: %d checks, %d failures", checks, failures))
os.exit(failures == 0 and 0 or 1)
