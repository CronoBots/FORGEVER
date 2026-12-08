-- Avancement de l'équipement envoyé à la guilde : celui de la spé principale (le rôle affiché), même quand le joueur
-- est dans sa spé secondaire ; et avec la seule partie « Guilde » installée. Principal choisi seul (plus de bouton).
dofile("tools/test/wowmock.lua")
PLAYER = { class = "DRUID", level = 60, faction = "Horde", name = "Tani", surname = "Côt" }
LOADED_ADDONS["WowForeverOptimizer_Perso"] = nil
LOADED_ADDONS["WowForeverOptimizer_Guilde"] = true
WFO_DB = { mainsManual = { ["Les Forever@Hurlesang"] = true }, mains = { ["Les Forever@Hurlesang"] = "Autre Perso" } }
ns = LoadAddon("WowForeverOptimizer", { "WowForeverOptimizer_Guilde" })
local TREE = 3
ns.TraitTrees = function() local t = {} for i = 1, 3 do t[i] = { tab = i, spent = (i == TREE) and 40 or 5 } end return t end
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local function talents(tree) TREE = tree; ns:InvalidateCaches("profil"); ns._detected = nil end

-- Équipement de soigneur (set simulé de Swing Timer pour le druide restauration)
local HEAL = "1:252561,2:22327,3:15067,15:18510,5:15066,9:22667,10:12554,6:19047,7:252486,8:13954,11:276073,12:22334,13:18470,14:18371,16:13360,17:19312,18:22398"
for slot, id in HEAL:gmatch("(%d+):(%d+)") do EQUIPPED[tonumber(slot)] = LINK(tonumber(id)) end
FireEvent("PLAYER_EQUIPMENT_CHANGED"); RunTimers()

-- 1) Partie « Guilde » seule : le personnage est bien lu
check("partie Guilde seule (sans « Mon personnage »)", not ns.PersoLoaded())
local rec = ns:UpdateMyRecord()
check("spé restauration lue dans les talents", ns:GetProfileKey() == "DRUID_RESTO" and rec.role == "H")
local resto = rec.pct or 0
print(string.format("  avancement en restauration : %.1f %%", resto))
check("avancement d'un soigneur bien équipé : plus de 50 %", resto > 50)

-- 2) Cas de Tani Côt : talents farouche actifs, MS Restauration, équipement de soigneur porté
talents(2)
ns:SetMySpec("ms", "Restauration")
rec = ns:UpdateMyRecord()
print(string.format("  spé active %s, MS %s, rôle %s, avancement %.1f %%", ns:GetProfileKey(), tostring(rec.ms), tostring(rec.role), rec.pct or -1))
check("spé active farouche, rôle soigneur (MS)", ns:GetProfileKey() == "DRUID_FERAL" and rec.role == "H")
check("avancement mesuré pour la MS (plus de 0 %)", math.abs((rec.pct or 0) - resto) < 0.5)

-- 3) Dans la spé secondaire avec un autre équipement : la valeur de la MS est gardée
EQUIPPED = {}
FireEvent("PLAYER_EQUIPMENT_CHANGED"); RunTimers()
rec = ns:UpdateMyRecord()
check("équipement de MS dans les sacs : avancement de la MS gardé", math.abs((rec.pct or 0) - resto) < 0.5)
-- … et la fiche envoyée porte cette valeur (8e champ de la fiche « P »)
SENT = {}
ns:GuildBroadcastMe(0)
for _ = 1, 50 do if #TIMERS == 0 then break end RunTimers() end
local sentPct, parts = nil, {}
for _, m in ipairs(SENT) do
  local kind, body = m[2]:match("^%d+~(%a)~(.*)$")
  if kind == "M" then
    local id, i, n, chunk = body:match("^(%d+)~(%d+)~(%d+)~(.*)$")
    i, n = tonumber(i), tonumber(n)
    parts[id] = parts[id] or {}; parts[id][i] = chunk
    if i == n then kind, body = table.concat(parts[id], "", 1, n):match("^(%a)~(.*)$") end
  end
  if kind == "P" and body then sentPct = tonumber((select(8, strsplit("^", body)))) end
end
print("  avancement envoyé :", sentPct)
check("fiche envoyée : avancement de la MS", sentPct ~= nil and math.abs(sentPct - resto) < 1)

-- 4) MS dans le même arbre que la spé active : mesurée pour la spé active
ns:SetMySpec("ms", "Combat farouche")
rec = ns:UpdateMyRecord()
check("MS Combat farouche en chat : avancement du chat (nu : 0 %)", (rec.pct or 0) < 1)

-- 5) Plus de bouton « Définir comme principal » ; l'ancien choix à la main est retiré
check("plus de fonction SetMain", ns.SetMain == nil)
check("ancien choix à la main retiré", ns.db.mainsManual == nil)
check("principal choisi seul (ancien choix « Autre Perso » remplacé)", ns.db.mains["Les Forever@Hurlesang"] == ns.GuildMe())

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("AVANCEMENT DE LA MS OK") end
