-- Damage over time of Greek god powers (fire, ice): attaches the battle script combat/aomGreSpellDot to the target,
-- which then takes damage at the start of each round, for as many rounds as the spell lasts ("turns" if fixed).
-- damage per round = the spell's damage to this stack (Spell Power x power + levelPower, with specialties, affinity and resistance) x "factor".
-- config: {"type": "aomGreDot", "factor": 0.5, "turns": 2, "school": "fire", "mass": "enemy" or omitted (by spell area), "filter": ...}
local Base = require("spells/unitEffect")
local Sac = require("spells/aomGreCommon")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

function Script:isValidTarget(mechanics, unit)
	if self.filter and not Sac.passes(self.filter, unit) then return false end
	return Base.isValidTarget(self, mechanics, unit)
end

function Script:transformTarget(mechanics, aimPoint, spellTarget)
	if self.mass then return Sac.massTarget(self, mechanics, self.mass) end
	return Base.transformTarget(self, mechanics, aimPoint, spellTarget)
end

function Script:applicableGeneral(mechanics, problem) return true end
function Script:applicableTarget(mechanics, problem, target) return true end

function Script:apply(mechanics, server, target)
	local battle = mechanics:getBattle()
	local spellKey = mechanics:getSpell():getJsonKey()
	local turns = (self.turns or mechanics:getEffectDuration()) + (Sac.favoured(self, mechanics) and 1 or 0)
	-- 2026-12-13 (QA14): settled at the start of each round; the engine counts the round down before triggering, so one tick would be lost; add 1 round so it ticks as many times as the description says
	turns = turns + 1
	for _, dest in ipairs(target) do
		local unit = dest.unit
		-- per-round damage computed for this stack (with specialty, affinity and resistance, like the spell's own damage)
		local per = unit and math.floor(mechanics:adjustEffectValue(unit) * (self.factor or 0.5)) or 0
		if unit and unit:isAlive() and per > 0 then
			-- the same spell lands on this stack again: remove the old one first (the engine updates a bonus of the same source in place without changing its value), keep the larger
			local old = unit:getBonuses({ type = "BATTLE_EVENT_TRIGGER" }):filter(function(b) return b:getStacking() == spellKey end)
			for i = 1, old:size() do per = math.max(per, old:getBonus(i):getVal()) end
			if old:size() > 0 then server:removeUnitBonuses(battle, unit, old) end
			server:addUnitBonus(battle, unit, {
				type = "BATTLE_EVENT_TRIGGER", subtype = "aomGreSpellDot", val = per,
				duration = ENUM.BonusDuration.nTurns, turns = turns,
				sourceType = ENUM.BonusSource.spellEffect, sourceID = spellKey, sourceSecondaryID = mechanics:getEffectLevel(), stacking = spellKey,
				addInfo = { school = self.school or "fire" }
			}, false)
		end
	end
end

return Script
