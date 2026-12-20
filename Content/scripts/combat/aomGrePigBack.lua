-- On the pig created by Swine Curse (attached by spells/aomGrePig.lua): remaining rounds decrease by one at the start of each round; at 0 it turns back into the original creature in proportion to the pig's remaining health (in place, or next to it if there is no room).
--   val = total health before the curse; addInfo: creature original creature, left remaining rounds.
local Base = require("battleEvent/battleEvent")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

function Script:onRoundStart(server, battle, unit)
	if not unit:isAlive() or unit:isGhost() then return end
	local left = (self.left or 1) - 1
	local old = unit:getBonuses({ type = "BATTLE_EVENT_TRIGGER" }):filter(function(b) return b:getStacking() == "aomGrePigBack" end)
	if left > 0 then
		server:removeUnitBonuses(battle, unit, old)
		server:addUnitBonus(battle, unit, { type = "BATTLE_EVENT_TRIGGER", subtype = "aom-greek:aomGrePigBack", val = self.val, duration = ENUM.BonusDuration.oneBattle, hidden = true,
			sourceType = ENUM.BonusSource.other, valueType = ENUM.BonusValueType.baseNumber, stacking = "aomGrePigBack", addInfo = { creature = self.creature, left = left } }, false)
		return
	end
	local c = LIBRARY:getCreatureByName(self.creature)
	if c == nil then return end
	local pigMax = unit:getMaxHealth() * unit:getBaseAmount()
	local hp = math.floor((self.val or 0) * unit:getAvailableHealth() / math.max(1, pigMax))
	local count = math.max(1, math.ceil(hp / math.max(1, c:getMaxHealth())))
	local side, pos = unit:getSide(), unit:getPosition()
	server:removeUnit(battle, unit)
	local p = pos
	if c:isDoubleWide() or not p:isValid() then p = battle:getAvailableHex(c, side, pos) end
	if p and p:isValid() then
		server:addUnit(battle, { count = count, type = c, side = side, position = p, summoned = false })
		local nu = battle:getUnitByPos(p, true)
		if nu then
			local lost = count * c:getMaxHealth() - hp
			if lost > 0 and lost < nu:getAvailableHealth() then server:damageUnit(battle, nu, lost) end
			server:showBattleAnimation(battle, { { unit = nu } }, "aom/gre/fx/spCurse.json", "", 1.0, true)
		end
	end
	server:refreshBattleUnits(battle)
	server:appendLog(battle, { append = { "core.bonus.AOM_GRE_PIG_BACK.description.2" }, replaceStrings = { c:getNameTextID(count) }, replaceNumbers = { count } })
end
return Script
