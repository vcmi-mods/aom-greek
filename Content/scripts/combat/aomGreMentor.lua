-- Mentor (Chiron, a shooter, so the range is 3 hexes): at the start of each round, heals each allied stack within 3 hexes by val% (max health of the first unit x count, no resurrection).
local Base = require("battleEvent/battleEvent")
local G = require("aom-greek:combat/aomGreLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

function Script:onRoundStart(server, battle, unit)
	if not unit:isAlive() or unit:isGhost() then return end
	local healed = {}
	for _, v in ipairs(G.within(battle, unit, 3, function(v) return G.ally(battle, unit, v) and v:isLiving() end)) do
		local hp = math.floor(v:getMaxHealth() * v:getCount() * (self.val or 10) / 100)
		if hp > 0 and (server:healUnit(battle, v, hp, ENUM.HealLevel.heal, ENUM.HealPower.permanent) or 0) > 0 then healed[#healed + 1] = v end      -- 2026-12-13 (QA14): stacks at full health do not count
	end
	if #healed > 0 then G.anim(server, battle, healed, G.FX.heal, true); if G.real(server) then server:refreshBattleUnits(battle) end; G.log(server, battle, 7, { G.name(unit) }, { #healed }) end
end
return Script
