--- Lord of the Seas (Poseidon's hero specialty, on the hero and carried by the whole army): at battle start a wave crashes into the enemy (once per side),
--- enemy ground stacks (not flying, not machines or towers) take val x hero level damage (water-immune ones are unharmed), and single-hex ones are pushed back 1 hex away from your side.
--- Hero level is read from the hidden marker AOM_GRE_HEROLV (val 1 with updater TIMES_HERO_LEVEL in the specialty). The army's speed +1 is in the specialty JSON.
local Base = require("battleEvent/battleEvent")
local G = require("aom-greek:combat/aomGreLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local DONE = "AOM_GRE_TIDE_DONE"
function Script:onBattleStart(server, battle, unit)
	if unit:isGhost() or not unit:isAlive() then return end
	local side = unit:getSide()
	local mine = battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() == side end)
	for _, u in ipairs(mine) do if u:hasBonuses({ type = DONE }) then return end end
	for _, u in ipairs(mine) do G.add(server, battle, u, { type = DONE, val = 1, hidden = true }) end
	local lv = math.max(1, unit:getBonusesValue({ type = "AOM_GRE_HEROLV" }))
	local dmg = (self.val or 10) * lv
	local dir = side == ENUM.BattleSide.attacker and 1 or -1         -- Attacker is on the left, enemies are pushed to the right
	local foes = battle:getUnitsIf(function(v) return G.foe(battle, unit, v) and not v:isTurret() and not v:hasBonuses({ type = "FLYING" })
		and not v:hasBonuses({ type = "SIEGE_WEAPON" }) and not v:isInvincible() end)
	if #foes == 0 then return end
	if G.real(server) then                                         -- Battlefield-wide wave: from your side toward the enemy, damage lands after the animation
		local arr2 = battle:getAllPossibleHexes()
		for i = 1, arr2:size() do
			local h = arr2:at(i)
			if h:getY() == 10 and h:getX() == 8 then server:showBattleAnimation(battle, { { hex = h } }, dir > 0 and G.FX.tideL or G.FX.tideR, "", 1.0, false) break end
		end
	end
	local arr = battle:getAllPossibleHexes()
	for _, v in ipairs(foes) do
		if not v:getCreature():isDoubleWide() then
			local p, best = v:getPosition(), nil
			for i = 1, arr:size() do
				local h = arr:at(i)
				if (h:getX() - p:getX()) * dir > 0 and G.hexDist(h, p) == 1 and h:isAvailable() and battle:getUnitByPos(h, true) == nil and battle:isAccessibleForUnit(v, h) then
					if best == nil or h:getY() == p:getY() then best = h end
				end
			end
			if best then server:moveUnit(battle, v, best, true) end
		end
	end
	G.anim(server, battle, foes, G.FX.tide, true)
	local list = {}
	for _, v in ipairs(foes) do if not G.immune(v, "water") then list[#list + 1] = { u = v, hp = dmg } end end
	local total = G.hurt(server, battle, list)
	server:refreshBattleUnits(battle)
	G.log(server, battle, 22, {}, { #foes, total })
end
return Script
