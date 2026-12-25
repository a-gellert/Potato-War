-- gui/main_menu/menu_daily.lua
-- Daily reward window: the 7-day cycle of lua_modules/daily_rewards.lua, today's card highlighted,
-- a claim button, the claimed loot and a rewarded-ad button that doubles it. Opens by itself on
-- the home screen once per day.

local kit = require("lua_modules.ui_kit")
local i18n = require("lua_modules.i18n")
local weapons = require("lua_modules.weapons")
local player_profile = require("lua_modules.player_profile")
local daily_rewards = require("lua_modules.daily_rewards")
local sound_manager = require("lua_modules.sound_manager")
local ad_reward = require("lua_modules.ad_reward")

local M = {}

local CARD_W, CARD_H, CARD_STEP = 80, 112, 88
-- A gold crate gives coins, up to four blueprint stacks and maybe a hat: six cards at most
local SLOTS = 6
local SLOT_STEP = 76
local AD_KEY = "daily_double"

-- Card image of a cycle day: { image, texture, amount text }
local function day_look(def)
	if def.crate then
		return "crate_" .. def.crate, "ui", ""
	elseif def.stars then
		return "ic_star", "ui", "+" .. def.stars
	end
	return "ic_coin", "ui", "+" .. kit.num(def.coins)
end

-- Card image of a claimed loot item (same looks as the results screen)
local function item_look(item)
	if item.type == "coins" then
		return "card_legendary", "ic_coin", "ui"
	elseif item.type == "stars" then
		return "card_epic", "ic_star", "ui"
	elseif item.type == "hat" then
		local h = player_profile.SKINS_BY_ID[item.hat_id]
		return "card_" .. (h and h.rarity or "epic"), h and h.hat or "hat_cap", "game"
	end
	local w = weapons.get(item.weapon_id)
	return "card_" .. (w.rarity or "common"), w.icon, "game"
end

function M.build(self, on_close)
	local win = kit.window(self.ui, nil, "daily", 680, 380, "", on_close)
	self.daily = win
	local p = win.panel
	win.days = {}
	for i = 1, daily_rewards.CYCLE do
		local x = (i - (daily_rewards.CYCLE + 1) / 2) * CARD_STEP
		local d = { node = kit.card(p, x, 56, CARD_W, CARD_H, "common") }
		d.label = kit.text(d.node, "", 0, 38, 13, { font = "label", max_w = CARD_W - 8 })
		d.icon = kit.icon(d.node, "ic_coin", 0, 2, 44)
		d.amount = kit.text(d.node, "", 0, -36, 15, { font = "label", color = kit.C.gold, max_w = CARD_W - 8 })
		d.check = kit.icon(d.node, "ic_check", 22, -22, 30)
		win.days[i] = d
	end
	-- Between the loot cards (bottom at -85) and the button row (top at -108), clear of both
	win.hint = kit.text(p, "", 0, -97, 16, { font = "label", color = kit.C.muted, max_w = 600 })

	win.slots = {}
	for i = 1, SLOTS do
		local s = { node = kit.card(p, (i - (SLOTS + 1) / 2) * SLOT_STEP, -48, 66, 74, "common") }
		s.icon = kit.icon(s.node, "ic_coin", 0, 8, 40)
		s.bp = kit.icon(s.node, "ic_blueprint", 20, 22, 20)
		s.amount = kit.text(s.node, "", 0, -26, 13, { font = "label" })
		-- "x2" stamp once the rewarded ad doubled the card
		s.x2 = kit.text(s.node, "x2", -19, 26, 16, { font = "title", color = kit.C.gold })
		gui.set_rotation(s.x2, vmath.quat_rotation_z(math.rad(14)))
		gui.set_enabled(s.x2, false)
		gui.set_enabled(s.node, false)
		win.slots[i] = s
	end

	win.claim = kit.button(self.ui, p, "daily_claim", 0, -136, 240, 56, { style = "gold", label = "", px = 22, on_click = function()
		M.claim(self)
	end })
	win.double = kit.button(self.ui, p, "daily_double", -100, -136, 230, 52, { style = "green", icon = "ic_ad", icon_size = 30, label = "", px = 19, on_click = function()
		M.double(self)
	end })
	win.ok = kit.button(self.ui, p, "daily_ok", 120, -136, 150, 52, { style = "steel", label = "OK", px = 22, on_click = on_close })
	gui.set_enabled(win.root, false)
end

local function show_loot(self, items, doubled)
	local win = self.daily
	for i, s in ipairs(win.slots) do
		local item = items[i]
		gui.set_enabled(s.node, item ~= nil)
		gui.set_enabled(s.x2, false)
		if item then
			gui.set_position(s.node, vmath.vector3((i - (math.min(#items, SLOTS) + 1) / 2) * SLOT_STEP, -48, 0))
			local frame, image, texture = item_look(item)
			kit.set_image(s.node, frame)
			kit.set_icon(s.icon, image, 44, 40, texture)
			gui.set_enabled(s.bp, item.type == "blueprints")
			gui.set_text(s.amount, item.amount and ("+" .. kit.num(item.amount)) or i18n.t("ui_new_hat"))
			kit.fit_text(s.amount, 60, 13, "label")
			kit.pop_in(s.node, i * 0.1)
			if doubled and item.amount then
				gui.set_enabled(s.x2, true)
				kit.pop_in(s.x2, i * 0.1 + 0.2)
			end
		end
	end
end

function M.refresh(self)
	local win = self.daily
	kit.set_text(win.title, i18n.t("ui_daily"), 520, 26, "title")
	local can = daily_rewards.can_claim()
	-- Before the claim the highlight is the day about to be given; after it, the day just taken
	local today = can and daily_rewards.next_cycle_day() or (((daily_rewards.next_cycle_day() - 2) % daily_rewards.CYCLE) + 1)
	for i, d in ipairs(win.days) do
		local image, texture, amount = day_look(daily_rewards.DAYS[i])
		kit.set_image(d.node, (i == today) and "card_legendary" or "card_common")
		kit.set_icon(d.icon, image, 48, 44, texture)
		gui.set_text(d.amount, amount)
		kit.set_text(d.label, string.format(i18n.t("ui_day_fmt"), i), CARD_W - 8, 13, "label")
		local taken = (i < today) or (i == today and not can)
		gui.set_enabled(d.check, taken)
		gui.set_color(d.icon, taken and vmath.vector4(1, 1, 1, 0.45) or vmath.vector4(1, 1, 1, 1))
	end
	win.claim.set_label(i18n.t("ui_claim"))
	if not win.double.notice_timer then
		win.double.set_label(i18n.t("ui_double"))
	end
	local offer_double = not can and self.daily_loot ~= nil and not self.daily_doubled and ad_reward.available()
	gui.set_enabled(win.claim.node, can)
	gui.set_enabled(win.double.node, offer_double)
	win.double.set_enabled(not ad_reward.is_waiting(AD_KEY)) -- dimmed while the ad runs
	gui.set_enabled(win.ok.node, not can)
	-- OK stands next to the x2 offer; on its own it is centred
	gui.set_position(win.ok.node, vmath.vector3(offer_double and 120 or 0, -136, 0))
	-- Doubled amounts (kept in daily_shown by the reward step) are redrawn on every refresh too
	local shown = self.daily_shown
	if shown and not can then
		for i, s in ipairs(win.slots) do
			local item = shown[i]
			if item and item.amount then
				local amount = "+" .. kit.num(item.amount)
				if gui.get_text(s.amount) ~= amount then
					gui.set_text(s.amount, amount)
					kit.fit_text(s.amount, 60, 13, "label")
				end
			end
		end
	end
	local hint, hint_color
	if can then
		hint, hint_color = i18n.t("ui_daily_hint"), kit.C.muted
	elseif self.daily_doubled then
		hint, hint_color = i18n.t("ui_doubled"), kit.C.green
	elseif not self.daily_loot then
		hint, hint_color = i18n.t("ui_daily_next"), kit.C.muted
	end
	if hint then
		if gui.get_text(win.hint) ~= hint then
			kit.set_text(win.hint, hint, 600, 16, "label")
		end
		gui.set_color(win.hint, hint_color)
	end
end

function M.claim(self)
	local loot = daily_rewards.claim()
	if not loot then
		return
	end
	self.daily_loot = loot
	self.daily_shown = nil
	self.daily_doubled = false
	sound_manager.play("coins")
	gui.set_text(self.daily.hint, "")
	show_loot(self, loot)
	M.refresh(self)
	if self.on_changed then
		self.on_changed()
	end
end

-- Claimed loot with the ad's second copy added to each card
local function merged(loot, extra)
	local shown = {}
	local used = {}
	for _, item in ipairs(loot) do
		local copy = { type = item.type, weapon_id = item.weapon_id, hat_id = item.hat_id, amount = item.amount }
		for k, e in ipairs(extra) do
			if not used[k] and e.type == item.type and e.weapon_id == item.weapon_id and e.amount and copy.amount then
				copy.amount = copy.amount + e.amount
				used[k] = true
				break
			end
		end
		table.insert(shown, copy)
	end
	return shown
end

-- Rewarded ad: the same reward once more (hats excluded, see daily_rewards.double). See
-- lua_modules/ad_reward.lua for why the reward and its drawing are separate steps.
function M.double(self)
	local loot = self.daily_loot
	if not loot or self.daily_doubled or ad_reward.is_waiting(AD_KEY) then
		return
	end
	local function current()
		return self.daily_loot == loot
	end
	self.daily.double.set_enabled(false) -- dimmed while the platform loads and shows the ad
	ad_reward.show(self, AD_KEY, {
		grant = function()
			local shown = merged(loot, daily_rewards.double(loot))
			if current() then
				self.daily_doubled = true
				self.daily_shown = shown
			end
		end,
		present = function()
			if not (current() and self.daily_shown) then
				return
			end
			show_loot(self, self.daily_shown, true)
			sound_manager.play("coins")
			M.refresh(self)
			kit.pop_in(self.daily.hint, 0.3)
			if self.on_changed then
				self.on_changed()
			end
		end,
		failed = function(skipped)
			if current() and not self.daily_doubled then
				local b = self.daily.double
				b.set_enabled(true)
				kit.button_notice(b, ad_reward.fail_text(skipped), i18n.t("ui_double"))
				-- the full sentence on the free line above the buttons
				local hint = self.daily.hint
				local text = ad_reward.fail_text(skipped, "ui_ad_unavailable")
				kit.set_text(hint, text, 600, 16, "label")
				gui.set_color(hint, kit.C.red)
				kit.pop_in(hint)
				timer.delay(3, false, function()
					if gui.get_text(hint) == text then
						gui.set_text(hint, "")
					end
				end)
			end
		end,
	})
end

function M.show(self, visible)
	gui.set_enabled(self.daily.root, visible)
	if visible then
		M.refresh(self)
		kit.pop_in(self.daily.panel)
	end
end

return M
