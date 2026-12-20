--- Favor (Greek version, rewritten from Norse aomNorFavor.lua; Yu 2026-11-27: the 8 minor gods carry Favor).
--- Set up as a BATTLE_EVENT_TRIGGER in the hero specialty (inherited by the whole army), addInfo:
---   creatures  specialty creatures (identifiers of each form of this line); patron patron god (minor god boons); god main god of the hero class (main god powers).
--- val = favor points added at the start of each round. Greek favor comes from temple prayer (in the original game villagers pray at the temple): a fixed amount each round, whether or not they fought.
--- Favor is counted per side and stored on all scripted units of that side (visible on the specialty creatures), so it is not lost when any of them dies.
--- Three boons (once each per battle, automatic, same for player and AI), thresholds 2, 3, 5 points (previously 2, 4, 7; the third was almost never reached):
---   tier 1  Divinity: specialty creatures ignore 15% of the target's Defense for 2 rounds
---   tier 2  minor blessing: by patron
---   tier 3  god power: by god
local Base = require("battleEvent/battleEvent")
local G = require("aom-greek:combat/aomGreLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local FAVOR, SEEN, TICK, TIER, DIVINE = "AOM_GRE_FAVOR", "AOM_GRE_FAVOR_SEEN", "AOM_GRE_FAVOR_TICK", "AOM_GRE_FAVOR_TIER", "AOM_GRE_DIVINITY"
local THRESHOLD = { 2, 3, 5 }
local NT = ENUM.BonusDuration.nTurns

local function setValue(server, battle, unit, t, value, hidden)
	G.drop(server, battle, unit, t)
	if value > 0 then G.add(server, battle, unit, { type = t, val = value, hidden = hidden }) end
end
local function shortKey(unit)
	local key = unit:getCreature():getJsonKey()
	key = key:match("([^:]+)$") or key
	return key:match("^kad%a+_aom_greek_(.+)$") or key        -- kad shrunk and demoted forms count as the original creature
end
function Script:isFavored(unit)
	local key = shortKey(unit)
	for _, id in ipairs(self.creatures or {}) do if id == key then return true end end
	return false
end
local function sideUnits(battle, unit)
	local side = unit:getSide()
	return battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() == side and u:getBonusesValue({ type = SEEN }) > 0 end)
end
local function sideMax(units, t)
	local best = 0
	for _, u in ipairs(units) do best = math.max(best, u:getBonusesValue({ type = t })) end
	return best
end
local function buff(server, battle, u, b)
	b.sourceType = ENUM.BonusSource.other
	b.valueType = b.valueType or ENUM.BonusValueType.additiveValue
	b.duration = b.duration or NT
	server:addUnitBonus(battle, u, b, false)
end
local function healPct(server, battle, list, pct)
	local healed = {}
	for _, u in ipairs(list) do
		if u:isLiving() and not u:hasBonuses({ type = "SIEGE_WEAPON" }) then
			local hp = math.floor(u:getMaxHealth() * u:getCount() * pct / 100)
			if hp > 0 and (server:healUnit(battle, u, hp, ENUM.HealLevel.heal, ENUM.HealPower.permanent) or 0) > 0 then healed[#healed + 1] = u end      -- 2026-12-13 (QA14): play the animation only if something was actually restored
		end
	end
	G.anim(server, battle, healed, G.FX.heal, true)
end

function Script:grant(server, battle, units, tier, favor)
	if #units == 0 then return end
	local favored = {}
	for _, u in ipairs(units) do if self:isFavored(u) then favored[#favored + 1] = u end end
	local wholeArmy = tier == 3
	-- Specialty creatures not on the field: boons that only affect them have no target, so they neither trigger nor write a log line (same as Norse, Yu 2026-11)
	if #favored == 0 and not wholeArmy then return end
	local side = units[1]:getSide()
	local function enemies() return battle:getUnitsIf(function(u) return u:isAlive() and not u:isGhost() and u:getSide() ~= side end) end
	if tier == 1 then
		for _, u in ipairs(favored) do
			buff(server, battle, u, { type = "ENEMY_DEFENCE_REDUCTION", val = 15, turns = 2, hidden = true })
			buff(server, battle, u, { type = DIVINE, val = 1, valueType = ENUM.BonusValueType.baseNumber, turns = 2 })
		end
		G.anim(server, battle, favored, G.FX.heal, true)
	elseif tier == 2 then
		local p = self.patron
		for _, u in ipairs(favored) do
			if p == "athena" then          -- Athena, Aegis: ranged damage taken -50% for 2 rounds
				buff(server, battle, u, { type = "GENERAL_DAMAGE_REDUCTION", subtype = "damageTypeRanged", val = 50, turns = 2, hidden = true })
			elseif p == "hera" then        -- Hera, Wrath of the Queen: damage +25% for 2 rounds
				buff(server, battle, u, { type = "PERCENTAGE_DAMAGE_BOOST", subtype = "damageTypeAll", val = 25, turns = 2, hidden = true })
			elseif p == "hermes" then      -- Hermes, Swift Feet: speed +3 for 2 rounds
				buff(server, battle, u, { type = "STACKS_SPEED", val = 3, turns = 2, hidden = true })
			elseif p == "aphrodite" then   -- Aphrodite, Grace of Love: attack and defense +4 for 2 rounds
				buff(server, battle, u, { type = "PRIMARY_SKILL", subtype = "attack", val = 4, turns = 2, hidden = true })
				buff(server, battle, u, { type = "PRIMARY_SKILL", subtype = "defence", val = 4, turns = 2, hidden = true })
			elseif p == "hephaestus" then  -- Hephaestus, Forge Armor: damage taken this round -50%
				buff(server, battle, u, { type = "GENERAL_DAMAGE_REDUCTION", subtype = "damageTypeAll", val = 50, turns = 1, hidden = true })
			elseif p == "ares" then        -- Ares, Courage of War: one extra attack this round
				buff(server, battle, u, { type = "ADDITIONAL_ATTACK", val = 1, turns = 1, hidden = true })
			elseif p == "artemis" then     -- Artemis, Moon Arrows: ranged damage +30% for 2 rounds
				buff(server, battle, u, { type = "PERCENTAGE_DAMAGE_BOOST", subtype = "damageTypeRanged", val = 30, turns = 2, hidden = true })
			elseif p == "pan" then         -- Pan, Wild Renewal: restores 30% of the stack's maximum health (no resurrection)
				local hp = math.floor(u:getMaxHealth() * u:getCount() * 30 / 100)
				if hp > 0 then server:healUnit(battle, u, hp, ENUM.HealLevel.heal, ENUM.HealPower.permanent) end
			else return end
		end
		G.anim(server, battle, favored, G.FX.heal, true)
	else
		local g = self.god
		if g == "zeus" then             -- Wrath of the Gods: all enemies defense -4 for 2 rounds
			for _, e in ipairs(enemies()) do buff(server, battle, e, { type = "PRIMARY_SKILL", subtype = "defence", val = -4, turns = 2 }) end
		elseif g == "poseidon" then     -- Raging Sea: all enemies attack -3 for 2 rounds
			for _, e in ipairs(enemies()) do buff(server, battle, e, { type = "PRIMARY_SKILL", subtype = "attack", val = -3, turns = 2 }) end
		elseif g == "hades" then        -- Dread of the Underworld: all enemies morale -2 for 2 rounds
			for _, e in ipairs(enemies()) do buff(server, battle, e, { type = "MORALE", val = -2, turns = 2 }) end
		elseif g == "demeter" then      -- Abundance: all our living units regain 30% health
			healPct(server, battle, units, 30)
		else return end
	end
	server:refreshBattleUnits(battle)
	local who = favored[1] or units[1]
	server:appendLog(battle, { append = { "core.bonus." .. FAVOR .. ".description." .. tier }, replaceStrings = { G.name(who) }, replaceNumbers = { favor } })
end

function Script:onBattleStart(server, battle, unit) setValue(server, battle, unit, SEEN, 1, true) end

function Script:onRoundStart(server, battle, unit)
	if not unit:isAlive() then return end
	local seen = unit:getBonusesValue({ type = SEEN }) + 1
	setValue(server, battle, unit, SEEN, seen, true)
	local units = sideUnits(battle, unit)
	if sideMax(units, TICK) >= seen then return end
	local side = unit:getSide()
	local pray = sideMax(battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() == side end), "AOM_GRE_FAVOR_PRAY")   -- reserved for commanders and buildings
	local favor = sideMax(units, FAVOR) + (self.val or 1) + pray
	local tier = sideMax(units, TIER)
	local reached = tier
	for i, need in ipairs(THRESHOLD) do if favor >= need then reached = math.max(reached, i) end end
	for _, u in ipairs(units) do
		setValue(server, battle, u, TICK, seen, true)
		setValue(server, battle, u, FAVOR, favor, not self:isFavored(u))
		setValue(server, battle, u, TIER, reached, true)
	end
	for t = tier + 1, reached do self:grant(server, battle, units, t, favor) end
end
return Script
