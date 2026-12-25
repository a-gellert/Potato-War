-- tools/test_android_ads.lua
-- Unit test of the Android ad path (main/sdk.lua + main/applovin_ads.lua) against a stubbed AppLovin
-- MAX extension. Run from the project root with LuaJIT:
--
--   luajit tools/test_android_ads.lua
--
-- Exit code 1 on a failed check.

package.path = "./?.lua;" .. package.path

local _print = print
print = function() end -- silence the module logs

local failures, checks = 0, 0
local function check(cond, what)
	checks = checks + 1
	if not cond then
		failures = failures + 1
		_print("FAIL: " .. what)
	end
end

-- ---------- engine stubs ----------
local config = {
	["max.sdk_key"] = "key",
	["max.android_rewarded_ad_unit_id"] = "R",
	["max.android_interstitial_ad_unit_id"] = "I",
}
hash = function(s) return s end
sys = {
	get_sys_info = function() return { system_name = "Android" } end,
	get_engine_info = function() return { is_debug = false } end,
	get_config_string = function(key, d) return config[key] or d end,
	get_config_int = function(_, d) return d end,
}
sound = { set_group_gain = function() end }

-- Timers remember the script that created them, like the engine's script instances
local context = "main"
local timers = {}
timer = {
	delay = function(delay, repeating, cb)
		local t = { left = delay, delay = delay, repeating = repeating, cb = cb, context = context }
		timers[#timers + 1] = t
		return t
	end,
	cancel = function(t) t.dead = true end,
}
local function advance(seconds)
	for _ = 1, math.floor(seconds / 0.05 + 0.5) do
		for _, t in ipairs({ unpack(timers) }) do
			if not t.dead then
				t.left = t.left - 0.05
				if t.left <= 0.0001 then
					t.left = t.delay
					if not t.repeating then t.dead = true end
					local back = context
					context = t.context
					t.cb(nil, t, t.delay)
					context = back
				end
			end
		end
	end
end

-- The MAX extension: events always arrive in the script that called set_callback (main.script)
local listener, init_key
local loads, ready, shown = { I = 0, R = 0 }, {}, {}
local function load_ad(id) loads[id] = loads[id] + 1 end
local function show_ad(id) shown[#shown + 1] = id; ready[id] = nil end
applovin = {
	set_callback = function(cb) listener = cb end,
	set_verbose_logging_enabled = function() end,
	initialize = function(key) init_key = key end,
	load_interstitial = load_ad,
	load_rewarded_ad = load_ad,
	is_interstitial_ready = function(id) return ready[id] == true end,
	is_rewarded_ad_ready = function(id) return ready[id] == true end,
	show_interstitial = show_ad,
	show_rewarded_ad = show_ad,
}
local function event(name, id)
	local back = context
	context = "main"
	listener(nil, name, { adUnitIdentifier = id })
	context = back
end

local silent = setmetatable({}, { __index = function() return function() end end })
package.loaded["main.gameanalytics"] = silent
package.loaded["main.firebase_analytics"] = silent
package.loaded["lua_modules.sound_manager"] = silent
package.loaded["lua_modules.player_profile"] = { data = {} }
local sdk = require("main.sdk")

-- ---------- start ----------
sdk.init()
check(sdk.active_platform == sdk.PLATFORM_ANDROID, "Android platform")
check(init_key == "key", "MAX is initialized with the key from game.project")
check(loads.I == 0 and loads.R == 0, "nothing loads before the SDK is ready")
event("OnSdkInitializedEvent")
check(loads.I == 1 and loads.R == 1, "both ads load after the init")

-- ---------- interstitial ----------
local ran_in = {}
local function leave() ran_in[#ran_in + 1] = context end
context = "gui"
sdk.commercial_break(leave, "test", true)
check(#shown == 0 and #ran_in == 1 and not sdk.ad_showing, "not loaded yet: the game goes on at once")

ready.I = true
event("OnInterstitialAdLoadedEvent", "I")
sdk.commercial_break(leave, "test", true)
advance(1)
check(shown[1] == "I" and sdk.ad_showing and #ran_in == 1, "interstitial on screen, the caller waits")
event("OnInterstitialAdHiddenEvent", "I")
check(#ran_in == 1, "nothing runs inside the MAX listener")
advance(1)
check(#ran_in == 2 and ran_in[2] == "gui", "callback ran once, in the script that asked")
check(not sdk.ad_showing and loads.I == 2, "UI unlocked, the next interstitial is loading")

-- ---------- rewarded ----------
local result = {}
local function reward() result[#result + 1] = "reward" end
local function close(ok) result[#result + 1] = ok end
sdk.rewarded_break(reward, close, "test")
check(#result == 1 and result[1] == false and not sdk.ad_showing, "no rewarded ad ready: reported, UI unlocked")

ready.R, result = true, {}
sdk.rewarded_break(reward, close, "test")
event("OnRewardedAdReceivedRewardEvent", "R")
event("OnRewardedAdHiddenEvent", "R")
check(result[1] == "reward" and result[2] == true and #result == 2, "watched: reward granted once")

ready.R, result = true, {}
sdk.rewarded_break(reward, close, "test")
event("OnRewardedAdHiddenEvent", "R")
advance(1)
check(#result == 1 and result[1] == false and sdk.reward_skipped, "closed early: no reward")

-- ---------- failed load ----------
local before = loads.R
event("OnRewardedAdLoadFailedEvent", "R")
advance(3)
check(loads.R == before + 1, "a failed load is retried")

_print(string.format("%d checks, %d failed", checks, failures))
os.exit(failures == 0 and 0 or 1)
