-- luajit tools/test_requires.lua   (from the project root)
-- bob refuses to build when modules require each other in a circle, even from inside a function;
-- LuaJIT runs the same code happily. This finds the circles without a build. pcall(require, "x") is
-- not seen by bob and is the project's way to break one on purpose.

local function read(path)
	local f = io.open(path, "rb")
	if not f then
		return nil
	end
	local text = f:read("*a")
	f:close()
	return (text:gsub("%-%-[^\r\n]*", ""))
end

local deps = {}
local function load_module(name)
	if deps[name] then
		return
	end
	deps[name] = {}
	local text = read((name:gsub("%.", "/")) .. ".lua")
	if not text then
		return -- a library or an engine module
	end
	for dep in text:gmatch("[^%w_]require%s*%(?%s*[\"']([%w_%.]+)[\"']") do
		table.insert(deps[name], dep)
		load_module(dep)
	end
end

local roots = read("main/main.script")
for dep in roots:gmatch("[^%w_]require%s*%(?%s*[\"']([%w_%.]+)[\"']") do
	load_module(dep)
end

local mark, trail, circles = {}, {}, 0
local function visit(name)
	if mark[name] == "done" then
		return
	end
	table.insert(trail, name)
	if mark[name] == "open" then
		circles = circles + 1
		local from = 1
		while trail[from] ~= name do
			from = from + 1
		end
		print("circular require: " .. table.concat(trail, " -> ", from))
		table.remove(trail)
		return
	end
	mark[name] = "open"
	for _, dep in ipairs(deps[name]) do
		visit(dep)
	end
	mark[name] = "done"
	table.remove(trail)
end
for name in pairs(deps) do
	visit(name)
end
print(circles .. " circular requires")
os.exit(circles == 0 and 0 or 1)
