-- gui/hud/hud_timer.lua
-- Turn timer: seconds inside a circle with a draining ring. Red is kept for the player's own last
-- seconds; a bot's turn is a calm grey circle without a number, and the training, where time never
-- counts, shows no number either.

local constants = require("lua_modules.constants")
local game_state = require("lua_modules.game_state")
local hud_sides = require("gui.hud.hud_sides")

local M = {}

local WARN_SECONDS = 5
local COLOR_SWAP_TIME = 0.25
local BLUE = vmath.vector4(0.16, 0.50, 0.92, 1.0)
local RED = vmath.vector4(0.90, 0.24, 0.20, 1.0)
local GREY = vmath.vector4(0.36, 0.40, 0.46, 1.0)   -- the bot is thinking
local STEEL = vmath.vector4(0.24, 0.38, 0.56, 1.0)  -- hot seat: the same for both players
local RING_COLOR = vmath.vector4(1.0, 1.0, 1.0, 0.9)
local RING_WARN_COLOR = vmath.vector4(1.0, 0.85, 0.25, 1.0)

function M.init(self)
	self.timer = {
		circle = gui.get_node("timer_circle"),
		ring = gui.get_node("timer_ring"),
		text = gui.get_node("timer_text"),
		last_seconds = -1,
		look = nil,
	}
end

-- Circle colour and the label shown instead of the seconds (nil: show them)
local function look_of(seconds_left)
	local warn = seconds_left <= WARN_SECONDS
	if game_state.net then
		-- A nearby duel: team colours, as the other phone shows them
		return (game_state.active_team == constants.TEAM_RED) and RED or BLUE, nil
	end
	if game_state.mode == constants.MODE_TUTORIAL then
		return (game_state.active_team == constants.TEAM_RED) and GREY or BLUE, ""
	end
	if hud_sides.hot_seat() then
		return warn and RED or STEEL, nil
	end
	if game_state.active_team == constants.TEAM_RED then
		return GREY, "..."
	end
	return warn and RED or BLUE, nil
end

local function set_circle_color(t, color)
	gui.cancel_animations(t.circle, "color")
	gui.animate(t.circle, "color", color, gui.EASING_OUTQUAD, COLOR_SWAP_TIME)
end

function M.update(self)
	local t = self.timer
	local seconds_left = math.max(0, math.ceil(game_state.turn_timer))
	local fraction = math.max(0, math.min(1.0, game_state.turn_timer / constants.TURN_DURATION))

	gui.set_fill_angle(t.ring, 360 * fraction)

	local color, label = look_of(seconds_left)
	local turn_changed = game_state.active_team ~= t.team
	if turn_changed or color ~= t.look then
		t.team, t.look = game_state.active_team, color
		set_circle_color(t, color)
	end
	if turn_changed then
		-- Small pop so the turn change is noticeable
		gui.cancel_animations(t.circle, "scale")
		gui.set_scale(t.circle, vmath.vector3(1.2, 1.2, 1))
		gui.animate(t.circle, "scale", vmath.vector3(1, 1, 1), gui.EASING_OUTBACK, 0.3)
	end

	if seconds_left ~= t.last_seconds or label ~= t.label then
		t.last_seconds, t.label = seconds_left, label
		gui.set_text(t.text, label or tostring(seconds_left))
		local is_warn = (seconds_left <= WARN_SECONDS) and not label
		gui.set_color(t.ring, is_warn and RING_WARN_COLOR or RING_COLOR)
		if is_warn and seconds_left > 0 then
			-- Tick pulse in the final seconds
			gui.cancel_animations(t.text, "scale")
			gui.set_scale(t.text, vmath.vector3(1.35, 1.35, 1))
			gui.animate(t.text, "scale", vmath.vector3(1, 1, 1), gui.EASING_OUTQUAD, 0.35)
		end
	end
end

-- Force a full refresh on the next update (new match)
function M.reset(self)
	self.timer.last_seconds = -1
	self.timer.team = nil
	self.timer.look = nil
	self.timer.label = nil
end

return M
