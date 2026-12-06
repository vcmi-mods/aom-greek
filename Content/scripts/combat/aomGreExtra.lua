-- Extra damage (ambush of the three Dryad forms, Icarus' sun flight): after an attack, each enemy hit takes another val% of this damage.
-- addInfo: school element (targets immune to that school are not hit); once only on the first active attack of each battle (ambush); log battle log line (1 ambush, 2 sun flight)
local Base = require("battleEvent/battleEvent")
local G = require("aom-greek:combat/aomGreLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local USED = "AOM_GRE_AMBUSH_USED"
function Script:onAfterAttack(server, battle, unit, other, payload)
	if not payload or not payload.targets then return end
	if self.once then
		if payload.isCounter or (payload.attackIndex or 0) > 0 or unit:hasBonuses({ type = USED }) then return end
		G.add(server, battle, unit, { type = USED, val = 1, hidden = true })
	end
	local hits = {}
	for _, t in ipairs(payload.targets) do
		local u = t.unit
		if G.foe(battle, unit, u) and (t.damage or 0) > 0 and not u:isInvincible() and (self.school == nil or not G.immune(u, self.school)) then
			hits[#hits + 1] = { u = u, hp = math.max(1, math.floor(t.damage * (self.val or 20) / 100)) }
		end
	end
	if #hits == 0 then return end
	local us, kills = {}, false
	for _, h in ipairs(hits) do us[#us + 1] = h.u; if h.hp >= h.u:getAvailableHealth() then kills = true end end
	G.anim(server, battle, us, self.school == "fire" and G.FX.fire or G.FX.hit, not kills)
	local total = G.hurt(server, battle, hits)
	if total > 0 then G.log(server, battle, self.log or 1, { G.name(unit) }, { total }) end
end
return Script
