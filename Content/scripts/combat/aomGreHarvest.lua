--- Harvest Goddess (Demeter's hero specialty, placed on the hero and carried by the whole army): at the start of each round, every living stack recovers val% of the stack's maximum health (can resurrect: based on the number at battle start, so fallen troops come back too).
local Base = require("battleEvent/battleEvent")
local G = require("aom-greek:combat/aomGreLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

function Script:onRoundStart(server, battle, unit)
	if not unit:isAlive() or unit:isGhost() or not G.leader(battle, unit) then return end         -- S12: one unit settles for the whole side, one battle log line
	local list, healed, total = battle:getUnitsIf(function(u) return u:isAlive() and not u:isGhost() and not u:isTurret() and u:getSide() == unit:getSide() and u:isLiving() end), {}, 0
	for _, u in ipairs(list) do
		if u:getAvailableHealth() < u:getMaxHealth() * u:getBaseAmount() then
			local hp = math.floor(u:getMaxHealth() * u:getBaseAmount() * (self.val or 5) / 100)
			hp = math.min(hp, u:getMaxHealth() * u:getBaseAmount() - u:getAvailableHealth())
			if hp > 0 then
				local restored = server:healUnit(battle, u, hp, ENUM.HealLevel.resurrect, ENUM.HealPower.permanent) or 0      -- 2026-12-13 (QA14): use the amount actually restored by healUnit
				if restored > 0 then healed[#healed + 1] = u; total = total + restored end
			end
		end
	end
	if #healed == 0 then return end
	G.anim(server, battle, healed, G.FX.heal, true)
	if G.real(server) then server:refreshBattleUnits(battle) end      -- 2026-12-13 (QA14): no refresh during simulation
	G.log(server, battle, 23, {}, { #healed, total })
end
return Script
