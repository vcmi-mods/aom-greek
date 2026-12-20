-- Displacing attack: after an active melee attack the single-hex main target is moved. addInfo.mode:
--   knock knockback (Minotaur): pushed back 1 hex (away from the attacker), cannot retaliate until its next action;
--   throw (Cyclops): val% chance to be thrown 3 hexes away, taking another 50% of this blow's damage on landing;
--   abduct (Harpy): val% chance to be carried 3 hexes away.
-- Double-wide units, towers, machines and invincible units are not moved.
local Base = require("battleEvent/battleEvent")
local G = require("aom-greek:combat/aomGreLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

function Script:onAfterAttack(server, battle, unit, other, payload)
	if not payload or payload.isCounter or (payload.attackIndex or 0) > 0 or payload.ranged then return end
	local t = payload.targets and payload.targets[1]
	local v = t and t.unit
	if not G.foe(battle, unit, v) or v:getCreature():isDoubleWide() or v:isTurret() or v:isInvincible() or v:hasBonuses({ type = "SIEGE_WEAPON" }) then return end
	local mode = self.mode or "knock"
	if mode ~= "knock" and server:rngInt(1, 100) > (self.val or 25) then return end
	local want = mode == "knock" and (G.dist(unit, v) + 1) or 3
	local arr, best = battle:getAllPossibleHexes(), {}
	for i = 1, arr:size() do
		local h = arr:at(i)
		if h:isAvailable() and battle:getUnitByPos(h, true) == nil and battle:isAccessibleForUnit(v, h) then
			local dv = G.hexDist(h, v:getPosition())
			local da = G.hexDist(h, unit:getPosition())
			if mode == "knock" then
				if dv == 1 and da >= want then best[#best + 1] = h end
			elseif da == want then best[#best + 1] = h end
		end
	end
	if #best == 0 then return end
	local h = best[server:rngInt(1, #best)]
	G.anim(server, battle, { v }, G.FX.hit, true)
	server:moveUnit(battle, v, h, true)
	local hurt, vName = 0, G.name(v)      -- 2026-12-13 (QA14): take the name before the landing damage (the count is 0 once the whole stack dies)
	if mode == "throw" and (t.damage or 0) > 0 and v:isAlive() then hurt = G.hurt(server, battle, { { u = v, hp = math.max(1, math.floor(t.damage / 2)) } }) end
	if mode == "knock" and v:isAlive() then G.add(server, battle, v, { type = "NO_RETALIATION", turns = 1, tag = "aomGreKnock", hidden = true }) end
	server:refreshBattleUnits(battle)
	G.log(server, battle, mode == "knock" and 13 or (mode == "throw" and 14 or 15), { G.name(unit), vName }, { hurt })
end
return Script
