-- Summon effects of Greek god powers: core summon with five additions (rewritten from the Aztec version)
--   "fromDead": cap percent  Underworld Invasion: total health of humanoid units of both sides that fell this battle (not summons or clones) x spell value% (up to the cap percent) / health of one summoned unit
--   "pool": ["creature", ...] each cast summons one of them at random (Great Hunt); otherwise "id" is summoned
--   "once": true summoned only once per battle (Nidhogg): cannot be cast again once we have summoned this creature (alive or dead)
--   "minCount": n summon at least n (Nidhogg: at least one, more with higher power)
--   "animation": animation  an entry animation played on the summoned stack (the original god power entry effect)
local Base = require("spells/summon")
local Sac = require("spells/aomGreCommon")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local G = nil
local function deadHumanHp(battle)
	if G == nil then G = require("aom-greek:combat/aomGreLib") end
	local hp = 0
	for _, u in ipairs(battle:getUnitsIf(function(u) return not u:isClone() and not u:copy():isSummoned() and not u:isTurret() end)) do
		if G.human(battle, u) then
			local lost = u:getBaseAmount() - (u:isAlive() and u:getCount() or 0)
			if lost > 0 then hp = hp + lost * u:getMaxHealth() end
		end
	end
	return hp
end
function Script:summonedCreatureAmount(mechanics)
	local n = self:rawAmount(mechanics)
	if self._boost and self._boost > 0 then n = math.floor(n * (100 + self._boost) / 100) end
	return n
end
function Script:rawAmount(mechanics)
	if self.fromDead then
		local pct = math.min(self.fromDead, mechanics:applySpecificSpellBonus(mechanics:getEffectValue()))
		local c = LIBRARY:getCreatureByName(self.id)
		return math.floor(deadHumanHp(mechanics:getBattle()) * pct / 100 / math.max(1, c:getMaxHealth()))
	end
	return math.max(self.minCount or 0, Base.summonedCreatureAmount(self, mechanics))
end

local function already(self, mechanics)
	local battle, side, key = mechanics:getBattle(), mechanics:getCasterSide(), LIBRARY:getCreatureByName(self.id):getJsonKey()
	return #battle:getUnitsIf(function(u) return u:getSide() == side and u:getCreature():getJsonKey() == key end) > 0
end

function Script:applicableGeneral(mechanics, problem)
	if (self.once and already(self, mechanics)) or (self.fromDead and self:summonedCreatureAmount(mechanics) < 1) then
		problem:addStandard(mechanics, ENUM.SpellCastProblem.noAppropriateTarget)
		return false
	end
	return Base.applicableGeneral(self, mechanics, problem)
end

local function appear(self, mechanics, server, id)
	if not self.animation or not server:describeChanges() then return end
	local battle, side = mechanics:getBattle(), mechanics:getCasterSide()
	local key = LIBRARY:getCreatureByName(id):getJsonKey()
	local list = {}
	for _, u in ipairs(battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() == side and u:getCreature():getJsonKey() == key end)) do
		table.insert(list, { unit = u })
	end
	if #list > 0 then server:showBattleAnimation(battle, list, self.animation, "", 1.0, true) server:refreshBattleUnits(battle) end
end

function Script:apply(mechanics, server, target)
	self._boost = Sac.prayBoost(mechanics, server)
	if self.pool and #self.pool > 0 then
		local default = self.id
		self.id = self.pool[server:rngInt(1, #self.pool)]
		if self.id ~= default then
			-- the hex the engine picked for the default creature may not fit another one (one-hex vs two-hex), so search again
			target = Base.transformTarget(self, mechanics, {}, {})
		end
		Base.apply(self, mechanics, server, target)
		appear(self, mechanics, server, self.id)
		self.id = default
		return
	end
	Base.apply(self, mechanics, server, target)
	appear(self, mechanics, server, self.id)
end

return Script
