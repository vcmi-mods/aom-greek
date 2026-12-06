-- Vengeance for Patroclus (exclusive skill of the Greek commander Eudoros, Yu 2026-11-28): once per battle, after the first of your stacks is wiped out, at the start of the next round,
--   the whole army burns with the wrath of Achilles: attack +val and speed +1 until the end of the battle; if the Legend hero Achilles (aomGreAchilles) is on the field he gets another attack +achilles and one extra attack.
-- Written like the Aztec New Fire Ceremony (aomAztNewFire.lua): at battle start count your stacks already wiped out (excluding summons, clones and machines), compare at round start; once triggered it is recorded on the commander.
local Base = require("battleEvent/battleEvent")
local G = require("aom-greek:combat/aomGreLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local RAGE, SEEN = "AOM_GRE_RAGE", "AOM_GRE_RAGE_SEEN"
local function fallen(battle, side)
	return battle:getUnitsIf(function(u)
		return u:getSide() == side and u:isDead() and not u:isTurret() and not u:copy():isSummoned() and not u:isClone() and not u:hasBonuses({ type = "SIEGE_WEAPON" })
	end)
end

function Script:onBattleStart(server, battle, unit, other)
	if not unit:isAlive() then return end
	G.add(server, battle, unit, { type = SEEN, val = #fallen(battle, unit:getSide()) + 1, hidden = true, tag = "aomGreRageSeen" })
end

function Script:onRoundStart(server, battle, unit, other)
	if not unit:isAlive() or unit:hasBonuses({ type = RAGE }) then return end
	local side = unit:getSide()
	local dead = fallen(battle, side)
	if #dead + 1 <= unit:getBonusesValue({ type = SEEN }) then return end
	G.add(server, battle, unit, { type = RAGE, val = 1, hidden = true, tag = "aomGreRage" })
	local atk, targets, achilles = self.val or 2, {}, false
	for _, u in ipairs(battle:getUnitsIf(function(u) return u:isAlive() and not u:isGhost() and u:getSide() == side and not u:hasBonuses({ type = "SIEGE_WEAPON" }) and not u:isTurret() end)) do
		G.add(server, battle, u, { type = "PRIMARY_SKILL", subtype = "attack", val = atk, tag = "aomGreRageAtk" })
		G.add(server, battle, u, { type = "STACKS_SPEED", val = 1, tag = "aomGreRageSpd" })
		if u:getCreature():getJsonKey():find("aomGreAchilles", 1, true) then
			achilles = true
			G.add(server, battle, u, { type = "PRIMARY_SKILL", subtype = "attack", val = self.achilles or 4, tag = "aomGreRageAchilles" })
			G.add(server, battle, u, { type = "ADDITIONAL_ATTACK", val = 1, tag = "aomGreRageTwice" })
		end
		targets[#targets + 1] = { unit = u }
	end
	if G.real(server) and #targets > 0 then
		server:showBattleAnimation(battle, targets, G.FX.fire, "", 1.0, true)
		server:refreshBattleUnits(battle)
		server:appendLog(battle, { append = { "core.bonus." .. RAGE .. ".description." .. (achilles and "2" or "1") }, replaceStrings = { dead[#dead]:getCreature():getNameTextID(2) }, replaceNumbers = { atk } })
	end
end

return Script
