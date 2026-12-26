--- Shared code of the Greek Petrobolos swap (only loaded via require). Done as in h7-creatures' h7WarfareLib: the original machine becomes a ghost, a temporary stack is added in place, deaths are synchronized.
local G = require("aom-greek:combat/aomGreLib")
local M = {}
M.UNIT = "aom-greek:aomGrePetrobolosWM"
M.HELEPOLIS = "aom-greek:aomGreHelepolis"
M.ANIM = "aom/gre/fx/stPetroDeploy.json"         -- Greek myth unit birth glow (myth_unit_birth_greek_large)
M.HEX = { [0] = 120, [1] = 134 }                  -- 4th entry of gameConfig attacker/defenderWarMachines (catapult slot)
M.DELTA = { [3] = { hp = 866, def = 12 }, [4] = { hp = 1733, def = 24 }, [5] = { hp = 4333, def = 35 } }   -- as the H7 catapult slot
M.LINK = "aomGrePetroLink"; M.LEVEL = "aomGrePetroLevel"

local function hidden(d)
	d.hidden = true; d.duration = ENUM.BonusDuration.oneBattle; d.sourceType = ENUM.BonusSource.other
	d.valueType = d.valueType or ENUM.BonusValueType.additiveValue
	return d
end
local function add(server, battle, u, d) server:addUnitBonus(battle, u, hidden(d), true) end
local function has(u, t, sub)
	local ok, r = pcall(function() return u:hasBonuses({ type = t, subtype = sub }) end)
	return ok and r
end
local function mark(u, key)
	local ok, list = pcall(function() return u:getBonuses({ type = "AOM_GRE_PETRO" }):filter(function(b) return b:getStacking() == key end) end)
	if not ok or list == nil or list:size() == 0 then return nil end
	return list:getBonus(1):getVal()
end
M.mark = mark

function M.isCoreCatapult(u) local k = u:getCreature():getJsonKey(); return k == "core:catapult" or k == "catapult" end
function M.isWM(u) return u:getCreature():getJsonKey() == M.UNIT end

--- This side already has a Greek Petrobolos (battle setup fires for every unit, also for units added later)
function M.done(battle, side)
	return #battle:getUnitsIf(function(u) return u:getSide() == side and M.isWM(u) end) > 0
end

--- Ballistics level (CATAPULT_EXTRA_SHOTS, the hero's bonus is on the whole army); 0 if none
function M.ballistics(u)
	local ok, v = pcall(function() return u:getBonusesValue({ type = "CATAPULT_EXTRA_SHOTS" }) end)
	return ok and v or 0
end
function M.levelFor(u)
	local b = M.ballistics(u)
	if b <= 0 then return nil end
	local art = has(u, "MANUAL_CONTROL", "creature.ballista") or has(u, "MANUAL_CONTROL", "ballista")
	local aid = has(u, "MANUAL_CONTROL", "creature.firstAidTent") or has(u, "MANUAL_CONTROL", "firstAidTent")
	if art and aid then return 5 end
	return math.min(4, b + 1)
end

function M.heroAttack(u)
	return u:getBonusesValue({ type = "PRIMARY_SKILL", subtype = "attack", sourceType = ENUM.BonusSource.artifact })
		+ u:getBonusesValue({ type = "PRIMARY_SKILL", subtype = "attack", sourceType = ENUM.BonusSource.heroBaseSkill })
end

--- Number added to hero attack in the ballista formula: the side's ballista (value of ballistaDamage, 5 with HotA balance); without a ballista read the creature's own AOM_GRE_BALLISTA_K; otherwise 1
function M.ballistaK(battle, side, W)
	for _, u in ipairs(battle:getUnitsIf(function(x) return x:getSide() == side end)) do
		local ok, list = pcall(function() return u:getBonuses({ type = "BATTLE_EVENT_TRIGGER" }) end)
		if ok and list ~= nil then
			for i = 1, list:size() do
				local b = list:getBonus(i); local s = tostring(b:getSubtype())
				if s == "ballistaDamage" or s:sub(-14) == "ballistaDamage" then return b:getVal() end
			end
		end
	end
	local v = W and W:getBonusesValue({ type = "AOM_GRE_BALLISTA_K" }) or 0
	return v > 0 and v or 1
end

local function hexAt(battle, n)
	local x, y = n % 17, math.floor(n / 17)
	local arr = battle:getAllPossibleHexes()
	for i = 1, arr:size() do local h = arr:at(i); if h:getX() == x and h:getY() == y then return h end end
	return nil
end

local function spawn(server, battle, side, hex)
	local cr = LIBRARY:getCreatureByName(M.UNIT)
	if cr == nil then return nil end
	local info = { count = 1, type = cr, side = side, position = hex, summoned = true }
	if hex ~= nil and hex:isValid() then
		local ok, W = pcall(function() return server:addUnit(battle, info) end)
		if ok and W ~= nil then return W end
	end
	hex = battle:getAvailableHex(cr, side, hex)
	if hex == nil or not hex:isValid() then return nil end
	info.position = hex
	return server:addUnit(battle, info)
end

--- O = regular catapult (siege) or nil (field battle); returns the Greek Petrobolos
function M.deploy(server, battle, src, O, side, level)
	local atk = M.heroAttack(src)
	local hex = O and O:getPosition() or hexAt(battle, M.HEX[side == ENUM.BattleSide.attacker and 0 or 1] or M.HEX[0])
	if O then local st = O:copy(); st:setGhost(true); st:setHadMorale(true); server:changeUnit(battle, st, 0) end
	local W = spawn(server, battle, side, hex)
	if W == nil then
		if O then local st = O:copy(); st:setGhost(false); server:changeUnit(battle, st, 0) end
		return nil
	end
	if O then
		server:addUnitBonus(battle, O, { type = "LEVEL_SPELL_IMMUNITY", val = 5, addInfo = 1, hidden = true, duration = ENUM.BonusDuration.oneBattle,
			sourceType = ENUM.BonusSource.other, stacking = "aomGrePetroHidden", valueType = ENUM.BonusValueType.additiveValue }, false)
		-- 2026-12-25: SPELL_LIKE_ATTACK shooters such as the Titan pick targets by hex, ignoring the ghost marker and spell immunity; a hidden catapult that gets hit freezes the battle. Only invincibility makes them skip it
		server:addUnitBonus(battle, O, { type = "INVINCIBLE", val = 0, hidden = true, duration = ENUM.BonusDuration.oneBattle,
			sourceType = ENUM.BonusSource.other, stacking = "aomGrePetroHidden", valueType = ENUM.BonusValueType.additiveValue }, false)
		add(server, battle, W, { type = "AOM_GRE_PETRO", stacking = M.LINK, val = O:unitID() })
	end
	local d = M.DELTA[level]
	if d then
		add(server, battle, W, { type = "STACK_HEALTH", val = d.hp })
		add(server, battle, W, { type = "PRIMARY_SKILL", subtype = "defence", val = d.def })
	end
	-- Throw damage: 3-5 per unit x (hero attack + ballista factor), fixed with independentMax as for H7 machines
	local k = atk + M.ballistaK(battle, side, W)
	add(server, battle, W, { type = "CREATURE_DAMAGE", subtype = "creatureDamageMin", val = W:getMinDamage(true) * k, valueType = ENUM.BonusValueType.independentMax })
	add(server, battle, W, { type = "CREATURE_DAMAGE", subtype = "creatureDamageMax", val = W:getMaxDamage(true) * k, valueType = ENUM.BonusValueType.independentMax })
	add(server, battle, W, { type = "AOM_GRE_PETRO", stacking = M.LEVEL, val = level })
	server:addUnitBonus(battle, W, { type = "AOM_GRE_PETRO_LV", val = level, duration = ENUM.BonusDuration.oneBattle,
		sourceType = ENUM.BonusSource.other, valueType = ENUM.BonusValueType.additiveValue, stacking = "aomGrePetroShow" }, false)
	local lost = W:getMaxHealth() - W:getFirstHPleft()
	if lost > 0 then local st = W:copy(); st:heal(lost, ENUM.HealLevel.heal, ENUM.HealPower.permanent); server:changeUnit(battle, st, lost) end
	return W
end

function M.original(battle, W)
	local id = mark(W, M.LINK)
	if id == nil then return nil end
	return battle:getUnitsIf(function(x) return x:unitID() == id end)[1]
end
return M
