-- gui/hud/hud_skill.lua
-- Class skill button (above the jump button) and the short card that explains a skill the first
-- time it shows up. Shown only while the local player can still use it: their turn, not aiming,
-- no pause or inventory on top, no training or nearby duel. Effects live in lua_modules/skills.lua.

local kit = require("lua_modules.ui_kit")
local i18n = require("lua_modules.i18n")
local game_state = require("lua_modules.game_state")
local player_profile = require("lua_modules.player_profile")
local sound_manager = require("lua_modules.sound_manager")
local skills = require("lua_modules.skills")
local pause = require("lua_modules.pause")
local hud_banner = require("gui.hud.hud_banner")

local M = {}

local W, H = 152, 62
local X, Y = 874, 124        -- right edge, above the jump button
local CARD_X, CARD_Y = 782, 232
local ICON_X = -48
local CARD_SEEN_AFTER = 2.0  -- shorter than this the player has not read it: show it again
local CARD_TIME = 8.0

local WHITE = vmath.vector4(1, 1, 1, 1)
local DIM_ICON = vmath.vector4(0.55, 0.55, 0.60, 0.35)

local function anchored(x, y)
	local root = kit.group(nil, x, y, 1, 1)
	gui.set_xanchor(root, gui.ANCHOR_RIGHT)
	gui.set_yanchor(root, gui.ANCHOR_BOTTOM)
	gui.set_enabled(root, false)
	return root
end

local function close_card(self, seen)
	local h = self.skill_hud
	if not h.card_id then
		return
	end
	if seen or h.card_t >= CARD_SEEN_AFTER then
		player_profile.mark_ftue_seen("skill_" .. h.card_id)
	end
	h.card_id = nil
	gui.set_enabled(h.card.root, false)
end

local function open_card(self, def)
	local h = self.skill_hud
	local card = h.card
	h.card_id, h.card_t = def.id, 0
	gui.set_enabled(card.root, true)
	kit.set_text(card.title, i18n.t("skill_card_title_fmt", i18n.field(def, "name")), 292, 17, "label")
	gui.set_text(card.desc, i18n.field(def, "desc"))
	kit.fit_block(card.desc, 292, 54, 14, "label")
	gui.set_text(card.hint, i18n.t(self.is_touch_screen and "skill_hint_touch" or "skill_hint_key"))
	kit.fit_block(card.hint, 292, 30, 12, "label")
	kit.pop_in(card.panel)
end

function M.build(self)
	local root = anchored(X, Y)
	local btn = kit.button(self.ui, root, "hud_skill_btn", 0, 0, W, H, { style = "blue", on_click = function()
		M.press(self)
	end })
	local icon = kit.icon(btn.node, "hand", ICON_X, 2, 40, { texture = "game" })
	local name = kit.text(btn.node, "", 24, 2, 15, { font = "label" })
	local cooldown = kit.text(btn.node, "", ICON_X, 2, 32, { font = "title", color = kit.C.gold })
	local key = kit.box(btn.node, "pill", W / 2 - 8, H / 2 - 4, 24, 22)
	kit.text(key, "E", 0, 0, 13, { font = "label", color = kit.C.gold })

	local card_root = anchored(CARD_X, CARD_Y)
	local panel = kit.panel(card_root, 0, 0, 320, 134)
	gui.set_id(panel, "hud_skill_card")
	local card = {
		root = card_root,
		panel = panel,
		title = kit.text(panel, "", 0, 45, 17, { font = "label", color = kit.C.gold }),
		desc = kit.text(panel, "", 0, 7, 14, { font = "label" }),
		hint = kit.text(panel, "", 0, -40, 12, { font = "label", color = kit.C.muted }),
	}
	self.skill_hud = {
		root = root, btn = btn, icon = icon, name = name, cooldown = cooldown, key = key, card = card,
		visible = false, ready = false, card_t = 0,
	}
	self.ui:button("hud_skill_card", function()
		close_card(self, true)
	end, { slop = 4 })
end

-- Button or key E
function M.press(self)
	local h = self.skill_hud
	if not h.visible or pause.is_frozen() then
		return
	end
	if not h.ready then
		sound_manager.play("tick")
		return
	end
	close_card(self, true)
	pcall(msg.post, "/aim_guide#aim_guide", "hide_aim")
	msg.post("/main#main", "use_skill")
end

local function current_info(self)
	if self.is_pause_open or self.is_inventory_open or self.is_aiming_declutter or self.exit_pending then
		return nil
	end
	local unit = game_state.active_potato
	if not (unit and unit.is_alive and game_state.is_local_turn() and skills.enabled()) then
		return nil
	end
	return skills.info(unit), unit
end

local function refresh(self, info)
	local h = self.skill_hud
	local def = info.def
	kit.set_icon(h.icon, def.icon, 42, 42, def.icon_texture or "game")
	gui.set_text(h.name, i18n.field(def, "name"))
	kit.fit_block(h.name, 92, 46, 15, "label")

	h.btn.set_enabled(info.ready)
	h.btn.enabled = true -- a tap while recharging answers with a tick
	gui.set_color(h.icon, info.ready and WHITE or DIM_ICON)
	gui.set_color(h.name, info.ready and kit.C.white or kit.C.disabled)
	gui.set_text(h.cooldown, info.ready and "" or tostring(info.cooldown))
	gui.set_enabled(h.key, not self.is_touch_screen)
	if info.ready and not h.ready then
		kit.pop_in(h.btn.node)
	end
	h.ready = info.ready
end

function M.update(self, dt)
	local h = self.skill_hud
	local info, unit = current_info(self)
	if not info then
		if h.visible then
			h.visible = false
			gui.set_enabled(h.root, false)
			close_card(self)
		end
		return
	end
	if not h.visible then
		h.visible = true
		gui.set_enabled(h.root, true)
		h.state = nil
	end

	local state = table.concat({ unit.id, info.def.id, info.cooldown, i18n.current_lang, tostring(self.is_touch_screen) }, ":")
	if state ~= h.state then
		h.state = state
		refresh(self, info)
	end

	if h.card_id and h.card_id ~= info.def.id then
		close_card(self)
	end
	-- The card waits for the turn banner to leave: one message at a time
	if hud_banner.is_visible(self) then
		close_card(self)
	elseif not h.card_id and info.ready and not player_profile.is_ftue_seen("skill_" .. info.def.id) then
		open_card(self, info.def)
	end
	if h.card_id and not pause.is_frozen() then
		h.card_t = h.card_t + dt
		if h.card_t >= CARD_TIME then
			close_card(self)
		end
	end
end

return M
