-- gui/main_menu/menu_net.lua
-- Bluetooth discovery window: lists paired/nearby phones, connects to the selected one.
-- The match itself starts from lua_modules/net_battle.lua once the host sends its config.

local kit = require("lua_modules.ui_kit")
local i18n = require("lua_modules.i18n")
local net = require("lua_modules.net")

local M = {}

local MAX_ROWS = 6
local ROW_H = 42
local ROW_GAP = 6
local ROW_TOP = 118

local function device_label(dev)
	local name = dev.name or ""
	if name ~= "" then
		return name
	end
	return dev.address or ""
end

local function status_text()
	local st = net.state
	if st == "connecting" then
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
	if st == "discovering" then
		return i18n.t("ui_net_searching")
	end
	if #net.devices == 0 then
		return i18n.t("ui_net_no_devices")
	end
	return ""
end

function M.build(self, on_back)
	local win = kit.window(self.ui, nil, "net_win", 680, 470, "", on_back)
	self.net_win = win
	local p = win.panel

	win.rows = {}
	for i = 1, MAX_ROWS do
		local y = ROW_TOP - (i - 1) * (ROW_H + ROW_GAP)
		local btn = kit.button(self.ui, p, "net_device_" .. i, 0, y, 560, ROW_H, {
			style = "dark",
			label = "",
			px = 17,
			on_click = function(b)
				local dev = b.device
				if dev then
					net.join(dev.address)
					M.refresh(self)
				end
			end,
		})
		gui.set_enabled(btn.node, false)
		win.rows[i] = btn
	end

	win.status = kit.text(p, "", 0, -162, 16, { font = "label", color = kit.C.gold, width = 600 })
	win.hint = kit.text(p, "", 0, -186, 13, { font = "label", color = kit.C.muted, width = 620 })
	win.refresh = kit.button(self.ui, p, "net_refresh", -140, -212, 230, 46, {
		style = "steel",
		label = "",
		px = 19,
		on_click = function()
			net.discover()
			M.refresh(self)
		end,
	})
	win.back = kit.button(self.ui, p, "net_back", 140, -212, 230, 46, {
		style = "dark",
		label = "",
		px = 19,
		on_click = function()
			if on_back then
				on_back()
			end
		end,
	})

	gui.set_enabled(win.root, false)
end

function M.refresh(self)
	local win = self.net_win
	if not win then
		return
	end
	kit.set_text(win.title, i18n.t("ui_net_title"), 470, 26, "title")
	kit.set_text(win.status, status_text(), 600, 16, "label")
	local hint = (#net.devices == 0) and i18n.t("ui_net_no_devices") or i18n.t("ui_lobby_net_hint")
	kit.set_text(win.hint, hint, 620, 13, "label")
	win.refresh.set_label(i18n.t("ui_net_refresh"))
	win.back.set_label(i18n.t("ui_back"))

	for i = 1, MAX_ROWS do
		local btn = win.rows[i]
		local dev = net.devices[i]
		btn.device = dev
		if dev then
			btn.set_label(device_label(dev))
			btn.set_enabled(true)
			gui.set_enabled(btn.node, true)
		else
			btn.device = nil
			gui.set_enabled(btn.node, false)
			btn.set_enabled(false)
		end
	end
end

function M.update(self, dt)
	local win = self.net_win
	if not win or not gui.is_enabled(win.root) then
		return
	end
	-- The permission dialog is asynchronous: retry discovery quietly until it is granted
	if net.last_error and net.last_error.code == "permission" and net.state ~= "discovering" then
		self.perm_retry = (self.perm_retry or 0) + dt
		if self.perm_retry > 1.5 then
			self.perm_retry = 0
			net.discover()
		end
	else
		self.perm_retry = 0
	end
	-- Keep the list fresh: Android discovery stops after ~12 seconds, but the host may only become
	-- discoverable a little later, so rescan while the window is open.
	if net.state == "idle" and not (net.last_error and net.last_error.code == "permission") then
		self.scan_timer = (self.scan_timer or 0) + dt
		if self.scan_timer > 6 then
			self.scan_timer = 0
			net.discover(true)
		end
	else
		self.scan_timer = 0
	end

	self.net_timer = (self.net_timer or 0) - dt
	if self.net_timer > 0 then
		return
	end
	self.net_timer = 0.3

	local signature = net.state .. "|" .. tostring(#net.devices) .. "|" .. tostring(net.last_error and net.last_error.code or "")
	if signature ~= self.net_signature then
		self.net_signature = signature
		M.refresh(self)
	end
end

function M.show(self, visible)
	local win = self.net_win
	if not win then
		return
	end
	gui.set_enabled(win.root, visible)
	if visible then
		self.net_signature = nil
		self.scan_timer = 0
		net.request_permissions()
		net.discover()
		M.refresh(self)
		kit.pop_in(win.panel)
	else
		net.stop_discovery()
	end
end

return M
