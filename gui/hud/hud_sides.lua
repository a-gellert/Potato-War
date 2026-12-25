-- gui/hud/hud_sides.lua
-- Who the two teams are for the person looking at the screen. In a hot-seat duel both of them are
-- players, so nothing may call the red team "the enemy" or colour its turn as an alarm.

local constants = require("lua_modules.constants")
local game_state = require("lua_modules.game_state")

local M = {}

-- Two people on one device (a nearby duel is MODE_QUICK_PVP too, but there each has a side)
function M.hot_seat()
	return game_state.mode == constants.MODE_QUICK_PVP and not game_state.net
end

return M
