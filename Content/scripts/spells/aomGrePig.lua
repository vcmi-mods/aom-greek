-- Swine Curse (Aphrodite's curse, S7): turns an enemy stack into the same number of pigs, turning back after "turns" rounds (one more with patron affinity).
--   Target: total health at most spell value x "hpCap" (Power x power + levelPower, including affinity); not level 7, commanders, Legend heroes or machines (aomGreCommon.passes "pig").
--   How: the original stack is removed and a stack of pigs (summoned) is placed in its spot; the pigs carry combat/aomGrePigBack, which records the original creature and total health and on expiry turns back in proportion to the pigs' remaining health.
--   Each pig has the health of the original creature (filled up with STACK_HEALTH), so damage to pigs is no longer magnified; the target checks immunities first (spell, school, negative effects, level).
--   If the pigs are killed the stack is dead; if the battle ends before they turn back, the stack is lost too (the original curse is permanent).
local Base = require("spells/spellEffect")
local Sac = require("spells/aomGreCommon")
local P = require("lib/kadAiProxy")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local PIG = "aom-greek:aomGrePig"
local function cap(self, mechanics) return mechanics:applySpecificSpellBonus(mechanics:getEffectValue()) * (self.hpCap or 1) * (100 + (self._boost or 0)) / 100 end
function Script:isValidTarget(mechanics, unit)
	return unit:isAlive() and Sac.passes("pig", unit) and unit:getSide() ~= mechanics:getCasterSide() and not Sac.immune(unit, "aomGrePig", "water", 4, true, false)
end
function Script:applicableGeneral(mechanics, problem) return true end
function Script:applicableTarget(mechanics, problem, target)
	for _, d in ipairs(target) do
		local u = d.unit or (d.hex and mechanics:getBattle():getUnitByPos(d.hex, true))
		if u and self:isValidTarget(mechanics, u) and u:getAvailableHealth() <= cap(self, mechanics) then return true end
	end
	problem:addStandard(mechanics, ENUM.SpellCastProblem.noAppropriateTarget)
	return false
end
function Script:apply(mechanics, server, target)
	local battle = mechanics:getBattle()
	self._boost = Sac.prayBoost(mechanics, server)
	for _, d in ipairs(target) do
		local u = d.unit or (d.hex and battle:getUnitByPos(d.hex, true))      -- AI target choice passes only the hex
		if u and u:isAlive() and self:isValidTarget(mechanics, u) and u:getAvailableHealth() <= cap(self, mechanics) then
			if P.trial(server) then P.damage(server, battle, u, u:getAvailableHealth() * 0.7) return end
			local key, count, total, side, pos, per = u:getCreature():getJsonKey(), u:getCount(), u:getAvailableHealth(), u:getSide(), u:getPosition(), u:getMaxHealth()
			local turns = (self.turns or 2) + (Sac.favoured(self, mechanics) and 1 or 0)
			local nm = u:getCreature():getNameTextID(count)
			server:removeUnit(battle, u)
			local pig = LIBRARY:getCreatureByName(PIG)
			local p = pos
			if p == nil or not p:isValid() then p = battle:getAvailableHex(pig, side, pos) end
			server:addUnit(battle, { count = count, type = pig, side = side, position = p, summoned = true })
			local nu = battle:getUnitByPos(p, true)
			if nu then
				local extra = per - nu:getMaxHealth()
				if extra > 0 then
					server:addUnitBonus(battle, nu, { type = "STACK_HEALTH", val = extra, duration = ENUM.BonusDuration.oneBattle, hidden = true,
						sourceType = ENUM.BonusSource.other, valueType = ENUM.BonusValueType.baseNumber, stacking = "aomGrePigHealth" }, false)
					local missing = nu:getMaxHealth() * count - nu:getAvailableHealth()
					if missing > 0 then server:healUnit(battle, nu, missing, ENUM.HealLevel.heal, ENUM.HealPower.permanent) end
				end
				server:addUnitBonus(battle, nu, { type = "BATTLE_EVENT_TRIGGER", subtype = "aom-greek:aomGrePigBack", val = total, duration = ENUM.BonusDuration.oneBattle, hidden = true,
					sourceType = ENUM.BonusSource.other, valueType = ENUM.BonusValueType.baseNumber, stacking = "aomGrePigBack", addInfo = { creature = key, left = turns } }, false)
				server:addUnitBonus(battle, nu, { type = "AOM_GRE_PIG_BACK", val = turns, duration = ENUM.BonusDuration.oneBattle,
					sourceType = ENUM.BonusSource.other, valueType = ENUM.BonusValueType.baseNumber }, false)
				if self.animation then server:showBattleAnimation(battle, { { unit = nu } }, self.animation, "", 1.0, true) end
			end
			server:refreshBattleUnits(battle)
			server:appendLog(battle, { append = { "core.bonus.AOM_GRE_PIG_BACK.description.1" }, replaceStrings = { nm }, replaceNumbers = { turns } })
			return
		end
	end
end

--- Cursor and status bar text while choosing a target: engine default (checklist section 11, "hover while choosing a target")
--- Texts copy the engine defaults: on a unit "Cast X on Y" (core.genrltxt.27), when it cannot be cast "Select spell target" (23); on a hex "Cast X" (26); damage and healing estimates are appended as usual.
local HOVER_CURSOR = {
	["aom-greek:aomGrePig"] = { "aomGreCursorCurse", "creature" },
}
local baseDescribe = Script.describeTargetStep
function Script:describeTargetStep(mechanics, partialTarget, hoveredHex)
	local spell = mechanics:getSpell()
	local entry = HOVER_CURSOR[spell:getJsonKey()]
	if entry == nil or #partialTarget ~= 0 or hoveredHex == nil or not hoveredHex:isValid() or mechanics:isMassive() then
		if baseDescribe ~= nil then return baseDescribe(self, mechanics, partialTarget, hoveredHex) end
		return nil
	end
	local spellName = spell:getNameTextID()
	if entry[2] == "creature" then
		local battle = mechanics:getBattle()
		local unit = battle:getUnitByPos(hoveredHex, true) or battle:getUnitByPos(hoveredHex, false)
		local names = { spellName }
		if unit ~= nil then table.insert(names, unit:getCreature():getNameTextID(unit:getCount())) end
		return {
			cursor = entry[1],
			text = { append = { "core.genrltxt.27" }, replaceStrings = names },
			blockedText = { append = { "core.genrltxt.23" } },
			healthGainTextID = "vcmi.battleWindow.healValuePreview"
		}
	end
	return {
		cursor = entry[1],
		text = { append = { "core.genrltxt.26" }, replaceStrings = { spellName } },
		healthGainTextID = "vcmi.battleWindow.healValuePreview"
	}
end

return Script
