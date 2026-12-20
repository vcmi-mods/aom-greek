-- Per-round settlement of the god-power sites placed by Greek god powers (Lure Glyph, Thunderstorm, Hearth Feast) (see spells/aomGreSite.lua; rewritten from the Aztec aomAztSite).
-- Each site is settled once only, by the lowest-id unit carrying it:
--   lure    Lure Glyph: each non-flying enemy within radius hexes is pulled 1 hex closer (double-wide units, machines and arrow towers do not move) and cannot retaliate this round
--   storm   Thunderstorm: enemies within radius hexes are struck by hits bolts, each on a random stack; in rounds 1, 2, 3 each bolt deals val x 1 / 1.5 / 2
--   hearth  Hearth Feast: each friendly stack within radius hexes recovers val health; of the enemy stack with the lowest total health within radius (except level 7, commanders, hero units, machines),
--           the part with total health up to val x 2 defects to your side (a new summoned stack that leaves after the battle)
-- Pull, bolts and defection all check immunities first (Az.immune: spell, school, negative effects, level; pull and defection also check mind immunity).
-- Remaining rounds are stored in addInfo.left, decreased after each settlement and removed at 0; stage records how many rounds have been settled (the Thunderstorm grows stronger).
local Base = require("battleEvent/battleEvent")
local Az = require("spells/aomGreCommon")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local LOG = "core.bonus.AOM_GRE_SITE.description."
local function myTag(unit, x, y)
	local found = nil
	unit:getBonuses({ type = "BATTLE_EVENT_TRIGGER" }):filter(function(b)
		local s = b:getStacking() or ""
		if s:match("@" .. x .. "," .. y .. "$") then found = s end
		return false
	end)
	return found
end
local function siteHex(battle, x, y)
	for _, o in ipairs(battle:getAllObstacles()) do
		local p = o:getPosition()
		if p:getX() == x and p:getY() == y then return p end
	end
	return nil
end
local function enemiesNear(battle, side, x, y, r)
	return battle:getUnitsIf(function(u) return u:isAlive() and not u:isGhost() and u:getSide() ~= side and not u:isTurret() and not u:isInvincible() and Az.unitDistance(u, x, y) <= r end)
end
local function hit(server, battle, u, val)
	local hp = math.min(val, u:getAvailableHealth())
	if hp <= 0 then return 0, 0 end
	local dealt, killed = server:damageUnit(battle, u, hp)      -- 2026-12-13 (QA14): return the actual damage from damageUnit
	return dealt or hp, killed or 0
end
local function name(u) return u:getCreature():getNameTextID(u:getCount()) end

function Script:onRoundStart(server, battle, unit, other)
	if not unit:isAlive() then return end
	local x, y, kind = self.x, self.y, self.kind
	local tag = myTag(unit, x, y)
	if tag == nil then return end
	local side = unit:getSide()
	for _, u in ipairs(battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() == side and u:unitID() < unit:unitID() end)) do
		if myTag(u, x, y) == tag then return end      -- not the leader
	end
	local val, r, anim, real = self.val or 0, self.radius or 2, self.animation or "", Az.real(server)
	local stage = (self.stage or 0) + 1
	if kind == "lure" then
		local arr, pulled = battle:getAllPossibleHexes(), {}
		for _, u in ipairs(enemiesNear(battle, side, x, y, r)) do
			local d0 = Az.unitDistance(u, x, y)
			if d0 > 1 and not Az.immune(u, "aomGreLure", "water", 2, true, true) and not u:hasBonuses({ type = "FLYING" }) and not u:hasBonuses({ type = "SIEGE_WEAPON" }) and not u:getCreature():isDoubleWide() then
				local p, best, bd = u:getPosition(), nil, d0
				for i = 1, arr:size() do
					local h = arr:at(i)
					if h:isAvailable() and Az.distance(h:getX(), h:getY(), p:getX(), p:getY()) == 1 and battle:getUnitByPos(h, true) == nil and battle:isAccessibleForUnit(u, h) then
						local d = Az.distance(h:getX(), h:getY(), x, y)
						if d < bd then best, bd = h, d end
					end
				end
				if best then
					server:moveUnit(battle, u, best, true)
					server:addUnitBonus(battle, u, { type = "NO_RETALIATION", val = 0, duration = ENUM.BonusDuration.nTurns, turns = 1, hidden = true,
						sourceType = ENUM.BonusSource.other, valueType = ENUM.BonusValueType.baseNumber, stacking = "aomGreLurePull" }, false)
					pulled[#pulled + 1] = { unit = u }
				end
			end
		end
		if real and #pulled > 0 then
			if anim ~= "" then server:showBattleAnimation(battle, pulled, anim, "", 1.0, true) end
			server:refreshBattleUnits(battle)
			server:appendLog(battle, { append = { LOG .. "1" }, replaceNumbers = { #pulled } })
		end
	elseif kind == "storm" then
		local dmg = math.floor(val * (1 + 0.5 * math.min(stage - 1, 2)))
		for i = 1, (self.hits or 3) do
			local list = {}
			for _, v in ipairs(enemiesNear(battle, side, x, y, r)) do if not Az.immune(v, "aomGreStorm", "air", 5, false, false) then list[#list + 1] = v end end
			if #list == 0 then break end
			local u = list[server:rngInt(1, #list)]
			local nm = name(u)
			if real and anim ~= "" then server:showBattleAnimation(battle, { { unit = u } }, anim, "", 1.0, true) end
			local hp, killed = hit(server, battle, u, dmg)
			if real then server:appendLog(battle, { append = { LOG .. "2" }, replaceStrings = { nm }, replaceNumbers = { hp, killed } }) end
		end
	elseif kind == "hearth" then
		local fx = {}
		for _, u in ipairs(battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() == side and not u:isTurret() end)) do
			if Az.unitDistance(u, x, y) <= r and u:isLiving() and not u:hasBonuses({ type = "SIEGE_WEAPON" }) and u:getFirstHPleft() < u:getMaxHealth() then
				server:healUnit(battle, u, val, ENUM.HealLevel.heal, ENUM.HealPower.permanent); fx[#fx + 1] = { unit = u }
			end
		end
		if real and #fx > 0 then server:appendLog(battle, { append = { LOG .. "3" }, replaceNumbers = { #fx, val } }) end
		local best = nil
		for _, u in ipairs(enemiesNear(battle, side, x, y, r)) do
			if Az.passes("pig", u) and not Az.immune(u, "aomGreHearth", "fire", 4, true, true) and u:isLiving() and not u:isClone() and (best == nil or u:getAvailableHealth() < best:getAvailableHealth()) then best = u end
		end
		if best then
			local per = best:getMaxHealth()
			local n = math.min(best:getCount() - (best:getCount() > 1 and 0 or 0), math.floor(val * 2 / per))
			if n >= 1 then
				local c, nm = best:getCreature(), nil
				nm = c:getNameTextID(n)
				local hp = (n >= best:getCount()) and best:getAvailableHealth() or ((n - 1) * per + best:getFirstHPleft())
				server:damageUnit(battle, best, hp)
				local pos = battle:getAvailableHex(c, side, siteHex(battle, x, y))
				if pos and pos:isValid() then
					server:addUnit(battle, { count = n, type = c, side = side, position = pos, summoned = true })
					local nu = battle:getUnitByPos(pos, true)
					if real and nu then fx[#fx + 1] = { unit = nu } end
				end
				if real then server:appendLog(battle, { append = { LOG .. "4" }, replaceStrings = { nm }, replaceNumbers = { n } }) end
			end
		end
		if real and #fx > 0 and anim ~= "" then server:showBattleAnimation(battle, fx, anim, "", 1.0, true) end
	end
	-- Rounds left minus one
	local left = (self.left or 1) - 1
	for _, u in ipairs(battle:getUnitsIf(function(u) return u:getSide() == side end)) do
		local mine = u:getBonuses({ type = "BATTLE_EVENT_TRIGGER" }):filter(function(b) return b:getStacking() == tag end)
		if mine:size() > 0 then
			server:removeUnitBonuses(battle, u, mine)
			if left > 0 and u:isAlive() then
				server:addUnitBonus(battle, u, { type = "BATTLE_EVENT_TRIGGER", subtype = "aom-greek:aomGreSite", val = val, duration = ENUM.BonusDuration.oneBattle, hidden = true,
					sourceType = ENUM.BonusSource.other, stacking = tag,
					addInfo = { kind = kind, x = x, y = y, radius = r, animation = anim, left = left, hits = self.hits or 1, stage = stage } }, true)
			end
		end
	end
	if real then server:refreshBattleUnits(battle) end
end

return Script
