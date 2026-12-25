-- lua_modules/pause.lua
-- One answer to "is the game standing still right now?": the pause menu, a portal pause, an ad on
-- screen (or requested), a hidden tab. Every update() that moves gameplay forward and every input
-- handler asks here, so a pause freezes the whole battle and not only main.script.

local game_state = require("lua_modules.game_state")
local sdk = require("main.sdk")

local M = {}

-- Longest step gameplay takes in one frame: the first frame after a hidden tab or a stall carries
-- the whole gap in its dt
M.MAX_DT = 0.1

-- Paused by the portal, an ad or a hidden tab: nothing may react to input, menus included
function M.is_platform()
	return sdk.is_platform_paused() == true or sdk.ad_requested == true
end

-- Paused for any reason, the in-game pause menu included: gameplay must not advance
function M.is_frozen()
	if M.is_platform() then
		return true
	end
	-- A nearby duel cannot stop the other phone: there the menu holds the turn (main.script), but
	-- a shell already in flight still lands, as it does on the peer
	return game_state.is_paused == true and game_state.net == nil
end

-- Seconds of gameplay for this frame's update(), nil while frozen
function M.step(dt)
	if M.is_frozen() then
		return nil
	end
	return math.min(dt, M.MAX_DT)
end

-- Changes whenever something takes the screen away from the player (ad, portal pause, hidden tab,
-- lost focus). A press remembers it: if it differs on release, the press was interrupted and must
-- not fire, even when no frame ran in between
function M.serial()
	return sdk.interrupt_count()
end

return M
