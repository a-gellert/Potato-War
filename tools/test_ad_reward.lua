-- tools/test_ad_reward.lua
-- Unit test of lua_modules/ad_reward.lua and lua_modules/gui_queue.lua outside Defold: the platform,
-- the clock and the "ad on screen" flag are stubbed, so every answer order the portals produce can
-- be replayed. Run from the project root with LuaJIT (or Lua 5.1):
--
--   luajit tools/test_ad_reward.lua
--
-- Exit code 1 on a failed check.

package.path = "./?.lua;" .. package.path

-- ---------- stubs ----------
local clock = 1000
socket = { gettime = function() return clock end }
sys = { get_engine_info = function() return { is_debug = false } end }
package.loaded["lua_modules.i18n"] = { t = function(key) return key end }

local sdk = { ad_showing = false, rewarded_supported = true }
function sdk.is_rewarded_supported() return sdk.rewarded_supported end
package.loaded["main.sdk"] = sdk

local pending = nil -- callback of the ad the "platform" is showing
local requests = 0
local sync_answer = nil -- when set, the platform answers inside rewarded_break
package.loaded["lua_modules.game_state"] = {
	rewarded_break = function(cb)
		requests = requests + 1
		if sync_answer ~= nil then
			cb(sync_answer)
		else
			pending = cb
		end
	end,
}

local gui_queue = require("lua_modules.gui_queue")
local ad_reward = require("lua_modules.ad_reward")
local _print = print
print = function() end -- silence the module log

-- ---------- tiny runner ----------
local failures, checks = 0, 0
local function check(cond, what)
	checks = checks + 1
	if not cond then
		failures = failures + 1
		_print("FAIL: " .. what)
	end
end
local function reset()
	gui_queue._reset()
	ad_reward._reset()
	pending, requests, sync_answer = nil, 0, nil
	sdk.ad_showing = false
	clock = 1000
end
local function case(name, fn)
	reset()
	local ok, err = pcall(fn)
	if not ok then
		failures = failures + 1
		_print("FAIL: " .. name .. ": " .. tostring(err))
	end
end

local function recorder()
	local log = {}
	return log, {
		grant = function() log[#log + 1] = "grant" end,
		present = function() log[#log + 1] = "present" end,
		failed = function() log[#log + 1] = "failed" end,
	}
end

-- ---------- cases ----------
case("reward under the ad is granted at once and drawn after the ad closes", function()
	local gui, log, h = {}, recorder()
	check(ad_reward.show(gui, "k", h) == true, "show returns true")
	sdk.ad_showing = true
	pending(true) -- Playgama: "rewarded" while the ad is still up, from main.script
	check(log[1] == "grant" and #log == 1, "grant runs in the callback")
	check(not ad_reward.is_waiting("k"), "request no longer waiting after the answer")
	ad_reward.flush(gui)
	check(#log == 1, "present waits while the ad is on screen")
	sdk.ad_showing = false
	ad_reward.flush(gui)
	check(log[2] == "present" and #log == 2, "present runs once the ad has closed")
	ad_reward.flush(gui)
	check(#log == 2, "present runs once")
end)

case("a stuck ad flag cannot hide the result", function()
	local gui, log, h = {}, recorder()
	ad_reward.show(gui, "k", h)
	sdk.ad_showing = true
	pending(true)
	clock = clock + ad_reward.PRESENT_GRACE + 0.1
	ad_reward.flush(gui)
	check(log[2] == "present", "present runs after PRESENT_GRACE even if ad_showing stays true")
end)

case("no reward: failed is drawn, nothing granted", function()
	local gui, log, h = {}, recorder()
	ad_reward.show(gui, "k", h)
	pending(false)
	ad_reward.flush(gui)
	check(#log == 1 and log[1] == "failed", "only failed runs")
	check(ad_reward.show(gui, "k", h) == true, "a new request is possible after a failure")
end)

case("failed is told whether the player closed the ad early", function()
	local gui, got = {}, {}
	local h = { failed = function(skipped) got[#got + 1] = skipped end }
	sdk.reward_skipped = true
	ad_reward.show(gui, "k", h)
	pending(false)
	ad_reward.flush(gui)
	sdk.reward_skipped = false
	ad_reward.show(gui, "k", h)
	pending(false)
	ad_reward.flush(gui)
	check(got[1] == true and got[2] == false, "skipped, then unavailable")
	check(ad_reward.fail_text(true) == "flow_ad_skipped" and ad_reward.fail_text(false) == "ui_ad_none", "two messages")
end)

case("second tap while the ad runs is ignored", function()
	local gui, log, h = {}, recorder()
	check(ad_reward.show(gui, "k", h) == true, "first tap requests")
	check(ad_reward.show(gui, "k", h) == false, "second tap is refused")
	check(requests == 1, "the platform was asked once")
	check(ad_reward.is_waiting("k"), "waiting while the ad runs")
	check(ad_reward.show(gui, "other", h) == true, "another key is independent")
end)

case("platform answers twice: granted once", function()
	local gui, log, h = {}, recorder()
	ad_reward.show(gui, "k", h)
	local cb = pending
	cb(true)
	cb(true)
	cb(false)
	ad_reward.flush(gui)
	check(#log == 2 and log[1] == "grant" and log[2] == "present", "one grant, one present")
end)

case("synchronous answer inside rewarded_break", function()
	local gui, log, h = {}, recorder()
	sync_answer = true
	ad_reward.show(gui, "k", h)
	check(log[1] == "grant", "granted during show()")
	ad_reward.flush(gui)
	check(log[2] == "present", "drawn on the next flush")
end)

case("silent platform: button comes back, a late reward still counts", function()
	local gui, log, h = {}, recorder()
	ad_reward.show(gui, "k", h)
	clock = clock + ad_reward.MAX_WAIT + 1
	ad_reward.flush(gui)
	check(log[1] == "failed", "failed after MAX_WAIT without an answer")
	check(not ad_reward.is_waiting("k"), "not waiting any more")
	pending(true)
	ad_reward.flush(gui)
	check(log[2] == "grant" and log[3] == "present", "late reward granted and drawn")
end)

case("silent platform then a late failure: failed is not repeated", function()
	local gui, log, h = {}, recorder()
	ad_reward.show(gui, "k", h)
	clock = clock + ad_reward.MAX_WAIT + 1
	ad_reward.flush(gui)
	pending(false)
	ad_reward.flush(gui)
	check(#log == 1, "a single failed")
end)

case("the SDK gave up, then the ad opened after all: granted once", function()
	local gui, log, h = {}, recorder()
	ad_reward.show(gui, "k", h)
	pending(false)
	ad_reward.flush(gui)
	pending(true)
	pending(true)
	ad_reward.flush(gui)
	check(#log == 3 and log[1] == "failed" and log[2] == "grant" and log[3] == "present", "late reward paid once")
end)

case("grant error: the player is told it failed", function()
	local gui, log = {}, {}
	ad_reward.show(gui, "k", {
		grant = function() error("boom") end,
		present = function() log[#log + 1] = "present" end,
		failed = function() log[#log + 1] = "failed" end,
	})
	pending(true)
	ad_reward.flush(gui)
	check(#log == 1 and log[1] == "failed", "failed instead of present")
end)

case("results go to the GUI that asked", function()
	local menu, results = {}, {}
	local log, h = recorder()
	ad_reward.show(results, "k", h)
	pending(true)
	ad_reward.flush(menu)
	check(#log == 1, "another GUI's flush does not draw it")
	ad_reward.flush(results)
	check(log[2] == "present", "the owner draws it")
end)

case("gui_queue keeps order and reports errors after running the rest", function()
	local gui, log = {}, {}
	gui_queue.post(gui, function() log[#log + 1] = 1 end)
	gui_queue.post(gui, function() error("bad presenter") end)
	gui_queue.post(gui, function() log[#log + 1] = 3 end)
	local ok, err = pcall(gui_queue.flush, gui)
	check(not ok and tostring(err):find("bad presenter", 1, true) ~= nil, "error re-raised")
	check(log[1] == 1 and log[2] == 3, "work around the error still ran, in order")
	check(not gui_queue.pending(gui), "queue empty")
end)

case("gui_queue holds later work behind held work", function()
	local gui, log = {}, {}
	local hold = true
	gui_queue.post(gui, function() log[#log + 1] = "a" end, { hold = function() return hold end, max_hold = 5 })
	gui_queue.post(gui, function() log[#log + 1] = "b" end)
	gui_queue.flush(gui)
	check(#log == 0, "nothing runs while the first item holds")
	hold = false
	gui_queue.flush(gui)
	check(log[1] == "a" and log[2] == "b", "both run in order once released")
end)

case("available() follows the platform, debug builds always offer", function()
	sdk.rewarded_supported = true
	check(ad_reward.available() == true, "supported")
	sdk.rewarded_supported = false
	check(ad_reward.available() == false, "unsupported in release")
	sys.get_engine_info = function() return { is_debug = true } end
	check(ad_reward.available() == true, "debug build offers anyway")
	sys.get_engine_info = function() return { is_debug = false } end
	sdk.rewarded_supported = true
end)

_print(string.format("%d checks, %d failed", checks, failures))
os.exit(failures == 0 and 0 or 1)
