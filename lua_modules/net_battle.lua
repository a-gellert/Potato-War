-- lua_modules/net_battle.lua
-- Glue between the transport session (lua_modules/net.lua) and the match state machine.
--
-- Owned by main.script: install() once in init, update() every frame. Keeping the gameplay
-- bindings out of net.lua lets the menu use net.lua without pulling in gameplay modules.

local net = require("lua_modules.net")
local game_state = require("lua_modules.game_state")
local constants = require("lua_modules.constants")

local M = {}

local installed = false
local move_timer = 0
local last_move = nil
local MOVE_INTERVAL = 0.12

local function round1(v)
	return math.floor((tonumber(v) or 0) * 10 + 0.5) / 10
end

function M.snapshot_units()
	local units = {}
	for _, p in ipairs(game_state.potatoes or {}) do
		units[#units + 1] = {
			id = p.id,
			x = round1(p.pos.x),
			y = round1(p.pos.y),
			hp = math.floor(p.hp or 0),
			max = math.floor(p.max_hp or 0),
			alive = p.is_alive and 1 or 0,
			f = p.facing or 1,
		}
	end
	return units
end

-- Called by game_state.begin_current_turn through game_state.net.on_local_turn
function M.on_local_turn(turn_no, team, unit_id, wind)
	if not net.is_host or net.state ~= "connected" then
		return
	end
	net.send_turn(turn_no, team, unit_id, wind, M.snapshot_units())
end

local function apply_remote_move(msg)
	if not msg or msg.id == nil then
		return
	end
	for _, p in ipairs(game_state.potatoes or {}) do
		if p.id == msg.id and p.is_alive then
			p.pos.x = msg.x or p.pos.x
			p.pos.y = msg.y or p.pos.y
			p.vel.x = 0
			p.vel.y = 0
			if msg.facing then
				p.facing = msg.facing
			end
			if p.url then
				pcall(msg.post, p.url, "net_sync", {
					x = p.pos.x,
					y = p.pos.y,
					facing = p.facing,
					alive = true,
				})
			end
			return
		end
	end
end

local function apply_remote_shot(msg)
	local shot = msg and msg.shot
	if not shot or game_state.state ~= constants.STATE_TURN_ACTIVE then
		return
	end
	local owner
	for _, p in ipairs(game_state.potatoes or {}) do
		if p.id == shot.owner then
			owner = p
			break
		end
	end
	if not owner or not owner.is_alive then
		return
	end
	if game_state.net_team and owner.team == game_state.net_team then
		return -- our own shot echoed back; never apply it twice
	end
	if owner.team ~= game_state.active_team then
		return -- late packet from a turn that has already advanced
	end
	if msg.turn and game_state.net_turn and msg.turn ~= game_state.net_turn then
		return
	end
	msg.post(".", "fire_weapon", {
		origin_x = shot.ox,
		origin_y = shot.oy,
		vel_x = shot.vx,
		vel_y = shot.vy,
		weapon_id = shot.weapon,
		owner_id = shot.owner,
		target_x = shot.tx,
		__net = true,
	})
end

function M.install()
	if installed then
		return
	end
	installed = true

	net.on_local_turn = M.on_local_turn

	net.on("start", function(config)
		game_state.net = net
		game_state.net_team = (config.net_role == "host") and constants.TEAM_BLUE or constants.TEAM_RED
		game_state.net_turn = 0
		game_state.net_waiting_turn = false
		game_state.net_wind = nil
		net.go = false
		last_move = nil
		move_timer = 0
		-- start_game_match runs from main.script so the terrain, spawner and camera are owned there
		msg.post(".", "net_start_match", config)
		-- Close the menu windows from inside the GUI script (gui.* must not be called from here)
		pcall(msg.post, "/gui_menu#gui", "net_started")
	end)

	net.on("turn", function(msg)
		if not game_state.net then
			return
		end
		game_state.net_apply_turn(msg.n, msg.team, msg.unit, msg.wind, msg.units)
	end)

	net.on("shot", apply_remote_shot)

	net.on("move", apply_remote_move)

	net.on("sync", function(msg)
		if game_state.net and game_state.net_apply_snapshot then
			game_state.net_apply_snapshot(msg.units)
		end
	end)

	net.on("end", function(msg)
		if game_state.net and game_state.net_apply_end then
			game_state.net_apply_end(msg.winner or 0)
		end
	end)

	net.on("disconnect", function(ev)
		if game_state.state ~= constants.STATE_MENU and game_state.state ~= constants.STATE_GAME_OVER then
			msg.post(".", "net_disconnected", ev)
		end
	end)

	net.on("error", function(err)
		constants.log(">>> [net] error:", err and err.code or "?", err and err.message or "")
	end)
end

-- Broadcast the local shot right before weapon_fire applies it locally.
function M.broadcast_shot(payload)
	if not game_state.net or net.state ~= "connected" then
		return false
	end
	if game_state.net_team and game_state.active_team ~= game_state.net_team then
		return false
	end
	return net.send_shot(payload, game_state.net_turn)
end

function M.update(self, dt)
	net.update(dt)

	if not game_state.net or net.state ~= "connected" then
		last_move = nil
		return
	end
	if game_state.is_paused then
		return
	end
	if game_state.state ~= constants.STATE_TURN_ACTIVE then
		last_move = nil
		return
	end
	if game_state.is_local_turn and not game_state.is_local_turn() then
		last_move = nil
		return
	end

	local p = game_state.active_potato
	if not p or not p.is_alive then
		return
	end

	move_timer = move_timer - dt
	if move_timer > 0 then
		return
	end
	move_timer = MOVE_INTERVAL

	if not last_move
		or math.abs(p.pos.x - last_move.x) > 1.5
		or math.abs(p.pos.y - last_move.y) > 1.5
		or p.facing ~= last_move.f then
		last_move = { x = p.pos.x, y = p.pos.y, f = p.facing }
		net.send_move(p.id, round1(p.pos.x), round1(p.pos.y), p.facing)
	end
end

return M
