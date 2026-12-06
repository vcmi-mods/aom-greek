-- Battle effects of the three Greek relic sets. The trigger bonuses pass from the hero to the whole army; on each side only the stack with the lowest id runs them. addInfo.mode:
--   kylix     Kylix of Dionysus: at the start of the battle the most valuable own stack and the allies within two hexes put on Bronze: -35% damage taken for 3 rounds.
--   lyre      Lyre of Apollo: at the start of each round, harmful spell effects with only 1 round left on own stacks (judged by the spell itself, spells of other mods included) end early, i.e. duration -1.
--   sestos    Tower of Sestos: when a siege battle starts, own arrow towers deal double damage to myth units.
--   pandora   Pandora's Box: at the start of the battle a random enemy stack is hit by a random harmful spell (Slow, Weakness, Curse, Sorrow, Misfortune, Blind).
--   kerkopes  Skull of the Kerkopes: at the start of the battle val Kerkopes Monkeys are summoned.
--   cybele    Chariot of Cybele: at the start of the battle val Lions of Cybele are summoned (the lions rise again once).
local Base = require("battleEvent/battleEvent")
local G = require("aom-greek:combat/aomGreLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local P = "aom-greek:"
local function RL(server, battle, n, strs, nums) server:appendLog(battle, { append = { "core.bonus.AOM_GRE_RL_LOG.description." .. n }, replaceStrings = strs, replaceNumbers = nums }) end
local function mine(battle, side) return battle:getUnitsIf(function(u) return u:isAlive() and not u:isGhost() and not u:isTurret() and u:getSide() == side end) end
local function leader(battle, unit)
	local best = nil
	for _, u in ipairs(mine(battle, unit:getSide())) do if best == nil or u:unitID() < best:unitID() then best = u end end
	return best ~= nil and best:unitID() == unit:unitID()
end
local function value(u) return u:getCount() * u:getCreature():getAIValue() end
local function summon(server, battle, unit, id, n, line)
	local c = LIBRARY:getCreatureByName(P .. id)
	if c == nil or n < 1 then return end
	local pos = battle:getAvailableHex(c, unit:getSide(), unit:getPosition())
	if not pos or not pos:isValid() then return end
	server:addUnit(battle, { count = n, type = c, side = unit:getSide(), position = pos, summoned = true })
	server:refreshBattleUnits(battle)
	if G.real(server) then RL(server, battle, line, {}, { n }) end
end
local negCache = {}
local function negative(id)
	if negCache[id] == nil then
		local sp = LIBRARY:getSpellByName(id)
		if sp == nil and not string.find(id, ":", 1, true) then sp = LIBRARY:getSpellByName("core:" .. id) end
		negCache[id] = sp ~= nil and sp:isNegative() or false
	end
	return negCache[id]
end
local BAD = { "core:slow", "core:weakness", "core:curse", "core:sorrow", "core:misfortune", "core:blind" }

function Script:onBattleStart(server, battle, unit)
	local m = self.mode
	if m == "lyre" or not unit:isAlive() or unit:isTurret() or not leader(battle, unit) then return end
	if m == "kylix" then
		local best = nil
		for _, u in ipairs(mine(battle, unit:getSide())) do if best == nil or value(u) > value(best) then best = u end end
		if best == nil then return end
		local list = G.within(battle, best, 2, function(v) return v:getSide() == best:getSide() end); list[#list + 1] = best
		for _, u in ipairs(list) do G.add(server, battle, u, { type = "GENERAL_DAMAGE_REDUCTION", subtype = "damageTypeAll", val = 35, turns = 3, tag = "aomGreRlKylix" }) end
		server:refreshBattleUnits(battle)
		if G.real(server) then RL(server, battle, 1, { G.name(best) }, { #list }) end
	elseif m == "sestos" then
		if not battle:hasFortifications() or unit:getSide() ~= ENUM.BattleSide.defender then return end
		local n = 0
		for _, t in ipairs(battle:getUnitsIf(function(u) return u:isAlive() and u:isTurret() and u:getSide() == unit:getSide() end)) do
			for _, tr in ipairs({ "AOM_MYTH" }) do G.add(server, battle, t, { type = "HATES_TRAIT", subtype = tr, val = 100, tag = "aomGreRlSestos" .. tr }) end
			n = n + 1
		end
		server:refreshBattleUnits(battle)
		if n > 0 and G.real(server) then RL(server, battle, 2, {}, { n }) end
	elseif m == "pandora" then
		if not G.real(server) then return end
		local foes = battle:getUnitsIf(function(v) return G.foe(battle, unit, v) and not v:isTurret() end)
		if #foes == 0 then return end
		local v = foes[server:rngInt(1, #foes)]
		local sp = LIBRARY:getSpellByName(BAD[server:rngInt(1, #BAD)])
		if sp ~= nil then server:castSpell(battle, unit, sp, { v }, 0); RL(server, battle, 3, { G.name(v) }, {}) end
	elseif m == "kerkopes" then
		summon(server, battle, unit, "aomGreRlKerkopes", self.val or 8, 4)
	elseif m == "cybele" then
		summon(server, battle, unit, "aomGreRlCybeleLion", self.val or 2, 5)
	end
end

function Script:onRoundStart(server, battle, unit)
	if self.mode ~= "lyre" or not unit:isAlive() or unit:isTurret() or not leader(battle, unit) then return end
	local n = 0
	local ok = pcall(function()
	for _, u in ipairs(mine(battle, unit:getSide())) do
		local drop = u:getBonuses({}):filter(function(b)
			return b:getSource() == ENUM.BonusSource.spellEffect and b:getTurnsRemain() == 1 and negative(tostring(b:getSourceID()))
		end)
		if drop:size() > 0 then
			local ids = {}
			for i = 1, drop:size() do ids[tostring(drop:getBonus(i):getSourceID())] = true end
			local all = u:getBonuses({}):filter(function(b) return b:getSource() == ENUM.BonusSource.spellEffect and ids[tostring(b:getSourceID())] end)
			server:removeUnitBonuses(battle, u, all); n = n + 1
		end
	end
	end)
	if ok and n > 0 then server:refreshBattleUnits(battle); if G.real(server) then RL(server, battle, 6, {}, { n }) end end
end

return Script
