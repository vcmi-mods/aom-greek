--- Greek shared library for S5 (only loaded via require("aom-greek:combat/aomGreLib"), not registered as a script).
local M = {}
M.FX = { fire = "aom/gre/fx/spFireHit.json", hit = "aom/gre/fx/stHit.json", stone = "aom/gre/fx/stStone.json", heal = "aom/gre/fx/stHeal.json",
	roar = "aom/gre/fx/spRoar.json", lure = "aom/gre/fx/spLure.json", head = "aom/gre/fx/stHead.json", shade = "aom/gre/fx/stShadeRise.json",
	wolf = "aom/gre/fx/stWolf.json", gold = "aom/gre/fx/stGold.json", burst = "aom/gre/fx/spBurst.json",
	tide = "aom/gre/fx/spStormHit.json", glow = "aom/gre/fx/spBronze.json", wither = "aom/gre/fx/spWither.json", tideL = "aom/gre/fx/fxTideL.json", tideR = "aom/gre/fx/fxTideR.json" }      -- tide: splash on each stack; tideL/R: battlefield-wide wave (left to right / right to left)
function M.real(server) return not server.describeChanges or server:describeChanges() end
function M.add(server, battle, u, b)
	b.valueType = b.valueType or ENUM.BonusValueType.baseNumber
	if b.tag then b.sourceID = b.tag; b.stacking = b.tag; b.tag = nil end
	b.sourceType = b.sourceType or ENUM.BonusSource.other
	if b.turns and not b.duration then b.duration = ENUM.BonusDuration.nTurns end
	b.duration = b.duration or ENUM.BonusDuration.oneBattle
	server:addUnitBonus(battle, u, b, false)
end
function M.drop(server, battle, u, t)
	local old = u:getBonuses({ type = t })
	if old:size() > 0 then server:removeUnitBonuses(battle, u, old) end
end
function M.foe(battle, a, v) return v ~= nil and v:isAlive() and not v:isGhost() and battle:isHostile(a, v) end
function M.ally(battle, a, v) return v ~= nil and v:isAlive() and not v:isGhost() and not battle:isHostile(a, v) and v:unitID() ~= a:unitID() end
--- Myth units: creatures with the AOM_MYTH marker (myth units of the four pantheons have it)
function M.myth(u) return u:hasBonuses({ type = "AOM_MYTH" }) end
--- Humanoid units: kad-mechanics' KAD_HUMANOID; without kad (no unit on the field has this marker) every non-myth unit counts
local KAD = nil      -- Does the bonus type KAD_HUMANOID exist (without kad-mechanics the engine does not know this name and a direct query raises an error)
function M.human(battle, u)
	if KAD == nil then KAD = pcall(function() return u:hasBonuses({ type = "KAD_HUMANOID" }) end) end
	if not KAD then return not M.myth(u) end
	if u:hasBonuses({ type = "KAD_HUMANOID" }) then return true end
	local any = battle:getUnitsIf(function(x) return x:hasBonuses({ type = "KAD_HUMANOID" }) end)
	return #any == 0 and not M.myth(u)
end
--- School immunity (spell school immunity, negative effect immunity, per school or all)
function M.immune(u, school)
	return u:hasBonuses({ type = "SPELL_SCHOOL_IMMUNITY", subtype = "spellSchool." .. school }) or u:hasBonuses({ type = "SPELL_SCHOOL_IMMUNITY", subtype = "spellSchool.any" })
		or u:hasBonuses({ type = "NEGATIVE_EFFECTS_IMMUNITY", subtype = "spellSchool." .. school }) or u:hasBonuses({ type = "NEGATIVE_EFFECTS_IMMUNITY", subtype = "spellSchool.any" })
end
--- Adjacent stacks (deduplicated)
function M.around(battle, u, pred)
	local hexes, out, seen = u:getSurroundingHexes(), {}, { [u:unitID()] = true }
	for i = 1, hexes:size() do
		local v = battle:getUnitByPos(hexes:at(i), true)
		if v and not seen[v:unitID()] and pred(v) then seen[v:unitID()] = true; out[#out + 1] = v end
	end
	return out
end
--- Hex distance (as engine BattleHex::getDistance); a stack uses the nearest of the hexes it occupies
function M.hexDist(a, b)
	local y1, y2 = a:getY(), b:getY()
	local x1, x2 = a:getX() + math.floor(y1 / 2), b:getX() + math.floor(y2 / 2)
	local dx, dy = x2 - x1, y2 - y1
	if (dx >= 0 and dy >= 0) or (dx < 0 and dy < 0) then return math.max(math.abs(dx), math.abs(dy)) end
	return math.abs(dx) + math.abs(dy)
end
function M.dist(u, v)
	local a, b, best = u:getHexes(), v:getHexes(), 99
	for i = 1, a:size() do for j = 1, b:size() do best = math.min(best, M.hexDist(a:at(i), b:at(j))) end end
	return best
end
--- within n hexes (excluding itself)
function M.within(battle, u, n, pred)
	return battle:getUnitsIf(function(v) return v:unitID() ~= u:unitID() and v:isAlive() and not v:isGhost() and not v:isTurret() and M.dist(u, v) <= n and pred(v) end)
end
function M.anim(server, battle, units, fx, deferred)
	if #units == 0 or not M.real(server) then return end
	local l = {}
	for _, v in ipairs(units) do l[#l + 1] = { unit = v } end
	server:showBattleAnimation(battle, l, fx, "", 1.0, deferred ~= false)
end
function M.hurt(server, battle, list)   -- list = { {u, hp} }, returns total damage
	local total = 0
	for _, h in ipairs(list) do
		local d = math.min(h.hp, h.u:getAvailableHealth())
		if d > 0 then total = total + (server:damageUnit(battle, h.u, d) or 0) end      -- 2026-12-13 (QA14): use the actual damage from damageUnit
	end
	return total
end
function M.log(server, battle, line, strs, nums)
	server:appendLog(battle, { append = { "core.bonus.AOM_GRE_LOG.description." .. line }, replaceStrings = strs or {}, replaceNumbers = nums or {} })
end
--- The "representative" of a side: the living stack with the lowest id (scripts carried by the whole army let only it write the log once)
function M.leader(battle, unit)
	local best = nil
	for _, x in ipairs(battle:getUnitsIf(function(x) return x:isAlive() and not x:isGhost() and not x:isTurret() and x:getSide() == unit:getSide() end)) do
		if best == nil or x:unitID() < best then best = x:unitID() end
	end
	return best == unit:unitID()
end
function M.name(u) return u:getCreature():getNameTextID(u:getCount()) end
--- Petrify (Perseus, Midas): loses its next action, cannot retaliate, takes half damage (like H3 petrification), one round
function M.petrify(server, battle, u)
	if u:hasBonuses({ type = "MIND_IMMUNITY" }) and false then return false end
	M.drop(server, battle, u, "AOM_GRE_STONE")
	local d = ENUM.BonusDuration.stackGetsTurn + ENUM.BonusDuration.nTurns
	M.add(server, battle, u, { type = "NOT_ACTIVE", val = 0, duration = d, turns = 2, hidden = true, tag = "aomGreStone" })
	M.add(server, battle, u, { type = "NO_RETALIATION", val = 0, duration = d, turns = 2, hidden = true, tag = "aomGreStone" })
	M.add(server, battle, u, { type = "GENERAL_DAMAGE_REDUCTION", subtype = "damageTypeAll", val = 50, duration = d, turns = 2, hidden = true, tag = "aomGreStone" })
	M.add(server, battle, u, { type = "AOM_GRE_STONE", val = 1, duration = d, turns = 2 })
	return true
end
return M
