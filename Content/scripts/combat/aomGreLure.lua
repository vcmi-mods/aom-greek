-- Lure (three Siren forms): at the start of each round, pulls the nearest enemy ground stack within val hexes next to the Siren (except mind-immune, double-wide, mechanical, flying units and towers),
-- the pulled stack cannot retaliate this round.
local Base = require("battleEvent/battleEvent")
local G = require("aom-greek:combat/aomGreLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local function lurable(v)
	return not v:getCreature():isDoubleWide() and not v:hasBonuses({ type = "MIND_IMMUNITY" }) and not v:hasBonuses({ type = "MECHANICAL" })
		and not v:hasBonuses({ type = "FLYING" }) and not v:hasBonuses({ type = "SIEGE_WEAPON" }) and not v:isTurret()
end
function Script:onRoundStart(server, battle, unit)
	if not unit:isAlive() or unit:isGhost() or unit:hasBonuses({ type = "NOT_ACTIVE" }) then return end
	local cands = G.within(battle, unit, self.val or 4, function(v) return battle:isHostile(unit, v) and lurable(v) and G.dist(unit, v) > 1 end)
	table.sort(cands, function(a, b) return G.dist(unit, a) < G.dist(unit, b) end)
	local hexes = unit:getSurroundingHexes()
	for _, v in ipairs(cands) do
		for i = 1, hexes:size() do
			local h = hexes:at(i)
			if h:isValid() and h:isAvailable() and battle:getUnitByPos(h, true) == nil and battle:isAccessibleForUnit(v, h) then
				G.anim(server, battle, { v }, G.FX.lure, true)
				server:moveUnit(battle, v, h, true)
				G.add(server, battle, v, { type = "NO_RETALIATION", val = 0, turns = 1, hidden = true, tag = "aomGreLure" })
				G.add(server, battle, v, { type = "AOM_GRE_LURED", val = 1, turns = 1 })
				server:refreshBattleUnits(battle)
				G.log(server, battle, 4, { G.name(unit), G.name(v) })
				return
			end
		end
	end
end
return Script
