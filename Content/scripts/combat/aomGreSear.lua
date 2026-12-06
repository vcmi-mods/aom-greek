-- Seared neck (Iolaus): after hitting a head-growing creature (Scylla, Hydra, with AOM_GRE_HEADGROWER), it grows no head next round (the +100% damage comes from HATES_TRAIT).
local Base = require("battleEvent/battleEvent")
local G = require("aom-greek:combat/aomGreLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

function Script:onAfterAttack(server, battle, unit, other, payload)
	if not payload or not payload.targets then return end
	for _, t in ipairs(payload.targets) do
		local v = t.unit
		if G.foe(battle, unit, v) and v:hasBonuses({ type = "AOM_GRE_HEADGROWER" }) and not v:hasBonuses({ type = "AOM_GRE_SEARED" }) then
			G.add(server, battle, v, { type = "AOM_GRE_SEARED", val = 1, turns = 2 })
			G.anim(server, battle, { v }, G.FX.fire, true)
			G.log(server, battle, 10, { G.name(unit), G.name(v) })
		end
	end
end
return Script
