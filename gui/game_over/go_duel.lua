-- gui/game_over/go_duel.lua
-- Results of a duel between two people: no experience, coins or crate, so one centred card with
-- the winner. On one device the title names the winning side; a nearby duel keeps each phone's
-- own "victory / defeat" (game_over.gui_script sets the title).

local kit = require("lua_modules.ui_kit")
local i18n = require("lua_modules.i18n")
local constants = require("lua_modules.constants")
local game_state = require("lua_modules.game_state")
local player_profile = require("lua_modules.player_profile")
local classes = require("lua_modules.classes")

local M = {}

function M.build(self, root)
	local group = kit.group(root, 0, 0)
	self.duel = { root = group }
	local d = self.duel
	kit.panel(group, 0, 4, 360, 290)
	d.glow = kit.box(group, "glow", 0, 4, 300, 260, vmath.vector4(1, 1, 1, 0.3))
	d.body = kit.icon(group, "recruit", 0, -6, 170, { texture = "game" })
	d.face = kit.icon(group, "s_happy", 2, 25, 58, { texture = "game" })
	d.hat = kit.icon(group, "hat_cap", 0, 80, 120, { texture = "game" })
	gui.set_enabled(group, false)
end

local function winner_hat(winner)
	local config = game_state.match_config or {}
	local skin = player_profile.SKINS_BY_ID[(winner == constants.TEAM_RED) and config.skin_red or config.skin_blue]
	local hat = skin and skin.hat
	return (hat and hat ~= "none") and hat or ((winner == constants.TEAM_RED) and "hat_viking" or nil)
end

-- Title and colour of a finished duel on one device
function M.title(winner)
	if winner == constants.TEAM_BLUE then
		return i18n.t("flow_wins_blue"), kit.C.blue
	elseif winner == constants.TEAM_RED then
		return i18n.t("flow_wins_red"), kit.C.red
	end
	return i18n.t("ui_draw"), kit.C.white
end

function M.show(self, data)
	local d = self.duel
	gui.set_enabled(d.root, data.duel ~= nil)
	if not data.duel then
		return
	end
	-- the winning side: in a nearby duel "blue" in the data means this phone (match_results)
	local side = data.winner
	if data.duel == "net" and game_state.net_team and side ~= 0 then
		if side ~= constants.TEAM_BLUE then
			side = (game_state.net_team == constants.TEAM_BLUE) and constants.TEAM_RED or constants.TEAM_BLUE
		else
			side = game_state.net_team
		end
	end
	local color = (side == constants.TEAM_RED) and kit.C.red or ((side == constants.TEAM_BLUE) and kit.C.blue or kit.C.white)
	gui.set_color(d.glow, vmath.vector4(color.x, color.y, color.z, 0.35))
	local class_id = "recruit"
	for _, p in ipairs(game_state.potatoes or {}) do
		if p.team == side and p.is_alive then
			class_id = p.class_id
			break
		end
	end
	kit.set_icon(d.body, classes.sprite_of(class_id), 170, 170, "game")
	local hat = winner_hat(side)
	gui.set_enabled(d.hat, hat ~= nil)
	if hat then
		kit.set_icon(d.hat, hat, 140, 130, "game")
	end
	kit.pop_in(d.root)
end

return M
