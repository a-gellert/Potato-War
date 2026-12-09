-- lua_modules/net.lua
-- Session layer on top of lua_modules/bluetooth.lua for Potato War local wireless duels.
--
-- Transport: Google Nearby Connections (Bluetooth + Wi-Fi, no pairing, no discoverable mode).
-- Every packet is a JSON object with a "type" field; the native layer preserves message
-- boundaries, so this module only encodes/decodes.
--
-- Handshake:
--   host advertises         -> guest discovers the endpoint by name
--   guest connects          -> both sides accept, both receive the connected event
--   both connected          -> hello
--   host receives hello     -> start {config, seed}  (host starts its match immediately)
--   guest receives start    -> ready                (guest starts its match immediately)
--   host receives ready     -> go                   (both leave the intro when net.go is true)
--
-- In-match authority: the host owns the turn order, wind and end-of-turn snapshots. The guest only
-- sends its own shot/move inputs and waits for the host's "turn" packet.

local bt = require("lua_modules.bluetooth")

local M = {}

local HEARTBEAT = 3.0
local TIMEOUT = 20.0

-- Public state read by the UI and by net_battle
M.state = "idle"      -- idle | listening | connecting | discovering | connected | closed | disabled
M.role = nil          -- "host" | "guest"
M.is_host = false
M.go = false          -- set when both sides have started their match
M.peer_name = ""
M.local_name = ""
M.devices = {}
M.last_error = nil
M.match_config = nil
M.pending_config = nil
M.match_started = false
M.last_turn = nil

local handlers = {}
local pending_messages = {}
local hs_timer = 0
local start_emitted = false
local go_emitted = false
local last_rx = 0
local ping_timer = 0
local closing = false
local device_by_address = {}

local function emit(name, data)
	local list = handlers[name]
	if not list then
		return
	end
	for i = 1, #list do
		local ok, err = pcall(list[i], data)
		if not ok then
			print("[net] handler error for " .. tostring(name) .. ": " .. tostring(err))
		end
	end
end

function M.on(name, fn)
	handlers[name] = handlers[name] or {}
	table.insert(handlers[name], fn)
end

local function local_name()
	local ok, info = pcall(sys.get_sys_info)
	if ok and info and info.device_model and info.device_model ~= "" then
		return info.device_model
	end
	return "Potato"
end

local function reset_session()
	M.state = "idle"
	M.role = nil
	M.is_host = false
	M.go = false
	M.peer_name = ""
	M.local_name = ""
	M.match_config = nil
	M.pending_config = nil
	M.match_started = false
	M.last_turn = nil
	M.last_error = nil
	pending_messages = {}
	hs_timer = 0
	start_emitted = false
	go_emitted = false
	last_rx = 0
	ping_timer = 0
	closing = false
end

function M.reset()
	reset_session()
	M.devices = {}
	device_by_address = {}
end

function M.available()
	return bt.available()
end

function M.enabled()
	return bt.enabled()
end

function M.request_permissions()
	bt.request_permissions()
end

function M.enable()
	bt.enable()
end

function M.make_discoverable(seconds)
	bt.make_discoverable(seconds or 300)
end

function M.is_connected()
	return M.state == "connected"
end

-- ------------------------------------------------------------------ discovery

function M.discover(keep_list)
	if not bt.available() then
		M.last_error = { code = "unavailable" }
		M.state = "idle"
		return
	end
	if not keep_list then
		M.devices = {}
		device_by_address = {}
	end
	M.last_error = nil
	M.state = "discovering"
	bt.discover()
end

function M.stop_discovery()
	bt.stop_discovery()
	if M.state == "discovering" then
		M.state = "idle"
	end
end

local function add_device(ev)
	local address = ev.address or ""
	if address == "" then
		return
	end
	-- Discovery reports every nearby gadget (TVs, watches, speakers). Hide unnamed non-phone
	-- devices; keep unnamed phones because the host may not have a Bluetooth name set.
	if (ev.name or "") == "" and not ev.bonded and (ev.major ~= 512) then
		return
	end
	local entry = device_by_address[address]
	if not entry then
		entry = { name = ev.name or "", address = address, bonded = ev.bonded or false, major = ev.major or -1 }
		device_by_address[address] = entry
		table.insert(M.devices, entry)
	else
		if ev.name and ev.name ~= "" then
			entry.name = ev.name
		end
		entry.bonded = ev.bonded or entry.bonded
		entry.major = ev.major or entry.major
	end
	table.sort(M.devices, function(a, b)
		if a.bonded ~= b.bonded then
			return a.bonded
		end
		-- 0x0200 = BluetoothClass.Device.Major.PHONE; sort phones above watches/audio/TVs
		local a_phone = (a.major == 512) and 0 or 1
		local b_phone = (b.major == 512) and 0 or 1
		if a_phone ~= b_phone then
			return a_phone < b_phone
		end
		return (a.name or "") < (b.name or "")
	end)
end

-- ------------------------------------------------------------------ host / join

function M.host(config)
	if not bt.available() then
		M.last_error = { code = "unavailable" }
		return false, "unavailable"
	end
	reset_session()
	M.role = "host"
	M.is_host = true
	M.pending_config = config
	M.state = "listening"
	-- Nearby advertises this name; the guest sees it in its list, so the host lobby shows it too.
	M.local_name = bt.local_name()
	bt.host(M.local_name)
	return true
end

function M.join(address)
	if not bt.available() then
		M.last_error = { code = "unavailable" }
		return false, "unavailable"
	end
	if not address or address == "" then
		M.last_error = { code = "address" }
		return false, "address"
	end
	reset_session()
	M.role = "guest"
	M.is_host = false
	M.state = "connecting"
	bt.connect(address)
	return true
end

function M.disconnect(notify_peer)
	if notify_peer and M.state == "connected" then
		M.send({ type = "bye" })
	end
	closing = true
	bt.close()
	M.state = "idle"
	M.role = nil
	M.is_host = false
	M.go = false
end

-- ------------------------------------------------------------------ sending

function M.send(msg)
	if M.state ~= "connected" or type(msg) ~= "table" then
		return false
	end
	local ok, encoded = pcall(json.encode, msg)
	if not ok or not encoded then
		return false
	end
	return bt.send(encoded)
end

function M.send_shot(payload, turn)
	if not payload then
		return false
	end
	return M.send({
		type = "shot",
		turn = turn,
		shot = {
			weapon = payload.weapon_id,
			ox = payload.origin_x,
			oy = payload.origin_y,
			vx = payload.vel_x,
			vy = payload.vel_y,
			owner = payload.owner_id,
			tx = payload.target_x,
			f = payload.facing,
			px = payload.potato_x,
			py = payload.potato_y,
		},
	})
end

function M.send_move(id, x, y, facing, vx, vy, grounded, jumped)
	return M.send({
		type = "move",
		id = id,
		x = x,
		y = y,
		facing = facing,
		vx = vx,
		vy = vy,
		g = grounded and 1 or 0,
		j = jumped and 1 or nil,
	})
end

function M.send_aim(id, vx, vy, facing)
	return M.send({ type = "aim", id = id, vx = vx, vy = vy, f = facing })
end

function M.send_weapon(id, weapon_id)
	return M.send({ type = "weapon", id = id, w = weapon_id })
end

function M.send_crater(cid, x, y, r, burst)
	if not M.is_host then
		return false
	end
	return M.send({
		type = "crater",
		cid = cid,
		x = x,
		y = y,
		r = r,
		b = burst and 1 or nil,
	})
end

function M.send_turn(n, team, unit_id, wind, units, craters)
	if not M.is_host then
		return false
	end
	local packet = {
		type = "turn",
		n = n,
		team = team,
		unit = unit_id,
		wind = wind and { x = wind.x or 0, y = wind.y or 0 } or { x = 0, y = 0 },
		units = units,
		craters = (craters and #craters > 0) and craters or nil,
	}
	-- Kept so a guest that missed the packet can ask for it again
	M.last_turn = packet
	print("[net] host -> turn " .. tostring(n) .. " team=" .. tostring(team))
	return M.send(packet)
end

function M.request_resync()
	return M.send({ type = "resync" })
end

function M.send_end(winner)
	if not M.is_host then
		return false
	end
	return M.send({ type = "end", winner = winner })
end

-- ------------------------------------------------------------------ incoming

-- Host: (re)send the match settings. Safe to call repeatedly; the match is started only once.
local function send_start()
	local config = M.pending_config or M.match_config or {}
	config.is_net = true
	config.opponent_type = "human"
	config.net_role = "host"
	config.net_no_meta = true
	config.net_seed = config.net_seed or math.random(1, 99999)
	M.match_config = config
	print("[net] host -> start")
	M.send({
		type = "start",
		config = config,
		seed = config.net_seed,
		name = local_name(),
	})
	if not start_emitted then
		start_emitted = true
		M.match_started = true
		emit("start", config)
	end
end

local function handle_message(msg)
	local kind = msg.type
	if kind == "hello" then
		M.peer_name = msg.name or M.peer_name
		print("[net] hello from " .. tostring(M.peer_name))
		emit("peer", msg)
		if M.role == "host" then
			send_start()
		end

	elseif kind == "start" then
		if M.role == "guest" then
			if not start_emitted then
				local config = msg.config or {}
				config.is_net = true
				config.opponent_type = "human"
				config.net_role = "guest"
				config.net_no_meta = true
				config.net_seed = msg.seed or config.net_seed or math.random(1, 99999)
				M.match_config = config
				start_emitted = true
				M.match_started = true
				print("[net] guest: start received")
				emit("start", config)
			end
			M.send({ type = "ready" })
		end

	elseif kind == "ready" then
		if M.role == "host" then
			M.go = true
			print("[net] host: ready -> go")
			M.send({ type = "go" })
			if not go_emitted then
				go_emitted = true
				emit("go")
			end
		end

	elseif kind == "go" then
		M.go = true
		if not go_emitted then
			go_emitted = true
			print("[net] guest: go")
			emit("go")
		end

	elseif kind == "turn" then
		emit("turn", msg)

	elseif kind == "shot" then
		emit("shot", msg)

	elseif kind == "move" then
		emit("move", msg)

	elseif kind == "aim" then
		emit("aim", msg)

	elseif kind == "weapon" then
		emit("weapon", msg)

	elseif kind == "crater" then
		emit("crater", msg)

	elseif kind == "sync" then
		emit("sync", msg)

	elseif kind == "end" then
		emit("end", msg)

	elseif kind == "resync" then
		if M.role == "host" then
			if M.last_turn then
				print("[net] host -> resend last turn")
				M.send(M.last_turn)
			else
				send_start()
			end
		end

	elseif kind == "ping" then
		M.send({ type = "pong" })

	elseif kind == "pong" then
		-- heartbeat only

	elseif kind == "bye" then
		closing = true
		bt.close()
		M.state = "closed"
		emit("disconnect", { reason = "peer" })

	else
		print("[net] unknown message type: " .. tostring(kind))
	end
end

local function handle_event(ev)
	local kind = ev.type
	if kind == "state" then
		local s = ev.state
		if s == "listening" or s == "connecting" then
			M.state = s
			emit("state", s)
		elseif s == "discovering" then
			M.state = "discovering"
			emit("state", s)
		elseif s == "disabled" then
			M.state = "disabled"
			M.last_error = { code = "disabled" }
			emit("error", M.last_error)
		elseif s == "discovery_done" then
			if M.state == "discovering" then
				M.state = "idle"
			end
			emit("discovery_done")
		elseif s == "closed" then
			if M.state ~= "idle" then
				M.state = "closed"
			end
		end

	elseif kind == "device" then
		add_device(ev)
		emit("device", ev)

	elseif kind == "connected" then
		M.state = "connected"
		M.peer_name = ev.name or ""
		last_rx = 0
		ping_timer = 0
		hs_timer = 0
		print("[net] connected role=" .. tostring(M.role) .. " peer=" .. tostring(M.peer_name))
		emit("connected", ev)
		M.send({ type = "hello", v = 1, name = local_name(), host = M.is_host })
		-- Do not wait for the peer's hello: the host sends the settings right away and repeats
		-- them until the guest acknowledges. A payload sent during connection setup may be lost.
		if M.role == "host" then
			send_start()
		end
		-- Nearby can deliver a payload a moment before its connection result reaches Lua; replay
		-- anything that arrived early so the handshake cannot lose the first hello/start.
		local early = pending_messages
		pending_messages = {}
		for _, msg in ipairs(early) do
			handle_message(msg)
		end

	elseif kind == "message" then
		last_rx = 0
		local ok, decoded = pcall(json.decode, ev.data or "")
		if ok and type(decoded) == "table" then
			if M.state == "connected" then
				handle_message(decoded)
			else
				table.insert(pending_messages, decoded)
			end
		end

	elseif kind == "error" then
		M.last_error = { code = ev.code or "error", message = ev.message or "" }
		-- Advertising/discovery/connecting failed: return to idle so the UI retry logic runs
		-- (after the user grants the permission the action is retried automatically).
		if M.state == "listening" or M.state == "discovering" or M.state == "connecting" then
			M.state = "idle"
		end
		emit("error", M.last_error)

	elseif kind == "disconnected" then
		local was_connected = (M.state == "connected")
		M.state = "closed"
		M.go = false
		if was_connected and not closing then
			emit("disconnect", { reason = "link" })
		end
		closing = false
	end
end

function M.update(dt)
	for _, ev in ipairs(bt.poll()) do
		handle_event(ev)
	end

	if M.state == "connected" then
		last_rx = last_rx + dt
		ping_timer = ping_timer + dt
		if ping_timer >= HEARTBEAT then
			ping_timer = 0
			M.send({ type = "ping" })
		end

		-- Handshake retry: a payload sent while the connection was still settling may be lost.
		hs_timer = hs_timer + dt
		if hs_timer >= 1.0 then
			hs_timer = 0
			if M.role == "host" and not M.go then
				send_start()
			elseif M.role == "guest" and start_emitted and not M.go then
				M.send({ type = "ready" })
			end
		end

		if last_rx > TIMEOUT then
			closing = true
			bt.close()
			M.state = "closed"
			M.go = false
			emit("disconnect", { reason = "timeout" })
			closing = false
		end
	end
end

return M
