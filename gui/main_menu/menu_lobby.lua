-- gui/main_menu/menu_lobby.lua
-- Custom battle lobby (the one-tap quick battle skips it, see lua_modules/quick_play.lua): fighters per team, opponent, team hats, location and terrain, start.
-- Opponent can be a bot, a friend on the same phone (hot-seat) or a friend over Bluetooth.

local kit = require("lua_modules.ui_kit")
local i18n = require("lua_modules.i18n")
local player_profile = require("lua_modules.player_profile")
local menu_data = require("gui.main_menu.menu_data")
local net = require("lua_modules.net")

local BIOMES = menu_data.BIOMES
local RELIEFS = menu_data.RELIEFS

local M = {}

local ROW_Y = { 132, 82, 32, -18, -68, -118 }
local LABEL_X = -280
local VALUE_X = 110
local OPP_Y = ROW_Y[2]
local OPP_W = 116
local OPP_GAP = 120

-- Wraps a 1-based index forward/backward over a list of `total` items.
local function cycle(idx, total, step)
	return ((idx - 1 + step) % total) + 1
end

local function row_label(parent, y)
	return kit.text(parent, "", LABEL_X, y, 19, { font = "label", align = "left", max_w = 200, color = kit.C.muted })
end

-- [<] value [>] selector cycling self.lobby[field] over `total` options
local function selector(self, parent, id, y, field, total)
	local box = kit.inset(parent, VALUE_X, y, 250, 42)
	local value = kit.text(box, "", 0, 0, 17, { font = "label", max_w = 170 })
	kit.icon_button(self.ui, parent, id .. "_prev", VALUE_X - 150, y, 42, "ic_left", function()
		self.lobby[field] = cycle(self.lobby[field], total(), -1)
		M.refresh(self)
	end, "round")
	kit.icon_button(self.ui, parent, id .. "_next", VALUE_X + 150, y, 42, "ic_right", function()
		self.lobby[field] = cycle(self.lobby[field], total(), 1)
		M.refresh(self)
	end, "round")
	return value
end

local function build_config(self)
	local l = self.lobby
	local blue = player_profile.SKINS[l.blue_hat] or player_profile.SKINS[1]
	local red = player_profile.SKINS[l.red_hat] or player_profile.SKINS[1]
	local config = {
		potato_count = l.count,
		blue_count = l.count,
		red_count = l.count,
		opponent_type = (l.opponent == "bot") and "bot" or "human",
		skin_blue = blue.id,
		skin_red = red.id,
		biome = BIOMES[l.biome].id,
		terrain_type = RELIEFS[l.relief].id,
	}
	if l.opponent == "net" then
		config.is_net = true
		config.net_no_meta = true
		config.net_role = "host"
		config.net_seed = math.random(1, 99999)
	end
	return config
end

local function net_status_text()
	local st = net.state
	if st == "listening" then
		local name = net.local_name
		if name and name ~= "" then
			return i18n.t("ui_net_hosting_fmt", name)
		end
		return i18n.t("ui_net_hosting")
	elseif st == "connecting" then
		return i18n.t("ui_net_connecting")
	elseif st == "connected" then
		return i18n.t("ui_net_connected")
	elseif st == "disabled" then
		return i18n.t("ui_net_disabled")
	end
	local err = net.last_error
	if err then
		if err.code == "permission" then
			return i18n.t("ui_net_permission")
		elseif err.code == "unavailable" then
			return i18n.t("ui_net_unavailable")
		elseif err.code == "disabled" then
			return i18n.t("ui_net_disabled")
		end
		return i18n.t("ui_net_error")
	end
	return i18n.t("ui_lobby_net_hint")
end

function M.build(self, on_close, on_start, on_join)
	self.lobby = { count = 2, opponent = "bot", blue_hat = 1, red_hat = 1, biome = 1, relief = 1, hosting = false }
	local win = kit.window(self.ui, nil, "lobby", 660, 470, "", on_close)
	self.lobby_ui = win
	local p = win.panel
	win.labels = {}
	for i = 1, 6 do
		win.labels[i] = row_label(p, ROW_Y[i])
	end

	win.count_btns = {}
	for i = 1, 4 do
		win.count_btns[i] = kit.button(self.ui, p, "lobby_cnt_" .. i, VALUE_X - 108 + (i - 1) * 72, ROW_Y[1], 62, 44, { style = "dark", label = tostring(i), px = 22, on_click = function()
			self.lobby.count = i
			M.refresh(self)
		end })
	end

	-- Three opponent options: bot / hot-seat friend / Bluetooth friend
	win.opp_bot = kit.button(self.ui, p, "lobby_bot", VALUE_X - OPP_GAP, OPP_Y, OPP_W, 44, { style = "dark", label = "", px = 17, on_click = function()
		self.lobby.opponent = "bot"
		self.lobby.hosting = false
		M.refresh(self)
	end })
	win.opp_human = kit.button(self.ui, p, "lobby_human", VALUE_X, OPP_Y, OPP_W, 44, { style = "dark", label = "", px = 17, on_click = function()
		self.lobby.opponent = "human"
		self.lobby.hosting = false
		M.refresh(self)
	end })
	win.opp_net = kit.button(self.ui, p, "lobby_net", VALUE_X + OPP_GAP, OPP_Y, OPP_W, 44, { style = "dark", label = "", px = 15, on_click = function()
		self.lobby.opponent = "net"
		self.lobby.hosting = false
		-- Ask once when the player opts into Bluetooth; Android 12+ needs runtime permissions
		net.request_permissions()
		M.refresh(self)
	end })

	local hats = function() return #player_profile.SKINS end
	win.blue_hat = selector(self, p, "lobby_blue_hat", ROW_Y[3], "blue_hat", hats)
	win.red_hat = selector(self, p, "lobby_red_hat", ROW_Y[4], "red_hat", hats)
	win.biome = selector(self, p, "lobby_biome", ROW_Y[5], "biome", function() return #BIOMES end)
	win.relief = selector(self, p, "lobby_relief", ROW_Y[6], "relief", function() return #RELIEFS end)

	win.hint = kit.text(p, "", 0, -162, 14, { font = "label", color = kit.C.gold, width = 580 })

	win.start = kit.button(self.ui, p, "lobby_start", 0, -200, 280, 52, { style = "gold", icon = "ic_battle", icon_size = 36, label = "", px = 22, on_click = function()
		local l = self.lobby
		if l.opponent == "net" then
			-- Host: advertise through Nearby and send this lobby's settings as soon as a guest connects.
			if net.state == "listening" or net.state == "connected" then
				return
			end
			net.request_permissions()
			local config = build_config(self)
			if net.host(config) then
				self.lobby.hosting = true
			end
			M.refresh(self)
			return
		end
		on_start(build_config(self))
	end })

	win.join = kit.button(self.ui, p, "lobby_join", 0, -200, 280, 52, { style = "steel", icon = "ic_battle", icon_size = 36, label = "", px = 22, on_click = function()
		if on_join then
			on_join()
		end
	end })

	gui.set_enabled(win.root, false)
end

function M.refresh(self)
	local win, l = self.lobby_ui, self.lobby
	kit.set_text(win.title, i18n.t("quick_custom"), 460, 26, "title")
	local keys = { "ui_lobby_count", "ui_lobby_opponent", "ui_lobby_blue_hat", "ui_lobby_red_hat", "ui_lobby_biome", "ui_lobby_relief" }
	for i, key in ipairs(keys) do
		kit.set_text(win.labels[i], i18n.t(key), 200, 19, "label")
	end
	for i, b in ipairs(win.count_btns) do
		b.set_style(l.count == i and "blue" or "dark")
	end
	win.opp_bot.set_style(l.opponent == "bot" and "blue" or "dark")
	win.opp_human.set_style(l.opponent == "human" and "blue" or "dark")
	win.opp_net.set_style(l.opponent == "net" and "blue" or "dark")
	win.opp_bot.set_label(i18n.t("ui_lobby_bot"))
	win.opp_human.set_label(i18n.t("ui_lobby_friend"))
	win.opp_net.set_label(i18n.t("ui_lobby_net"))

	local skins = player_profile.SKINS
	kit.set_text(win.blue_hat, player_profile.get_skin_name(skins[l.blue_hat] or skins[1], i18n.current_lang), 170, 17, "label")
	kit.set_text(win.red_hat, player_profile.get_skin_name(skins[l.red_hat] or skins[1], i18n.current_lang), 170, 17, "label")
	kit.set_text(win.biome, i18n.pick(BIOMES[l.biome]), 170, 17, "label")
	kit.set_text(win.relief, i18n.pick(RELIEFS[l.relief]), 170, 17, "label")

	local is_net = (l.opponent == "net")
	if is_net then
		gui.set_position(win.start.node, vmath.vector3(-140, -200, 0))
		gui.set_position(win.join.node, vmath.vector3(140, -200, 0))
		gui.set_enabled(win.join.node, true)
		win.join.set_enabled(true)
		win.join.set_label(i18n.t("ui_lobby_join"))
		win.start.set_label(net.state == "listening" and i18n.t("ui_net_hosting") or i18n.t("ui_lobby_host"))
		gui.set_enabled(win.hint, true)
		kit.set_text(win.hint, net_status_text(), 580, 14, "label")
	else
		gui.set_position(win.start.node, vmath.vector3(0, -200, 0))
		gui.set_enabled(win.join.node, false)
		win.join.set_enabled(false)
		win.start.set_label(i18n.t("ui_lobby_start"))
		local hint = (l.opponent == "bot") and i18n.t("ui_lobby_hint") or ""
		gui.set_enabled(win.hint, hint ~= "")
		kit.set_text(win.hint, hint, 580, 14, "label")
	end
end

function M.update(self, dt)
	local win = self.lobby_ui
	if not win or not gui.is_enabled(win.root) then
		return
	end
	if self.lobby.opponent ~= "net" then
		return
	end
	self.lobby_status_timer = (self.lobby_status_timer or 0) - dt
	if self.lobby_status_timer > 0 then
		return
	end
	self.lobby_status_timer = 0.25

	-- If the player just granted the Bluetooth permission, retry the listen automatically
	if net.state ~= "listening" and net.state ~= "connected"
		and net.last_error and net.last_error.code == "permission" and net.pending_config then
		self.perm_retry = (self.perm_retry or 0) + dt
		if self.perm_retry > 1.5 then
			self.perm_retry = 0
			net.host(net.pending_config)
			M.refresh(self)
		end
	end

	local was_hosting = self.lobby.hosting
	self.lobby.hosting = (net.state == "listening" or net.state == "connecting" or net.state == "connected")
	if net.state ~= "connected" and not self.lobby.hosting then
		-- a failed listen/connect: show the reason and let the player retry
		gui.set_enabled(win.hint, true)
		kit.set_text(win.hint, net_status_text(), 580, 14, "label")
		win.start.set_label(i18n.t("ui_lobby_host"))
		gui.set_enabled(win.start.node, true)
	end
	if was_hosting ~= self.lobby.hosting then
		M.refresh(self)
	end
end

function M.show(self, visible)
	gui.set_enabled(self.lobby_ui.root, visible)
	if visible then
		-- Start with the player's own hat on the blue team
		local equipped = player_profile.get_equipped_skin()
		for i, s in ipairs(player_profile.SKINS) do
			if s.id == equipped.id then
				self.lobby.blue_hat = i
			end
		end
		self.lobby.hosting = (net.state == "listening")
		M.refresh(self)
		kit.pop_in(self.lobby_ui.panel)
	else
		-- Closing the lobby while still waiting for a guest cancels the listening socket
		if net.state == "listening" or net.state == "connecting" then
			net.disconnect(false)
		end
		self.lobby.hosting = false
	end
end

return M
