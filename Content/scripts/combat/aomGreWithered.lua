-- Stacks hit by Withering Tide (attached by spells/aomGreDamage.lua "wither"): cannot recover health for left rounds; addInfo drain: also lose drain% of health at the start of each round (the Blight of the grail spell).
-- The engine has many sources of healing (regeneration, healing spells, allies' healing abilities) that cannot be blocked one by one, so the health when withered is recorded (hidden AOM_GRE_WITHER_HP):
-- at the start of each round, when hit by a spell, before being attacked and after its own action, any health above the record is taken away again; if wounded below it, the record is lowered.
-- Remaining rounds decrease by one at round start and the effect is removed at 0 (the visible AOM_GRE_WITHERED shows the rounds left).
local Base = require("battleEvent/battleEvent")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local HP, MARK = "AOM_GRE_WITHER_HP", "AOM_GRE_WITHERED"
local function set(server, battle, u, t, v, hidden)
	local old = u:getBonuses({ type = t }); if old:size() > 0 then server:removeUnitBonuses(battle, u, old) end
	if v > 0 then
		server:addUnitBonus(battle, u, { type = t, val = v, hidden = hidden, sourceType = ENUM.BonusSource.other, valueType = ENUM.BonusValueType.baseNumber,
			duration = ENUM.BonusDuration.oneBattle }, false)
	end
end
local function clamp(server, battle, u)
	if not u:isAlive() or u:isGhost() then return end
	local keep, cur = u:getBonusesValue({ type = HP }), u:getAvailableHealth()
	if keep <= 0 then return end
	if cur > keep then server:damageUnit(battle, u, cur - keep); server:refreshBattleUnits(battle)
	elseif cur < keep then set(server, battle, u, HP, cur, true) end
end
function Script:onRoundStart(server, battle, unit)
	clamp(server, battle, unit)
	-- drain (S11 grail spell Wrath of the Gods, Demeter, Blight): at the start of each round first lose drain% of current total health, lowering the record with it
	if (self.drain or 0) > 0 and unit:isAlive() and not unit:isGhost() then
		local hp = math.max(1, math.floor(unit:getAvailableHealth() * self.drain / 100))
		if not server.describeChanges or server:describeChanges() then server:showBattleAnimation(battle, { { unit = unit } }, "aom/gre/fx/spWither.json", "", 1.0, true) end
		server:damageUnit(battle, unit, hp)
		if unit:isAlive() then set(server, battle, unit, HP, unit:getAvailableHealth(), true) end
		if not server.describeChanges or server:describeChanges() then server:refreshBattleUnits(battle) end
	end
	local left = (self.left or 1) - 1
	local mine = unit:getBonuses({ type = "BATTLE_EVENT_TRIGGER" }):filter(function(b) return b:getStacking() == "aomGreWithered" end)
	if mine:size() > 0 then server:removeUnitBonuses(battle, unit, mine) end
	if left > 0 and unit:isAlive() then
		server:addUnitBonus(battle, unit, { type = "BATTLE_EVENT_TRIGGER", subtype = "aom-greek:aomGreWithered", val = 1, hidden = true, stacking = "aomGreWithered",
			sourceType = ENUM.BonusSource.other, valueType = ENUM.BonusValueType.baseNumber, duration = ENUM.BonusDuration.oneBattle, addInfo = { left = left, drain = self.drain } }, false)
		set(server, battle, unit, MARK, left, false)
	else
		set(server, battle, unit, HP, 0, true); set(server, battle, unit, MARK, 0, false)
	end
end
function Script:onSpellHit(server, battle, unit) clamp(server, battle, unit) end
function Script:onBeforeAttacked(server, battle, unit) clamp(server, battle, unit) end
function Script:onActionFinished(server, battle, unit) clamp(server, battle, unit) end
return Script
