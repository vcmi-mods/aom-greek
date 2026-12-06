-- Temple Prayer (racial skill 2): gathers "prayer" in battle, all spent when casting a Greek god power, each point makes the effect +8% (spells/aomGreCommon.prayBoost).
-- Setup: BATTLE_EVENT_TRIGGER in the skill (on the hero, inherited by the whole army); skill level read from hidden AOM_GRE_PRAY_LV 1-3:
--   +1 / +1 / +2 points per round, up to 3 / 4 / 5 points (+24% / 32% / 40%); Wisdom combo raises the cap by 1 (AOM_GRE_PRAY_WISDOM);
--   Mysticism combo starts the battle with 1 point (AOM_GRE_PRAY_MYST); Legends combo adds 1 point at battle start for each Legend hero on the field (AOM_GRE_LEGEND_PRAY).
-- Prayer is counted per side and stored on all scripted units of that side (visible AOM_GRE_PRAYER), so it is not lost when any of them dies; settled only once per round (SEEN / TICK as for favor).
local Base = require("battleEvent/battleEvent")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local PRAY, SEEN, TICK = "AOM_GRE_PRAYER", "AOM_GRE_PRAY_SEEN", "AOM_GRE_PRAY_TICK"
local function set(server, battle, u, t, v, hidden)
	local old = u:getBonuses({ type = t }); if old:size() > 0 then server:removeUnitBonuses(battle, u, old) end
	if v > 0 then server:addUnitBonus(battle, u, { type = t, val = v, hidden = hidden, sourceType = ENUM.BonusSource.other,
		valueType = ENUM.BonusValueType.baseNumber, duration = ENUM.BonusDuration.oneBattle }, false) end
end
local function side(battle, unit)
	local s = unit:getSide()
	return battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() == s and u:getBonusesValue({ type = SEEN }) > 0 end)
end
local function maxOf(us, t) local v = 0; for _, u in ipairs(us) do v = math.max(v, u:getBonusesValue({ type = t })) end; return v end
local function cap(unit) return 2 + unit:getBonusesValue({ type = "AOM_GRE_PRAY_LV" }) + unit:getBonusesValue({ type = "AOM_GRE_PRAY_WISDOM" }) end

function Script:onBattleStart(server, battle, unit)
	set(server, battle, unit, SEEN, 1, true)
	local s = unit:getSide()
	local start = unit:getBonusesValue({ type = "AOM_GRE_PRAY_MYST" })
	if unit:getBonusesValue({ type = "AOM_GRE_LEGEND_PRAY" }) > 0 then
		local seen, n = {}, 0
		for _, u in ipairs(battle:getUnitsIf(function(x) return x:isAlive() and x:getSide() == s and x:hasBonuses({ type = "AOM_GRE_HERO" }) end)) do
			local k = u:getCreature():getJsonKey(); if not seen[k] then seen[k] = true; n = n + 1 end
		end
		start = start + n
	end
	start = math.min(start, cap(unit))
	if start > 0 then set(server, battle, unit, PRAY, start, false) end
end
function Script:onRoundStart(server, battle, unit)
	if not unit:isAlive() then return end
	local seen = unit:getBonusesValue({ type = SEEN }) + 1
	set(server, battle, unit, SEEN, seen, true)
	local us = side(battle, unit)
	if maxOf(us, TICK) >= seen then return end
	local lv = unit:getBonusesValue({ type = "AOM_GRE_PRAY_LV" })
	local pts = math.min(cap(unit), maxOf(us, PRAY) + ((lv >= 3) and 2 or 1))
	for _, u in ipairs(us) do set(server, battle, u, TICK, seen, true); set(server, battle, u, PRAY, pts, false) end
end
return Script
