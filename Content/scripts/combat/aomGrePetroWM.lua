--- Abilities of the Greek Petrobolos (war machine version):
---   * Field battle: at battle start it becomes an auto-firing ranged machine (targets chosen like the ballista; can be controlled manually with Ballistics like the regular catapult), the boulder hits the target and enemies around it (not allies);
---     from level 4 flaming boulders: stacks hit burn for 2 rounds, taking 20% of the shot as fire damage each round; level 5 fires 2 shots per round.
---   * Siege: only attacks fortifications. "Defend" = automatic throw (the engine's automatic throw only knows the regular catapult, so this throws for it, with the hit chances of the regular catapult at each level);
---     level 5 shoots the walls once more per round; double siege engines: one more when the same side has a Helepolis (thrown automatically at the start of each round).
---   * Death: the hidden regular catapult dies with it.
local Base = require("battleEvent/battleEvent")
local G = require("aom-greek:combat/aomGreLib")
local P = require("aom-greek:combat/aomGrePetroLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local SHOTS = { [0] = 1, [1] = 1, [2] = 2, [3] = 2 }
local HIT = { [0] = { keep = 5, gate = 25, tower = 10, wall = 50 }, [1] = { keep = 7, gate = 60, tower = 15, wall = 60 },
	[2] = { keep = 7, gate = 60, tower = 15, wall = 60 }, [3] = { keep = 100, gate = 100, tower = 100, wall = 100 } }
local NORMAL = { [0] = 60, [1] = 50, [2] = 50, [3] = 0 }
local CRIT = { [0] = 30, [1] = 50, [2] = 50, [3] = 100 }
local PARTS = { keep = "keep", bottomTower = "tower", upperTower = "tower", gate = "gate", bottomWall = "wall", belowGate = "wall", overGate = "wall", upperWall = "wall" }

local function level(u) return P.mark(u, P.LEVEL) or 2 end

local function bombardWalls(server, battle, W, shots)
	local lv = math.max(0, math.min(3, P.ballistics(W)))
	local done = 0
	for _ = 1, shots do
		local parts = {}
		for name, kind in pairs(PARTS) do
			local p = ENUM.WallPart[name]
			if p ~= nil and battle:isWallPartAttackable(p) and (battle:getWallState(p) or 0) > 0 then parts[#parts + 1] = { p, kind } end
		end
		if #parts == 0 then return done end
		table.sort(parts, function(a, b) return a[1] < b[1] end)
		local pick = parts[server:rngInt(1, #parts)]
		if server:rngInt(1, 100) <= HIT[lv][pick[2]] then
			local r = server:rngInt(1, 100)
			local dmg = (r <= CRIT[lv]) and 2 or ((r <= CRIT[lv] + NORMAL[lv]) and 1 or 0)
			if dmg > 0 then server:catapultAttack(battle, W, pick[1], dmg) end
		end
		done = done + 1
	end
	return done
end

local function hidden(d)
	d.hidden = true; d.duration = ENUM.BonusDuration.oneBattle; d.sourceType = ENUM.BonusSource.other
	d.valueType = d.valueType or ENUM.BonusValueType.additiveValue; return d
end

function Script:onBattleStart(server, battle, unit)
	if unit:isGhost() or battle:getDefendedTown() ~= nil then return end
	-- Field battle: ranged war machine (auto-fire; can be controlled manually with Ballistics at the regular catapult's manual control chance)
	server:addUnitBonus(battle, unit, hidden({ type = "SHOOTER" }), true)
	server:addUnitBonus(battle, unit, hidden({ type = "CPU_CONTROLLED" }), true)
	if level(unit) >= 5 then server:addUnitBonus(battle, unit, hidden({ type = "ADDITIONAL_ATTACK", val = 1 }), true) end
end

function Script:onRoundStart(server, battle, unit)
	if unit:isGhost() or not unit:isAlive() or battle:getDefendedTown() == nil then return end
	local extra, combo = (level(unit) >= 5) and 1 or 0, 0
	local side = unit:getSide()
	if #battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() == side and u:getCreature():getJsonKey() == P.HELEPOLIS end) > 0 then combo = 1 end
	if extra + combo == 0 then return end
	local n = bombardWalls(server, battle, unit, extra + combo)
	if n > 0 then G.log(server, battle, 21, { G.name(unit) }, { n }) end
end

function Script:onDefend(server, battle, unit)
	if unit:isGhost() or not unit:isAlive() or battle:getDefendedTown() == nil then return end
	bombardWalls(server, battle, unit, SHOTS[math.max(0, math.min(3, P.ballistics(unit)))])
end

function Script:onAfterAttack(server, battle, unit, other, payload)
	if not payload or not payload.ranged or payload.isCounter then return end
	local main = payload.targets and payload.targets[1]
	if not main or not main.unit or (main.damage or 0) <= 0 then return end
	local dmg = main.damage
	local vs = G.within(battle, main.unit, 1, function(v) return battle:isHostile(unit, v) and not v:isInvincible() end)
	local total = 0
	if #vs > 0 then
		G.anim(server, battle, vs, G.FX.hit, true)
		local list = {}
		for _, v in ipairs(vs) do list[#list + 1] = { u = v, hp = dmg } end
		total = G.hurt(server, battle, list)
		if total > 0 then G.log(server, battle, 19, { G.name(unit) }, { #vs, total }) end      -- 2026-12-13 (QA14): no battle log line for 0 damage
	end
	if level(unit) >= 4 then
		local burn = math.max(1, math.floor(dmg * 20 / 100))
		local hit = { main.unit }
		for _, v in ipairs(vs) do hit[#hit + 1] = v end
		for _, v in ipairs(hit) do
			if v:isAlive() and not G.immune(v, "fire") then
				local old = v:getBonuses({ sourceID = "aomGreBurn" })
				if old:size() > 0 then server:removeUnitBonuses(battle, v, old) end
				server:addUnitBonus(battle, v, { type = "BATTLE_EVENT_TRIGGER", subtype = "aom-greek:aomGreBurn", val = burn, turns = 3, -- 2026-12-13 (QA14): the description says it burns for 2 rounds; the engine counts the round down before triggering, so it needs 3 to tick twice
					duration = ENUM.BonusDuration.nTurns, sourceType = ENUM.BonusSource.other, sourceID = "aomGreBurn", stacking = "aomGreBurn",
					valueType = ENUM.BonusValueType.additiveValue, icon = "aom/gre/abicons/sear.png" }, false)
			end
		end
		G.anim(server, battle, hit, G.FX.fire, true)
	end
	server:refreshBattleUnits(battle)
end

function Script:onDeath(server, battle, unit)
	if unit:isGhost() then return end
	local O = P.original(battle, unit)
	if O == nil or not O:isAlive() then return end
	local h = O:getAvailableHealth()
	local st = O:copy(); st:damage(h); server:changeUnit(battle, st, -h)
end
return Script
