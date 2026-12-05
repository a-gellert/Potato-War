-- lua_modules/bluetooth.lua
-- Thin Lua wrapper around the PotatoBluetooth native extension (Google Nearby Connections).
-- Every function is safe to call on platforms where the extension does not exist: it degrades to
-- a disconnected no-op so the rest of the game can require this module unconditionally.

local M = {}

local native = nil
local sys_info = sys.get_sys_info()
if sys_info and sys_info.system_name == "Android" then
	local ok, mod = pcall(require, "potato_bluetooth")
	if ok and type(mod) == "table" then
		native = mod
	end
end

M.is_native = native ~= nil

function M.available()
	return native ~= nil and native.available()
end

function M.enabled()
	return native ~= nil and native.enabled()
end

function M.request_permissions()
	if native then
		native.request_permissions()
	end
end

function M.enable()
	if native then
		native.enable()
	end
end

function M.make_discoverable(seconds)
	if native then
		native.make_discoverable(seconds or 300)
	end
end

function M.local_name()
	if native then
		return native.local_name() or ""
	end
	return ""
end

function M.host(service_name)
	if native then
		native.host(service_name or "PotatoWar")
	end
end

function M.discover()
	if native then
		native.discover()
	end
end

function M.stop_discovery()
	if native then
		native.stop_discovery()
	end
end

function M.connect(address)
	if native and address then
		native.connect(address)
	end
end

function M.send(data)
	if native and data then
		return native.send(data)
	end
	return false
end

function M.close()
	if native then
		native.close()
	end
end

-- Returns a list of event tables: {type="device"|"state"|"message"|"error"|...}
function M.poll()
	if not native then
		return {}
	end
	local raw = native.poll()
	if not raw or raw == "" then
		return {}
	end
	local ok, decoded = pcall(json.decode, raw)
	if ok and type(decoded) == "table" then
		return decoded
	end
	return {}
end

return M
