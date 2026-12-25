-- gui/hud/hud_objective.lua
-- Sector battles: the objective panel under the wind widget (icon, short text, counter) and the
-- boss HP bar at the top. Display only; the rules live in lua_modules/objectives.lua.

local kit = require("lua_modules.ui_kit")
local game_state = require("lua_modules.game_state")
local objectives = require("lua_modules.objectives")
local constants = require("lua_modules.constants")

local M = {}

local BAR_COLOR = vmath.vector4(0.92, 0.30, 0.28, 1.0)
local RAGE_COLOR = vmath.vector4(1.0, 0.58, 0.12, 1.0)

function M.build(self)
	-- Anchored like the wind widget and the timer, so 4:3 and 20:9 screens keep them apart
	local panel = kit.box(nil, "pill", 115, 468, 210, 38)
	gui.set_xanchor(panel, gui.ANCHOR_LEFT)
	gui.set_yanchor(panel, gui.ANCHOR_TOP)
	local icon = kit.icon(panel, "ic_skull", -86, 0, 26)
	local text = kit.text(panel, "", -68, 0, 14, { font = "label", align = "left" })
	local counter = kit.text(panel, "", 92, 0, 18, { font = "label", align = "right", color = kit.C.gold })

	local boss = kit.inset(nil, 480, 443, 340, 40)
	gui.set_yanchor(boss, gui.ANCHOR_TOP)
	local name = kit.text(boss, "", 0, 9, 14, { font = "label", color = kit.C.gold })
	local hp = kit.text(boss, "", 156, 9, 12, { font = "label", align = "right", color = kit.C.muted })
	local bar = kit.bar(boss, 0, -9, 312, 11, BAR_COLOR)

	gui.set_enabled(panel, false)
	gui.set_enabled(boss, false)
	self.objective = { panel = panel, icon = icon, text = text, counter = counter, boss = boss, name = name, hp = hp, bar = bar }
end

local function update_panel(self, o)
	local info = objectives.info(game_state.potatoes)
	-- The inventory overlay is a static node drawn below this one
	local visible = info ~= nil and not self.is_inventory_open
	gui.set_enabled(o.panel, visible)
	if not visible then
		return
	end
	if info.icon ~= o.shown_icon then
		o.shown_icon = info.icon
		kit.set_icon(o.icon, info.icon, 26, 26)
	end
	if info.text ~= o.shown_text then
		o.shown_text = info.text
		kit.set_text(o.text, info.text, 120, 14, "label")
	end
	if info.counter ~= o.shown_counter then
		o.shown_counter = info.counter
		kit.set_text(o.counter, info.counter, 40, 18, "label")
		kit.pop_in(o.counter)
	end
	gui.set_color(o.counter, info.warn and kit.C.red or kit.C.gold)
end

local function update_boss(self, o)
	local boss = objectives.boss()
	-- The card titles take its place before the first turn
	local visible = boss ~= nil and not self.is_inventory_open and game_state.state ~= constants.STATE_CARD_SELECT
	gui.set_enabled(o.boss, visible)
	if not visible then
		return
	end
	if boss.name ~= o.shown_name then
		o.shown_name = boss.name
		kit.set_text(o.name, boss.name, 220, 14, "label")
	end
	local hp = math.max(0, math.ceil(boss.hp))
	if hp ~= o.shown_hp then
		o.shown_hp = hp
		kit.set_text(o.hp, tostring(hp), 50, 12, "label")
		o.bar.set(hp / boss.max_hp, 0.25)
	end
	o.bar.set_color(boss.enraged and RAGE_COLOR or BAR_COLOR)
	gui.set_color(o.name, boss.enraged and kit.C.red or kit.C.gold)
end

function M.update(self)
	local o = self.objective
	if o then
		update_panel(self, o)
		update_boss(self, o)
	end
end

-- New match: forget what was drawn (language or numbers may repeat)
function M.reset(self)
	local o = self.objective
	if o then
		o.shown_icon, o.shown_text, o.shown_counter, o.shown_name, o.shown_hp = nil, nil, nil, nil, nil
		gui.set_enabled(o.panel, false)
		gui.set_enabled(o.boss, false)
	end
end

return M
