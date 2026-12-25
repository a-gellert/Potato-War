-- lua_modules/ad_reward.lua
-- Every rewarded ad offered by a menu or the results screen goes through here: x2 crate loot,
-- the daily reward x2 and the free coins in the store. (The revive on defeat stays in main.script:
-- it changes the battle, not a GUI.)
--
-- A request is split in two, because the platform answers from main.script on Playgama and may say
-- "rewarded" while the ad is still on the page:
--   grant()             changes the profile only. Runs as soon as the platform confirms the reward,
--                       in whatever script it answers from, so a watched ad is never lost.
--   present()/failed()  draw the result. Queued with gui_queue for the GUI that asked and run from
--                       its own update() (gui_queue.flush) once the ad has left the screen, so the
--                       pop-in and the coin sound are seen and heard. failed(skipped): skipped is
--                       true when the player closed the ad early (M.fail_text picks the words).
--
--   ad_reward.show(self, "loot_double", { grant = fn, present = fn, failed = fn })
--
-- One request per key at a time: a second tap while the ad runs is ignored. If the platform never
-- answers, the request is given up after MAX_WAIT and failed() gives the button back; a reward
-- confirmed after that is still granted and drawn.

local gui_queue = require("lua_modules.gui_queue")
local game_state = require("lua_modules.game_state")
local i18n = require("lua_modules.i18n")
local sdk = require("main.sdk")

local M = {}

M.MAX_WAIT = 150 -- seconds; the SDK gives up on a silent ad after 120
M.PRESENT_GRACE = 3 -- seconds a result waits for the ad to close before it is drawn anyway

local live = {} -- key -> request still waiting for the platform

local function log(...)
	print("[AD_REWARD]", ...)
end

local function ad_on_screen()
	return sdk.ad_showing == true
end

local function post(req, fn)
	if fn then
		gui_queue.post(req.owner, fn, { hold = ad_on_screen, max_hold = M.PRESENT_GRACE })
	end
end

local function answer(req, success)
	if req.state == "done" then
		return
	end
	-- "failed" can still turn into a reward: the SDK gives up on an ad that takes long to open
	local timed_out = (req.state == "timed_out" or req.state == "failed")
	req.state = success and "done" or "failed"
	if live[req.key] == req then
		live[req.key] = nil
	end
	if not success then
		log(req.key, "- no reward")
		if not timed_out then
			local failed, skipped = req.h.failed, sdk.reward_skipped == true
			post(req, failed and function() failed(skipped) end)
		end
		return
	end
	local ok, err = pcall(req.h.grant or function() end)
	if not ok then
		log(req.key, "- grant failed:", err)
		post(req, req.h.failed)
		return
	end
	log(req.key, "- reward granted")
	post(req, req.h.present)
end

-- What to tell the player: the ad was closed early, or there is none
function M.fail_text(skipped, key)
	return i18n.t(skipped and "flow_ad_skipped" or key or "ui_ad_none")
end

-- owner: the GUI script's self. key: names the offer. handlers: grant, present, failed (optional).
-- Returns false when a request with this key is still waiting for the platform.
function M.show(owner, key, handlers, placement)
	if live[key] then
		return false
	end
	local req = { owner = owner, key = key, h = handlers or {}, started = gui_queue.now(), state = "waiting" }
	live[key] = req
	log(key, "- requesting a rewarded ad")
	local ok, err = pcall(game_state.rewarded_break, function(success)
		answer(req, success == true)
	end, placement)
	if not ok then
		log(key, "- request failed:", err)
		answer(req, false)
	end
	return true
end

function M.is_waiting(key)
	return live[key] ~= nil
end

-- Whether to offer rewarded buttons at all: a button that can never show an ad must not be on
-- screen (portal moderation). Debug builds always offer them: the local bridge mock reports no
-- rewarded ads but completes them.
function M.available()
	local ok, supported = pcall(sdk.is_rewarded_supported)
	if ok and supported then
		return true
	end
	return sys.get_engine_info().is_debug == true
end

-- Call from the owner's update() every frame: gives up on requests the platform never answered,
-- then draws whatever results arrived.
function M.flush(owner)
	local t = gui_queue.now()
	for key, req in pairs(live) do
		if req.owner == owner and req.state == "waiting" and t - req.started > M.MAX_WAIT then
			log(key, "- no answer from the platform, giving the button back")
			req.state = "timed_out"
			live[key] = nil
			post(req, req.h.failed)
		end
	end
	gui_queue.flush(owner)
end

-- Test helper: forget every request (lua tests only)
function M._reset()
	for k in pairs(live) do
		live[k] = nil
	end
end

return M
