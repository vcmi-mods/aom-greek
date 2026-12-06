-- Underworld rebirth (Shades of Hades): while the side has Shades on the field, when a humanoid unit of that side is killed, val% of the health lost is stored as "shade essence";
-- at the end of the action one Shade is summoned for every full Shade's health (merged into the summoned stack on the field, or a new summoned stack; summoned, gone after the battle).
-- Setup: the Shades carry a BATTLE_EVENT_TRIGGER spread to the whole field with BATTLE_WIDE; the script checks whether the side of the dead unit has Shades.
-- hades = true (Hades' "Lord of the Underworld", on the hero and carried by the whole army): rises as Shades even with no Shades on the field; when there are Shades the Shades' entry handles it, not counted twice.
local Base = require("battleEvent/battleEvent")
local G = require("aom-greek:combat/aomGreLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local STORE = "AOM_GRE_SOULS"
local SHADE = "aom-greek:aomGreShade"
local function shadesOf(battle, side)
	return battle:getUnitsIf(function(u) return u:isAlive() and not u:isGhost() and u:getSide() == side and u:getCreature():getJsonKey() == SHADE end)
end
local function sideUnits(battle, side) return battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() == side and not u:isTurret() end) end
local function stored(us) local v = 0; for _, u in ipairs(us) do v = math.max(v, u:getBonusesValue({ type = STORE })) end; return v end
local function store(server, battle, us, val)
	for _, u in ipairs(us) do G.drop(server, battle, u, STORE); if val > 0 then G.add(server, battle, u, { type = STORE, val = val, hidden = true }) end end
end
function Script:onAfterAttacked(server, battle, unit, attacker, payload)
	local e = self:ownEntry(unit, payload)
	if e == nil or (e.killed or 0) <= 0 or unit:isClone() or unit:copy():isSummoned() then return end
	if unit:getCreature():getJsonKey() == SHADE or not G.human(battle, unit) then return end
	local side = unit:getSide()
	local has = #shadesOf(battle, side) > 0
	if has == (self.hades == true) then return end
	local us = sideUnits(battle, side)
	if #us == 0 then return end
	local gain = math.floor(e.killed * unit:getMaxHealth() * (self.val or 20) / 100)
	if gain > 0 then store(server, battle, us, stored(us) + gain) end
end
function Script:onActionFinished(server, battle, unit, actor)
	local side = unit:getSide()
	local us = sideUnits(battle, side)
	local have = stored(us)
	if have <= 0 then return end
	local c = LIBRARY:getCreatureByName(SHADE)
	if c == nil then return end
	local n = math.floor(have / c:getMaxHealth())
	if n < 1 then return end
	store(server, battle, us, have - n * c:getMaxHealth())
	local old = battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() == side and u:getCreature():getJsonKey() == SHADE and u:copy():isSummoned() end)
	local pos, count = nil, n
	if #old > 0 then pos, count = old[1]:getPosition(), n + old[1]:getCount(); server:removeUnit(battle, old[1])
	else pos = battle:getAvailableHex(c, side); if not pos or not pos:isValid() then return end end
	server:addUnit(battle, { count = count, type = c, side = side, position = pos, summoned = true })
	local u = battle:getUnitByPos(pos, true)
	if u then G.anim(server, battle, { u }, G.FX.shade, true) end
	server:refreshBattleUnits(battle)
	G.log(server, battle, 11, { c:getNameTextID(n) }, { n })
end
return Script
