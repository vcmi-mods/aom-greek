-- Swarm Strike (Ant Myrmidons, summoned by the Greek commander, Yu 2026-11-28): after attacking, for each other allied stack (not itself) adjacent to the enemy hit,
--   it takes another val% of this blow's damage (written like the Dryad ambush extra damage in aomGreExtra.lua). Retaliations count too.
local Base = require("battleEvent/battleEvent")
local G = require("aom-greek:combat/aomGreLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

function Script:onAfterAttack(server, battle, unit, other, payload)
	if not payload or not payload.targets then return end
	local hits = {}
	for _, t in ipairs(payload.targets) do
		local v = t.unit
		if G.foe(battle, unit, v) and (t.damage or 0) > 0 and not v:isInvincible() then
			local n = #G.around(battle, v, function(x) return G.ally(battle, unit, x) end)
			if n > 0 then hits[#hits + 1] = { u = v, hp = math.max(1, math.floor(t.damage * (self.val or 15) * n / 100)) } end
		end
	end
	if #hits == 0 then return end
	local us, kills = {}, false
	for _, h in ipairs(hits) do us[#us + 1] = h.u; if h.hp >= h.u:getAvailableHealth() then kills = true end end
	G.anim(server, battle, us, G.FX.hit, not kills)
	local total = G.hurt(server, battle, hits)
	if total > 0 then G.log(server, battle, 11, { G.name(unit) }, { total }) end
end
return Script
