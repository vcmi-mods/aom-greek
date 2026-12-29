-- Legends (racial skill 1): at battle start, for each different Legend hero (AOM_GRE_HERO) on your side, Legend heroes get attack and defense +1, up to +2 / +3 / +4.
-- Setup: BATTLE_EVENT_TRIGGER in the skill (on the hero, inherited by the whole army); skill level read from hidden AOM_GRE_LEGEND 1-3. The reduced veteran rank for enlisting is handled in town (S8).
local Base = require("battleEvent/battleEvent")
local G = require("aom-greek:combat/aomGreLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

function Script:onBattleStart(server, battle, unit)
	if unit:isGhost() or not unit:isAlive() or not unit:hasBonuses({ type = "AOM_GRE_HERO" }) then return end
	local s, seen, n = unit:getSide(), {}, 0
	for _, u in ipairs(battle:getUnitsIf(function(x) return x:isAlive() and not x:isGhost() and x:getSide() == s and x:hasBonuses({ type = "AOM_GRE_HERO" }) end)) do
		local k = u:getCreature():getJsonKey(); k = k:match("([^:]+)$") or k; k = k:match("^kad%a+_aom_greek_(.+)$") or k      -- kad copies count as the original (S14)
		if not seen[k] then seen[k] = true; n = n + 1 end
	end
	local v = math.min(n, 1 + unit:getBonusesValue({ type = "AOM_GRE_LEGEND" }))
	if v <= 0 then return end
	for _, ps in ipairs({ "attack", "defence" }) do
		server:addUnitBonus(battle, unit, { type = "PRIMARY_SKILL", subtype = ps, val = v, hidden = true, stacking = "aomGreLegend_" .. ps, sourceType = ENUM.BonusSource.other,
			valueType = ENUM.BonusValueType.additiveValue, duration = ENUM.BonusDuration.oneBattle }, false)
	end
	-- S12: the first Legend hero of the side writes one battle log line
	local first = nil
	for _, u in ipairs(battle:getUnitsIf(function(x) return x:isAlive() and not x:isGhost() and x:getSide() == s and x:hasBonuses({ type = "AOM_GRE_HERO" }) end)) do
		if first == nil or u:unitID() < first then first = u:unitID() end
	end
	if first == unit:unitID() then G.log(server, battle, 25, {}, { n, v }) end
end
return Script
