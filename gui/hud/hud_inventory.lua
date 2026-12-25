-- gui/hud/hud_inventory.lua
-- The look of the in-battle weapon window: the static nodes of hud.gui dressed in ui_kit's style
-- (panel, header, rarity cards as in the arsenal). Opening, ammo and picking stay in hud_weapons.

local kit = require("lua_modules.ui_kit")
local i18n = require("lua_modules.i18n")
local weapons = require("lua_modules.weapons")
local progression = require("lua_modules.progression")

local M = {}

local PANEL_W, PANEL_H = 760, 476
local CARD_W, CARD_H = 174, 88
local STEP_X, STEP_Y = 182, 96
local FIRST_X, FIRST_Y = -273, 120
local NAME_W, NAME_H = CARD_W - 16, 36

local AMMO_GOLD = kit.C.gold
local CARD_OFF = vmath.vector4(0.45, 0.48, 0.55, 0.60)
local ICON_OFF = vmath.vector4(0.30, 0.30, 0.34, 0.55)
local TEXT_OFF = vmath.vector4(0.50, 0.54, 0.60, 0.75)
local WHITE = vmath.vector4(1, 1, 1, 1)

local function skin(node, image, w, h)
	gui.set_texture(node, "ui")
	gui.set_size_mode(node, gui.SIZE_MODE_MANUAL)
	kit.set_image(node, image)
	gui.set_size(node, vmath.vector3(w, h, 0))
	gui.set_color(node, WHITE)
end

local function restyle_text(node, font, px, x, y, color)
	gui.set_font(node, font)
	local k = px / kit.FONT_PX[font]
	gui.set_scale(node, vmath.vector3(k, k, 1))
	gui.set_position(node, vmath.vector3(x, y, 0))
	gui.set_color(node, color)
	gui.set_outline(node, kit.C.outline)
	gui.set_shadow(node, kit.C.shadow)
end

function M.build(self)
	-- The overlay stays as the container; a kit dim replaces its own flat fill
	local overlay = gui.get_node("inventory_overlay")
	gui.set_color(overlay, WHITE)
	gui.set_visible(overlay, false)
	local modal = gui.get_node("inventory_modal")
	gui.move_below(kit.dim(overlay, 0.78), modal)

	skin(modal, "panel", PANEL_W, PANEL_H)
	local header = kit.box(modal, "header", 0, PANEL_H / 2 - 22, PANEL_W - 8, 44)
	local title = gui.get_node("inventory_title")
	gui.move_below(header, title)
	restyle_text(title, "title", 26, 0, PANEL_H / 2 - 20, kit.C.gold)
	restyle_text(gui.get_node("inventory_sub"), "label", 14, 0, PANEL_H / 2 - 58, kit.C.muted)

	local close = gui.get_node("btn_inv_close")
	skin(close, "round", 50, 50)
	gui.set_position(close, vmath.vector3(PANEL_W / 2 - 6, PANEL_H / 2 - 6, 0))
	gui.set_enabled(gui.get_node("txt_inv_close"), false)
	kit.icon(close, "ic_close", 0, 2, 26)

	self.inv_cards = {}
	for i, w in ipairs(weapons.PLAYER_LIST) do
		local ok, slot = pcall(gui.get_node, "inv_slot_" .. i)
		if ok then
			local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
			skin(slot, "card_" .. (w.rarity or "common"), CARD_W, CARD_H)
			gui.set_position(slot, vmath.vector3(FIRST_X + col * STEP_X, FIRST_Y - row * STEP_Y, 0))
			local icon = gui.get_node("inv_icon_" .. i)
			local rc = progression.RARITY[w.rarity or "common"].color
			local glow = kit.box(slot, "glow", -46, 17, 80, 46, vmath.vector4(rc.x, rc.y, rc.z, 0.22))
			gui.move_below(glow, icon)
			gui.set_position(icon, vmath.vector3(-46, 17, 0))
			local name = gui.get_node("inv_name_" .. i)
			restyle_text(name, "label", 14, 0, -20, WHITE)
			local ammo = gui.get_node("inv_ammo_" .. i)
			restyle_text(ammo, "label", 18, CARD_W / 2 - 14, 19, WHITE)
			gui.set_pivot(ammo, gui.PIVOT_E)
			local select = kit.box(slot, "card_select", 0, 0, CARD_W + 8, CARD_H + 8)
			gui.set_enabled(select, false)
			self.inv_cards[i] = { slot = slot, icon = icon, glow = glow, name = name, ammo = ammo, select = select }
		end
	end
end

-- Headline texts, fitted: called whenever the language may have changed
function M.titles()
	kit.set_text(gui.get_node("inventory_title"), i18n.t("inventory_title"), PANEL_W - 140, 26, "title")
	kit.set_text(gui.get_node("inventory_sub"), i18n.t("inventory_sub"), PANEL_W - 60, 14, "label")
end

-- One card: `ammo` < 0 means unlimited, 0 means empty
function M.paint(self, i, w, ammo, selected)
	local c = self.inv_cards and self.inv_cards[i]
	if not c then
		return
	end
	local has = ammo ~= 0
	kit.set_icon(c.icon, w.icon or w.projectile_sprite or "circle", 52, 42, "game")
	-- Two lines at most; long names shrink until they fit
	gui.set_text(c.name, i18n.field(w, "name"))
	kit.fit_block(c.name, NAME_W, NAME_H, 14, "label")
	gui.set_text(c.ammo, (ammo < 0) and i18n.t("ammo_inf") or ("x" .. ammo))
	gui.set_color(c.ammo, (not has) and TEXT_OFF or ((ammo < 0) and AMMO_GOLD or WHITE))
	gui.set_color(c.slot, has and WHITE or CARD_OFF)
	gui.set_color(c.icon, has and WHITE or ICON_OFF)
	gui.set_color(c.name, has and kit.C.white or TEXT_OFF)
	gui.set_enabled(c.glow, has)
	gui.set_enabled(c.select, selected and has)
end

function M.pop()
	kit.pop_in(gui.get_node("inventory_modal"))
end

return M
