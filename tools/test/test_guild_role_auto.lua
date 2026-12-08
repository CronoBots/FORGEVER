-- Rôle dans la guilde : plus de choix à la main, il suit la spé principale (MS) ; celui de l'OS est affiché aussi.
-- Fiches reçues (même d'anciennes versions) et autres personnages : rôle d'après leur MS.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "PALADIN", level = 60, faction = "Horde", name = "Lumina" }
ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

-- 1) Spé → rôle
local R = ns.RoleOfSpec
check("Protection, ours (menace) : tank", R("Protection") == "T" and R("Guerrier – Protection (menace)") == "T" and R("Farouche (ours, menace)") == "T")
check("Sacré, Discipline, Restauration : soigneur", R("Sacré") == "H" and R("Discipline") == "H" and R("Restauration") == "H")
check("Vindicte, Ombre, Élémentaire, Maîtrise des bêtes : DPS", R("Vindicte") == "D" and R("Ombre") == "D" and R("Élémentaire") == "D" and R("Maîtrise des bêtes") == "D")
check("Shockadin (Horion sacré) : DPS, pas soigneur", R("Shockadin (Horion sacré)") == "D")
check("Combat farouche : ours si le profil actif est l'ours, chat sinon",
  R("Combat farouche", "Druide – Farouche (ours, menace)") == "T" and R("Combat farouche", "Druide – Farouche (chat)") == "D")
check("sans spé : rien", R(nil) == nil and R("") == nil)

-- 2) Ta fiche : paladin Vindicte → DPS (plus « soigneur » par défaut de la classe)
ns:SetOverride("PALADIN_RET")
local rec = ns:UpdateMyRecord()
check("paladin Vindicte : DPS", rec.ms == "Vindicte" and rec.role == "D")
ns:SetMySpec("ms", "Protection")
rec = ns:UpdateMyRecord()
check("MS changée en Protection : tank", rec.role == "T")
ns:SetMySpec("os", "Sacré")
rec = ns:UpdateMyRecord()
check("OS Sacré : rôle d'OS soigneur", rec.roleOS == "H")

-- 3) Fiche reçue : rôle recalculé d'après la MS, même si l'ancienne version envoyait autre chose
local d = ns:GuildDB()
d.members["Vieux-Hurlesang"] = { class = "PRIEST", ms = "Ombre", role = "H", level = 60 }
ns:UpdateMyRecord()
check("fiche gardée d'une ancienne version : rôle d'après la MS", d.members["Vieux-Hurlesang"].role == "D")

-- 4) « Ma fiche » : plus de boutons Tank / Soigneur / DPS, rôle affiché à côté de la MS et de l'OS
ns:ShowHub("guild")
local hub = WFOHubFrame
hub.gtab = "me"
ns:ShowHub("guild")
local labels = {}
for _, bt in ipairs(hub.toolButtons) do if bt:IsShown() then labels[#labels + 1] = bt.text:GetText() end end
print("  barre :", table.concat(labels, " | "))
check("barre : seulement « Définir comme principal »", #labels == 1 and labels[1] == "Définir comme principal")
local msRow, osRow
for _, r in ipairs(ns._GuildTabList("me")) do
  if r.title == "Spé principale (MS)" then msRow = r end
  if r.title == "Spé secondaire (OS)" then osRow = r end
end
check("MS : rôle affiché (Tank)", msRow and tostring(msRow.right2):find("Tank", 1, true) ~= nil)
check("OS : rôle affiché (Soigneur)", osRow and tostring(osRow.right2):find("Soigneur", 1, true) ~= nil)

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("RÔLES OK") end
