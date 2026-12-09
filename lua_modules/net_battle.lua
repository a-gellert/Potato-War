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
local aim_timer = 0
local last_aim = nil
local last_sent_weapon = nil
local resync_timer = 0
local MOVE_INTERVAL = 0.05
local AIM_INTERVAL = 0.06

local next_crater_id = 0
local turn_craters = {}
local pending_craters = {}
local applied_craters = {}
local awaiting_remote_shot = false
local main_ref = nil

local function round1(v)
	return math.floor((tonumber(v) or 0) * 10 + 0.5) / 10
end

local function clear_remote_targets()
	for _, p in ipairs(game_state.potatoes or {}) do
		p.net_target = nil
		p.net_skip_physics = nil
	end
end

local function reset_crater_sync()
	next_crater_id = 0
	turn_craters = {}
	pending_craters = {}
	applied_craters = {}
	awaiting_remote_shot = false
	last_aim = nil
	last_sent_weapon = nil
	aim_timer = 0
	clear_remote_targets()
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

function M.on_local_crater(x, y, radius, spawn_burst)
	if not net.is_host or net.state ~= "connected" then
		return
	end
	next_crater_id = next_crater_id + 1
	local entry = {
		cid = next_crater_id,
		x = round1(x),
		y = round1(y),
		r = round1(radius),
		b = spawn_burst and 1 or nil,
	}
	turn_craters[#turn_craters + 1] = entry
	net.send_crater(entry.cid, entry.x, entry.y, entry.r, spawn_burst)
end

local function enqueue_crater(c)
	if not c or c.cid == nil or applied_craters[c.cid] then
		return
	end
	for i = 1, #pending_craters do
		if pending_craters[i].cid == c.cid then
			return
		end
	end
	pending_craters[#pending_craters + 1] = c
end

local function flush_craters(force)
	if #pending_craters == 0 then
		return
	end
	if not force then
		if awaiting_remote_shot or game_state.state == constants.STATE_ACTION then
			return
		end
		if main_ref then
			if #(main_ref.active_projectiles or {}) > 0 or #(main_ref.burst_queue or {}) > 0 then
				return
			end
		end
	end
	local batch = pending_craters
	pending_craters = {}
	for i = 1, #batch do
		local c = batch[i]
		if not applied_craters[c.cid] then
			applied_craters[c.cid] = true
			msg.post("/terrain#terrain", "carve_crater", {
				x = c.x,
				y = c.y,
				radius = c.r,
				spawn_burst = (c.b == 1),
				__net_crater = true,
			})
		end
	end
end

function M.on_local_fire_applied()
	awaiting_remote_shot = false
end

-- Called by game_state.begin_current_turn through game_state.net.on_local_turn
function M.on_local_turn(turn_no, team, unit_id, wind)
	if not net.is_host or net.state ~= "connected" then
		return
	end
	local craters = turn_craters
	turn_craters = {}
	net.send_turn(turn_no, team, unit_id, wind, M.snapshot_units(), craters)
end

local function apply_remote_move(pkt)
	if not pkt or pkt.id == nil then
		return
	end
	for _, p in ipairs(game_state.potatoes or {}) do
		if p.id == pkt.id and p.is_alive then
			local tx = pkt.x or p.pos.x
			local ty = pkt.y or p.pos.y
			local facing_changed = pkt.facing and (p.facing ~= pkt.facing)
			if pkt.facing then
				p.facing = pkt.facing
			end

			local dx = tx - p.pos.x
			local dy = ty - p.pos.y
			local dist2 = dx * dx + dy * dy
			local jumped = (pkt.j == 1)

			-- Large discrepancy: snap directly instead of gliding across the map
			if dist2 > 90 * 90 then
				p.pos.x = tx
				p.pos.y = ty
				p.vel.x = pkt.vx or 0
				p.vel.y = pkt.vy or 0
				p.is_grounded = (pkt.g ~= 0)
				p.net_target = nil
				p.net_skip_physics = nil
				if p.url then
					pcall(msg.post, p.url, "net_sync", {
						x = p.pos.x,
						y = p.pos.y,
						facing = p.facing,
						alive = true,
					})
				end
			else
				p.net_target = {
					x = tx,
					y = ty,
					vx = pkt.vx or 0,
					vy = pkt.vy or 0,
					g = (pkt.g ~= 0),
					age = 0,
				}
				if jumped then
					p.is_grounded = false
					p.vel.x = pkt.vx or p.vel.x
					p.vel.y = pkt.vy or p.vel.y
					if p.url then
						pcall(msg.post, p.url, "on_jump")
					end
				elseif facing_changed and p.url then
					pcall(msg.post, p.url, "set_facing", { facing = p.facing })
				end
			end
			return
		end
	end
end

local function apply_remote_aim(pkt)
	if not pkt or pkt.id == nil then
		return
	end
	for _, p in ipairs(game_state.potatoes or {}) do
		if p.id == pkt.id and p.is_alive and p.url then
			if pkt.f and p.facing ~= pkt.f then
				p.facing = pkt.f
				pcall(msg.post, p.url, "set_facing", { facing = p.facing })
			end
			if pkt.vx ~= nil and pkt.vy ~= nil then
				pcall(msg.post, p.url, "set_aim", { vx = pkt.vx, vy = pkt.vy })
			end
			return
		end
	end
end

local function apply_remote_weapon(pkt)
	if not pkt or pkt.id == nil or not pkt.w then
		return
	end
	for _, p in ipairs(game_state.potatoes or {}) do
		if p.id == pkt.id and p.is_alive and p.url then
			pcall(msg.post, p.url, "set_weapon", { weapon_id = tostring(pkt.w) })
			return
		end
	end
end

local function update_remote_smoothing(dt)
	for _, p in ipairs(game_state.potatoes or {}) do
		local tgt = p.net_target
		if tgt then
			tgt.age = tgt.age + dt
			if not p.is_alive or tgt.age >= 0.35 or game_state.state ~= constants.STATE_TURN_ACTIVE then
				p.net_target = nil
				p.net_skip_physics = nil
			else
				-- Short dead-reckoning window so 20 Hz updates glide smoothly at 60 FPS
				if tgt.age < 0.10 then
					tgt.x = tgt.x + (tgt.vx or 0) * dt
				end
				if not tgt.g then
					tgt.vy = math.max(-constants.MAX_FALL_SPEED, (tgt.vy or 0) - constants.GRAVITY * dt)
					tgt.y = tgt.y + tgt.vy * dt
					p.net_skip_physics = true
					p.is_grounded = false
				else
					p.net_skip_physics = nil
				end

				local k = math.min(1, dt * 18)
				p.pos.x = p.pos.x + (tgt.x - p.pos.x) * k
				if not tgt.g or math.abs(tgt.y - p.pos.y) > 2.5 then
					p.pos.y = p.pos.y + (tgt.y - p.pos.y) * k
				end

				local moving_x = math.abs(tgt.vx or 0) > 5 or math.abs(tgt.x - p.pos.x) > 1.2
				if tgt.g and moving_x then
					p.is_walking = true
					p.vel.x = 0
					p.vel.y = 0
					p.walk_step_time = (p.walk_step_time or 0) + dt * 14
					if p.url then
						pcall(msg.post, p.url, "on_step", { hop = math.abs(math.sin(p.walk_step_time)) })
					end
				elseif tgt.g then
					p.is_walking = false
				end
			end
		end
	end
end

local function apply_remote_shot(pkt)
	local shot = pkt and pkt.shot
	local can_accept = (game_state.state == constants.STATE_TURN_ACTIVE)
		or (game_state.state == constants.STATE_SETTLING and not game_state.net_waiting_turn)
	if not shot or not can_accept then
		print("[net] shot ignored: state=" .. tostring(game_state.state))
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
		print("[net] shot ignored: owner missing/dead")
		return
	end
	if game_state.net_team and owner.team == game_state.net_team then
		return -- our own shot echoed back; never apply it twice
	end
	if owner.team ~= game_state.active_team then
		print("[net] shot ignored: owner team " .. tostring(owner.team) .. " != active " .. tostring(game_state.active_team))
		return -- late packet from a turn that has already advanced
	end
	if pkt.turn and game_state.net_turn and pkt.turn ~= game_state.net_turn then
		print("[net] shot ignored: turn " .. tostring(pkt.turn) .. " != " .. tostring(game_state.net_turn))
		return
	end
	if shot.px and shot.py then
		owner.pos.x = shot.px
		owner.pos.y = shot.py
	elseif shot.ox and shot.oy then
		owner.pos.x = shot.ox
		owner.pos.y = shot.oy - 8
	end
	owner.net_target = nil
	owner.net_skip_physics = nil
	if shot.f then
		owner.facing = shot.f
	end
	if owner.url then
		pcall(msg.post, owner.url, "net_sync", {
			x = owner.pos.x,
			y = owner.pos.y,
			facing = owner.facing,
			alive = true,
		})
	end
	awaiting_remote_shot = true
	print("[net] shot applied: turn=" .. tostring(pkt.turn) .. " weapon=" .. tostring(shot.weapon))
	msg.post("/main#main", "fire_weapon", {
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
		print("[net] match start role=" .. tostring(config.net_role))
		reset_crater_sync()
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

	net.on("turn", function(pkt)
		if not game_state.net then
			return
		end
		clear_remote_targets()
		if type(pkt.craters) == "table" then
			for i = 1, #pkt.craters do
				enqueue_crater(pkt.craters[i])
			end
		end
		if game_state.state ~= constants.STATE_ACTION then
			flush_craters(false)
		end
		game_state.net_apply_turn(pkt.n, pkt.team, pkt.unit, pkt.wind, pkt.units)
	end)

	net.on("shot", apply_remote_shot)

	net.on("move", apply_remote_move)

	net.on("aim", apply_remote_aim)

	net.on("weapon", apply_remote_weapon)

	net.on("crater", function(pkt)
		if not game_state.net or net.is_host then
			return
		end
		enqueue_crater(pkt)
		flush_craters(false)
	end)

	net.on("sync", function(pkt)
		if game_state.net and game_state.net_apply_snapshot then
			game_state.net_apply_snapshot(pkt.units)
		end
	end)

	net.on("end", function(pkt)
		if game_state.net and game_state.net_apply_end then
			flush_craters(true)
			game_state.net_apply_end(pkt.winner or 0)
		end
	end)

	net.on("disconnect", function(ev)
		reset_crater_sync()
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
	local p = game_state.active_potato
	if p and p.id == payload.owner_id then
		payload.facing = payload.facing or p.facing
		payload.potato_x = payload.potato_x or round1(p.pos.x)
		payload.potato_y = payload.potato_y or round1(p.pos.y)
	end
	return net.send_shot(payload, game_state.net_turn)
end

function M.update(self, dt)
	main_ref = self
	net.update(dt)

	if not game_state.net or net.state ~= "connected" then
		last_move = nil
		return
	end
	if not net.is_host and #pending_craters > 0 then
		flush_craters(false)
	end
	if game_state.is_paused then
		return
	end

	-- Guest can be stuck in the intro if the first turn packet was lost: ask the host to resend it.
	if not net.is_host and net.match_started and game_state.state == constants.STATE_INTRO then
		resync_timer = resync_timer + dt
		if resync_timer >= 2.0 then
			resync_timer = 0
			net.request_resync()
		end
	else
		resync_timer = 0
	end

	if game_state.state ~= constants.STATE_TURN_ACTIVE then
		last_move = nil
		last_aim = nil
		last_sent_weapon = nil
		clear_remote_targets()
		return
	end
	if game_state.is_local_turn and not game_state.is_local_turn() then
		last_move = nil
		last_aim = nil
		last_sent_weapon = nil
		update_remote_smoothing(dt)
		return
	end

	local p = game_state.active_potato
	if not p or not p.is_alive then
		return
	end

	-- Sync weapon selection right away so the opponent sees the swapped weapon immediately
	local sel_w = game_state.selected_weapon_id
	if sel_w and sel_w ~= last_sent_weapon then
		last_sent_weapon = sel_w
		net.send_weapon(p.id, sel_w)
	end

	-- Throttled aim sync so the opponent's weapon rig tracks aiming smoothly
	if game_state.is_aiming and game_state.aim_vx ~= nil and game_state.aim_vy ~= nil then
		aim_timer = aim_timer - dt
		if aim_timer <= 0 then
			aim_timer = AIM_INTERVAL
			local avx = round1(game_state.aim_vx)
			local avy = round1(game_state.aim_vy)
			if not last_aim or math.abs(avx - last_aim.vx) > 2 or math.abs(avy - last_aim.vy) > 2 or p.facing ~= last_aim.f then
				last_aim = { vx = avx, vy = avy, f = p.facing }
				net.send_aim(p.id, avx, avy, p.facing)
			end
		end
	else
		aim_timer = 0
		last_aim = nil
	end

	local jumped = (game_state.net_just_jumped == true)
	game_state.net_just_jumped = nil

	move_timer = move_timer - dt
	if not jumped and move_timer > 0 then
		return
	end
	local elapsed = math.max(0.016, MOVE_INTERVAL - move_timer)
	move_timer = MOVE_INTERVAL

	local prev = last_move
	local vx = prev and round1((p.pos.x - prev.x) / elapsed) or 0
	local vy = round1(p.vel.y or 0)
	local moved = not prev
		or math.abs(p.pos.x - prev.x) > 0.6
		or math.abs(p.pos.y - prev.y) > 0.6
		or p.facing ~= prev.f
		or (not p.is_grounded)
		or jumped

	if moved then
		last_move = { x = p.pos.x, y = p.pos.y, f = p.facing, moving = true }
		net.send_move(p.id, round1(p.pos.x), round1(p.pos.y), p.facing, vx, vy, p.is_grounded, jumped)
	elseif prev and prev.moving then
		-- Final zero-velocity packet so the remote client stops smoothly at the exact spot
		last_move = { x = p.pos.x, y = p.pos.y, f = p.facing, moving = false }
		net.send_move(p.id, round1(p.pos.x), round1(p.pos.y), p.facing, 0, 0, p.is_grounded, false)
	end
end

return M
