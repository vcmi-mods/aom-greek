-- Stronger with each kill (Heracles' Twelve Labours, the Hydra's nine heads): for each enemy stack destroyed by this blow (myth = myth units only), attack +val for the battle, up to +addInfo.cap.
local Base = require("battleEvent/battleEvent")
local G = require("aom-greek:combat/aomGreLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local T = "AOM_GRE_GROW"
function Script:onAfterAttack(server, battle, unit, other, payload)
	if not payload or not payload.targets then return end
	local n = 0
	for _, t in ipairs(payload.targets) do
		local u = t.unit
		if u and not u:isAlive() and battle:isHostile(unit, u) and (not self.myth or G.myth(u)) then n = n + 1 end
	end
	if n == 0 then return end
	local cur = unit:getBonusesValue({ type = T })
	local new = math.min(self.cap or 10, cur + n * (self.val or 2))
	if new == cur then return end
	G.drop(server, battle, unit, T)
	local old = unit:getBonuses({ type = "PRIMARY_SKILL", sourceID = "aomGreGrow" })
	if old:size() > 0 then server:removeUnitBonuses(battle, unit, old) end
	G.add(server, battle, unit, { type = "PRIMARY_SKILL", subtype = "attack", val = new, hidden = true, tag = "aomGreGrow" })
	G.add(server, battle, unit, { type = T, val = new })
	G.anim(server, battle, { unit }, G.FX.glow, true)
	G.log(server, battle, 6, { G.name(unit) }, { new })
end
return Script
