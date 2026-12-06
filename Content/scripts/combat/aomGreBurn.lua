--- Burning of the flaming boulder (Greek Petrobolos from level 4): a stack that is hit takes val fire damage at the start of each round for 2 rounds (the bonus expires by rounds). Fire-immune stacks do not burn.
local Base = require("battleEvent/battleEvent")
local G = require("aom-greek:combat/aomGreLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

function Script:onRoundStart(server, battle, unit)
	if not unit:isAlive() or unit:isGhost() or G.immune(unit, "fire") then return end
	local hp = self.val or 0
	if hp <= 0 then return end
	G.anim(server, battle, { unit }, G.FX.fire, true)
	local d = G.hurt(server, battle, { { u = unit, hp = hp } })
	server:refreshBattleUnits(battle)
	if d > 0 then G.log(server, battle, 20, { G.name(unit) }, { d }) end
end
return Script
