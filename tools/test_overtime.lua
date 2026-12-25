-- tools/test_overtime.lua
-- Unit test of lua_modules/overtime.lua outside Defold. Run from the project root:
--
--   luajit tools/test_overtime.lua
--
-- Exit code 1 on a failed check.

package.path = "./?.lua;" .. package.path
require("tools.engine_stubs")

local say = print
print = function() end -- module logs

local overtime = require("lua_modules.overtime")

local failures, checks = 0, 0
local function check(cond, what)
	checks = checks + 1
	if not cond then
		failures = failures + 1
		say("FAIL: " .. what)
	end
end

local function rounds(n)
	local last = 0
	for _ = 1, 2 * n do
		last = overtime.on_turn_end()
	end
	return last
end

-- ---------- damage ----------
overtime.reset(true)
check(overtime.damage_mult() == 1 and overtime.note() == nil and overtime.take_announcement() == nil, "calm start")
rounds(overtime.START_ROUND - 1)
check(overtime.damage_mult() == 1, "normal damage until the overtime round")
rounds(1)
check(overtime.damage_mult() == 1 + overtime.STEP, "first step")
check(overtime.note():find("25", 1, true), "note shows the bonus")
local a = overtime.take_announcement()
check(a and a.title and a.sub, "announced")
check(overtime.take_announcement() == nil, "once")
rounds(1)
check(overtime.damage_mult() == 1 + 2 * overtime.STEP, "grows every round")

local weapon = { max_damage = 40, napalm_dps = 10, blast_radius = 36 }
local view = overtime.tune_weapon(weapon)
check(view.max_damage == 60 and view.napalm_dps == 15 and view.blast_radius == 36, "damage only")
check(weapon.max_damage == 40, "the weapon table is untouched")

rounds(30)
check(overtime.damage_mult() == overtime.MAX_MULT, "capped")

-- ---------- drain ----------
overtime.reset(true)
rounds(overtime.DRAIN_ROUND - 1)
overtime.take_announcement()
check(overtime.on_turn_end() == 0, "nothing in the middle of a round")
check(overtime.on_turn_end() == overtime.DRAIN, "after the round")
a = overtime.take_announcement()
check(a and a.title ~= nil, "sudden death announced")
check(rounds(1) == 2 * overtime.DRAIN, "grows")

local function potato(team, hp, depot)
	return { team = team, hp = hp, is_alive = true, is_depot = depot }
end
local list = { potato(1, 50), potato(2, 10), potato(2, 100, true) }
local losses = overtime.drain(list, 15)
check(#losses == 2 and list[1].hp == 35 and list[2].hp == 0 and list[2].is_dying and list[3].hp == 100,
	"everyone pays, objects do not")

list = { potato(1, 10), potato(1, 12), potato(2, 20), potato(2, 8) }
overtime.drain(list, 30)
check(list[3].hp == 1 and list[3].is_alive, "the richer side keeps one")
check(not list[1].is_alive and not list[2].is_alive and not list[4].is_alive, "the others fall")

list = { potato(1, 10), potato(2, 10) }
overtime.drain(list, 30)
check(list[1].is_alive and not list[2].is_alive, "the player wins a tie")

list = { potato(1, 10) }
check(#overtime.drain(list, 30) == 0 and list[1].hp == 10, "a decided battle is left alone")

-- ---------- revive and switched off ----------
overtime.reset(true)
rounds(overtime.START_ROUND + 4)
overtime.after_revive()
check(overtime.damage_mult() == 1, "a revive buys calm rounds")

overtime.reset(false)
check(rounds(40) == 0 and overtime.damage_mult() == 1 and overtime.take_announcement() == nil, "off in duels")

if failures > 0 then
	say(string.format("%d of %d checks FAILED", failures, checks))
	os.exit(1)
end
say(string.format("all %d checks passed", checks))
