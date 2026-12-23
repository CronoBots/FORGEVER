-- Objets à enchantement aléatoire (23/12/2026) : les variantes (« de la chouette »…) viennent des tables du jeu ; un objet à
-- variante porté ou en sac est noté avec ses vraies caractéristiques, un objet de la base avec sa meilleure variante.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "MAGE", level = 60, faction = "Horde", name = "Test" }
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. ((not ok and v ~= nil) and (" · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()

-- Données
check("données : objets, arbres, budgets et noms présents", ns.VARIANT_COUNT > 1500 and next(ns.VARIANT_TREES) and ns.VARIANT_BUDGET[20] and ns.VARIANT_NAMES[14299] ~= nil, ns.VARIANT_COUNT)
-- Valeurs contrôlées sur Wowhead Forever le 23/12/2026
-- Bottes de cuir sauvage (8213, niveau d'objet 49, vertes, pieds) « de magie » : +18 dégâts et soins
local function statsOf(id, name)
  for _, v in ipairs(ns.VariantsOf(id) or {}) do
    if (ns.VARIANT_NAMES[v.name] or ""):match("^([^|]*)") == name then return ns.VariantStats(id, v.list), v end
  end
end
local st = statsOf(8213, "of Magic")
check("bottes niveau 49 « de magie » : +18 dégâts et soins des sorts", st and st.SP == 18, st and st.SP)
-- (ces deux-là ne sont pas dans la base : niveau, qualité et emplacement viennent du jeu)
local realInfo = C_Item.GetItemInfo
C_Item.GetItemInfo = function(id, ...)
  if id == 16664 then return "Ornate Bracers", nil, 2, 54, 49, nil, nil, nil, "INVTYPE_WRIST" end
  if id == 7554 then return "Willow Branch", nil, 2, 19, 14, nil, nil, nil, "INVTYPE_HOLDABLE" end
  return realInfo(id, ...)
end
if GetItemInfo then GetItemInfo = C_Item.GetItemInfo end
-- Brassards ornés (16664, niveau 54, poignets) « de protection contre les arcanes » : +9 endurance
st = statsOf(16664, "of Arcane Protection")
check("brassards niveau 54 « de protection contre les arcanes » : +9 endurance, +9 résistance", st and st.STA == 9 and st.RESARC == 9, st and st.STA)
-- Robe (10143, niveau 64, torse) « de la chouette » : +19 intelligence, +19 esprit
st = statsOf(10143, "of the Owl")
check("robe niveau 64 « de la chouette » : +19 intelligence et +19 esprit", st and st.INT == 19 and st.SPI == 19, st and st.INT)
-- Branche de saule (7554, niveau 19, tenue en main gauche) « de colère givrée » : +4 dégâts de givre
st = statsOf(7554, "of Frozen Wrath")
check("objet tenu en main gauche niveau 19 « de colère givrée » : +4 dégâts de givre", st and st.SPFROST == 4, st and st.SPFROST)
check("budget : inconnu pour un emplacement sans budget ou un niveau hors table", ns._VariantBudget(49, 2, "INVTYPE_TABARD") == nil and ns._VariantBudget(9999, 2, "INVTYPE_FEET") == nil)
check("objet sans variante : rien", ns.VariantsOf(647) == nil and ns.VariantStats(647, 12734) == nil and ns:VariantBest(647) == nil)
check("variante inconnue de l'objet : rien", ns.VariantStats(8213, 1) == nil)
check("nom de la variante en français, en anglais si l'interface l'est", ns.VariantName(14299) == "de la chouette")
local lang = ns.LANG; ns.LANG = "en"
check("… en anglais", ns.VariantName(14299) == "of the Owl"); ns.LANG = lang

-- Lien du jeu
local _, magic = statsOf(8213, "of Magic")
local link = "|cff1eff00|Hitem:8213::::::::60::::1:" .. magic.list .. ":::::|h[Wild Leather Boots of Magic]|h|r"
local list, bonus = ns.VariantOfLink(link, 8213)
check("lien du jeu : la variante est reconnue", list == magic.list and bonus == true, list)
check("lien sans bonus : pas de variante", select(1, ns.VariantOfLink("|Hitem:8213::::::::60:::::::::|h[x]|h", 8213)) == nil and select(2, ns.VariantOfLink("item:8213", 8213)) == false)
check("lien fabriqué pour une variante : relu pareil", ns.VariantOfLink(ns.VariantLink(8213, magic.list), 8213) == magic.list)

-- Un objet à variante porté ou en sac : ses vraies caractéristiques (avant : l'armure seule)
local d = ns.DBItem(8213)
check("la base connaît l'objet, sans autre bonus que son armure", d ~= nil and d.stats.SP == nil and d.stats.ARMOR ~= nil)
local t = ns:GetItemStatTable(link)
check("objet en sac « de magie » : armure de la base + 18 de la variante", t and t.SP == 18 and t.ARMOR == d.stats.ARMOR, t and t.SP)
check("… la fiche de la base n'est pas modifiée", d.stats.SP == nil)
local plain = ns:GetItemStatTable("|Hitem:8213::::::::60:::::::::|h[Wild Leather Boots]|h")
check("le même sans variante : la base seule", plain == d.stats)
local sMagic, sPlain = ns:ScoreItem(link), ns:ScoreItem("|Hitem:8213::::::::60:::::::::|h[Wild Leather Boots]|h")
check("… donc mieux noté pour un mage", sMagic and sPlain and sMagic > sPlain, tostring(sMagic) .. "/" .. tostring(sPlain))
-- Variante que les données ne connaissent pas, sur un objet à variantes : lue sur le jeu, pas sur la base
local asked
local real = C_Item.GetItemStats
C_Item.GetItemStats = function(l) asked = l; return { ITEM_MOD_INTELLECT_SHORT = 7 } end
if GetItemStats then GetItemStats = C_Item.GetItemStats end
local odd = "|Hitem:8213::::::::60::::1:999999:::::|h[Wild Leather Boots of Mystery]|h"
local to = ns:GetItemStatTable(odd)
check("variante inconnue : jamais les caractéristiques de la base, c'est au jeu de les donner", to ~= d.stats and ns.ItemInfo(odd).db == nil and ns.ItemInfo(odd).var == nil)
C_Item.GetItemStats = real

-- Un objet de la base : sa meilleure variante pour la spé
local key = ns:GetProfileKey()
local b = ns:VariantBest(8213, key)
check("meilleure variante pour un mage : elle donne des dégâts des sorts ou de l'intelligence", b ~= nil and ((b.stats.SP or 0) > 0 or (b.stats.INT or 0) > 0 or (b.stats.SPFROST or 0) + (b.stats.SPFIRE or 0) + (b.stats.SPARC or 0) > 0), b and ns.VariantName(b.name))
local better = true
for _, v in ipairs(ns.VariantsOf(8213)) do
  local vs = ns.VariantStats(8213, v.list)
  local sc = 0
  for k, val in pairs(vs or {}) do sc = sc + ((ns:GetWeights(key))[k] or 0) * val end
  if sc > b.score + 1e-9 then better = false end
end
check("… aucune autre variante ne vaut plus", better)
check("… et l'objet de la base est noté avec elle", ns:ScoreItem("wfo:8213", { profileKey = key, intrinsic = true }) > ns:StatsScore(d.stats, key) , ns:ScoreItem("wfo:8213", { profileKey = key, intrinsic = true }))
check("un guerrier n'a pas la même meilleure variante", (function() local w = ns:VariantBest(8213, "WARRIOR_ARMS"); return w == nil or w.list ~= b.list end)())
-- Le classement ne l'écarte plus
local found
for _, list in pairs(ns:RankIndex().byLoc) do for _, x in ipairs(list) do if ns.VARIANT_ITEMS[x.id] and x.src == "w" and next(x.stats) == "ARMOR" and next(x.stats, "ARMOR") == nil then found = x.id end end end
check("un vert du monde à variantes entre dans le classement", found ~= nil)
check("ligne de la fenêtre : lien et nom de la variante", (function() local l, n = ns:VariantRow(8213); return l == ns.VariantLink(8213, b.list) and n == ns.VariantName(b.name) end)())

-- Dans la fenêtre : la ligne porte le nom de la variante, le survol dit que l'enchantement est au hasard
local hub = WFOHubFrame or (ns:ShowHub("lookup") and nil) or WFOHubFrame
ns:ShowHub("lookup"); hub = WFOHubFrame
hub.query = "wild leather boots"; hub.lookMine = false; ns:ShowHub("lookup"); RunTimers()
local row
for _, r in ipairs(hub.rows) do if r._shown and r.data and r.data.id == 8213 then row = r end end
check("fenêtre : la ligne de l'objet est là", row ~= nil)
if row then
  local title = tostring(row.name and row.name._text or "")
  check("… son nom porte la meilleure variante", title:find(ns.VariantName(b.name), 1, true) ~= nil, title)
  check("… une seule fois", select(2, title:gsub(ns.VariantName(b.name):gsub("%p", "%%%0"), "")) == 1, title)
  check("… et le survol montrera cette variante", row.data._vlink == ns.VariantLink(8213, b.list) and row.data._vcount == b.count)
end
hub.query = ""

-- Contrôle en jeu : ce que le jeu dit d'une variante, comparé au calcul
C_Item.GetItemStats = function() return { ITEM_MOD_SPELL_POWER_SHORT = 18, RESISTANCE0_NAME = d.stats.ARMOR } end
if GetItemStats then GetItemStats = C_Item.GetItemStats end
local okC, diff = ns.VariantCheck(link)
check("contrôle : le jeu confirme la valeur, c'est compté", okC == true and ns.db.checked.variants.ok >= 1, tostring(diff))
check("… une seule fois par objet et variante", ns.VariantCheck(link) == nil)
local _, owl = statsOf(10143, "of the Owl")
C_Item.GetItemStats = function() return { ITEM_MOD_INTELLECT_SHORT = 20, ITEM_MOD_SPIRIT_SHORT = 19 } end
okC, diff = ns.VariantCheck("|Hitem:10143::::::::60::::1:" .. owl.list .. ":::::|h[x]|h")
check("contrôle : un écart est noté pour la prochaine relecture", okC == false and ns.db.checked.variants.bad["10143:" .. owl.list] ~= nil, tostring(diff))
local rep = table.concat(ns.CheckReport(), "\n")
check("… et joint au texte de « Signaler un problème »", rep:find("variant 10143:" .. owl.list, 1, true) ~= nil)
C_Item.GetItemStats = real

-- Hôtel des ventes : le numéro de variante vient des tables
check("hôtel des ventes : le numéro de nom de la variante est celui des tables", ns._AHSuffix == nil or ns._AHSuffix(link) == magic.name)
print(fails == 0 and "TOUT OK" or (fails .. " ÉCHEC(S)")); os.exit(fails == 0 and 0 or 1)
