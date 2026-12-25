-- lua_modules/battle_camera.lua
-- Battle camera director for main.script: intro flyover, Worms-style damage focus,
-- projectile tracking, aiming lead and the victory celebration.

local constants = require("lua_modules.constants")
local terrain_grid = require("lua_modules.terrain_grid")
local game_state = require("lua_modules.game_state")
local camera_controller = require("lua_modules.camera_controller")
local tutorial = require("lua_modules.tutorial")
local objectives = require("lua_modules.objectives")

local M = {}

local FLYOVER_ZOOM = 0.82
local FOCUS_HOLD = 1.4 -- on the boss or depot; the loading screen covers the first half second
local FOCUS_PAN = 1.0  -- then on to the first fighter
local FOCUS_DIP = 0.18 -- zoom out on the way to show what lies between
local VICTORY_ZOOM = 1.42
local DAMAGE_ZOOM = 1.38
local AIM_ZOOM = 0.67 -- Zoomed out further while aiming to see wider trajectory
local PROJECTILE_ZOOM = 1.55 -- dramatic close-up while the shell is near the ground
local PROJECTILE_ZOOM_FAR = 0.6 -- widest shot of a high arc
local PROJECTILE_GROUND_MARGIN = 60 -- px of ground kept below the surface line in the frame
local PROJECTILE_GROUND_SCREEN = 90 -- ... and never less than this many screen px on wide shots
local PROJECTILE_SKY_MARGIN = 90 -- px of sky kept above the shell
local TUTORIAL_AIM_ZOOM = 0.95
local TUTORIAL_PROJECTILE_ZOOM = 1.60
local VICTORY_JUMP_INTERVAL = 0.55

function M.init(self)
	self.victory_celebration = false
	self.victory_timer = 0
	self.victory_jump_timer = 0
	self.victory_potato = nil
	self.pending_game_over_data = nil
	self.damage_focus = nil
	self.intro_flyover = false
	self.intro_flyover_timer = 0
	self.intro_flyover_duration = 2.0
end

local function snap_to_active()
	local p = game_state.active_potato
	if p and p.is_alive then
		camera_controller.follow(p.pos.x, p.pos.y, true)
	end
	camera_controller.set_zoom(1.0)
end

-- 2-second pan from the right edge to the first active potato to showcase the battlefield.
-- A boss or depot battle starts on its target, holds, and pans from there instead
function M.start_flyover(self)
	local active = game_state.active_potato
	local goal = objectives.state
	local focus = goal and (goal.boss or goal.depot)
	local start_x = math.min(constants.WORLD_WIDTH - 240, 1620)
	local start_y = math.max(270, math.min(constants.WORLD_HEIGHT - 200, terrain_grid.get_smooth_ground_y(start_x, 4.0) + 90))
	local duration = 2.0
	self.intro_hold, self.intro_zoom, self.intro_dip = 0, FLYOVER_ZOOM, 0
	if focus then
		start_x, start_y = focus.pos.x, focus.pos.y + 20
		duration = FOCUS_HOLD + FOCUS_PAN
		self.intro_hold, self.intro_zoom, self.intro_dip = FOCUS_HOLD, 1.0, FOCUS_DIP
	end

	self.intro_flyover = true
	self.intro_flyover_timer = duration
	self.intro_flyover_duration = duration
	self.intro_cam_start_x = start_x
	self.intro_cam_start_y = start_y
	self.intro_cam_dest_x = active and active.pos.x or 350
	self.intro_cam_dest_y = active and active.pos.y or 270

	camera_controller.reset(start_x, start_y)
	camera_controller.set_zoom(self.intro_zoom)
end

-- Returns true if a running flyover was skipped
function M.skip_flyover(self)
	if not self.intro_flyover then
		return false
	end
	self.intro_flyover = false
	snap_to_active()
	return true
end

function M.focus_damage(self, x, y, potato_id)
	self.damage_focus = { x = x, y = y, timer = 1.5, potato_id = potato_id }
end

function M.is_settled(self)
	return self.damage_focus == nil
end

-- Zoom on the victorious potato with jumps; the result screen opens afterwards
function M.start_victory(self, game_over_data)
	local winner = nil
	for _, p in ipairs(game_state.potatoes) do
		if p.team == constants.TEAM_BLUE and p.is_alive then
			winner = p
			break
		end
	end

	self.victory_celebration = true
	self.victory_timer = game_over_data.seamless and 0.8 or 2.4
	self.victory_jump_timer = VICTORY_JUMP_INTERVAL
	self.victory_potato = winner
	self.pending_game_over_data = game_over_data

	if winner then
		camera_controller.follow(winner.pos.x, winner.pos.y)
		camera_controller.set_zoom(VICTORY_ZOOM)
		if winner.url then
			msg.post(winner.url, "on_jump")
		end
	end
end

function M.cancel_victory(self)
	self.victory_celebration = false
	self.pending_game_over_data = nil
end

local function update_victory(self, dt)
	self.victory_timer = self.victory_timer - dt
	self.victory_jump_timer = (self.victory_jump_timer or VICTORY_JUMP_INTERVAL) - dt
	if self.victory_jump_timer <= 0 then
		self.victory_jump_timer = VICTORY_JUMP_INTERVAL
		if self.victory_potato and self.victory_potato.url then
			msg.post(self.victory_potato.url, "on_jump")
		end
	end

	if self.victory_potato and self.victory_potato.is_alive then
		camera_controller.follow(self.victory_potato.pos.x, self.victory_potato.pos.y)
		camera_controller.set_zoom(VICTORY_ZOOM)
	end

	if self.victory_timer <= 0 then
		self.victory_celebration = false
		msg.post("/gui_game_over", "enable")
		if self.pending_game_over_data then
			msg.post("/gui_game_over#gui", "show_result") -- payload in match_results.last
			self.pending_game_over_data = nil
		end
	end
end

local function update_flyover(self, dt)
	self.intro_flyover_timer = self.intro_flyover_timer - dt
	local duration, hold = self.intro_flyover_duration or 2.0, self.intro_hold or 0
	local t = math.max(0, math.min(1, (duration - self.intro_flyover_timer - hold) / (duration - hold)))
	local ease = t * t * (3.0 - 2.0 * t) -- Smoothstep easing
	local cur_x = self.intro_cam_start_x + (self.intro_cam_dest_x - self.intro_cam_start_x) * ease
	local cur_y = self.intro_cam_start_y + (self.intro_cam_dest_y - self.intro_cam_start_y) * ease

	camera_controller.follow(cur_x, cur_y, true)
	local from = self.intro_zoom or FLYOVER_ZOOM
	camera_controller.set_zoom(from + (1.0 - from) * ease - (self.intro_dip or 0) * math.sin(math.pi * ease))

	if self.intro_flyover_timer <= 0 then
		self.intro_flyover = false
		snap_to_active()
	end
end

local function update_damage_focus(self, dt)
	-- Linger at the damage location with zoom-in, tracking the potato if the blast moves it
	local focus = self.damage_focus
	focus.timer = focus.timer - dt

	local focus_x, focus_y = focus.x, focus.y
	if focus.potato_id then
		for _, p in ipairs(game_state.potatoes) do
			if p.id == focus.potato_id then
				focus_x, focus_y = p.pos.x, p.pos.y
				break
			end
		end
	end

	camera_controller.follow(focus_x, focus_y)
	camera_controller.set_zoom(DAMAGE_ZOOM)

	if focus.timer <= 0 then
		self.damage_focus = nil
	end
end

local function update_turn(self)
	local p = game_state.active_potato
	if tutorial.is_active() and tutorial.tutorial_level == 1 and tutorial.stage ~= "move" and tutorial.stage ~= "jump" then
		-- In level 1 tutorial (aim & shoot): zoom in close-up and center on player & enemy
		local target = nil
		for _, other in ipairs(game_state.potatoes or {}) do
			if other.team == constants.TEAM_RED and other.is_alive then
				target = other
				break
			end
		end
		local cx = p.pos.x
		local cy = p.pos.y
		if target then
			cx = p.pos.x * 0.55 + target.pos.x * 0.45
			cy = (p.pos.y + target.pos.y) * 0.5 + 24
		end
		camera_controller.follow(cx, cy)
		camera_controller.set_zoom(game_state.is_aiming and TUTORIAL_AIM_ZOOM or 1.22)
		return
	end

	if game_state.is_aiming and not game_state.is_bot_turn() then
		-- Zoom out while aiming and lead the camera towards the crosshair (60% potato + 40% aim point)
		local target_x, target_y = p.pos.x, p.pos.y
		if game_state.aim_target_x and game_state.aim_target_y then
			target_x = p.pos.x * 0.60 + game_state.aim_target_x * 0.40
			target_y = (p.pos.y + 12) * 0.60 + game_state.aim_target_y * 0.40
		end
		camera_controller.follow(target_x, target_y)
		camera_controller.set_zoom(AIM_ZOOM)
	else
		camera_controller.follow(p.pos.x, p.pos.y)
		camera_controller.set_zoom(1.0)
	end
end

local function projectile_zoom(height, near)
	local fit = math.min(constants.SCREEN_HEIGHT / (height + PROJECTILE_GROUND_MARGIN + PROJECTILE_SKY_MARGIN),
		(constants.SCREEN_HEIGHT - PROJECTILE_GROUND_SCREEN) / (height + PROJECTILE_SKY_MARGIN))
	return math.max(PROJECTILE_ZOOM_FAR, math.min(near, fit))
end

-- Close-up near the ground; on a high arc the camera pulls back to hold both the shell and the
-- ground below it. Shells can fly higher than the world: then the ground stays in the frame.
local function follow_projectile(ppos)
	local ground = math.max(terrain_grid.get_smooth_ground_y(ppos.x, 4.0), constants.WATER_LEVEL)
	local near = tutorial.is_active() and TUTORIAL_PROJECTILE_ZOOM or PROJECTILE_ZOOM
	local zoom = projectile_zoom(math.max(0, ppos.y - ground), near)
	if zoom < 1.0 then
		-- Wide shot: fighters standing lower than the ground under the shell stay in the frame too
		local half_w = constants.SCREEN_WIDTH * 0.5 / zoom
		for _, p in ipairs(game_state.potatoes) do
			if p.is_alive and math.abs(p.pos.x - ppos.x) < half_w then
				ground = math.min(ground, p.pos.y - constants.POTATO_RADIUS)
			end
		end
		zoom = projectile_zoom(math.max(0, ppos.y - ground), near)
	end
	local half_view = constants.SCREEN_HEIGHT * 0.5 / zoom
	local margin = math.max(PROJECTILE_GROUND_MARGIN, PROJECTILE_GROUND_SCREEN / zoom)
	local y = math.min(ppos.y, ground - margin + half_view)
	game_state.shell_pos = ppos -- above the frame the HUD marks it with an arrow (hud_shell.lua)
	camera_controller.set_zoom(zoom) -- first: follow() clamps to the world by the target zoom
	camera_controller.follow(ppos.x, y)
end

function M.update(self, dt)
	game_state.shell_pos = nil
	if self.victory_celebration then
		update_victory(self, dt)
		return
	end

	local in_action = (game_state.state == constants.STATE_ACTION or game_state.state == constants.STATE_SETTLING)

	if self.intro_flyover then
		update_flyover(self, dt)
	elseif self.damage_focus and self.damage_focus.timer > 0 then
		update_damage_focus(self, dt)
	elseif in_action and #self.active_projectiles > 0 then
		-- Flying projectile tracking: smooth 50% closer zoom
		local ok, ppos = pcall(go.get_position, self.active_projectiles[#self.active_projectiles])
		if ok and ppos then
			follow_projectile(ppos)
		end
	elseif in_action then
		-- Projectiles exploded and settling: hold the camera, do NOT snap back to the shooter
	elseif game_state.state == constants.STATE_TURN_ACTIVE and game_state.active_potato and game_state.active_potato.is_alive then
		update_turn(self)
	else
		camera_controller.set_zoom(1.0)
	end
end

return M
