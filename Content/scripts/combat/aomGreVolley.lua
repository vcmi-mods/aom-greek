-- Volley (Centaur archers): once per battle, when other enemies stand around the target of a shot, they also take val% of this arrow's damage (not used up if no one is around the target).
local Base = require("battleEvent/battleEvent")
local G = require("aom-greek:combat/aomGreLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local USED = "AOM_GRE_VOLLEY_USED"
function Script:onAfterAttack(server, battle, unit, other, payload)
	if not payload or not payload.ranged or payload.isCounter or (payload.attackIndex or 0) > 0 or unit:hasBonuses({ type = USED }) then return end
	local main = payload.targets and payload.targets[1]
	if not main or not main.unit or (main.damage or 0) <= 0 then return end
	local hp = math.max(1, math.floor(main.damage * (self.val or 100) / 100))
	local vs = G.within(battle, main.unit, 1, function(v) return battle:isHostile(unit, v) and not v:isInvincible() end)
	if #vs == 0 then return end
	G.add(server, battle, unit, { type = USED, val = 1, hidden = true })
	G.anim(server, battle, vs, G.FX.hit, true)
	local list = {}
	for _, v in ipairs(vs) do list[#list + 1] = { u = v, hp = hp } end
	local total = G.hurt(server, battle, list)
	if total > 0 then G.log(server, battle, 16, { G.name(unit) }, { #vs, total }) end
end
return Script
