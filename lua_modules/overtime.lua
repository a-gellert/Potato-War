-- lua_modules/overtime.lua
-- No battle drags on: after START_ROUND full rounds every hit of both sides grows round by round,
-- and after DRAIN_ROUND every fighter also loses health between rounds (bots and people can end up
-- where no shot reaches). Off in nearby duels and on the training ground.
-- Pure logic: game_state counts the turns and applies the drain, the shot code asks for the damage.

local i18n = require("lua_modules.i18n")

local M = {}

M.START_ROUND = 8   -- full rounds at normal damage
M.STEP = 0.25       -- extra damage per further round
M.MAX_MULT = 2.5
M.DRAIN_ROUND = 12  -- full rounds before the drain starts
M.DRAIN = 15        -- health lost after the first such round, twice that after the next one, ...

local OVER = {
	title = { ru = "ОВЕРТАЙМ!", en = "OVERTIME!", pt = "PRORROGAÇÃO!", fr = "PROLONGATIONS !", es = "¡PRÓRROGA!", tr = "UZATMA!" },
	sub = { ru = "Урон обеих сторон растёт с каждым раундом", en = "Both sides hit harder every round", pt = "Os dois lados batem mais forte a cada rodada", fr = "Les deux camps frappent plus fort à chaque manche", es = "Ambos bandos pegan más fuerte cada ronda", tr = "İki taraf da her turda daha sert vurur" },
}
local SUDDEN = {
	title = { ru = "ВНЕЗАПНАЯ СМЕРТЬ!", en = "SUDDEN DEATH!", pt = "MORTE SÚBITA!", fr = "MORT SUBITE !", es = "¡MUERTE SÚBITA!", tr = "ANİ ÖLÜM!" },
	sub = { ru = "После каждого раунда все бойцы теряют здоровье", en = "Every fighter loses health after each round", pt = "Todos os lutadores perdem vida a cada rodada", fr = "Tous les combattants perdent de la vie à chaque manche", es = "Todos los luchadores pierden salud tras cada ronda", tr = "Her turdan sonra tüm savaşçılar can kaybeder" },
}
local NOTE = { ru = "Овертайм: урон +%d%%", en = "Overtime: damage +%d%%", pt = "Prorrogação: dano +%d%%", fr = "Prolongations : dégâts +%d %%", es = "Prórroga: daño +%d %%", tr = "Uzatma: hasar +%%%d" }

local state = nil -- { turns, seen_over, seen_sudden }

-- A new battle; enabled = false for nearby duels and training
function M.reset(enabled)
	state = enabled and { turns = 0 } or nil
end

-- Full rounds already played
function M.rounds()
	return state and math.floor(state.turns / 2) or 0
end

function M.damage_mult()
	local over = M.rounds() - M.START_ROUND + 1
	if over <= 0 then
		return 1
	end
	return math.min(M.MAX_MULT, 1 + M.STEP * over)
end

-- One side finished its turn. Returns the health every fighter loses now (0 almost always)
function M.on_turn_end()
	if not state then
		return 0
	end
	state.turns = state.turns + 1
	local over = M.rounds() - M.DRAIN_ROUND + 1
	if state.turns % 2 ~= 0 or over <= 0 then
		return 0
	end
	return M.DRAIN * over
end

-- Takes `amount` from every fighter (not from objects like the depot). When that would empty both
-- sides, the side with more health keeps its strongest fighter at 1 HP. Returns the losses
-- { { potato, amount } } for the caller to show.
function M.drain(potatoes, amount)
	local total, best, survivors = {}, {}, false
	for _, p in ipairs(potatoes) do
		if p.is_alive and not p.is_depot then
			total[p.team] = (total[p.team] or 0) + p.hp
			if not best[p.team] or p.hp > best[p.team].hp then
				best[p.team] = p
			end
			survivors = survivors or p.hp > amount
		end
	end
	if not (best[1] and best[2]) then
		return {} -- the battle is already decided
	end
	local spared = nil
	if not survivors then
		-- teams are 1 (the player, who wins a tie) and 2
		local richer = ((total[2] or 0) > (total[1] or 0)) and 2 or 1
		spared = best[richer]
	end
	local losses = {}
	for _, p in ipairs(potatoes) do
		if p.is_alive and not p.is_depot then
			local lost = math.min(p.hp - (p == spared and 1 or 0), amount)
			if lost > 0 then
				p.hp = p.hp - lost
				if p.hp <= 0 then
					p.is_alive = false
					p.is_dying = true
				end
				losses[#losses + 1] = { potato = p, amount = lost }
			end
		end
	end
	return losses
end

-- A per-shot view of a weapon with the overtime damage
function M.tune_weapon(weapon)
	local mult = M.damage_mult()
	if mult == 1 then
		return weapon
	end
	local view = {}
	for _, key in ipairs({ "max_damage", "napalm_dps", "pepper_dps" }) do
		if weapon[key] then
			view[key] = math.floor(weapon[key] * mult + 0.5)
		end
	end
	return setmetatable(view, { __index = weapon })
end

-- A revived player gets two calm rounds instead of walking into the worst of it
function M.after_revive()
	if state then
		state.turns = math.min(state.turns, (M.START_ROUND - 2) * 2)
	end
end

-- Banner texts when a stage begins, handed out once each: { title, sub }
function M.take_announcement()
	if not state then
		return nil
	end
	local text
	if M.rounds() >= M.DRAIN_ROUND and not state.seen_sudden then
		state.seen_sudden, state.seen_over, text = true, true, SUDDEN
	elseif M.damage_mult() > 1 and not state.seen_over then
		state.seen_over, text = true, OVER
	end
	return text and { title = i18n.pick(text.title), sub = i18n.pick(text.sub) }
end

-- Line under the turn banner while the damage is raised, nil otherwise
function M.note()
	local mult = M.damage_mult()
	if mult == 1 then
		return nil
	end
	return string.format(i18n.pick(NOTE), math.floor((mult - 1) * 100 + 0.5))
end

return M
