-- Analyse du 24/12/2026, JcJ et classement : traduction d'une expression entière, option qui écrit dans la discussion
-- jamais allumée en lot, retrait d'une fiche du classement, partie sans résultat.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
WFO_DB = { lang = "en" }
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()

-- Traductions : une expression entière qui commence par « %d » ou un signe
check("interface en anglais pour ce test", ns.LANG == "en", ns.LANG)
check("« %d à %d » → « %d to %d »", ns.Tr("%d à %d") == "%d to %d", ns.Tr("%d à %d"))
check("« %d victoires » → « %d wins » (plus « kills »)", ns.Tr("%d victoires") == "%d wins" and ns.Tr("%d défaites") == "%d losses", ns.Tr("%d victoires"))
check("« %d victoires sur %d » → « %d wins out of %d »", ns.Tr("%d victoires sur %d") == "%d wins out of %d")
check("« %d faites » → « %d done »", ns.Tr("%d faites") == "%d done")
check("un mot seul se traduit toujours", ns.Tr("Aujourd'hui") == "Today", ns.Tr("Aujourd'hui"))
-- Toutes les expressions qui ne commencent pas par une lettre : traduites quand on les donne entières
do
  local f = io.open("tools/i18n/en.json", "r"); local raw = f:read("a"); f:close()
  local n, bad = 0, nil
  for fr, en in raw:gmatch('"(%%[ds][^"\\]*)"%s*:%s*"([^"\\]*)"') do
    n = n + 1
    if fr ~= en and ns.Tr(fr) ~= en then bad = fr end
  end
  check("chaque expression en « %d… » / « %s… » du fichier de traduction ressort traduite (" .. n .. ")", n > 20 and bad == nil, bad)
end

-- « Tout allumer » n'allume jamais une option qui écrit dans la discussion
check("le rang moyen au raid : éteint au départ", ns:Confort("bgRankSay") ~= true)
local isNew = false
for _, k in ipairs(ns.NEW_FEATURES or {}) do if k == "bgRankSay" then isNew = true end end
check("plus dans la liste des nouveautés à allumer en lot", not isNew)
ns.ConfortAllOn(ns.NEW_FEATURES)
check("après « Tout allumer » des nouveautés : toujours éteint", ns:Confort("bgRankSay") ~= true)
ns.ConfortAllOn({ "bgRankSay" })
check("même nommée dans un lot : pas allumée", ns:Confort("bgRankSay") ~= true)
ns:SetConfort("bgRankSay", true)
check("choisie à la main : allumée", ns:Confort("bgRankSay") == true)
ns:SetConfort("bgRankSay", false)

-- Classement : retrait par son auteur, envoyeur sous la forme de Forever (« Prénom Nom- »)
if ns.WorldMessage then
  local now = time()
  local me = ns.GuildFullName("Vif Argent-")
  ns.WorldMessage("1~D~" .. me .. "^ROGUE^" .. now .. "^1584.1500.e", "Vif Argent-", "PARTY")
  check("fiche reçue", type(ns.db.world) == "table" and ns.db.world[me] ~= nil, me)
  ns.WorldMessage("1~U~" .. me .. "^" .. now, "Autre Joueur-", "PARTY")
  check("un autre ne peut pas la retirer", ns.db.world[me] ~= nil)
  ns.WorldMessage("1~U~" .. me .. "^" .. now, "Vif Argent-", "PARTY")
  check("retrait accepté de son auteur (« Prénom Nom- »)", ns.db.world[me] == nil)
end
-- Récompenses de rang : camp, anciennes pièces, bijou de rang 2
local D = ns.DBItem
local nofac, n = nil, 0
for id in pairs(ns.ITEMS_DB) do
  local d = D(id)
  if d and d.src == "p" then n = n + 1; if d.fac == 0 then nofac = id end end
end
check("chaque récompense de rang a son camp (" .. n .. ")", n > 500 and nofac == nil, nofac)
check("ceinture et collier « Premier » : Horde / Alliance", D(272494).fac == 2 and D(274969).fac == 1)
check("bijou de rang 2 (Grand insigne) : récompense de rang, un par camp", D(274444).src == "p" and D(274444).fac == 2 and D(274445).src == "p" and D(274445).fac == 1
  and ns:PvPRankRequired(D(274444)) == 2)
check("insignes de classe d'une autre version du jeu : hors des récompenses", D(209626) and D(209626).src == "" and D(209626).pvpOld == true)
local old = 0
for id in pairs(ns.PVP_LEGACY) do if D(id) and D(id).src ~= "" then old = old + 1 end end
check("aucune ancienne pièce de rang parmi les récompenses sans vendeur lu", old == 0, old)
-- Étal : ce que le jeu dit inutilisable n'est pas « à ta portée »
do
  ns.db.pvpShop = { [29466] = "1 Points d'honneur" }
  local function shopRow() for _, x in ipairs(ns.PvPShop()) do if x.id == 29466 then return x end end end
  local before = shopRow()
  ns.db.pvpShopLocked = { [ns.charKey] = { [29466] = true } }
  local after = shopRow()
  check("monture que le jeu dit inutilisable : plus « à ta portée »", before and after and after.ok == false and after.locked == true, after and tostring(after.ok))
  ns.db.pvpShopLocked = nil; ns.db.pvpShop = nil
end
if fails > 0 then print("ÉCHEC : " .. fails) os.exit(1) end
print("JCJ (ANALYSE) OK")
