-- Epic of Heroes (grand prize spell of the Greek banks "Trials of the Heroes", S10, Yu 2026-11-28): Greek-class heroes learn it once the trophies of all four lairs are offered at the Hero Shrine.
--   Casting: first plays a battlefield-wide animation ("screen", like the Aztec Gate of the Dead), then beside every Legend hero unit (AOM_GRE_HERO marker) on your side
--   summons a stack of the myth creature matching their legend ("pairs": hero unit -> creature, 16 all different). Summoned, gone after the battle.
--   Stack size = Power x "perPower" health converted; below one unit, 1 is given only if one unit's health is at most twice the budget. A Legend hero split into several stacks summons only once.
--   Can be cast once per battle (not again if any unit on your side carries AOM_GRE_EPIC); cannot be cast with no Legend hero unit on your side.
local Base = require("spells/spellEffect")
local Sac = require("spells/aomGreCommon")
local P = require("lib/kadAiProxy")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local SEEN = "AOM_GRE_EPIC"

local function key(u)
	local k = u:getCreature():getJsonKey()
	return (k:gsub("^.*:", ""))
end
local function heroes(battle, side)
	local out, seen = {}, {}
	for _, u in ipairs(battle:getUnitsIf(function(u) return u:isAlive() and not u:isGhost() and u:getSide() == side and u:hasBonuses({ type = "AOM_GRE_HERO" }) end)) do
		local k = key(u)
		if not seen[k] then seen[k] = true; out[#out + 1] = u end
	end
	return out
end
local function howMany(budget, c)
	local hp = math.max(1, c:getMaxHealth())
	local n = math.floor(budget / hp)
	if n < 1 and hp <= budget * 2 then n = 1 end
	return n
end

function Script:applicableGeneral(mechanics, problem)
	local battle, side = mechanics:getBattle(), mechanics:getCasterSide()
	for _, u in ipairs(battle:getUnitsIf(function(u) return u:getSide() == side end)) do
		if u:getBonusesValue({ type = SEEN }) > 0 then problem:addGeneric(mechanics) return false end
	end
	local pairs_ = self.pairs or {}
	for _, u in ipairs(heroes(battle, side)) do
		if pairs_[key(u)] then return true end
	end
	problem:addGeneric(mechanics)
	return false
end
function Script:applicableTarget(mechanics, problem, target) return true end

function Script:apply(mechanics, server, target)
	local battle, side = mechanics:getBattle(), mechanics:getCasterSide()
	local real = Sac.real(server)
	local power = math.max(1, mechanics:getEffectPower())
	local budget = mechanics:applySpecificSpellBonus(power * (self.perPower or 10))
	-- AI simulation: summons have no value on the hypothetical battlefield, so a proxy "take equivalent health from the enemy's most valuable stack" is used instead (kadAiProxy, at 60%)
	if P.trial(server) then
		local value = 0
		for _, hu in ipairs(heroes(battle, side)) do
			local cid = (self.pairs or {})[key(hu)]
			local c = cid and LIBRARY:getCreatureByName(cid)
			if c then value = value + howMany(budget, c) * math.max(1, c:getAIValue()) end
		end
		local best, bv = nil, 0
		for _, e in ipairs(battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() ~= side and not u:isTurret() end)) do
			local v = P.value(e) * e:getCount()
			if v > bv then best, bv = e, v end
		end
		if best then P.damage(server, battle, best, P.hpOf(value * 0.6, best)) end
		return
	end
	-- Marker: once per battle
	for _, u in ipairs(battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() == side end)) do
		server:addUnitBonus(battle, u, { type = SEEN, val = 1, valueType = ENUM.BonusValueType.baseNumber, duration = ENUM.BonusDuration.oneBattle,
			sourceType = ENUM.BonusSource.other, hidden = true }, false)
	end
	-- Battlefield-wide animation: 8th hex of the bottom row (y = 10) (full-field image 820x1012, battlefield at top left); no deferred, creatures appear after it plays
	if real and self.screen then
		local arr = battle:getAllPossibleHexes()
		for i = 1, arr:size() do
			local h = arr:at(i)
			if h:getY() == 10 and h:getX() == 8 then server:showBattleAnimation(battle, { { hex = h } }, self.screen, "", 1.0, false) break end
		end
	end
	local n = 0
	for _, hu in ipairs(heroes(battle, side)) do
		local cid = (self.pairs or {})[key(hu)]
		local c = cid and LIBRARY:getCreatureByName(cid)
		local count = c and howMany(budget, c) or 0
		if c and count >= 1 then
			local pos = battle:getAvailableHex(c, side, hu:getPosition())
			if pos and pos:isValid() then
				local heroName = hu:getCreature():getNameTextID(1)
				server:addUnit(battle, { count = count, type = c, side = side, position = pos, summoned = true })
				local nu = battle:getUnitByPos(pos, true)
				if nu then
					server:addUnitBonus(battle, nu, { type = SEEN, val = 1, valueType = ENUM.BonusValueType.baseNumber, duration = ENUM.BonusDuration.oneBattle,
						sourceType = ENUM.BonusSource.other, hidden = true }, false)
					if real and self.animation then server:showBattleAnimation(battle, { { unit = nu } }, self.animation, "", 1.0, true) end
					if real then
						server:appendLog(battle, { append = { "core.bonus." .. SEEN .. ".description.1" }, replaceStrings = { heroName, c:getNameTextID(count) }, replaceNumbers = { count } })
					end
					n = n + 1
				end
			end
		end
	end
	if real then server:refreshBattleUnits(battle) end
end

return Script
