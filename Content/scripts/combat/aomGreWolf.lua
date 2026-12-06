-- Lycaon's bloodlust (Lycaon wolves): val% of the health of humanoid units killed by this blow rises as Lycaon wolves on your side (summoned, gone after the battle; merged into the summoned stack on the field).
local Base = require("battleEvent/battleEvent")
local G = require("aom-greek:combat/aomGreLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local WOLF = "aom-greek:aomGreLykaon"
function Script:onAfterAttack(server, battle, unit, other, payload)
	if not payload or not payload.targets then return end
	local gain = 0
	for _, t in ipairs(payload.targets) do
		local v = t.unit
		if v and battle:isHostile(unit, v) and (t.killed or 0) > 0 and G.human(battle, v) and not v:copy():isSummoned() then
			gain = gain + t.killed * v:getMaxHealth() * (self.val or 15) / 100
		end
	end
	if gain > 0 then
		local cur = unit:getBonusesValue({ type = "AOM_GRE_WOLFHP" })
		G.drop(server, battle, unit, "AOM_GRE_WOLFHP")
		G.add(server, battle, unit, { type = "AOM_GRE_WOLFHP", val = math.floor(cur + gain), hidden = true })
	end
end
function Script:onActionFinished(server, battle, unit, actor)
	local have = unit:getBonusesValue({ type = "AOM_GRE_WOLFHP" })
	if have <= 0 or not unit:isAlive() then return end
	local c = LIBRARY:getCreatureByName(WOLF)
	if c == nil then return end
	local n = math.floor(have / c:getMaxHealth())
	if n < 1 then return end
	G.drop(server, battle, unit, "AOM_GRE_WOLFHP")
	if have - n * c:getMaxHealth() > 0 then G.add(server, battle, unit, { type = "AOM_GRE_WOLFHP", val = have - n * c:getMaxHealth(), hidden = true }) end
	local side = unit:getSide()
	local old = battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() == side and u:getCreature():getJsonKey() == WOLF and u:copy():isSummoned() end)
	local pos, count = nil, n
	if #old > 0 then pos, count = old[1]:getPosition(), n + old[1]:getCount(); server:removeUnit(battle, old[1])
	else pos = battle:getAvailableHex(c, side); if not pos or not pos:isValid() then return end end
	server:addUnit(battle, { count = count, type = c, side = side, position = pos, summoned = true })
	local u = battle:getUnitByPos(pos, true)
	if u then G.anim(server, battle, { u }, G.FX.wolf, true) end
	server:refreshBattleUnits(battle)
	G.log(server, battle, 12, { G.name(unit), c:getNameTextID(n) }, { n })
end
return Script
