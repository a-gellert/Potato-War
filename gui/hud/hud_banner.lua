-- gui/hud/hud_banner.lua
-- Short "YOUR TURN / ENEMY TURN / FIGHT!" banner on a small plate under the timer and the boss bar.
-- It never covers a modal window, the fighter or a training hint. No gameplay logic, no input.

local kit = require("lua_modules.ui_kit")
local i18n = require("lua_modules.i18n")
local constants = require("lua_modules.constants")
local game_state = require("lua_modules.game_state")
local objectives = require("lua_modules.objectives")
local overtime = require("lua_modules.overtime")
local tutorial = require("lua_modules.tutorial")
local pause = require("lua_modules.pause")
local hud_sides = require("gui.hud.hud_sides")

local M = {}

local BLUE = vmath.vector4(0.35, 0.72, 1.0, 1.0)
local RED = vmath.vector4(1.0, 0.36, 0.30, 1.0)
local GOLD = vmath.vector4(1.0, 0.80, 0.25, 1.0)

local Y = 394                -- below the timer ring and the boss bar, above the fighter
local MIN_W, MAX_W = 220, 560
local FADE = 0.25

function M.build(self)
	local root = kit.group(nil, 480, Y, 1, 1)
	gui.set_yanchor(root, gui.ANCHOR_TOP)
	local plate = kit.inset(root, 0, 0, MIN_W, 52)
	local accent = kit.box(plate, "white", 0, -24, MIN_W - 24, 3, GOLD)
	local title = kit.text(plate, "", 0, 8, 26, { font = "title", color = GOLD })
	local sub = kit.text(plate, "", 0, -13, 13, { font = "label" })
	-- Under every modal window: the static inventory, and the cards and pause built in code after it
	gui.move_below(root, gui.get_node("inventory_overlay"))
	self.banner = { root = root, plate = plate, accent = accent, title = title, sub = sub, left = nil }
	gui.set_enabled(root, false)
end

function M.hide(self)
	local b = self.banner
	if b then
		b.left = nil
		gui.set_enabled(b.root, false)
	end
end

function M.is_visible(self)
	return self.banner ~= nil and self.banner.left ~= nil
end

-- Something that must not share the screen with a banner
local function blocked(self)
	local state = game_state.state
	if self.is_pause_open or self.is_inventory_open then
		return true
	end
	if state == constants.STATE_CARD_SELECT or state == constants.STATE_GAME_OVER or state == constants.STATE_MENU then
		return true
	end
	return gui.is_enabled(gui.get_node("tutorial_hint_panel")) or gui.is_enabled(gui.get_node("ftue_card"))
end

local function text_width(node)
	local metrics = resource.get_text_metrics(gui.get_font_resource(gui.get_font(node)), gui.get_text(node))
	return metrics.width * gui.get_scale(node).x
end

function M.show(self, title, sub, color, duration)
	local b = self.banner
	if not b then
		return
	end
	M.hide(self)
	if blocked(self) then
		return
	end
	color = color or GOLD
	sub = sub or ""
	kit.set_text(b.title, title or "", MAX_W - 32, 26, "title")
	kit.set_text(b.sub, sub, MAX_W - 32, 13, "label")
	local two_lines = sub ~= ""
	local w = math.max(MIN_W, math.min(MAX_W, math.max(text_width(b.title), two_lines and text_width(b.sub) or 0) + 48))
	local h = two_lines and 52 or 38
	gui.set_size(b.plate, vmath.vector3(w, h, 0))
	gui.set_position(b.title, vmath.vector3(0, two_lines and 9 or 1, 0))
	gui.set_position(b.accent, vmath.vector3(0, -h / 2 + 3, 0))
	gui.set_size(b.accent, vmath.vector3(w - 28, 3, 0))
	gui.set_color(b.accent, color)
	gui.set_color(b.title, color)
	gui.set_color(b.root, vmath.vector4(1, 1, 1, 1))
	gui.set_enabled(b.root, true)
	kit.pop_in(b.title)
	b.left = duration or 1.05
end

function M.update(self, dt)
	local b = self.banner
	if not (b and b.left) then
		return
	end
	if blocked(self) then
		M.hide(self)
		return
	end
	local step = pause.step(dt) -- nil under a portal pause: the banner holds still
	if step then
		b.left = b.left - step
		if b.left <= 0 then
			M.hide(self)
		else
			gui.set_color(b.root, vmath.vector4(1, 1, 1, math.min(1, b.left / FADE)))
		end
	end
end

-- In a training lesson the hint panel takes this place on the player's turn
local function lesson_turn()
	return tutorial.is_active() and game_state.is_local_turn()
end

function M.show_turn(self, team)
	-- The first turn of a sector battle announces its objective instead (longer: it is new text)
	local goal = objectives.take_announcement() or overtime.take_announcement()
	if goal then
		M.show(self, goal.title, goal.sub, GOLD, 2.8)
		return
	end
	if lesson_turn() then
		M.hide(self)
		return
	end
	local blue = (team == constants.TEAM_BLUE)
	local key
	if hud_sides.hot_seat() then
		key = blue and "hud_turn_blue" or "hud_turn_red"
	else
		-- Over Bluetooth the local side may be the red team; non-net matches treat blue as the player
		local my_team = game_state.net_team or constants.TEAM_BLUE
		key = (team == my_team) and "turn_your" or "turn_enemy"
	end
	M.show(self, i18n.t(key), overtime.note() or "", blue and BLUE or RED)
end

function M.show_fight(self)
	if tutorial.is_active() then
		M.hide(self)
		return
	end
	M.show(self, i18n.t("turn_fight"), i18n.t("turn_fight_sub"), GOLD)
end

return M
