-- Swarm Growth (skill of the Greek commander Eudoros after Spell Power upgrades, Yu 2026-11-28): at the start of each round, every stack of Ant Myrmidons on your side (summoned, creatures in the creature list)
--   grows by val% (at least 1), up to cap times the stack's size when first seen. Uses overheal (may exceed the starting count), only for this battle.
local Base = require("battleEvent/battleEvent")
local G = require("aom-greek:combat/aomGreLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local BASE = "AOM_GRE_SWARM_BASE"
local function isAnt(u, names)
	local k = u:getCreature():getJsonKey()
	for _, n in ipairs(names) do if k == n or k:sub(-#n) == n then return true end end
	return false
end

function Script:onRoundStart(server, battle, unit, other)
	if not unit:isAlive() or unit:isGhost() then return end
	local side, names = unit:getSide(), self.creature and { self.creature } or { "ck_greMyrmidon" }
	local grown = {}
	for _, u in ipairs(battle:getUnitsIf(function(x) return x:isAlive() and not x:isGhost() and x:getSide() == side and isAnt(x, names) end)) do
		local b = u:getBonusesValue({ type = BASE })
		if b <= 0 then
			b = u:getCount(); G.add(server, battle, u, { type = BASE, val = b, hidden = true, tag = "aomGreSwarmBase" })
		end
		local cap = b * (self.cap or 2)
		local add = math.min(math.max(1, math.floor(u:getCount() * (self.val or 10) / 100)), cap - u:getCount())
		if add > 0 then
			local _, raised = server:healUnit(battle, u, add * u:getMaxHealth(), ENUM.HealLevel.overheal, ENUM.HealPower.oneBattle)
			if (raised or 0) > 0 then grown[#grown + 1] = { unit = u, n = raised } end
		end
	end
	if G.real(server) and #grown > 0 then
		local us, total = {}, 0
		for _, g in ipairs(grown) do us[#us + 1] = { unit = g.unit }; total = total + g.n end
		server:showBattleAnimation(battle, us, G.FX.heal, "", 1.0, true)
		server:refreshBattleUnits(battle)
		server:appendLog(battle, { append = { "core.bonus." .. BASE .. ".description.1" }, replaceNumbers = { total } })
	end
end

return Script
