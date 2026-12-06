-- Petrify (Perseus' Gorgon Head: myth units only; Midas' golden touch): after an active attack, val% chance to petrify the main target for one round (cannot act or retaliate, takes half damage).
-- addInfo: myth myth units only; log battle log line (8 Gorgon Head, 9 golden touch)
local Base = require("battleEvent/battleEvent")
local G = require("aom-greek:combat/aomGreLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

function Script:onAfterAttack(server, battle, unit, other, payload)
	if not payload or payload.isCounter or (payload.attackIndex or 0) > 0 then return end
	local t = payload.targets and payload.targets[1]
	local v = t and t.unit
	if not G.foe(battle, unit, v) or v:isInvincible() or v:hasBonuses({ type = "SIEGE_WEAPON" }) then return end
	if self.myth and not G.myth(v) then return end
	if server:rngInt(1, 100) > (self.val or 25) then return end
	if G.petrify(server, battle, v) then
		G.anim(server, battle, { v }, self.log == 9 and G.FX.gold or G.FX.stone, true)
		G.log(server, battle, self.log or 8, { G.name(unit), G.name(v) })
	end
end
return Script
