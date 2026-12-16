-- lua_modules/gui_queue.lua
-- GUI work handed over from code that may run in another script's context.
--
-- Platform callbacks (rewarded ads, purchases, cloud saves) run in the script that registered the
-- platform listener: on Playgama and in the Google Play billing listener that is main.script.
-- gui.* called there fails ("Node used in the wrong scene"), and on Playgama the callback can
-- even come while the ad still covers the page. Such callbacks change data only and post the
-- drawing here; the GUI script that owns the nodes runs it from its own update():
--
--   gui_queue.post(self, function() ... gui work ... end)   -- from any context
--   gui_queue.flush(self)                                   -- in the owner's update()
--
-- owner is the GUI script's self table. No message addresses, no refresh timers. A disabled
-- GUI keeps its work until it is enabled again.

local M = {}

local inbox = setmetatable({}, { __mode = "k" }) -- owner -> { { fn, at, hold, max_hold }, ... }

local function now()
	if socket and socket.gettime then
		return socket.gettime()
	end
	return os.time()
end
M.now = now

-- opts.hold: function() -> true while the work should wait (e.g. an ad is on screen);
-- opts.max_hold: seconds after which it runs anyway (a stuck flag must never hide a result)
function M.post(owner, fn, opts)
	if not owner or not fn then
		return
	end
	local list = inbox[owner]
	if not list then
		list = {}
		inbox[owner] = list
	end
	opts = opts or {}
	list[#list + 1] = { fn = fn, at = now(), hold = opts.hold, max_hold = opts.max_hold or 3 }
end

function M.pending(owner)
	local list = inbox[owner]
	return list ~= nil and #list > 0
end

-- Runs the owner's queued work in order. Work that asks to hold stops the queue there, so the
-- order of results is kept. Errors are re-raised after the queue ran, so they reach the log.
function M.flush(owner)
	local list = inbox[owner]
	if not list or #list == 0 then
		return
	end
	local t = now()
	local first_error = nil
	while #list > 0 do
		local item = list[1]
		if item.hold and item.hold() and (t - item.at) < item.max_hold then
			break
		end
		table.remove(list, 1)
		local ok, err = pcall(item.fn)
		if not ok and not first_error then
			first_error = err
		end
	end
	if #list == 0 then
		inbox[owner] = nil
	end
	if first_error then
		error("[gui_queue] " .. tostring(first_error), 0)
	end
end

-- Test helper: forget everything (lua tests only)
function M._reset()
	for k in pairs(inbox) do
		inbox[k] = nil
	end
end

return M
