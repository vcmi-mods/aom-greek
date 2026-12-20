-- Wrath of the Gods (Greek grail spell, Yu 2026-11-28): the four patron gods appear in turn; each first plays their battlefield-wide animation ("screen"), then curses all enemies and plays their own animation ("anim"):
--   Zeus, Judgment: each stack takes Power x "perPower" lightning damage (air-immune ones are unharmed), defense -3;
--   Poseidon, Raging Sea: attack -3, speed -2; Hades, Dread: morale -3, luck -3;
--   Demeter, Blight: cannot recover health, loses 5% of health at the start of each round (combat/aomGreWithered.lua, drain).
--   The curses last "turns" rounds; can be cast once per battle (not again if any unit on your side carries AOM_GRE_WRATH).
--   "gods": four entries in order { key, screen, anim, damage (Zeus only), bonuses = {{type, subtype, val}}, wither (Demeter only), drain }.
local Base = require("spells/spellEffect")
local Sac = require("spells/aomGreCommon")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local SEEN = "AOM_GRE_WRATH"

function Script:applicableGeneral(mechanics, problem)
	local side = mechanics:getCasterSide()
	for _, u in ipairs(mechanics:getBattle():getUnitsIf(function(u) return u:getSide() == side end)) do
		if u:getBonusesValue({ type = SEEN }) > 0 then problem:addGeneric(mechanics) return false end
	end
	return true
end
function Script:applicableTarget(mechanics, problem, target) return true end

local function immuneAir(u)
	return u:hasBonuses({ type = "SPELL_SCHOOL_IMMUNITY", subtype = "spellSchool.air" }) or u:hasBonuses({ type = "SPELL_SCHOOL_IMMUNITY", subtype = "spellSchool.any" })
end
local function screenAt(server, battle, path)
	local arr = battle:getAllPossibleHexes()
	for i = 1, arr:size() do
		local h = arr:at(i)
		if h:getY() == 10 and h:getX() == 8 then server:showBattleAnimation(battle, { { hex = h } }, path, "", 1.0, false) return end      -- No deferred: the curses land after the animation plays
	end
end

function Script:apply(mechanics, server, target)
	local battle, side = mechanics:getBattle(), mechanics:getCasterSide()
	local real = Sac.real(server)
	local power = math.max(1, mechanics:getEffectPower())
	local turns = self.turns or 3
	local base = { sourceType = ENUM.BonusSource.other, valueType = ENUM.BonusValueType.baseNumber }
	for _, u in ipairs(battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() == side end)) do
		server:addUnitBonus(battle, u, { type = SEEN, val = 1, valueType = base.valueType, duration = ENUM.BonusDuration.oneBattle, sourceType = base.sourceType, hidden = true }, false)
	end
	local foes = function() return battle:getUnitsIf(function(u) return u:isAlive() and not u:isGhost() and u:getSide() ~= side and not u:isTurret() end) end
	for gi, g in ipairs(self.gods or {}) do
		if real and g.screen then screenAt(server, battle, g.screen) end
		local list, targets = foes(), {}
		for _, u in ipairs(list) do targets[#targets + 1] = { unit = u } end
		if real and g.anim and #targets > 0 then server:showBattleAnimation(battle, targets, g.anim, "", 1.0, true) end
		for _, u in ipairs(list) do
			for _, b in ipairs(g.bonuses or {}) do
				server:addUnitBonus(battle, u, { type = b.type, subtype = b.subtype, val = b.val, valueType = base.valueType, sourceType = base.sourceType,
					duration = ENUM.BonusDuration.nTurns, turns = turns, stacking = "aomGreWrath" .. g.key .. (b.subtype or b.type) }, false)
			end
			if g.wither then
				for _, t in ipairs({ "AOM_GRE_WITHER_HP", "AOM_GRE_WITHERED" }) do
					local old = u:getBonuses({ type = t }); if old:size() > 0 then server:removeUnitBonuses(battle, u, old) end
				end
				local old = u:getBonuses({ type = "BATTLE_EVENT_TRIGGER" }):filter(function(b) return b:getStacking() == "aomGreWithered" end)
				if old:size() > 0 then server:removeUnitBonuses(battle, u, old) end
				local d = { sourceType = base.sourceType, valueType = base.valueType, duration = ENUM.BonusDuration.oneBattle }
				server:addUnitBonus(battle, u, { type = "AOM_GRE_WITHER_HP", val = u:getAvailableHealth(), hidden = true, sourceType = d.sourceType, valueType = d.valueType, duration = d.duration }, false)
				server:addUnitBonus(battle, u, { type = "AOM_GRE_WITHERED", val = turns, sourceType = d.sourceType, valueType = d.valueType, duration = d.duration }, false)
				server:addUnitBonus(battle, u, { type = "BATTLE_EVENT_TRIGGER", subtype = "aom-greek:aomGreWithered", val = 1, hidden = true, stacking = "aomGreWithered",
					sourceType = d.sourceType, valueType = d.valueType, duration = d.duration, addInfo = { left = turns, drain = g.drain or 5 } }, false)
			end
		end
		local dmg = 0
		if g.damage then
			local per = mechanics:applySpecificSpellBonus(power * g.damage)
			for _, u in ipairs(list) do
				if u:isAlive() and not u:isInvincible() and not immuneAir(u) then
					local hp = math.min(per, u:getAvailableHealth())
					if hp > 0 then dmg = dmg + (server:damageUnit(battle, u, hp) or 0) end      -- 2026-12-13 (QA14): use the actual damage from damageUnit
				end
			end
		end
		if real then
			server:refreshBattleUnits(battle)
			server:appendLog(battle, { append = { "core.bonus." .. SEEN .. ".description." .. gi }, replaceNumbers = g.damage and { #list, dmg, turns } or { #list, turns } })
		end
	end
end

return Script
