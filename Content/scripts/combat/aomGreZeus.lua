--- King of the Gods (Zeus' hero specialty, on the hero and carried by the whole army): at battle start, Legend hero units get attack +val and speed +1;
--- for each different Legend hero (AOM_GRE_HERO marker) on your side, the whole army gets another attack +1, up to +cap.
local Base = require("battleEvent/battleEvent")
local G = require("aom-greek:combat/aomGreLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

function Script:onBattleStart(server, battle, unit)
	if unit:isGhost() or not unit:isAlive() or unit:isTurret() then return end
	local side, seen, n = unit:getSide(), {}, 0
	for _, u in ipairs(battle:getUnitsIf(function(x) return x:isAlive() and not x:isGhost() and x:getSide() == side and x:hasBonuses({ type = "AOM_GRE_HERO" }) end)) do
		local k = u:getCreature():getJsonKey(); k = k:match("([^:]+)$") or k; k = k:match("^kad%a+_aom_greek_(.+)$") or k   -- kad copies count as the original (S14)
		if not seen[k] then seen[k] = true; n = n + 1 end
	end
	local atk = math.min(n, self.cap or 4)
	if unit:hasBonuses({ type = "AOM_GRE_HERO" }) then
		atk = atk + (self.val or 2)
		G.add(server, battle, unit, { type = "STACKS_SPEED", val = 1, hidden = true, tag = "aomGreZeus" })
	end
	if atk > 0 then G.add(server, battle, unit, { type = "PRIMARY_SKILL", subtype = "attack", val = atk, hidden = true, tag = "aomGreZeus" }) end
	if G.leader(battle, unit) and n > 0 then                         -- S12: one battle log line, glow on the Legend heroes
		local heroes = battle:getUnitsIf(function(x) return x:isAlive() and not x:isGhost() and x:getSide() == side and x:hasBonuses({ type = "AOM_GRE_HERO" }) end)
		G.anim(server, battle, heroes, G.FX.glow, true)
		G.log(server, battle, 24, {}, { n, math.min(n, self.cap or 4) })
	end
end
return Script
