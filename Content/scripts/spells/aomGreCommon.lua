-- Shared parts of the Greek god powers (S7, rewritten from the Aztec version).
--   Patron affinity: the casting hero's patron god (hidden AOM_GRE_GOD, inherited by the whole army: 1 Zeus 2 Poseidon 3 Hades 4 Demeter) is in the effect's "gods" list.
--     Damage, healing and summoning +25% come from the hero specialty's SPECIFIC_SPELL_DAMAGE; statuses lasting one more round come from here.
local M = {}

local function own(battle, side)
	return battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() == side end)
end
local function maxOf(units, t)
	local v = 0
	for _, u in ipairs(units) do v = math.max(v, u:getBonusesValue({ type = t })) end
	return v
end
M.own, M.maxOf = own, maxOf

function M.sideMax(battle, side, t) return maxOf(own(battle, side), t) end

function M.favoured(effect, mechanics)
	if not mechanics:getHeroCaster() or not effect.gods then return false end
	local g = maxOf(own(mechanics:getBattle(), mechanics:getCasterSide()), "AOM_GRE_GOD")
	for _, want in ipairs(effect.gods) do
		if want == g then return true end
	end
	return false
end

--- The Greeks have no "Lasting Sites": the hook is kept, sites stay no extra rounds
function M.relicLevel(battle, side) return 0 end
function M.relicExtra(battle, side, earth) return 0 end

local LIVING_NOT = { "NON_LIVING", "MECHANICAL", "UNDEAD", "SIEGE_WEAPON" }
function M.passes(filter, unit)
	if filter == nil then return not unit:hasBonuses({ type = "SIEGE_WEAPON" }) end
	if filter == "living" then
		for _, t in ipairs(LIVING_NOT) do if unit:hasBonuses({ type = t }) then return false end end
		return true
	elseif filter == "notFlying" then
		return not unit:hasBonuses({ type = "FLYING" }) and not unit:hasBonuses({ type = "SIEGE_WEAPON" })
	elseif filter == "notSeventh" then      -- S14: not on commanders either (Earth Monster and Butterfly Purge are nearly instant kills)
		return unit:creatureLevel() < 7 and not unit:hasBonuses({ type = "SIEGE_WEAPON" }) and not unit:isTurret() and not unit:isCommander()
	elseif filter == "turret" then      -- Pestilence: arrow towers in sieges
		return unit:isTurret()
	elseif filter == "human" then      -- Bronze: humanoid units and myth units (not machines); Swine Curse does not affect hero units
		return not unit:hasBonuses({ type = "SIEGE_WEAPON" }) and not unit:isTurret()
	elseif filter == "pig" then
		return unit:creatureLevel() < 7 and not unit:isCommander() and not unit:isTurret() and not unit:hasBonuses({ type = "SIEGE_WEAPON" })
			and not unit:hasBonuses({ type = "AOM_GRE_HERO" }) and not unit:hasBonuses({ type = "AOM_GRE_PIG_BACK" })
	elseif filter == "sleepable" then      -- S14: Coyote Lullaby (hypnosis-type control): not on mind-immune stacks, commanders or war machines
		return not unit:hasBonuses({ type = "MIND_IMMUNITY" }) and not unit:isCommander() and not unit:hasBonuses({ type = "SIEGE_WEAPON" }) and not unit:isTurret()
	end
	return true
end
function M.massTarget(effect, mechanics, which)
	local battle, side, out = mechanics:getBattle(), mechanics:getCasterSide(), {}
	for _, u in ipairs(battle:getUnitsIf(function(u)
		if not u:isAlive() then return false end
		if which == "own" and u:getSide() ~= side then return false end
		if which == "enemy" and u:getSide() == side then return false end
		return M.passes(effect.filter, u) and effect:isValidTarget(mechanics, u) and effect:isReceptive(mechanics, u)
	end)) do
		out[#out + 1] = { unit = u, hex = u:getPosition() }
	end
	return out
end

--- steps between two hexes (same algorithm as the engine's BattleHex::getDistance)
function M.distance(x1, y1, x2, y2)
	local a1, a2 = x1 + math.floor(y1 / 2), x2 + math.floor(y2 / 2)
	local dx, dy = a2 - a1, y2 - y1
	if (dx >= 0 and dy >= 0) or (dx < 0 and dy < 0) then return math.max(math.abs(dx), math.abs(dy)) end
	return math.abs(dx) + math.abs(dy)
end
function M.unitDistance(u, x, y)
	local p = u:getPosition()
	local best = M.distance(p:getX(), p:getY(), x, y)
	if u:getCreature():isDoubleWide() then
		local q = u:getSide() == ENUM.BattleSide.attacker and p:copyToWest() or p:copyToEast()
		if q:isValid() then best = math.min(best, M.distance(q:getX(), q:getY(), x, y)) end
	end
	return best
end
--- Temple Prayer (racial skill 2, hidden AOM_GRE_PRAYER gathered by combat/aomGrePray, counted per side): casting a Greek god power spends all prayer, each point making this effect +8%.
--- When one cast has several effects, the first effect spends the prayer and records the bonus in AOM_GRE_PRAY_LAST (stacking = spell identifier); later effects use that number.
--- Not spent during AI simulation. Returns the bonus percentage.
function M.prayBoost(mechanics, server)
	local battle, side = mechanics:getBattle(), mechanics:getCasterSide()
	if not mechanics:getHeroCaster() then return 0 end
	local units = own(battle, side)
	local key = mechanics:getSpell():getJsonKey()
	local pts = maxOf(units, "AOM_GRE_PRAYER")
	if pts <= 0 then
		local last = 0
		for _, u in ipairs(units) do
			u:getBonuses({ type = "AOM_GRE_PRAY_LAST" }):filter(function(b) if b:getStacking() == key then last = math.max(last, b:getVal()) end return false end)
		end
		return last
	end
	local boost = pts * 8
	if not M.real(server) then return boost end
	for _, u in ipairs(units) do
		for _, t in ipairs({ "AOM_GRE_PRAYER", "AOM_GRE_PRAY_LAST" }) do
			local old = u:getBonuses({ type = t }); if old:size() > 0 then server:removeUnitBonuses(battle, u, old) end
		end
		server:addUnitBonus(battle, u, { type = "AOM_GRE_PRAY_LAST", val = boost, hidden = true, stacking = key, sourceType = ENUM.BonusSource.other,
			valueType = ENUM.BonusValueType.baseNumber, duration = ENUM.BonusDuration.nTurns, turns = 1 }, false)     -- only reused within this round
	end
	server:appendLog(battle, { append = { "core.bonus.AOM_GRE_PRAYER.description.1" }, replaceStrings = { mechanics:getSpell():getNameTextID() }, replaceNumbers = { pts, boost } })
	return boost
end
function M.real(server) return not server.describeChanges or server:describeChanges() end
--- Effects not resolved by the engine's spell handling (sites, pigs) check the four immunities from the list (spell, school, negative effects, level); mind = control effects also check mind immunity
function M.immune(u, spell, school, level, negative, mind)
	if u:isInvincible() then return true end
	local function has(t, st) local ok, r = pcall(function() return u:hasBonuses({ type = t, subtype = st }) end) return ok and r end
	if has("SPELL_IMMUNITY", spell) or has("SPELL_IMMUNITY", "aom-greek:" .. spell) then return true end
	for _, st in ipairs({ "spellSchool." .. school, "spellSchool.any" }) do
		if has("SPELL_SCHOOL_IMMUNITY", st) then return true end
		if negative and has("NEGATIVE_EFFECTS_IMMUNITY", st) then return true end
	end
	if u:getBonusesValue({ type = "LEVEL_SPELL_IMMUNITY" }) >= level then return true end
	if mind and u:hasBonuses({ type = "MIND_IMMUNITY" }) then return true end
	return false
end
--- The hidden CHANGECHANCE_BOOST from Prediction (changechanceskill) (raise in percent 20/50/100, 0 if not installed) scales the chance proportionally, up to 100 (S14, like h6Lib.chance)
function M.boosted(unit, base)
	local ok, v = pcall(function() return unit:getBonusesValue({ type = "CHANGECHANCE_BOOST" }) end)
	if not ok or type(v) ~= "number" or v < 0 then v = 0 end
	return math.min(100, math.floor((base or 0) * (100 + v) / 100))
end

return M
