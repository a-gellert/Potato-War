-- gui/hud/hud_shell.lua
-- Marker for a shell that flies above the top of the screen: the battle camera stays on the field
-- (lua_modules/battle_camera.lua), an arrow shows where the shell is and how high.

local kit = require("lua_modules.ui_kit")
local camera_controller = require("lua_modules.camera_controller")
local game_state = require("lua_modules.game_state")

local M = {}

local MARKER_Y = 425 -- under the turn timer
local TOP_Y = 540
local PX_PER_UNIT = 10

function M.build(self)
	local root = kit.group(nil, 480, MARKER_Y)
	kit.icon(root, "ic_up", 0, 8, 34)
	local value = kit.text(root, "", 0, -18, 15, { font = "label", max_w = 80 })
	gui.set_enabled(root, false)
	self.shell_marker = { root = root, value = value }
end

function M.update(self)
	local m = self.shell_marker
	local p = game_state.shell_pos -- set by battle_camera while it follows a shell
	local sx, sy = 0, 0
	if p then
		sx, sy = camera_controller.world_to_screen(p.x, p.y)
	end
	local visible = p ~= nil and sy > TOP_Y
	gui.set_enabled(m.root, visible)
	if visible then
		gui.set_position(m.root, vmath.vector3(math.max(60, math.min(900, sx)), MARKER_Y, 0))
		gui.set_text(m.value, tostring(math.floor(p.y / PX_PER_UNIT)))
	end
end

return M
