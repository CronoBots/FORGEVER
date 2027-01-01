-- Page « Mes enchantements » (Équipement › Mes enchantements, 26/12/2026) : une ligne par pièce, ses composants, leur prix,
-- qui peut le poser, ce qu'il reste à acheter en tout, et le bouton « Tout dans mes courses »
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, info) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and info ~= nil) and (" · " .. tostring(info)) or "")); if not ok then fails = fails + 1 end end
ns:ShowHub("home")
local hub = WFOHubFrame

check("la page existe, dans le menu d'Équipement", ns.HubEnv.PAGE_FUNCS.enchants ~= nil and ns._ViewOk("enchants"))
local inGear = false
for _, s in ipairs(ns._SUBJECTS.perso) do if s[1] == "gear" then for _, k in ipairs(s[4]) do if k == "enchants" then inGear = true end end end end
check("… rangée sous Équipement", inGear)
check("… avec sa phrase dans le menu", ns.isStr(ns._NAV_DESC.enchants))

local best = ns.EnchantByEffect(1891) -- Enchantement de plastron (Stats supérieures)
local spell = ns:EnchantRecipeSpell(best)
local rec = ns:RecipeBySpell(spell)
check("enchantement de test et sa recette", best ~= nil and rec ~= nil and #rec.reag >= 2)
local m1, n1 = rec.reag[1], rec.reag[2]

-- Trois pièces : une sans rien, une à améliorer (même enchantement : mêmes composants), une déjà au mieux
local realAdvice, realPick, realOwned, realPrice, realMakers = ns.EnchantAdvice, ns.EnchantPick, ns.OwnedCount, ns.AHPrice, ns.EnchantMakers
local LINK = "|cffffffff|Hitem:1::::::::60|h[Pièce]|h|r"
ns.EnchantAdvice = function()
  return { { slot = 5, link = LINK, status = "missing", best = best, curId = 0 }, { slot = 10, link = LINK, status = "better", best = best, cur = best, curId = 1 },
    { slot = 9, link = LINK, status = "ok", cur = best, curId = 1891, top = true }, { slot = 15, link = LINK, status = "none", curId = 0 } }
end
ns.EnchantPick = function(_, x) return x.best end
local owned = {}
ns.OwnedCount = function(_, id) return owned[id] or 0 end
ns.AHPrice = function(_, id) return 100 end
ns.VendorPrice = function() return nil end
ns.EnchantMakers = function() return {} end

-- Le calcul partagé avec la page Équipement
local need = ns:EnchantNeeds(best)
check("ce qu'il faut : les composants de la recette, rien en stock", #need.rows == #rec.reag / 2 and need.all == false and need.rows[1].have == 0, #need.rows)
local each = 0
for i = 2, #rec.reag, 2 do each = each + rec.reag[i] * 100 end
check("… au prix de l'hôtel des ventes", need.cost == each and need.unknown == 0, need.cost)
owned[m1] = n1
local need2 = ns:EnchantNeeds(best)
check("un composant en stock : il ne coûte plus", need2.cost == each - n1 * 100 and need2.rows[1].have == n1, need2.cost)

local list = ns._EnchantPieces()
check("trois pièces sur la page (celle sans bonus utile n'y est pas)", #list == 3, #list)
-- (le stock d'un composant ne sert qu'une fois : deux pièces veulent le même enchantement)
local cost, unknown, lacking = ns._EnchantShopping()
check("reste à acheter : le stock n'est compté qu'une fois pour les deux pièces", cost == 2 * each - n1 * 100 and unknown == 0 and lacking == #rec.reag / 2, cost)
check("… alors que les deux lignes, vues seules, diraient moins", need2.cost * 2 < cost)

ns:ShowHub("enchants"); RunTimers()
check("la page s'ouvre", hub.page == "enchants", hub.page)
local L = hub.list
local heads, byKey, mats = {}, {}, 0
for _, d in ipairs(L) do
  if d.header then heads[#heads + 1] = d.header .. " " .. tostring(d.count) end
  if d.key then byKey[d.key] = d end
  if d.key and d.key:find("^enchm:5:") then mats = mats + 1 end
end
check("trois parties : à poser, à améliorer, au mieux", table.concat(heads, " | ") == "À poser 1 | À améliorer 1 | Au mieux 1", table.concat(heads, " | "))
local p5, p10, p9 = byKey["ench:5"], byKey["ench:10"], byKey["ench:9"]
check("pièce sans bonus : l'enchantement conseillé, « rien de posé », ce qu'il coûte", p5 and p5.title:find(ns:EnchantName(best), 1, true) and p5.sub:find("rien de posé", 1, true)
  and p5.right == ns.MoneyText(need2.cost), p5 and (p5.sub .. " / " .. tostring(p5.right)))
check("pièce à améliorer : « à la place de … »", p10 and p10.sub:find("à la place de", 1, true) ~= nil, p10 and p10.sub)
check("pièce au mieux : son bonus, l'étoile", p9 and p9.right:find("★", 1, true) ~= nil and p9.title:find(ns:EnchantName(best), 1, true), p9 and p9.right)
check("ses composants, un par ligne, sous la pièce", mats == #rec.reag / 2, mats)
local c1 = byKey["enchm:5:" .. m1]
check("composant en stock : coché, « n / n »", c1 and c1.right == "✓" and c1.sub:find("^" .. n1 .. " / " .. n1) ~= nil, c1 and c1.sub)
local other
for i = 3, #rec.reag, 2 do other = other or byKey["enchm:5:" .. rec.reag[i]] end
check("composant qui manque : son prix", other and other.right ~= "✓" and other.right ~= "" and other.sub:find("^0 / ") ~= nil, other and other.right)
check("personne chez toi : la démarche, entière dans l'infobulle", byKey["ench?:5"] and ns.isStr(byKey["ench?:5"].tip) and not byKey["ench?:5"].tip:find("|c", 1, true))
check("un clic sur la pièce : la page Équipement", type(p5.onClick) == "function")
p5.onClick(); check("… ouverte", hub.page == "gear", hub.page)

-- Artisans de la guilde : une ligne chacun, un clic prépare le message (rien ne part)
local told
local realWhisper = ns.WhisperReady
ns.WhisperReady = function(who, text) told = { who, text } end
ns.EnchantMakers = function() return { { name = "Zed", raw = "Zed Loin", online = true }, { name = "Alba", raw = "Alba Lune", online = false } } end
ns:ShowHub("enchants"); RunTimers()
byKey = {}
for _, d in ipairs(hub.list) do if d.key then byKey[d.key] = d end end
local z = byKey["enchw:5:Zed"]
check("artisan en ligne : sa ligne, « en ligne »", z and z.right == "en ligne" and byKey["enchw:5:Alba"].right == "hors ligne", z and z.right)
check("… à la place de la démarche", byKey["ench?:5"] == nil)
z.onClick()
check("clic : le message prêt pour lui, avec ce qui manque", told and told[1] == "Zed Loin" and ns.isStr(told[2]) and told[2] ~= "", told and told[2])
ns.WhisperReady = realWhisper

-- Tout en stock : « Tu as tout », rien à acheter
for i = 1, #rec.reag, 2 do owned[rec.reag[i]] = rec.reag[i + 1] * 2 end
local c2, _, l2 = ns._EnchantShopping()
check("tout en stock pour les deux pièces : rien à acheter", c2 == 0 and l2 == 0, c2)
ns:ShowHub("enchants"); RunTimers()
for _, d in ipairs(hub.list) do if d.key == "ench:5" then check("la pièce dit « Tu as tout »", d.right == "Tu as tout", d.right) end end

-- Le bouton « Tout dans mes courses »
ns:CraftListClear()
local said
local realNotice = ns.Notice
ns.Notice = function(t) said = t end
ns.OpenCraftList = function() end
ns:EnchantsShop()
check("tout dans mes courses : la recette comptée deux fois, un mot pour le dire", ns:CraftListGet(spell) == 2 and ns.isStr(said), tostring(said))
ns:CraftListClear(); ns.Notice = realNotice

-- Tout au mieux, puis rien à enchanter
ns.EnchantAdvice = function() return { { slot = 9, link = LINK, status = "ok", cur = best, curId = 1891 } } end
ns:ShowHub("enchants"); RunTimers()
check("tout au mieux : une seule partie, sans bouton de courses", #ns._EnchantPieces() == 1 and hub.list[1].header == "Au mieux")
ns.EnchantAdvice = function() return {} end
ns:ShowHub("enchants"); RunTimers()
check("aucune pièce : la page le dit, sans erreur", #hub.list == 1 and ns.isStr(hub.list[1].title))
ns.EnchantAdvice = function() error("lecture impossible") end
check("conseil illisible : page vide, pas d'erreur", pcall(function() ns:ShowHub("enchants"); RunTimers() end) and #ns._EnchantPieces() == 0)

-- Accueil : la case « Enchanter » mène à cette page
ns.EnchantAdvice, ns.EnchantPick, ns.OwnedCount, ns.AHPrice, ns.EnchantMakers = realAdvice, realPick, realOwned, realPrice, realMakers
local real = ns.MissingEnchants
ns.MissingEnchants = function() return { 5 } end
for _, d in ipairs(ns._HomeTodo()) do
  if d.key == "todo:ench" then d.onClick(); check("accueil : « Enchanter » ouvre la page", hub.page == "enchants", hub.page) end
end
ns.MissingEnchants = real

-- (27/12/2026) Le haut de la page dit pour quelle spé et quelle liste les conseils sont faits
do
  local hub = WFOHubFrame
  ns:SetBisMode("pvp"); ns:ShowHub("enchants")
  local a = tostring(hub.pageSub._text)
  ns:SetBisMode("pre"); ns:ShowHub("enchants")
  local b = tostring(hub.pageSub._text)
  local okA, okB = a:find("Conseils pour ", 1, true) and a:find("liste PvP", 1, true), b:find("liste Avant raid", 1, true)
  if not (okA and okB) then fails = fails + 1; print("ÉCHEC mention de la liste suivie : " .. a .. " // " .. b) end
end

-- (27/12/2026, « main droite alors que j'ai une arme à deux mains ? ») L'arme à deux mains porte son nom
do
  local hub = WFOHubFrame
  local keepA, keepL = ns.EnchantAdvice, ns.GetEquipLoc
  local TWO, ONE = "|cffffffff|Hitem:2::::::::60|h[Hallebarde]|h|r", "|cffffffff|Hitem:3::::::::60|h[Dague]|h|r"
  ns.GetEquipLoc = function(l) return l == TWO and "INVTYPE_2HWEAPON" or l == ONE and "INVTYPE_WEAPON" or keepL(l) end
  local function title(link)
    ns.EnchantAdvice = function() return { { slot = 16, link = link, status = "ok", cur = ns.EnchantByEffect(1891), curId = 1891, top = true } } end
    ns:ShowHub("enchants"); RunTimers()
    for _, r in ipairs(hub.list or {}) do if r.key == "ench:16" then return tostring(r.title) end end
    return "?"
  end
  local a, b = title(TWO), title(ONE)
  if not (a:find("^Deux mains · ") and b:find("^Main droite · ")) then fails = fails + 1; print("ÉCHEC nom de l'emplacement d'arme : " .. a .. " // " .. b) end
  ns.EnchantAdvice, ns.GetEquipLoc = keepA, keepL
end

if fails > 0 then print("ÉCHEC " .. fails .. " vérification(s)") os.exit(1) else print("OK page Mes enchantements") end
