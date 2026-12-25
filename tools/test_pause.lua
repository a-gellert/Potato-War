-- tools/test_pause.lua
-- Unit test of the pause and platform-SDK rules that need no engine: lua_modules/pause.lua, the
-- input side of lua_modules/ui_manager.lua, the mute in lua_modules/sound_manager.lua and the
-- Playgama calls of main/sdk.lua against a stubbed bridge. Run from the project root with LuaJIT:
--
--   luajit tools/test_pause.lua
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
hash = function(s) return s end
sys = {
	get_sys_info = function() return { system_name = "HTML5" } end,
	get_engine_info = function() return { is_debug = false } end,
	get_config_string = function(_, d) return d end,
	get_config_int = function(_, d) return d end,
}
local gains = {}
sound = { set_group_gain = function(g, v) gains[g] = v end, play = function() end, stop = function() end }
json = { encode = function() return "{}" end, decode = function() return {} end }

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
				if t.left <= 0 then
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

-- The page: only the window variables the SDK reads back
local page = { interstitial = "", rewarded = "idle", interrupts = 0, js = {} }
html5 = { run = function(js)
	page.js[#page.js + 1] = js
	if js == "window._sdkInterrupts || 0" then return tostring(page.interrupts) end
	if js == "window._interstitialState || ''" then return page.interstitial end
	if js:find('window._interstitialState = "loading"', 1, true) then page.interstitial = "loading" end
	if js:find("window._interstitialState = 'closed'", 1, true) then page.interstitial = "closed" end
	if js:find('window._rewardedState = "loading"', 1, true) then page.rewarded = "loading" end
	if js:find("window._rewardedState || ''", 1, true) then return page.rewarded .. "|0" end
	if js:find("window._isAudioEnabled === false ?", 1, true) then
		return (page.audio_off and "0" or "1") .. "|" .. (page.paused and "1" or "0") .. "|" .. (page.hidden and "1" or "0")
	end
	return ""
end }

-- The Lua binding of the Playgama bridge
local sent, listeners, shown = {}, {}, {}
local function on(event, cb) listeners[event] = cb end
_bridge = {
	platform = {
		on = on,
		id = function() return "test" end,
		language = function() return "en" end,
		send_message = function(msg) sent[#sent + 1] = msg end,
	},
	advertisement = {
		on = on,
		show_interstitial = function() shown[#shown + 1] = "interstitial" end,
		show_rewarded = function() shown[#shown + 1] = "rewarded" end,
	},
}

-- ---------- pause.lua ----------
local sdk_stub = { paused = false, ad_requested = false, interrupts = 0 }
function sdk_stub.is_platform_paused() return sdk_stub.paused end
function sdk_stub.interrupt_count() return sdk_stub.interrupts end
local game_state = { is_paused = false, net = nil }
package.loaded["main.sdk"] = sdk_stub
package.loaded["lua_modules.game_state"] = game_state
local pause = require("lua_modules.pause")

check(not pause.is_frozen() and pause.step(0.016) == 0.016, "running: gameplay takes the frame's dt")
check(pause.step(3) == pause.MAX_DT, "a hitch or a hidden tab does not jump the world")
game_state.is_paused = true
check(pause.is_frozen() and pause.step(0.016) == nil and not pause.is_platform(), "pause menu freezes, input stays")
game_state.net = {}
check(not pause.is_frozen(), "nearby duel: shells in flight land under the local menu")
sdk_stub.paused = true
check(pause.is_frozen() and pause.is_platform(), "platform pause freezes a nearby duel too")
game_state.is_paused, game_state.net, sdk_stub.paused = false, nil, false
sdk_stub.ad_requested = true
check(pause.is_platform() and pause.is_frozen(), "a requested ad counts as a platform pause")
sdk_stub.ad_requested = false

-- ---------- ui_manager.lua ----------
local hit = {} -- node id -> under the pointer
gui = {
	get_node = function(id) return id end,
	is_enabled = function() return true end,
	get_parent = function() return nil end,
	pick_node = function(node) return hit[node] == true end,
	animate = function() end, set_scale = function() end,
	EASING_OUTQUAD = 1, EASING_OUTBACK = 2, PLAYBACK_ONCE_PINGPONG = 3,
}
vmath = { vector3 = function(x, y, z) return { x = x, y = y, z = z } end }
package.loaded["lua_modules.sound_manager"] = { play_click = function() end }
local ui_manager = require("lua_modules.ui_manager")

local function press(ui) ui:on_input("touch", { pressed = true, x = 1, y = 1 }) end
local function release(ui) ui:on_input("touch", { released = true, x = 1, y = 1 }) end
do
	local clicks, held = 0, 0
	local ui = ui_manager.create()
	ui:hold_button("walk", { on_press = function() held = held + 1 end })
	ui:button("ok", function() clicks = clicks + 1 end)
	hit.ok = true
	press(ui) release(ui) ui:update(0.1) ui:update(0.1) ui:update(0.1)
	check(clicks == 1, "a click fires")
	press(ui)
	sdk_stub.interrupts = sdk_stub.interrupts + 1 -- the tab was hidden and shown, no frame between
	release(ui)
	check(clicks == 1, "a press interrupted by a pause does not fire")
	sdk_stub.paused = true
	press(ui) release(ui)
	check(clicks == 1, "no clicks during a platform pause")
	sdk_stub.paused = false
	release(ui)
	check(clicks == 1, "nothing queued fires after the resume")

	hit = { walk = true }
	press(ui) release(ui)
	check(held == 1, "walk is a hold button")
	ui:blocker("dim") -- the pause menu dim, over the walk button
	hit = { walk = true, dim = true }
	press(ui) release(ui)
	check(held == 1, "no walking or jumping through the pause menu")
	ui:button("resume", function() clicks = clicks + 1 end)
	hit = { walk = true, dim = true, resume = true }
	ui:update(0.1) ui:update(0.1) ui:update(0.1)
	press(ui) release(ui)
	check(clicks == 2 and held == 1, "a dialog button over a hold button still works")
end

-- ---------- sound_manager.lua ----------
package.loaded["lua_modules.sound_manager"] = nil
package.loaded["lua_modules.player_profile"] = {
	get_volume = function() return 0 end, -- the player turned sound off
	set_volume = function() end,
}
local sm = require("lua_modules.sound_manager")
sm.init()
sm.on_game_loaded()
sm.pause_all()
check(gains.master == 0, "platform pause silences the master group")
sm.music("music_battle")
sm.set_volume("sfx", 0)
check(gains.master == 0, "a volume change does not unmute a paused game")
sm.resume_all()
check(gains.master == 1 and gains.sfx == 0 and gains.music == 0, "resume keeps the player's sound off")

-- ---------- main/sdk.lua ----------
package.loaded["main.sdk"] = nil
package.loaded["lua_modules.sound_manager"] = sm
for _, name in ipairs({ "main.applovin_ads", "main.gameanalytics", "main.firebase_analytics" }) do
	package.loaded[name] = false -- not on the web: sdk.lua falls back to its no-ops
end
local sdk = require("main.sdk")

local function count(msg)
	local n = 0
	for _, m in ipairs(sent) do
		if m == msg then n = n + 1 end
	end
	return n
end
local function js_sends()
	local n = 0
	for _, js in ipairs(page.js) do
		if js:find("b.platform.sendMessage(msg", 1, true) then n = n + 1 end
	end
	return n
end

sdk.init()
sdk.send_game_ready()
sdk.send_game_ready()
sdk.gameplay_start()
sdk.gameplay_start()
sdk.gameplay_stop()
check(count("game_ready") == 1 and count("gameplay_started") == 1 and count("gameplay_stopped") == 1, "one message per action")
check(js_sends() == 0, "the JS sender is not used on top of the Lua binding")

-- platform pause and hidden tab: the two signals stay separate and the sync timer settles
page.hidden = true
advance(0.2)
check(sdk.tab_hidden and not sdk.platform_paused and sdk.is_platform_paused(), "hidden tab pauses")
local before = sdk.interrupt_count()
advance(1)
check(sdk.interrupt_count() == before, "no pause/resume flapping while the tab stays hidden")
page.hidden = false
advance(0.2)
check(not sdk.is_platform_paused(), "shown again: running")

-- interstitial: the caller's callback runs in the caller's script, not in the listener's
sdk.gameplay_start()
context = "gui"
local ran_in = {}
sdk.commercial_break(function() ran_in[#ran_in + 1] = context end, "test", true)
context = "main"
check(sdk.ad_requested and count("gameplay_stopped") == 2, "ad requested: gameplay stopped")
listeners.interstitial_state_changed(nil, "opened")
page.interstitial = "opened"
advance(0.2)
check(sdk.is_platform_paused() and #ran_in == 0, "ad on screen")
listeners.interstitial_state_changed(nil, "closed")
check(#ran_in == 0 and sdk.ad_requested, "nothing runs inside the platform listener")
advance(0.2)
check(#ran_in == 1 and ran_in[1] == "gui", "callback ran once, in the script that asked")
check(not sdk.ad_requested and not sdk.ad_showing, "UI unlocked after the ad")
check(count("gameplay_started") == 3, "gameplay resumed once after the ad")

-- a rewarded ad the bridge never opens must not lock the UI
local result = {}
sdk.rewarded_break(function() result[#result + 1] = "reward" end, function(ok) result[#result + 1] = ok end, "test")
advance(5)
check(sdk.ad_requested, "still loading")
advance(20)
check(not sdk.ad_requested and not sdk.ad_showing, "gave up: UI unlocked")
check(#result == 1 and result[1] == false, "reported as no reward, once")

_print(string.format("%d checks, %d failed", checks, failures))
os.exit(failures == 0 and 0 or 1)
