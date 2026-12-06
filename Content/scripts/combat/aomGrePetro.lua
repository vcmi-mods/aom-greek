--- Greek Petrobolos special swap (Yu 2026-11-27, mechanism as in H7 memorial warfare units h7WarfareSwap / h7WarfareLib).
--- Carrier: hidden battle event the hero gets at the out-of-town "Greek Petrobolos" dwelling (only Greek-class heroes with Ballistics get it, S10 gate), carried by the whole army;
--- the first unit triggered at battle setup does it once for the side:
---   * Siege (the side has a regular catapult): the catapult is hidden (ghost) and replaced in place by the Greek Petrobolos; when the Petrobolos dies the catapult dies too;
---   * Field battle (the engine places no catapult in field battles; Yu: "it also takes the field"): a Greek Petrobolos is placed at the catapult position (summoned, not lost as a war machine when killed).
--- Condition: the hero still knows Ballistics (no swap if forgotten before the battle). Level: Basic 2, Advanced 3, Expert 4; 5 with all of Artillery, Ballistics and First Aid.
--- Level differences (health, defense) as the H7 catapult slot; field throw damage uses the ballista formula: 3-5 per unit x (hero attack + ballista factor).
local Base = require("battleEvent/battleEvent")
local G = require("aom-greek:combat/aomGreLib")
local P = require("aom-greek:combat/aomGrePetroLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

function Script:onBattleSetup(server, battle, unit, other, payload)
	if unit:isGhost() or not unit:isAlive() then return end
	local side = unit:getSide()
	if P.done(battle, side) then return end
	local level = P.levelFor(unit)
	if level == nil then return end
	local siege = battle:getDefendedTown() ~= nil
	local O = nil
	if siege then
		local list = battle:getUnitsIf(function(u) return u:getSide() == side and u:isAlive() and not u:isGhost() and P.isCoreCatapult(u) end)
		O = list[1]
		if O == nil then return end          -- Defender, or attacker without a catapult: no swap
	end
	local W = P.deploy(server, battle, unit, O, side, level)
	if W ~= nil and G.real(server) then
		server:showBattleAnimation(battle, { { hex = W:getPosition() } }, P.ANIM, "", 1.0)
		server:refreshBattleUnits(battle)
		G.log(server, battle, 18, { G.name(W) }, { level })
	end
end
return Script
