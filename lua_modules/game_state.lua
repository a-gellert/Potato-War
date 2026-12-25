-- lua_modules/game_state.lua
-- Central match state, 15-second turn manager, card choices, and campaign progression for Potato War

local constants = require("lua_modules.constants")
local weapons = require("lua_modules.weapons")
local cards = require("lua_modules.cards")
local player_profile = require("lua_modules.player_profile")
local sound_manager = require("lua_modules.sound_manager")
local level_config = require("lua_modules.level_config")
local inventory_manager = require("lua_modules.inventory_manager")
local classes = require("lua_modules.classes")
local meta_progression = require("lua_modules.meta_progression")
local objectives = require("lua_modules.objectives")
local daily_challenge = require("lua_modules.daily_challenge")
local overtime = require("lua_modules.overtime")

local sdk = require("main.sdk")

local M = {}

-- Campaign level definitions: delegated to level_config module
M.CAMPAIGN_LEVELS = level_config.LEVELS

-- SDK Safety Wrappers & State Tracking
M.is_gameplay_active = false
M.gameplay_started = false -- backwards-compatibility alias

function M.gameplay_start(world, level)
	if M.is_gameplay_active then
		return
	end
	M.is_gameplay_active = true
	M.gameplay_started = true
	constants.log(">>> SDK: gameplayStart")
	sdk.gameplay_start(world, level)
end
M.poki_gameplay_start = M.gameplay_start

function M.gameplay_stop(world, level)
	if not M.is_gameplay_active then
		return
	end
	M.is_gameplay_active = false
	M.gameplay_started = false
	constants.log(">>> SDK: gameplayStop")
	sdk.gameplay_stop(world, level)
end
M.poki_gameplay_stop = M.gameplay_stop

function M.commercial_break(callback, placement)
	constants.log(">>> SDK: commercialBreak")
	sdk.commercial_break(callback, placement or "interstitial")
end
M.poki_commercial_break = M.commercial_break

function M.try_commercial_break(callback, placement)
	sdk.try_commercial_break(callback, placement or "interstitial")
end

function M.on_level_closed(callback, is_level_exit, is_match_finish)
	sdk.on_level_closed(callback, is_level_exit, is_match_finish)
end

function M.on_match_finished(callback, is_level_exit)
	sdk.on_match_finished(callback, is_level_exit)
end

function M.rewarded_break(callback, placement)
	constants.log(">>> SDK: rewardedBreak")
	local called = false
	local rewarded = false
	-- Grant as soon as the platform reports the reward, not on the later "closed" event: some
	-- portals keep the ad state open for a while after the watch, and the shop must update at once.
	-- A reward confirmed after a failure (the SDK gave up on an ad that opened late) still counts.
	local paid = false
	local function finish(success)
		if paid or (called and not success) then return end
		called = true
		paid = success == true
		if callback then callback(success) end
	end
	sdk.rewarded_break(function()
		rewarded = true
		finish(true)
	end, function(earned)
		finish(rewarded or (earned == true))
	end, placement or "rewarded")
end
M.poki_rewarded_break = M.rewarded_break

-- Runtime state
M.mode = constants.MODE_CAMPAIGN
M.state = constants.STATE_MENU
M.campaign_level = 1

M.active_team = constants.TEAM_BLUE
M.turn_timer = constants.TURN_DURATION
M.selected_weapon_id = weapons.TYPES.GRENADE
M.current_biome = "grass" -- set by terrain.script; read by debris/particle effects
M.wind_vector = vmath.vector3(0, 0, 0) -- Dynamic wind vector { x, y, 0 }

M.potatoes = {} -- list of all potato records { id, team, pos, vel, hp, max_hp, is_alive, is_grounded, url, class_id, statuses }
M.team_turn_index = {
	[constants.TEAM_BLUE] = 1,
	[constants.TEAM_RED] = 1,
}

M.active_potato = nil
M.winner_team = nil
M.settle_timer = 0

-- Local wireless duel state (see lua_modules/net.lua and lua_modules/net_battle.lua)
M.net = nil            -- net session object while a local wireless match is running
M.net_team = nil       -- team controlled by this device
M.net_turn = 0         -- host turn counter / guest's last accepted turn
M.net_waiting_turn = false
M.net_wind = nil       -- wind sent by the host for the turn about to begin
M.net_pending_turn = nil

M.current_cards = nil -- { card1, card2 } during card select phase
M.MAX_LOADOUT_SLOTS = 5
M.player_loadout = { "grenade" } -- 5-slot active weapon stack
M.player_ammo = {
	grenade = -1, -- Unlimited!
	rifle = 0,
	knife = 0,
	molotov = 0,
	burst = 0,
	bazooka = 0,
	shotgun = 0,
	holy_grenade = 0,
	beetle = 0,
	drill = 0,
	pepper = 0,
	garlic = 0,
}

function M.get_slot_weapon(slot_idx)
	if M.active_potato and M.active_potato.id and inventory_manager.inventories[M.active_potato.id] then
		local loadout = inventory_manager.get_loadout(M.active_potato.id)
		local w_id = loadout[slot_idx]
		if w_id then
			return weapons.get(w_id)
		end
		return nil
	end

	if not M.player_loadout then
		M.player_loadout = { "grenade" }
	end
	local w_id = M.player_loadout[slot_idx]
	if w_id then
		return weapons.get(w_id)
	end
	return nil
end

function M.get_ammo(weapon_id)
	if weapon_id == "grenade" then
		return -1 -- Unlimited
	end

	if M.active_potato and M.active_potato.id and inventory_manager.inventories[M.active_potato.id] then
		return inventory_manager.get_ammo(M.active_potato.id, weapon_id)
	end

	if not M.player_ammo then
		M.player_ammo = { grenade = -1 }
	end
	if M.player_ammo[weapon_id] ~= nil then
		return M.player_ammo[weapon_id]
	end
	local w = weapons.get(weapon_id)
	return (w and w.default_ammo) or 0
end

function M.is_in_loadout(weapon_id)
	local loadout = M.player_loadout
	if M.active_potato and M.active_potato.id and inventory_manager.inventories[M.active_potato.id] then
		loadout = inventory_manager.get_loadout(M.active_potato.id)
	end
	if not loadout then return false end
	for _, w_id in ipairs(loadout) do
		if w_id == weapon_id then return true end
	end
	return false
end

function M.add_ammo(weapon_id, count)
	if M.active_potato and M.active_potato.id and inventory_manager.inventories[M.active_potato.id] then
		inventory_manager.add_ammo(M.active_potato.id, weapon_id, count, true)
		M.player_loadout = inventory_manager.get_loadout(M.active_potato.id)
	end

	if not M.player_ammo then
		M.player_ammo = { grenade = -1 }
	end
	if not M.player_loadout then
		M.player_loadout = { "grenade" }
	end

	M.player_ammo[weapon_id] = (M.player_ammo[weapon_id] or 0) + count

	-- Add to 5-slot weapon stack
	if not M.is_in_loadout(weapon_id) then
		if #M.player_loadout < M.MAX_LOADOUT_SLOTS then
			table.insert(M.player_loadout, weapon_id)
		else
			-- Stack is full (5 weapons): replace slot 2 (keeping Grenade at slot 1)
			table.remove(M.player_loadout, 2)
			table.insert(M.player_loadout, weapon_id)
		end
	end

	if M.on_ammo_changed then
		M.on_ammo_changed()
	end
end

function M.consume_ammo(weapon_id)
	if weapon_id == "grenade" then
		return true
	end

	if M.active_potato and M.active_potato.id and inventory_manager.inventories[M.active_potato.id] then
		local res = inventory_manager.consume_ammo(M.active_potato.id, weapon_id)
		M.player_loadout = inventory_manager.get_loadout(M.active_potato.id)
		if M.on_ammo_changed then
			M.on_ammo_changed()
		end
		return res
	end

	if not M.player_ammo then M.player_ammo = { grenade = -1 } end
	local cur = M.player_ammo[weapon_id] or 0
	if cur > 0 then
		M.player_ammo[weapon_id] = cur - 1
		if M.player_ammo[weapon_id] <= 0 then
			-- Remove depleted weapon from active 5-slot loadout
			if M.player_loadout then
				for idx, w_id in ipairs(M.player_loadout) do
					if w_id == weapon_id and w_id ~= "grenade" then
						table.remove(M.player_loadout, idx)
						break
					end
				end
			end
			M.select_weapon("grenade")
		end
		if M.on_ammo_changed then
			M.on_ammo_changed()
		end
		return true
	else
		M.select_weapon("grenade")
		if M.on_ammo_changed then
			M.on_ammo_changed()
		end
		return false
	end
end

function M.has_perk(perk_id)
	return false
end

function M.is_weapon_unlocked(weapon_id)
	if weapon_id == "grenade" then
		return true
	end
	return M.get_ammo(weapon_id) > 0
end

function M.unlock_weapon(weapon_id)
	M.add_ammo(weapon_id, 0)
end

-- Callback hooks for UI / Main
M.on_state_changed = nil
M.on_turn_changed = nil
M.on_timer_updated = nil
M.on_weapon_changed = nil
M.on_ammo_changed = nil
M.on_cards_offered = nil
M.on_game_over = nil
M.can_settle = nil
M.on_unit_turn_start = nil
M.on_unit_turn_end = nil

function M.set_state(new_state)
	M.state = new_state
	if M.on_state_changed then
		M.on_state_changed(new_state)
	end
end

function M.select_weapon(weapon_id)
	if weapon_id ~= "grenade" and M.get_ammo(weapon_id) <= 0 then
		return
	end
	M.selected_weapon_id = weapon_id
	if M.active_potato and M.active_potato.id and inventory_manager.inventories[M.active_potato.id] then
		inventory_manager.select_weapon(M.active_potato.id, weapon_id)
		M.player_loadout = inventory_manager.get_loadout(M.active_potato.id)
	else
		if not M.is_in_loadout(weapon_id) then
			if not M.player_loadout then M.player_loadout = { "grenade" } end
			if #M.player_loadout < M.MAX_LOADOUT_SLOTS then
				table.insert(M.player_loadout, weapon_id)
			else
				table.remove(M.player_loadout, 2)
				table.insert(M.player_loadout, weapon_id)
			end
		end
	end
	if M.on_weapon_changed then
		M.on_weapon_changed(weapon_id)
	end
	if M.on_ammo_changed then
		M.on_ammo_changed()
	end
end

function M.select_slot(slot_idx)
	local w = M.get_slot_weapon(slot_idx)
	if w and M.is_weapon_unlocked(w.id) then
		M.select_weapon(w.id)
	end
end

-- Start a new match
function M.start_match(mode, campaign_lvl)
	M.mode = mode or constants.MODE_CAMPAIGN
	overtime.reset(M.mode ~= constants.MODE_TUTORIAL and not M.net)
	M.campaign_level = campaign_lvl or 1
	M.net_turn = 0
	M.net_waiting_turn = false
	M.net_wind = nil
	M.net_pending_turn = nil
	inventory_manager.reset()
	M.potatoes = {}
	M.active_team = constants.TEAM_BLUE
	M.team_turn_index[constants.TEAM_BLUE] = 1
	M.team_turn_index[constants.TEAM_RED] = 1
	M.turn_timer = constants.TURN_DURATION
	M.selected_weapon_id = weapons.TYPES.GRENADE
	M.active_potato = nil
	M.winner_team = nil
	M.settle_timer = 0
	M.current_cards = nil
	if (campaign_lvl or 1) == 1 then
		M.tutorial_first_shot_done = false
	end

	-- Setup inventory loadout (up to 5 weapons)
	if M.mode == constants.MODE_TUTORIAL then
		M.player_loadout = { "bazooka" }
		M.player_ammo = {
			bazooka = -1, -- Unlimited bazooka shots in tutorial!
			grenade = 0,
		}
		M.wind_vector = vmath.vector3(0, 0, 0) -- No wind in tutorial!
	elseif M.mode == constants.MODE_CAMPAIGN then
		if M.campaign_level == 1 then
			player_profile.reset_campaign_hp()
			M.player_loadout = { "grenade", "bazooka", "molotov" }
			M.player_ammo = {
				grenade = -1,
				rifle = 0,
				knife = 0,
				molotov = 2,
				burst = 0,
				bazooka = 2,
				shotgun = 0,
				holy_grenade = 0,
				beetle = 0,
				drill = 0,
				pepper = 0,
				garlic = 0,
			}
		end
	else
		-- Quick Battle vs Bot, PvP 3v3, or Quick PvP: provide complete arsenal
		M.player_loadout = { "grenade", "bazooka", "shotgun", "rifle", "drill" }
		M.player_ammo = {
			grenade = -1, -- Unlimited!
			rifle = 3,
			knife = 4,
			molotov = 3,
			burst = 3,
			bazooka = 3,
			shotgun = 4,
			holy_grenade = 1,
			beetle = 2,
			drill = 3,
			pepper = 3,
			garlic = 2,
		}
	end

	-- Ensure prior session stopped and reset gameplay flag for new match
	if M.is_gameplay_active then
		M.poki_gameplay_stop()
	end
	M.is_gameplay_active = false
	M.gameplay_started = false

	-- Offer bonus card selection in campaign mode only for subsequent levels (level > 1)
	-- Level 1 starts INSTANTLY with 0 friction into battle!
	if M.mode == constants.MODE_CAMPAIGN and M.campaign_level > 1 then
		local max_p_hp = meta_progression.get_player_max_hp()
		local p_hp = math.min(player_profile.get_campaign_hp() or max_p_hp, max_p_hp)
		local c1, c2 = cards.draw_2_cards(p_hp, max_p_hp, M.campaign_level)
		M.current_cards = { c1, c2 }
		M.set_state(constants.STATE_CARD_SELECT)
		if M.on_cards_offered then
			M.on_cards_offered(c1, c2)
		end
	else
		M.set_state(constants.STATE_INTRO)
	end
end

-- Start custom battle configured from Lobby
function M.start_battle(lobby_config)
	lobby_config = lobby_config or {}
	M.mode = (lobby_config.opponent_type == "human") and constants.MODE_QUICK_PVP or constants.MODE_QUICK_BOT
	overtime.reset(not (lobby_config.is_net or lobby_config.is_seamless_battle))
	M.campaign_level = 1
	M.net_turn = 0
	M.net_waiting_turn = false
	M.net_wind = nil
	M.net_pending_turn = nil
	inventory_manager.reset()
	M.potatoes = {}
	M.active_team = constants.TEAM_BLUE
	M.team_turn_index[constants.TEAM_BLUE] = 1
	M.team_turn_index[constants.TEAM_RED] = 1
	M.turn_timer = constants.TURN_DURATION
	M.selected_weapon_id = weapons.TYPES.GRENADE
	M.active_potato = nil
	M.winner_team = nil
	M.settle_timer = 0
	M.current_cards = nil
	M.match_config = lobby_config

	-- Worms full arsenal for team battles!
	M.player_loadout = { "grenade", "bazooka", "shotgun", "rifle", "drill" }
	M.player_ammo = {
		grenade = -1, -- Unlimited!
		rifle = 4,
		knife = 5,
		molotov = 4,
		burst = 4,
		bazooka = 4,
		shotgun = 5,
		holy_grenade = 2,
		beetle = 3,
		drill = 4,
		pepper = 4,
		garlic = 3,
	}

	-- Ensure prior session stopped and reset gameplay flag for new battle
	if M.is_gameplay_active then
		M.poki_gameplay_stop()
	end
	M.is_gameplay_active = false
	M.gameplay_started = false

	-- War-map sector battles open with a choice of two bonus cards (gui/hud/hud_cards.lua)
	if cards.eligible(lobby_config) then
		local first = player_profile.get_squad()[1]
		M.current_cards = { cards.draw(first and first.class_id) }
		M.set_state(constants.STATE_CARD_SELECT)
		if M.on_cards_offered then
			M.on_cards_offered(M.current_cards[1], M.current_cards[2])
		end
	else
		M.set_state(constants.STATE_INTRO)
	end
end

-- Get current match configuration
function M.get_current_config()
	if M.match_config and M.match_config.potato_count then
		return {
			name = require("lua_modules.i18n").pick({ ru = "Командный Бой", en = "Team Battle", pt = "Batalha em Equipe", fr = "Combat d'Équipe", es = "Batalla por Equipos", tr = "Takım Savaşı" }),
			enemy_hp = 100,
			enemy_count = M.match_config.red_count or M.match_config.potato_count,
			red_count = M.match_config.red_count or M.match_config.potato_count,
			player_count = M.match_config.blue_count or M.match_config.potato_count,
			blue_count = M.match_config.blue_count or M.match_config.potato_count,
			terrain_type = M.match_config.terrain_type or "hills",
			terrain_preset = M.match_config.terrain_preset or M.match_config.terrain_type or "hills",
			biome = M.match_config.biome or "grass",
			blue_classes = M.match_config.blue_classes,
			red_classes = M.match_config.red_classes,
			hat_blue = M.match_config.hat_blue,
			red_hats = M.match_config.red_hats,
			is_seamless_battle = M.match_config.is_seamless_battle,
			seamless_stage = M.match_config.seamless_stage,
			enemy_skill = M.match_config.enemy_skill or "normal",
			bot_difficulty = M.match_config.bot_difficulty or "normal",
		}
	elseif M.mode == constants.MODE_CAMPAIGN then
		return level_config.get(M.campaign_level)
	else
		return level_config.get_quick_match(M.mode)
	end
end

-- Check if current turn belongs to a bot
function M.is_bot_turn()
	if M.mode == constants.MODE_QUICK_PVP or (M.match_config and M.match_config.opponent_type == "human") then
		return false
	end
	return M.active_team == constants.TEAM_RED
end

-- True only when this device may aim, move and fire right now. Bot turns and the opponent's
-- turns in a nearby duel are both "not local", so every input gate can use this one function.
function M.is_local_turn()
	if M.state ~= constants.STATE_TURN_ACTIVE then
		return false
	end
	if M.is_bot_turn() then
		return false
	end
	if M.net and M.net_team and M.active_team ~= M.net_team then
		return false
	end
	return true
end

-- Select next living potato for current active team
function M.pick_active_potato()
	local team_potatoes = {}
	for _, p in ipairs(M.potatoes) do
		if p.team == M.active_team and p.is_alive and not p.no_turn then
			table.insert(team_potatoes, p)
		end
	end

	if #team_potatoes == 0 then
		M.active_potato = nil
		return nil
	end

	local idx = M.team_turn_index[M.active_team]
	if idx > #team_potatoes then
		idx = 1
	end
	M.active_potato = team_potatoes[idx]
	M.team_turn_index[M.active_team] = (idx % #team_potatoes) + 1

	return M.active_potato
end

-- Burn / poison tick on the logic record at the start of the unit's turn.
-- Returns { burn, poison } so potato.script can mirror the same amounts on its HP bar.
local function apply_turn_start_dot(p)
	local dot = {}
	if not (p.is_alive and p.statuses) then
		return dot
	end
	for _, st in ipairs({ "burning", "poisoned" }) do
		local s = p.statuses[st]
		if s and (s.duration or 0) > 0 then
			local dmg = s.power or ((st == "burning") and 14 or 10)
			dmg = math.floor(dmg * overtime.damage_mult() + 0.5)
			p.hp = math.max(0, p.hp - dmg)
			dot[(st == "burning") and "burn" or "poison"] = dmg
			s.duration = s.duration - 1
			if s.duration <= 0 then
				p.statuses[st] = nil
			end
		end
	end
	if p.hp <= 0 then
		p.is_alive = false
		p.is_dying = true
	end
	return dot
end

-- Glue and concussion wear off at the end of the unit's own turn (potato.script mirrors this)
local function decay_turn_end_statuses(p)
	if not p.statuses then
		return
	end
	for _, st in ipairs({ "glued", "concussed" }) do
		local s = p.statuses[st]
		if s then
			s.duration = (s.duration or 0) - 1
			if s.duration <= 0 then
				p.statuses[st] = nil
			end
		end
	end
end

-- Begin turn for current active team (no turn interruptions during match!)
local function begin_current_turn()
	M.pick_active_potato()
	M.turn_timer = constants.TURN_DURATION

	-- Dynamic Wind update for the new turn (0 to 30 m/s).
	-- In a local wireless duel the host rolls it and the guest applies the received vector, so both shells
	-- fly through exactly the same wind.
	local wind_x, wind_y
	if M.net_wind then
		wind_x = M.net_wind.x or 0
		wind_y = M.net_wind.y or 0
		M.net_wind = nil
	else
		local wind_dir = (math.random() > 0.5) and 1 or -1
		wind_x = wind_dir * math.random(0, 30)
		wind_y = math.random(-3, 3)
		wind_x = daily_challenge.tune_wind(wind_x)
	end
	if M.mode == constants.MODE_TUTORIAL then
		wind_x, wind_y = 0, 0
	end
	M.wind_vector = vmath.vector3(wind_x, wind_y, 0)

	-- Local wireless: the host owns the turn order. Send the active unit, wind and the pre-DoT snapshot
	-- before applying turn-start damage, so the guest runs the exact same turn-start effects.
	if M.net then
		if M.net.is_host then
			M.net_turn = (M.net_turn or 0) + 1
		end
		if M.net.on_local_turn then
			M.net.on_local_turn(M.net_turn or 0, M.active_team, M.active_potato and M.active_potato.id, M.wind_vector)
		end
	end

	-- Turn start triggers for active potato: skill cooldown and DoT / debuffs
	if M.active_potato then
		if M.active_potato.id and inventory_manager.inventories[M.active_potato.id] then
			inventory_manager.update_turn(M.active_potato.id)
			M.player_loadout = inventory_manager.get_loadout(M.active_potato.id)
		end
		-- Class skills (lua_modules/skills.lua): guards expire, regeneration ticks
		if M.on_unit_turn_start then
			M.on_unit_turn_start(M.active_potato)
		end
		local dot = apply_turn_start_dot(M.active_potato)
		if M.active_potato.url then
			msg.post(M.active_potato.url, "on_turn_start", dot)
		end
	end

	-- Meta-progression regeneration: heal the player's active fighter at the start of its turn.
	-- Works in every battle against bots; duels between two people stay free of profile bonuses.
	if M.mode ~= constants.MODE_TUTORIAL and M.mode ~= constants.MODE_QUICK_PVP and M.active_team == constants.TEAM_BLUE
		and not (M.battle and M.battle.fixed_levels) then
		meta_progression.apply_round_regen(M.active_potato, M)
	end

	if M.on_turn_changed then
		M.on_turn_changed(M.active_team, M.active_potato)
	end
	sound_manager.play(M.is_bot_turn() and "turn_enemy" or "turn_player")

	-- Ensure selected weapon is valid and matches active potato
	if not M.is_bot_turn() then
		local unit_weapon = "grenade"
		if M.active_potato and M.active_potato.id and inventory_manager.inventories[M.active_potato.id] then
			local inv = inventory_manager.get(M.active_potato.id)
			if inv and inv.active_weapon_id then
				unit_weapon = inv.active_weapon_id
			end
		else
			unit_weapon = M.selected_weapon_id or "grenade"
		end

		if unit_weapon ~= weapons.TYPES.GRENADE and M.get_ammo(unit_weapon) <= 0 then
			unit_weapon = weapons.TYPES.GRENADE
		end
		M.select_weapon(unit_weapon)
	else
		M.selected_weapon_id = weapons.TYPES.GRENADE
	end

	M.set_state(constants.STATE_TURN_ACTIVE)
end

-- Guest: apply the authoritative turn sent by the host.
function M.net_apply_turn(turn_no, team, unit_id, wind, units)
	if not M.net or M.net.is_host then
		return
	end
	if M.state == constants.STATE_GAME_OVER then
		return
	end
	-- The host may finish settling a few frames before us; hold its turn until our shell has landed
	if M.state == constants.STATE_ACTION then
		M.net_pending_turn = { n = turn_no, team = team, unit = unit_id, wind = wind, units = units }
		return
	end

	-- If our local next_turn() has not run yet, apply the turn-end status decay here so the guest
	-- matches the host (the first turn starts from INTRO and must not decay anything).
	if not M.net_waiting_turn and (M.net_turn or 0) > 0 and M.state ~= constants.STATE_INTRO then
		if M.active_potato and M.active_potato.is_alive then
			decay_turn_end_statuses(M.active_potato)
			if M.active_potato.url then
				pcall(function() msg.post(M.active_potato.url, "on_turn_end") end)
			end
		end
	end
	if turn_no and M.net_turn and turn_no <= M.net_turn then
		print("[net] guest: stale turn " .. tostring(turn_no) .. " <= " .. tostring(M.net_turn))
		return
	end
	M.net_turn = turn_no or ((M.net_turn or 0) + 1)
	M.net_waiting_turn = false
	print("[net] guest: turn " .. tostring(M.net_turn) .. " team=" .. tostring(team))
	M.net_apply_snapshot(units)

	M.active_team = team or M.active_team
	M.net_wind = { x = (wind and wind.x) or 0, y = (wind and wind.y) or 0 }

	-- Align the local rotation with the unit the host picked, then begin the turn normally.
	local alive = {}
	for _, p in ipairs(M.potatoes) do
		if p.team == M.active_team and p.is_alive then
			table.insert(alive, p)
		end
	end
	local idx = 1
	for i, p in ipairs(alive) do
		if p.id == unit_id then
			idx = i
			break
		end
	end
	M.team_turn_index[M.active_team] = idx

	M.settle_timer = 0
	begin_current_turn()
end

-- Overwrite the visual/logic state with the host's end-of-turn snapshot.
function M.net_apply_snapshot(units)
	if type(units) ~= "table" then
		return
	end
	for _, u in ipairs(units) do
		for _, p in ipairs(M.potatoes) do
			if p.id == u.id then
				if u.x then p.pos.x = u.x end
				if u.y then p.pos.y = u.y end
				if u.hp then p.hp = u.hp end
				if u.max and u.max > 0 then p.max_hp = u.max end
				if u.f then p.facing = u.f end
				if u.alive ~= nil then
					local alive = (u.alive == 1 or u.alive == true)
					if p.is_alive and not alive then
						p.is_dying = true
					end
					p.is_alive = alive
				end
				p.vel.x = 0
				p.vel.y = 0
				if p.url then
					pcall(msg.post, p.url, "net_sync", {
						x = p.pos.x,
						y = p.pos.y,
						hp = p.hp,
						max_hp = p.max_hp,
						facing = p.facing,
						alive = p.is_alive,
					})
				end
				break
			end
		end
	end
end

-- Guest: the host declares the winner.
function M.net_apply_end(winner)
	if not M.net or M.state == constants.STATE_GAME_OVER then
		return
	end
	M.net_waiting_turn = false
	M.net_pending_turn = nil
	-- Show the local perspective: the guest may control the red team, but the result screens and
	-- progression treat the local player as blue ("victory" == local win).
	local local_winner = ((winner or 0) == M.net_team) and constants.TEAM_BLUE or constants.TEAM_RED
	M.winner_team = local_winner
	M.set_state(constants.STATE_GAME_OVER)
	M.poki_gameplay_stop()
	if M.on_game_over then
		M.on_game_over(M.winner_team, 0, 0, 0, 0)
	end
end

-- Skip intro flyover/countdown and begin turn immediately
function M.skip_intro()
	if M.net and (not M.net.go or not M.net.is_host) then
		return
	end
	if M.state == constants.STATE_INTRO then
		M.settle_timer = 0
		begin_current_turn()
	end
end

-- Called when player selects one of the bonus cards at level start
function M.select_card(card_index)
	if M.state ~= constants.STATE_CARD_SELECT or not M.current_cards then
		return
	end

	local chosen_card = M.current_cards[card_index]
	if not chosen_card then
		return
	end

	if chosen_card.type == "hp" then
		-- Units spawn at full health, so the card raises the maximum for this battle
		sound_manager.play_heal()
		local amount = chosen_card.hp
		for _, p in ipairs(M.potatoes) do
			if p.team == constants.TEAM_BLUE and p.is_alive then
				p.max_hp = p.max_hp + amount
				p.hp = p.hp + amount
				if p.url then
					msg.post(p.url, "apply_heal", { amount = amount, max_hp = p.max_hp })
				end
				msg.post("/gui_hud#gui", "show_damage", {
					x = p.pos.x,
					y = p.pos.y,
					amount = amount,
					is_heal = true
				})
			end
		end
	elseif chosen_card.type == "weapon" then
		M.add_ammo(chosen_card.weapon_id, chosen_card.ammo or 2)
		M.select_weapon(chosen_card.weapon_id)
	end

	M.current_cards = nil
	M.set_state(constants.STATE_INTRO)
	M.settle_timer = 0
end

-- Advance to next turn
function M.next_turn()
	-- The result is already out: a late settle must not resolve the match (and pay rewards) twice
	if M.state == constants.STATE_GAME_OVER then
		return
	end
	-- The guest waits for the host's "turn" packet instead of advancing on its own
	if M.net and not M.net.is_host and M.net_waiting_turn then
		return
	end
	if M.active_potato and M.active_potato.is_alive then
		decay_turn_end_statuses(M.active_potato)
		if M.active_potato.url then
			pcall(function() msg.post(M.active_potato.url, "on_turn_end") end)
		end
	end
	if M.on_unit_turn_end then
		M.on_unit_turn_end(M.active_potato)
	end

	-- Guest: freeze until the host sends the next authoritative turn
	if M.net and not M.net.is_host then
		M.net_waiting_turn = true
		M.set_state(constants.STATE_SETTLING)
		M.settle_timer = 0
		return
	end

	-- Long battles: every fighter pays between rounds (lua_modules/overtime.lua)
	local drain = overtime.on_turn_end()
	if drain > 0 then
		for _, loss in ipairs(overtime.drain(M.potatoes, drain)) do
			local p = loss.potato
			if p.url then
				msg.post(p.url, "apply_damage", { damage = loss.amount })
				msg.post("/gui_hud#gui", "show_damage", { x = p.pos.x, y = p.pos.y, amount = loss.amount })
			end
		end
	end

	-- Check match end
	local blue_alive = 0
	local red_alive = 0
	local blue_potato = nil

	for _, p in ipairs(M.potatoes) do
		if p.is_alive and not p.is_dying then
			if p.team == constants.TEAM_BLUE then
				blue_alive = blue_alive + 1
				blue_potato = p
			elseif not p.is_depot then
				red_alive = red_alive + 1
			end
		end
	end

	-- Sector battles can end on more than a wiped-out side (lua_modules/objectives.lua)
	-- Reinforcements may arrive right now: they count before the verdict
	red_alive = red_alive + objectives.on_turn_end(M.active_team, blue_alive, red_alive)
	local winner = objectives.judge(blue_alive, red_alive)
	if winner then
		M.set_state(constants.STATE_GAME_OVER)
		local points_earned = 0
		local hp_healed = 0
		local current_hp = 0
		local next_hp = 0

		if winner == constants.TEAM_BLUE then
			M.winner_team = constants.TEAM_BLUE
			if M.mode == constants.MODE_CAMPAIGN and blue_potato then
				current_hp = blue_potato.hp
				-- +70% max HP bonus on winning arena (at least +65 HP)
				hp_healed = math.max(65, math.floor(blue_potato.max_hp * 0.70))
				next_hp = math.min(blue_potato.max_hp, current_hp + hp_healed)
				player_profile.set_campaign_hp(next_hp)

				-- Points reward: 100 base + 50 * level + HP bonus
				points_earned = 100 + (M.campaign_level * 50) + math.floor(current_hp * 0.5)
				player_profile.add_points(points_earned, "battle")
			end
			-- Other modes pay their coins through progression.finish_battle (match_results)
		elseif winner == constants.TEAM_RED then
			M.winner_team = constants.TEAM_RED
			if M.mode == constants.MODE_CAMPAIGN then
				player_profile.reset_campaign_hp()
			end
		else
			M.winner_team = 0 -- Draw
		end

		M.poki_gameplay_stop()
		if M.net and M.net.is_host and M.net.send_end then
			M.net.send_end(M.winner_team)
		end
		if M.on_game_over then
			M.on_game_over(M.winner_team, points_earned, hp_healed, current_hp, next_hp)
		end
		return
	end

	M.active_team = (M.active_team == constants.TEAM_BLUE) and constants.TEAM_RED or constants.TEAM_BLUE
	if M.mode == constants.MODE_TUTORIAL and M.active_team == constants.TEAM_BLUE then
		M.add_ammo("bazooka", 1)
		M.select_weapon("bazooka")
	end
	begin_current_turn()
end

-- Update game state timers
function M.update(dt, active_projectiles_count)
	active_projectiles_count = active_projectiles_count or 0

	-- A turn packet that arrived while our own shell was still in the air is applied now
	local pending = M.net_pending_turn
	if pending and active_projectiles_count == 0
		and (M.state == constants.STATE_SETTLING or M.state == constants.STATE_INTRO) then
		M.net_pending_turn = nil
		M.net_apply_turn(pending.n, pending.team, pending.unit, pending.wind, pending.units)
		return
	end

	if M.state == constants.STATE_INTRO then
		-- In a nearby duel both devices must have built the same match before the first turn starts.
		-- Only the host leaves the intro on its own; the guest begins when the host's turn arrives.
		if M.net and (not M.net.go or not M.net.is_host) then
			M.settle_timer = 0
		else
			M.settle_timer = M.settle_timer + dt
			if M.settle_timer >= 2.0 then
				M.settle_timer = 0
				begin_current_turn()
			end
		end

	elseif M.state == constants.STATE_CARD_SELECT then
		-- Card selection active: timer pauses or gives player time to choose
		-- No timeout pressure during card selection

	elseif M.state == constants.STATE_TURN_ACTIVE then
		-- The active unit died mid-turn without drowning (DoT at turn start, an airship bomb): end the turn.
		-- TURN_ACTIVE is only entered from begin_current_turn / revive, so this never runs in the intro.
		if not (M.active_potato and M.active_potato.is_alive) then
			M.on_action_fired()
			return
		end

		local is_tutorial_turn = (M.mode == constants.MODE_TUTORIAL) or (M.mode == constants.MODE_CAMPAIGN and (M.campaign_level or 1) == 1 and not M.tutorial_first_shot_done and M.active_team == constants.TEAM_BLUE)
		if not is_tutorial_turn then
			local before = math.ceil(M.turn_timer)
			M.turn_timer = M.turn_timer - dt
			local after = math.ceil(M.turn_timer)
			-- Last seconds of the turn tick audibly
			if after < before and after >= 1 and after <= 5 then
				sound_manager.play("tick", { speed = 1 + (5 - after) * 0.06 })
			elseif after < before and after == 0 then
				sound_manager.play("alarm")
			end
		else
			M.turn_timer = constants.TURN_DURATION
		end

		if M.on_timer_updated then
			M.on_timer_updated(math.max(0, math.ceil(M.turn_timer)), M.turn_timer / constants.TURN_DURATION)
		end

		-- Turn timeout (15 seconds exceeded!). When waiting for the peer over Bluetooth, give
		-- a 1s grace window so a shot fired right before timeout is not dropped by link latency.
		local timeout_at = (M.net and M.net_team and M.active_team ~= M.net_team) and -1.0 or 0
		if M.turn_timer <= timeout_at then
			M.on_action_fired() -- Switch to settling
		end

	elseif M.state == constants.STATE_ACTION then
		-- In action phase: projectile is flying
		if active_projectiles_count == 0 then
			M.set_state(constants.STATE_SETTLING)
			M.settle_timer = 0
		end

	elseif M.state == constants.STATE_SETTLING then
		M.settle_timer = M.settle_timer + dt

		-- Check if all potatoes have stopped moving
		local all_settled = true
		for _, p in ipairs(M.potatoes) do
			if p.is_alive or p.is_dying then
				local speed = math.sqrt(p.vel.x * p.vel.x + p.vel.y * p.vel.y)
				if speed > 6.0 or not p.is_grounded or p.is_dying then
					all_settled = false
					break
				end
			end
		end

		local camera_ready = true
		if M.can_settle and not M.can_settle() then
			camera_ready = false
		end

		-- Bomblets, burst rounds, napalm and the airstrike plane must resolve before the turn passes;
		-- a projectile that never removes itself must not hang the match, hence the hard cap
		local projectiles_done = (active_projectiles_count == 0) or (M.settle_timer > constants.SETTLE_TIMEOUT * 4)
		if camera_ready and projectiles_done and ((all_settled and M.settle_timer > 0.8) or M.settle_timer > constants.SETTLE_TIMEOUT) then
			for _, p in ipairs(M.potatoes) do
				if p.is_dying then
					p.is_dying = false
					if p.url then
						msg.post(p.url, "die")
					end
				end
			end
			M.next_turn()
		end
	end
end

-- Called when an attack is launched
function M.on_action_fired()
	M.set_state(constants.STATE_ACTION)
end

return M
