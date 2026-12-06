-- Roar (three Nemean Lion forms): on the first active attack of each battle, enemies within 2 hexes of the lion that were not hit by this blow take val% of its damage.
local Base = require("battleEvent/battleEvent")
local G = require("aom-greek:combat/aomGreLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local USED = "AOM_GRE_ROAR_USED"
function Script:onAfterAttack(server, battle, unit, other, payload)
	if not payload or payload.isCounter or (payload.attackIndex or 0) > 0 or unit:hasBonuses({ type = USED }) then return end
	local main = payload.targets and payload.targets[1]
	if not main or not main.unit or (main.damage or 0) <= 0 then return end
	G.add(server, battle, unit, { type = USED, val = 1, hidden = true })
	local hitAlready = {}
	for _, t in ipairs(payload.targets) do if t.unit then hitAlready[t.unit:unitID()] = true end end
	local hp = math.max(1, math.floor(main.damage * (self.val or 50) / 100))
	local vs = G.within(battle, unit, 2, function(v) return battle:isHostile(unit, v) and not hitAlready[v:unitID()] and not v:isInvincible() end)
	if #vs == 0 then return end
	G.anim(server, battle, { unit }, G.FX.roar, true)
	local list = {}
	for _, v in ipairs(vs) do list[#list + 1] = { u = v, hp = hp } end
	local total = G.hurt(server, battle, list)
	if total > 0 then G.log(server, battle, 3, { G.name(unit) }, { #vs, total }) end
end
return Script
