-- lua_modules/bot_speed.lua
-- A tap or key during a bot's turn plays the rest of that turn faster: looking around, walking,
-- thinking and aiming, and the camera's pause on the damage. Off in nearby duels.

local constants = require("lua_modules.constants")
local game_state = require("lua_modules.game_state")
local potato_updater = require("lua_modules.potato_updater")
local bot_turn = require("lua_modules.bot_turn")

local M = {}

M.FACTOR = 3

local wanted = false

local function possible()
	local state = game_state.state
	return game_state.net == nil and game_state.is_bot_turn()
		and (state == constants.STATE_TURN_ACTIVE or state == constants.STATE_ACTION or state == constants.STATE_SETTLING)
end

-- Every new turn (and match) starts at normal speed
function M.reset()
	wanted = false
end

function M.tap()
	if possible() then
		wanted = true
	end
end

function M.active()
	return wanted and possible()
end

-- main.script, after its own bot_turn.update: more steps of the same length, so walking and
-- jumping stay as exact as at normal speed. Stops as soon as the shot is out
function M.extra_steps(self, dt)
	if not M.active() then
		return
	end
	for _ = 2, M.FACTOR do
		if game_state.state ~= constants.STATE_TURN_ACTIVE or not self.bot_thinking or self.bot_state == "retreat" then
			return
		end
		potato_updater.update(dt)
		bot_turn.update(self, dt)
	end
end

-- dt for the battle camera: only its linger on the damage is shortened
function M.camera_dt(self, dt)
	if self.damage_focus and M.active() then
		return dt * M.FACTOR
	end
	return dt
end

return M
