-- gui/hud/hud_cards.lua
-- The bonus choice before a sector battle: two big cards, tap one (or press 1 / 2).
-- Shown while game_state is in STATE_CARD_SELECT; main.script applies the pick ("select_card").

local kit = require("lua_modules.ui_kit")
local i18n = require("lua_modules.i18n")
local constants = require("lua_modules.constants")
local game_state = require("lua_modules.game_state")
local pause = require("lua_modules.pause")

local M = {}

local READY_AFTER = 0.8 -- the loading screen is still up: an impatient tap must not pick a card
local CARD_W, CARD_H = 260, 326
local CARD_X = { -150, 150 }

local TITLE = { ru = "ВЫБЕРИ БОНУС", en = "PICK A BONUS", pt = "ESCOLHA UM BÔNUS", fr = "CHOISISSEZ UN BONUS", es = "ELIGE UNA BONIFICACIÓN", tr = "BİR BONUS SEÇ" }
local SUB = { ru = "Одна карта на этот бой", en = "One card for this battle", pt = "Uma carta para esta batalha", fr = "Une carte pour ce combat", es = "Una carta para esta batalla", tr = "Bu savaş için bir kart" }

local function take(self, index)
	local c = self.cards
	if c.shown and c.age >= READY_AFTER and not pause.is_frozen() then
		msg.post("/main#main", "select_card", { card_index = index })
	end
end

local function build_card(self, root, index)
	local node = kit.card(root, CARD_X[index], -24, CARD_W, CARD_H, "common")
	gui.set_id(node, "bonus_card_" .. index)
	self.ui:button("bonus_card_" .. index, function()
		take(self, index)
	end, { slop = 6 })
	local card = { node = node }
	kit.text(node, tostring(index), -CARD_W / 2 + 22, CARD_H / 2 - 24, 18, { font = "title", color = kit.C.muted })
	card.badge = kit.text(node, "", 0, 136, 14, { font = "label" })
	card.icon = kit.icon(node, "w_grenade", 0, 76, 90, { texture = "game" })
	card.title = kit.text(node, "", 0, 10, 21, { font = "label" })
	card.stat = kit.text(node, "", 0, -24, 17, { font = "label", color = kit.C.gold })
	card.target = kit.text(node, "", 0, -58, 14, { font = "label", color = kit.C.muted })
	card.take = kit.button(self.ui, node, "bonus_take_" .. index, 0, -112, 210, 58, {
		style = "gold",
		label = "",
		px = 22,
		on_click = function()
			take(self, index)
		end,
	})
	return card
end

-- Built before the pause dialog, so pause stays on top; the pause button keeps working
function M.build(self)
	local root = kit.group(nil, 480, 270, 960, 540)
	kit.dim(root, 0.66)
	local c = { root = root, age = 0 }
	self.cards = c
	c.title = kit.text(root, "", 0, 190, 32, { font = "title", color = kit.C.gold })
	c.sub = kit.text(root, "", 0, 160, 15, { font = "label", color = kit.C.muted })
	c[1] = build_card(self, root, 1)
	c[2] = build_card(self, root, 2)
	gui.set_enabled(root, false)
end

-- No turn is running yet, and the card title sits where the timer is
local function set_timer_visible(visible)
	gui.set_enabled(gui.get_node("timer_circle"), visible)
end

local function show(self, offered)
	local c = self.cards
	set_timer_visible(false)
	c.shown, c.age = offered, 0
	gui.set_enabled(c.root, true)
	kit.set_text(c.title, i18n.pick(TITLE), 560, 32, "title")
	kit.set_text(c.sub, i18n.pick(SUB), 560, 15, "label")
	for i = 1, 2 do
		local view, card = c[i], offered[i]
		if card then
			local accent = card.accent_color
			kit.set_image(view.node, "card_" .. card.rarity)
			kit.set_icon(view.icon, card.icon, 90, 90, card.texture)
			kit.set_text(view.badge, card.badge, CARD_W - 60, 14, "label")
			gui.set_color(view.badge, vmath.vector4(accent[1], accent[2], accent[3], 1))
			kit.set_text(view.title, card.title, CARD_W - 28, 21, "label")
			kit.set_text(view.stat, card.stat_str, CARD_W - 28, 17, "label")
			kit.set_text(view.target, card.target_str, CARD_W - 28, 14, "label")
			view.take.set_label(card.btn_label)
			kit.pop_in(view.node, 0.08 * (i - 1))
		end
	end
end

local function hide(self)
	local c = self.cards
	c.shown = nil
	gui.set_enabled(c.root, false)
	set_timer_visible(true)
end

function M.update(self, dt)
	local c = self.cards
	local offered = (game_state.state == constants.STATE_CARD_SELECT) and game_state.current_cards or nil
	if offered ~= c.shown then
		if offered then
			show(self, offered)
		else
			hide(self)
		end
	elseif offered then
		c.age = c.age + dt
	end
end

-- Returns true while the cards own the input (the battle below must not react)
function M.on_input(self, action_id, action)
	if not (self.cards and self.cards.shown) then
		return false
	end
	if action.pressed and action_id == hash("weapon_1") then
		take(self, 1)
	elseif action.pressed and action_id == hash("weapon_2") then
		take(self, 2)
	else
		self.ui:on_input(action_id, action)
	end
	return true
end

return M
