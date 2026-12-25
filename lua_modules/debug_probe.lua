-- lua_modules/debug_probe.lua
-- Publishes a few numbers about the match as window._probe, so tools/web_smoke.js can check what
-- a screenshot cannot show (turn timer, shells in flight, pause). Debug HTML5 builds started with
-- potato_war.probe=1 only; a no-op everywhere else.

local game_state = require("lua_modules.game_state")
local pause = require("lua_modules.pause")
local sdk = require("main.sdk")

local M = {}

local ON = html5 ~= nil and sys.get_engine_info().is_debug
	and sys.get_config_int("potato_war.probe", 0) == 1

local frames = 0

function M.update(self)
	if not ON then
		return
	end
	frames = frames + 1
	local shells = {}
	for _, pr in ipairs(self.active_projectiles or {}) do
		local ok, p = pcall(go.get_position, pr) -- the list holds game object ids
		if ok then
			shells[#shells + 1] = { x = math.floor(p.x * 10) / 10, y = math.floor(p.y * 10) / 10 }
		end
	end
	local units = {}
	for _, p in ipairs(game_state.potatoes) do
		units[#units + 1] = { x = math.floor(p.pos.x), y = math.floor(p.pos.y), hp = p.hp, team = p.team }
	end
	local data = {
		frame = frames,
		state = tostring(game_state.state),
		timer = math.floor(game_state.turn_timer * 100) / 100,
		team = game_state.active_team,
		shells = shells,
		units = units,
		frozen = pause.is_frozen(),
		platform = pause.is_platform(),
		menu_pause = game_state.is_paused == true,
		aiming = game_state.is_aiming == true,
		gameplay = sdk.gameplay_active == true,
		ad_showing = sdk.ad_showing == true,
		ad_requested = sdk.ad_requested == true,
		audio_enabled = sdk.platform_audio_enabled == true,
	}
	html5.run("window._probe = " .. json.encode(data) .. ";")
end

return M
