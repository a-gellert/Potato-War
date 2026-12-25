-- gui/game_over/go_actions.lua
-- Results, bottom buttons: menu, retry and the main action of this outcome
-- (back to the war map, next quick battle, or on to the menu after the onboarding).

local kit = require("lua_modules.ui_kit")
local i18n = require("lua_modules.i18n")
local constants = require("lua_modules.constants")
local game_state = require("lua_modules.game_state")
local strategic_campaign = require("lua_modules.strategic_campaign")
local territory_map = require("lua_modules.territory_map")
local quick_play = require("lua_modules.quick_play")

local M = {}

local function leave(path, message_id, message)
	local is_level_exit = (message_id == "show_menu" or message_id == "show_campaign_map")
	local sdk_ok, sdk = pcall(require, "main.sdk")
	if sdk_ok and sdk and sdk.on_level_closed then
		sdk.on_level_closed(function()
			msg.post(".", "disable")
			msg.post(path, message_id, message or {})
		end, is_level_exit, true)
	elseif sdk_ok and sdk and sdk.on_match_finished then
		sdk.on_match_finished(function()
			msg.post(".", "disable")
			msg.post(path, message_id, message or {})
		end, is_level_exit)
	else
		msg.post(".", "disable")
		msg.post(path, message_id, message or {})
	end
end

-- Same battle once more: the sector for war map battles, the lobby setup for quick battles
local function retry(self)
	local outcome = self.result and self.result.campaign_outcome
	if outcome and outcome.sector_id then
		local cfg = strategic_campaign.prepare_battle(outcome.sector_id)
		if cfg then
			leave("/main#main", "start_battle", cfg)
		end
	elseif game_state.match_config then
		leave("/main#main", "start_battle", game_state.match_config)
	end
end

function M.build(self, root)
	self.actions = {}
	local a = self.actions
	a.menu = kit.button(self.ui, root, "go_menu", -326, -222, 160, 56, { style = "steel", icon = "ic_home", icon_size = 28, label = "", px = 18, on_click = function()
		leave("/main#main", "show_menu")
	end })
	a.retry = kit.button(self.ui, root, "go_retry", -122, -222, 220, 56, { style = "steel", icon = "ic_retry", icon_size = 28, label = "", px = 18, on_click = function()
		retry(self)
	end })
	a.main = kit.button(self.ui, root, "go_main", 238, -222, 320, 64, { style = "gold", label = "", px = 23, on_click = function()
		if self.on_main then
			self.on_main()
		end
	end })
end

function M.show(self, data)
	local a = self.actions
	local outcome = data.campaign_outcome
	local won = data.winner == constants.TEAM_BLUE
	a.menu.set_label(i18n.t("ui_menu"))
	a.retry.set_label(i18n.t("ui_retry"))
	gui.set_position(a.menu.node, vmath.vector3(data.duel and -170 or -326, -222, 0))
	gui.set_position(a.main.node, vmath.vector3(data.duel and 90 or 238, -222, 0))

	-- Retry only makes sense when there is something left to win
	local can_retry
	if outcome and outcome.sector_id then
		local s = territory_map.get_sector(outcome.sector_id)
		-- not after the front moved away (or the campaign was lost): that attacked an unreachable sector
		can_retry = not won and s ~= nil and territory_map.can_attack(outcome.sector_id)
	else
		can_retry = game_state.match_config ~= nil and not data.seamless
	end
	gui.set_enabled(a.retry.node, can_retry and not data.duel)

	if data.duel then
		-- one button for the rematch: "next" would start the very same battle
		a.main.set_label(i18n.t("ui_retry"))
		self.on_main = function() retry(self) end
	elseif data.seamless then
		a.main.set_label(i18n.t("ui_continue"))
		self.on_main = function() leave("/main#main", "show_menu") end
	elseif outcome then
		a.main.set_label(i18n.t("ui_to_map"))
		self.on_main = function() leave("/main#main", "show_campaign_map") end
	elseif game_state.match_config and game_state.match_config.daily then
		-- one challenge a day: on to the menu (Retry replays it)
		a.main.set_label(i18n.t("ui_continue"))
		self.on_main = function() leave("/main#main", "show_menu") end
	elseif game_state.match_config and game_state.match_config.quick_play then
		-- a fresh arena and the difficulty of the moment
		a.main.set_label(i18n.t("ui_next_battle"))
		self.on_main = function() leave("/main#main", "start_battle", quick_play.build_config()) end
	elseif game_state.match_config then
		-- custom battle: Retry repeats it, this one moves to another arena
		a.main.set_label(i18n.t("ui_next_battle"))
		self.on_main = function() leave("/main#main", "start_battle", quick_play.other_arena(game_state.match_config)) end
	else
		a.main.set_label(i18n.t("ui_continue"))
		self.on_main = function() leave("/main#main", "show_menu") end
	end
end

return M
