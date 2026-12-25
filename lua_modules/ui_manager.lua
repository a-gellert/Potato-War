-- lua_modules/ui_manager.lua
-- Mobile-first UI input manager with continuous hold support, multi-touch handling, and generous touch tolerance

local M = {}

local sound_manager = require("lua_modules.sound_manager")
local pause = require("lua_modules.pause")

-- True while the portal/platform paused the game (or an ad is on screen). The overlay is not
-- part of this game and the GUI loop keeps running, so its buttons must stop reacting to input.
function M.is_input_blocked()
	return pause.is_platform()
end

local function is_node_effectively_enabled(node)
	if not node then return false end
	local curr = node
	while curr do
		local ok, enabled = pcall(gui.is_enabled, curr)
		if not ok or not enabled then
			return false
		end
		local ok_parent, parent = pcall(gui.get_parent, curr)
		if not ok_parent or not parent then
			break
		end
		curr = parent
	end
	return true
end

local function pick_node_with_slop(node, x, y, slop)
	if not is_node_effectively_enabled(node) then
		return false
	end
	if gui.pick_node(node, x, y) then
		return true
	end
	if slop and slop > 0 then
		local offsets = {
			{ -slop, 0 }, { slop, 0 }, { 0, -slop }, { 0, slop },
			{ -slop, -slop }, { slop, -slop }, { -slop, slop }, { slop, slop }
		}
		for i = 1, #offsets do
			if gui.pick_node(node, x + offsets[i][1], y + offsets[i][2]) then
				return true
			end
		end
	end
	return false
end

-- Button styling is managed declaratively via .gui templates (slice9, panels, themes)
local function decorate_button(node, node_id)
end

local function animate_button_press(node, pressed)
	pcall(function()
		local s = pressed and 0.9 or 1.0
		gui.animate(node, "scale", vmath.vector3(s, s, 1.0), gui.EASING_OUTQUAD, 0.08)
	end)
end

local function animate_button_click(node)
	pcall(function()
		gui.set_scale(node, vmath.vector3(1.0, 1.0, 1.0))
		gui.animate(node, "scale", vmath.vector3(1.14, 1.14, 1.0), gui.EASING_OUTBACK, 0.14, 0, nil, gui.PLAYBACK_ONCE_PINGPONG)
	end)
end

-- Shows an atlas image in a box node at its own aspect ratio, scaled to fit max_w x max_h.
-- The first call remembers the node's designed size as the default box.
local fit_boxes = {}
function M.fit_icon(node, image, max_w, max_h)
	local key = gui.get_id(node)
	if not fit_boxes[key] then
		local s = gui.get_size(node)
		local sc = gui.get_scale(node)
		fit_boxes[key] = { s.x * sc.x, s.y * sc.y }
	end
	max_w = max_w or fit_boxes[key][1]
	max_h = max_h or fit_boxes[key][2]
	gui.set_size_mode(node, gui.SIZE_MODE_AUTO)
	gui.play_flipbook(node, image)
	local size = gui.get_size(node)
	local k = math.min(max_w / math.max(1, size.x), max_h / math.max(1, size.y))
	gui.set_scale(node, vmath.vector3(k, k, 1))
end

function M.create(script_instance)
	local ui = {
		buttons = {},
		hold_buttons = {},
		active_btn = nil,
		captured_touch = false,
		pointer_down = false,
		pointer_x = 0,
		pointer_y = 0,
		multi_touches = {},
		touch_serials = {}, -- pause.serial() at the press of each finger
		last_multitouch_frame = -1,
		frame_counter = 0,
	}

	function ui:button(node_id, callback, opts)
		local node = gui.get_node(node_id)
		opts = opts or {}
		local entry
		local wrapped_callback = function(...)
			if entry and (self.frame_counter - (entry.last_fire_frame or -10)) <= 2 then
				return
			end
			if entry then
				entry.last_fire_frame = self.frame_counter
			end
			sound_manager.play_click()
			if callback then callback(...) end
		end
		entry = {
			id = node_id,
			node = node,
			callback = wrapped_callback,
			instant = opts.instant or false,
			slop = opts.slop or 8,
			last_fire_frame = -10,
		}
		decorate_button(node, node_id)
		table.insert(self.buttons, entry)
		return entry
	end

	function ui:hold_button(node_id, callbacks)
		local node = gui.get_node(node_id)
		local entry = {
			id = node_id,
			node = node,
			on_press = callbacks and callbacks.on_press or nil,
			on_release = callbacks and callbacks.on_release or nil,
			on_hold = callbacks and callbacks.on_hold or nil,
			is_held = false,
			slop = (callbacks and callbacks.slop) or 12,
		}
		decorate_button(node, node_id)
		table.insert(self.hold_buttons, entry)
		return entry
	end

	-- Modal backdrop (window dim): swallows touches on `node` without a callback or sound, so the
	-- buttons registered before it (the screen underneath) can't fire through it. Buttons registered
	-- after it are checked first and keep working.
	function ui:blocker(node)
		local entry = { node = node, blocker = true, slop = 0 }
		table.insert(self.buttons, entry)
		return entry
	end

	-- Drops a press/touch that was in progress when the platform paused, so releasing the
	-- pointer after the resume cannot fire the button or stay stuck on a hold control.
	function ui:cancel_input()
		if self.active_btn then
			animate_button_press(self.active_btn.node, false)
			self.active_btn = nil
		end
		self.pointer_down = false
		self.captured_touch = false
		self.multi_touches = {}
		self.last_multitouch_frame = -1
		for _, hb in ipairs(self.hold_buttons) do
			if hb.is_held then
				hb.is_held = false
				animate_button_press(hb.node, false)
				if hb.on_release then hb.on_release() end
			end
		end
	end

	-- Under a modal backdrop (the pause menu dim) walk/jump must not react. Hold buttons are
	-- checked before the ordinary ones, so the backdrop entry alone does not stop them
	local function picks_hold(self, hb, x, y)
		for _, b in ipairs(self.buttons) do
			if b.blocker and is_node_effectively_enabled(b.node) and gui.pick_node(b.node, x, y) then
				return false
			end
		end
		return pick_node_with_slop(hb.node, x, y, hb.slop)
	end

	local function evaluate_hold_buttons(self)
		local has_multitouch = (self.frame_counter - self.last_multitouch_frame) <= 2
		for _, hb in ipairs(self.hold_buttons) do
			local now_held = false
			if is_node_effectively_enabled(hb.node) then
				if has_multitouch then
					for _, pt in pairs(self.multi_touches) do
						if picks_hold(self, hb, pt.x, pt.y) then
							now_held = true
							break
						end
					end
				elseif self.pointer_down then
					if picks_hold(self, hb, self.pointer_x, self.pointer_y) then
						now_held = true
					end
				end
			end

			if now_held and not hb.is_held then
				hb.is_held = true
				sound_manager.play_click()
				animate_button_press(hb.node, true)
				if hb.on_press then hb.on_press() end
			elseif not now_held and hb.is_held then
				hb.is_held = false
				animate_button_press(hb.node, false)
				if hb.on_release then hb.on_release() end
			end
		end
	end

	function ui:on_input(action_id, action)
		-- Platform pause (portal overlay, ad, hidden tab): swallow all touches and drop any press
		-- that started before it, so no button fires until the platform resumes the game.
		if M.is_input_blocked() then
			self:cancel_input()
			return true
		end

		-- 1. Handle multi-touch (mobile fingers)
		if action_id == hash("touch_multi") and action.touch then
			self.last_multitouch_frame = self.frame_counter
			local any_on_ui = false
			local new_touches = {}

			for _, t in ipairs(action.touch) do
				if t.pressed then
					self.touch_serials[t.id] = pause.serial()
				end
				local interrupted = t.released and self.touch_serials[t.id] ~= nil and self.touch_serials[t.id] ~= pause.serial()
				if not t.released then
					new_touches[t.id] = { x = t.x, y = t.y, pressed = t.pressed }
				end

				for _, hb in ipairs(self.hold_buttons) do
					if picks_hold(self, hb, t.x, t.y) then
						any_on_ui = true
					end
				end
				for i = #self.buttons, 1, -1 do
					local btn = self.buttons[i]
					if pick_node_with_slop(btn.node, t.x, t.y, btn.slop) then
						any_on_ui = true
						if not btn.blocker and ((t.pressed and btn.instant) or (t.released and not btn.instant and not interrupted)) then
							animate_button_click(btn.node)
							btn.callback()
						end
						break
					end
				end
			end

			self.multi_touches = new_touches
			evaluate_hold_buttons(self)

			if any_on_ui then
				return true
			end
		end

		-- 2. Handle single touch / mouse click
		if action_id == hash("touch") then
			if action.pressed then
				self.pointer_down = true
				self.pointer_x = action.x
				self.pointer_y = action.y
				self.active_btn = nil
				self.captured_touch = false
				self.press_serial = pause.serial()

				-- Check hold buttons first
				for _, hb in ipairs(self.hold_buttons) do
					if picks_hold(self, hb, action.x, action.y) then
						self.captured_touch = true
					end
				end

				evaluate_hold_buttons(self)
				if self.captured_touch then
					return true
				end

				-- Check regular buttons (reverse order so top-most / overlay buttons hit first)
				for i = #self.buttons, 1, -1 do
					local btn = self.buttons[i]
					if pick_node_with_slop(btn.node, action.x, action.y, btn.slop) then
						self.captured_touch = true
						if btn.blocker then
							return true
						end
						self.active_btn = btn
						if btn.instant then
							animate_button_click(btn.node)
							btn.callback()
							self.active_btn = nil
						else
							animate_button_press(btn.node, true)
						end
						return true
					end
				end

			elseif action.released then
				self.pointer_down = false
				self.pointer_x = action.x
				self.pointer_y = action.y
				evaluate_hold_buttons(self)

				local was_captured = self.captured_touch
				local btn = self.active_btn
				self.active_btn = nil
				self.captured_touch = false

				if btn then
					animate_button_press(btn.node, false)
					-- A press interrupted by a pause or a hidden tab must not fire on release.
					-- Generous release slop (24px) so slight thumb roll on mobile still triggers the button
					if self.press_serial == pause.serial() and pick_node_with_slop(btn.node, action.x, action.y, 24) then
						animate_button_click(btn.node)
						btn.callback()
					end
					return true
				end

				if was_captured then
					return true
				end

			else
				-- Pointer held / moved
				if self.pointer_down then
					self.pointer_x = action.x
					self.pointer_y = action.y
					evaluate_hold_buttons(self)
					if self.captured_touch then
						return true
					end
				end
			end
		end

		return false
	end

	function ui:update(dt)
		self.frame_counter = self.frame_counter + 1
		if M.is_input_blocked() then
			self:cancel_input()
			return
		end
		for _, hb in ipairs(self.hold_buttons) do
			if hb.is_held and hb.on_hold then
				hb.on_hold(dt)
			end
		end
	end

	return ui
end

return M

