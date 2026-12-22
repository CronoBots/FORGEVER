-- Étoile sur la case d'un enchantement quand c'est le meilleur pour la spé et l'objectif, JcJ compris (22/12/2026)
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
ns:SetOverride("HUNTER_BM")
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. (v ~= nil and ("  · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
local function wear(slot, id, ench) EQUIPPED[slot] = LINK(id, ench); FireEvent("PLAYER_EQUIPMENT_CHANGED"); RunTimers() end
local function box(slot)
  for _, x in ipairs(ns:EnchantAdvice()) do if x.slot == slot then return ns:EnchantBoxInfo(slot, EQUIPPED[slot], x) end end
end
-- Torse : le meilleur, un autre, aucun
wear(5, 275708)
local best = ns:BestEnchant(5, EQUIPPED[5])
wear(5, 275708, best.effect); local b = box(5)
check("le meilleur : étoile, et dit au survol", b.top == true and b.state == "best" and b.sub:find("★", 1, true), best.nameEN)
wear(5, 275708, 24); b = box(5)
check("un moins bon : pas d'étoile", b.state == "better" and not b.top)
wear(5, 275708); b = box(5)
check("aucun : pas d'étoile", b.state == "missing" and not b.top)
-- Bottes : le choix JcJ n'est le meilleur qu'avec l'objectif JcJ
ns:SetBisMode("pvp"); wear(8, 17728)
local pvp = ns:PvPEnchant(8, EQUIPPED[8])
wear(8, 17728, pvp.effect)
check("objectif JcJ : étoile sur l'enchantement JcJ", box(8).top == true, pvp.nameEN)
ns:SetBisMode("pre")
local pve = ns:BestEnchant(8, EQUIPPED[8])
check("avant raid : seulement s'il y est aussi le meilleur", (box(8).top or false) == (pve.effect == pvp.effect))
wear(8, 17728, pve.effect); ns:SetBisMode("pvp")
check("objectif JcJ : pas d'étoile sur celui d'avant raid", (box(8).top or false) == (pve.effect == pvp.effect), pve.nameEN)
ns:SetBisMode("pre")
-- Page Équipement
ns:ShowHub("gear"); RunTimers()
check("page Équipement : étoile montrée", WFOHubFrame.armory.slots[8].ench.star:IsShown())
check("page Équipement : pas sur une pièce sans enchantement", not WFOHubFrame.armory.slots[5].ench.star:IsShown())
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") end
