-- tools/engine_stubs.lua
-- Just enough of the Defold API to load the game's economy and campaign modules under plain LuaJIT
-- (tools/test_campaign_plus.lua, tools/sim_economy.lua). Require it before any game module.

package.path = "./?.lua;" .. package.path

local M = { save_table = nil } -- what sys.load returns; nil = no save file

sys = {
	get_save_file = function() return "save" end,
	load = function() return M.save_table or {} end,
	save = function() return true end,
	get_sys_info = function() return { system_name = "Linux", language = "en", device_language = "en" } end,
	get_engine_info = function() return { is_debug = false } end,
	get_config_int = function(_, default) return default or 0 end,
	get_config_string = function(_, default) return default end,
}
timer = { delay = function() return 1 end, cancel = function() end }
json = { encode = function() return "{}" end, decode = function() return {} end }
vmath = {
	vector3 = function(x, y, z) return { x = x or 0, y = y or 0, z = z or 0 } end,
	vector4 = function(x, y, z, w) return { x = x or 0, y = y or 0, z = z or 0, w = w or 0 } end,
}
msg = { post = function() end, url = function(u) return u end }
hash = function(s) return s end

local silent = setmetatable({}, { __index = function() return function() end end })
package.loaded["main.gameanalytics"] = silent
package.loaded["main.sdk"] = silent
package.loaded["lua_modules.sound_manager"] = silent

return M
