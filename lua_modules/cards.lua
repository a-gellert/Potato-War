-- lua_modules/cards.lua
-- The two-card bonus offered before a war-map sector battle. Numbers and names come from the
-- weapon data, so the cards cannot drift away from what the weapons really do.

local weapons = require("lua_modules.weapons")
local classes = require("lua_modules.classes")
local i18n = require("lua_modules.i18n")
local progression = require("lua_modules.progression")
local player_profile = require("lua_modules.player_profile")

local M = {}

M.HP_BONUS = 30
local HP_CHANCE = 0.4 -- how often one of the two cards is the squad HP card

local TEXT = {
	weapon = { ru = "ОРУЖИЕ", en = "WEAPON", pt = "ARMA", fr = "ARME", es = "ARMA", tr = "SİLAH" },
	toughness = { ru = "СТОЙКОСТЬ", en = "TOUGHNESS", pt = "RESISTÊNCIA", fr = "ENDURANCE", es = "AGUANTE", tr = "DAYANIKLILIK" },
	hp_title = { ru = "+%d ЗДОРОВЬЯ", en = "+%d HEALTH", pt = "+%d DE SAÚDE", fr = "+%d DE SANTÉ", es = "+%d DE SALUD", tr = "+%d SAĞLIK" },
	hp_stat = { ru = "Всему отряду", en = "Whole squad", pt = "Todo o esquadrão", fr = "Toute l'escouade", es = "Todo el escuadrón", tr = "Tüm tim" },
	hp_target = { ru = "К максимуму, на этот бой", en = "Max HP, this battle only", pt = "HP máximo, só nesta batalha", fr = "PV max, pour ce combat", es = "HP máximo, solo esta batalla", tr = "Azami can, yalnız bu savaş" },
	damage = { ru = "Урон: %s", en = "Damage: %s", pt = "Dano: %s", fr = "Dégâts : %s", es = "Daño: %s", tr = "Hasar: %s" },
	ammo = { ru = "+%d выстр. первому бойцу", en = "+%d shots for your first fighter", pt = "+%d tiros ao primeiro lutador", fr = "+%d tirs au 1er combattant", es = "+%d disparos al 1er combatiente", tr = "İlk askere +%d atış" },
	take = { ru = "ВЗЯТЬ", en = "TAKE", pt = "PEGAR", fr = "PRENDRE", es = "TOMAR", tr = "AL" },
}

local STATUS = {
	burning = { ru = "огонь", en = "fire", pt = "fogo", fr = "feu", es = "fuego", tr = "ateş" },
	poisoned = { ru = "яд", en = "poison", pt = "veneno", fr = "poison", es = "veneno", tr = "zehir" },
	glued = { ru = "клей", en = "glue", pt = "cola", fr = "colle", es = "pegamento", tr = "yapışkan" },
	concussed = { ru = "оглушение", en = "stun", pt = "atordoa", fr = "étourdit", es = "aturde", tr = "sersemletme" },
}

local function weapon_card(id, ammo, accent)
	return { id = id, type = "weapon", weapon_id = id, ammo = ammo, accent_color = accent }
end

M.ALL_CARDS = {
	weapon_card("bazooka", 2, { 1.0, 0.45, 0.35 }),
	weapon_card("burst", 3, { 0.75, 0.6, 1.0 }),
	weapon_card("holy_grenade", 1, { 1.0, 0.9, 0.3 }),
	weapon_card("shotgun", 3, { 0.6, 0.9, 0.4 }),
	weapon_card("rifle", 3, { 1.0, 0.85, 0.3 }),
	weapon_card("molotov", 2, { 1.0, 0.55, 0.2 }),
	weapon_card("knife", 3, { 0.4, 0.8, 0.9 }),
	weapon_card("beetle", 2, { 1.0, 0.85, 0.2 }),
	weapon_card("drill", 2, { 0.55, 0.75, 1.0 }),
	weapon_card("pepper", 2, { 1.0, 0.4, 0.3 }),
	weapon_card("garlic", 2, { 0.9, 0.95, 0.6 }),
	{ id = "squad_hp", type = "hp", hp = M.HP_BONUS, accent_color = { 0.4, 1.0, 0.55 } },
}

-- "40", "90 (5x18)", "20 + fire": what a hit of the weapon does at the player's upgrade level
function M.damage_text(weapon_id)
	local w = weapons.get(weapon_id)
	if w.on_hit == "beetles" then
		-- The minions are a weapon of their own and are not upgraded with the jar
		local n, d = w.beetle_count or 3, weapons.get("beetle_minion").max_damage
		return string.format("%d (%dx%d)", n * d, n, d)
	end
	local bonus = progression.level_bonus(progression.weapon_level(weapon_id))
	local d = math.floor(w.max_damage * bonus.damage + 0.5)
	local n = w.shot_count or 1
	local text = (n > 1) and string.format("%d (%dx%d)", n * d, n, d) or tostring(d)
	local status = w.status_effect and STATUS[w.status_effect.type]
	if status then
		text = text .. " + " .. i18n.pick(status)
	end
	return text
end

-- A card with its localized texts and picture, ready for gui/hud/hud_cards.lua
function M.describe(card)
	local c = {}
	for k, v in pairs(card) do
		c[k] = v
	end
	c.btn_label = i18n.pick(TEXT.take)
	if card.type == "hp" then
		c.badge = i18n.pick(TEXT.toughness)
		c.title = string.format(i18n.pick(TEXT.hp_title), card.hp)
		c.stat_str = i18n.pick(TEXT.hp_stat)
		c.target_str = i18n.pick(TEXT.hp_target)
		c.icon, c.texture, c.rarity = "ic_heart", "ui", "rare"
	else
		local w = weapons.get(card.weapon_id)
		c.badge = i18n.pick(TEXT.weapon)
		c.title = i18n.field(w, "name")
		c.stat_str = string.format(i18n.pick(TEXT.damage), M.damage_text(card.weapon_id))
		c.target_str = string.format(i18n.pick(TEXT.ammo), card.ammo)
		c.icon, c.texture, c.rarity = w.icon, "game", w.rarity or "common"
	end
	return c
end

-- Two different cards for a fighter of this class (weapons it has without limit are skipped)
function M.draw(class_id)
	local arsenal = classes.get(class_id).base_arsenal or {}
	local pool, hp_card = {}, nil
	for _, card in ipairs(M.ALL_CARDS) do
		if card.type == "hp" then
			hp_card = card
		elseif arsenal[card.weapon_id] ~= -1 then
			pool[#pool + 1] = card
		end
	end
	local first = table.remove(pool, math.random(1, #pool))
	local second = pool[math.random(1, #pool)]
	if math.random() < HP_CHANCE then
		if math.random() < 0.5 then
			first = hp_card
		else
			second = hp_card
		end
	end
	return M.describe(first), M.describe(second)
end

-- Old campaign mode entry point (nothing starts that mode any more)
function M.draw_2_cards()
	return M.draw(classes.DEFAULT_CLASS_ID)
end

-- Sector battles only, assault or defence; the very first one a new player fights stays plain
function M.eligible(cfg)
	if not (cfg and cfg.sector_id) or cfg.is_net or cfg.opponent_type == "human" then
		return false
	end
	local stats = player_profile.get_campaign_stats() or {}
	return (stats.battles_won or 0) + (stats.battles_lost or 0) > 0
end

return M
