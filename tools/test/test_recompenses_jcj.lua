-- Page « Récompenses » de l'onglet JcJ : objets contre honneur et marques (22/12/2026)
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. (v ~= nil and ("  · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
local honor, bag = 15559, { [20559] = 30 }
C_CurrencyInfo = C_CurrencyInfo or {}
C_CurrencyInfo.GetCurrencyInfo = function(id) return id == 1792 and { quantity = honor, name = "Points d’honneur" } or nil end
C_Item.GetItemCount = function(id) return bag[id] or 0 end
ns.BigNum = function(n) return tostring(n) end
ns.PvPRank = function() return 10 end
-- Étal du vendeur : une monture, payée en honneur et en marques
GetMerchantNumItems = function() return 1 end
GetMerchantItemLink = function() return "|Hitem:29466::|h[Kodo]|h" end
GetMerchantItemCostInfo = function() return 2 end
GetMerchantItemCostItem = function(_, j) if j == 1 then return 1, 8000, nil, "Points d’honneur" end return 1, 30, nil, "Marque d'honneur du bassin d'Arathi" end
FireEvent("MERCHANT_SHOW"); RunTimers()
check("monture du vendeur relevée", ns.db.pvpShop and ns.db.pvpShop[29466] ~= nil, ns.db.pvpShop and ns.db.pvpShop[29466])
local function page()
  ns:ShowHub("pvpshop"); RunTimers()
  local g, cur = {}, nil
  for _, r in ipairs(WFOHubFrame.list) do if r.header then cur = {}; g[r.header] = cur elseif cur then cur[#cur + 1] = r end end
  return g
end
local OTHER = "Autres objets des vendeurs"
local function rank(g, r) for h, l in pairs(g) do if h:find("^Rang " .. r .. " ") then return l, h end end end
local g = page()
check("titre et réserves", WFOHubFrame.pageTitle._text == "Récompenses JcJ" and WFOHubFrame.pageSub._text:find("15559 honneur", 1, true) and WFOHubFrame.pageSub._text:find("Arathi 30", 1, true) ~= nil, WFOHubFrame.pageSub._text)
local heads = {}
for _, r in ipairs(WFOHubFrame.list) do if r.header and r.header:find("^Rang") then heads[#heads + 1] = tonumber(r.header:match("%d+")) end end
check("un titre par rang, du plus haut au plus bas", table.concat(heads, " ") == "14 13 12 10 9 8 4 3" or table.concat(heads, " ") == "14 13 12 10 9 8 4 3 2", table.concat(heads, " "))
local r13, h13 = rank(g, 13)
local _, h10 = rank(g, 10)
check("rang 13 : les sceaux de tête et de torse d'abord, puis les pièces", r13[1].id == 275238 and r13[2].id == 275241 and r13[1].sub:find("2650", 1, true) and r13[3] ~= nil)
check("rang atteint ou non", h10:find("atteint", 1, true) and not h13:find("atteint", 1, true), h10)
local bad, wear, near = 0, 0, 0
for h, l in pairs(g) do
  for _, r in ipairs(l) do
    local d = r.id and ns.DBItem(r.id)
    if d and h ~= OTHER then
      if r.right == "à ta portée" then near = near + 1; if not ns.PvPCanBuy(d) or ns:PvPRankRequired(d) > 10 then bad = bad + 1 end end
      if not ns:CanWear(d, 60) then wear = wear + 1 end
    end
  end
end
check("« à ta portée » : assez d'honneur, de marques et de rang", bad == 0 and near > 0, near)
check("seulement ce que ta classe porte", wear == 0, wear)
check("autres objets du vendeur : la monture, à ta portée", g[OTHER] and g[OTHER][1].id == 29466 and g[OTHER][1].right == "à ta portée")
-- Sous-menu : une ligne par vue dans la liste de gauche (23/12/2026)
local hub = WFOHubFrame
local AISLE = { seals = "Sceaux", arms = "Armes et boucliers", other = "Autres", armor = "Armures" } -- (01/01/2027 : des boutons en haut de la boutique)
local function nav(k)
  local a = AISLE[k:match("^pvpshop:(.+)$") or ""]
  if k == "pvpshop" or a then k = "pvpshop:shop" end
  local b = hub.navButtons[k]; b._scripts.OnClick(b, "LeftButton"); RunTimers()
  if a then PickChoice(hub.toolButtons[0], a); RunTimers() end
end
local function read()
  local out, cur = {}, nil
  for _, r in ipairs(hub.list) do if r.header then cur = {}; out[r.header] = cur; out[#out + 1] = r.header elseif cur then cur[#cur + 1] = r end end
  return out
end
local function plain(x) return (tostring(x):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
nav("pvpshop:seals")
local ids, wishable = 0, true
for _, r in ipairs(hub.list) do if r.id then ids = ids + 1; if r.noWish then wishable = false end end end
check("Sceaux : les huit, ajoutables aux souhaits", ids == 8 and wishable and hub.pageTitle._text == "Récompenses JcJ · Sceaux", ids)
check("la vue ouverte allumée, pas sa page", hub.navButtons["pvpshop:shop"].active and hub.navButtons.pvpshop.subOn == true)
nav("pvpshop:arms"); local badArm = 0
for _, r in ipairs(hub.list) do local d = r.id and ns.DBItem(r.id); if d and d.cls ~= 2 and d.loc ~= "INVTYPE_SHIELD" and d.loc ~= "INVTYPE_HOLDABLE" and not d.loc:find("RANGED") and d.loc ~= "INVTYPE_RELIC" then badArm = badArm + 1 end end
check("Armes : que des armes", #hub.list > 3 and badArm == 0, badArm)
nav("pvpshop:other"); check("Autres objets : la monture", read()["Autres objets des vendeurs"][1].id == 29466)
-- Retour en arrière : la vue d'avant, puis la page entière sans filtre
check("Précédent : revient à la vue d'avant", ns._HubGo(-1) and ns._HubGo(-1) and hub.pageTitle._text:find("Armes", 1, true) ~= nil)
nav("pvpshop"); check("clic sur Récompenses : la page entière", hub.navButtons["pvpshop:shop"].active and #read() > 6, #read())
-- À réunir
nav("pvpshop:goal"); local g2 = read()
check("rien de choisi : comment faire", g2["Choisis ce que tu veux"] ~= nil and g2["Ton armure épique · 0/8"] ~= nil, table.concat(g2, " / "))
local w = ns:Wishlist()
-- Un sceau seul, puis avec une arme : l'honneur s'additionne
local row; nav("pvpshop:seals"); for _, r in ipairs(hub.rows) do if r._shown and r.data and r.data.id == 275241 then row = r end end
row._scripts.OnClick(row, "RightButton"); check("clic droit sur un sceau : dans tes souhaits", w[275241] == true)
w[272594] = true; nav("pvpshop:goal"); g2 = read()
local H = ns._HeroFrame; local function M(i) local r = H.side.rows[i]; return r:IsShown() and r or nil end
check("sceau + arme : 14 650 honneur, 10 marques", H:IsShown() and H.line._text == "Tu as 15559 sur 14650" and H.title._text == "10 marques" and M(1).right._text == "0 / 10" and M(1).sub._text:find("4 victoires", 1, true) and not M(2), H.title._text .. " " .. M(1).sub._text)
-- Le total à farmer reste en haut, en chiffres : honneur et marques qui manquent, déjà possédés déduits
w[272601] = true; nav("pvpshop:goal")
check("total : l'honneur et les marques qui manquent", H.title._text == "21591 honneur + " .. (ns.PvPWantOf(w).marks[20560] - (bag[20560] or 0) + 10) .. " marques" and M(2) ~= nil, H.over._text .. " : " .. H.title._text .. " / " .. H.stats[1].value._text .. " " .. H.stats[1].label._text)
check("fiche : le rang qu'il faut pour tout prendre, et le tien", H.todo._text:find("^Rang 14 nécessaire, tu es %d") ~= nil, H.todo._text)
check("fiche : le rang demandé est celui du plus exigeant", ns.PvPWantRank(ns.PvPWantOf({ [275241] = true })) == 13 and ns.PvPWantRank(ns.PvPWantOf({ [29466] = true })) == 0)
check("total : rien ne se répète dans la liste", hub.list[1].header == "Ce que tu veux", hub.list[1].header)
w[272601] = nil; nav("pvpshop:goal")
-- L'épique qui se sert du sceau voulu : compté une seule fois
local epic; for id in pairs(ns.ITEMS_DB) do local d = ns.DBItem(id); local c = d and d.src and ns.PvPCost(d); if c and c.seal and c.seal[1] == 275241 and ns:CanWear(d, 60) and d.fac ~= 1 then epic = epic and math.min(epic, id) or id end end
w[272594] = nil; w[epic] = true
check("sceau et épique du même emplacement : un seul sceau compté", ns.PvPWantOf(w).honor == ns.PvPCost(ns.DBItem(epic)).honor, ns.PvPWantOf(w).honor)
bag[275241] = 1; check("sceau déjà là : il ne reste que la bleue", ns.PvPWantOf(w).honor == ns.PvPCost(ns.DBItem(epic)).honor and ns.PvPWantOf(w).honor == 9000, ns.PvPWantOf(w).honor); bag[275241] = nil
wipe(w); w[29466] = true; check("monture du vendeur : comptée aussi", ns.PvPWantOf(w).honor == 8000 and ns.PvPWantOf(w).marks[20559] == 30)
-- Toute l'armure épique d'un clic
wipe(w); nav("pvpshop:goal"); for _, r in ipairs(hub.list) do if r.key == "goal:epic" then r.onClick() end end
local n = 0; for _ in pairs(w) do n = n + 1 end
check("toute l'armure épique : huit pièces voulues, un seul total", n == 8 and H.line._text == "Tu as 15559 sur 75850" and H.title._text == "60291 honneur + 65 marques" and read()["Ton armure épique · 0/8"] == nil, H.line._text)
nav("pvpshop"); check("page entière : le total en tête", read()["À réunir"][1].right == "8" and read()["À réunir"][1].sub:find("60291 honneur", 1, true), read()["À réunir"][1].sub)
-- Déjà acheté : plus parmi ce qu'il y a à prendre (23/12/2026)
do
  local MINE = "Déjà à toi"
  local function where(id) local g = read(); for h, l in pairs(g) do if type(h) == "string" then for _, r in ipairs(l) do if r.id == id then return h, r end end end end end
  bag[epic] = 1; nav("pvpshop:seals")
  local h, r = where(275241); check("épique de tête à toi : son sceau n'est plus proposé", h == MINE and r.right == "Tu as l'épique", h)
  h = where(275238); check("les autres sceaux restent", h ~= nil and h ~= MINE, h)
  nav("pvpshop:armor"); h = where(epic); check("l'épique elle-même : à part, en bas", h == MINE and hub.list[#hub.list].header == nil and read()[#read()] == MINE, h)
  local blue = ns._PvPBlueOf(ns.DBItem(epic)); h, r = where(blue.id); check("sa pièce bleue non plus", h == nil or h == MINE and r.right == "Tu as l'épique", h)
  wipe(w); w[275241] = true; w[blue.id] = true; check("dans tes souhaits : plus rien à payer", ns.PvPWantOf(w).honor == 0, ns.PvPWantOf(w).honor)
  local again = false; for _, g in ipairs(ns:PvPGear()) do if g.d.id == epic or g.d.id == blue.id then again = true end end
  check("Mon JcJ : plus dans les meilleures pièces", not again)
  bag[epic] = nil; bag[275241] = 1; nav("pvpshop:seals"); h, r = where(275241); check("sceau dans tes sacs : à part aussi", h == MINE and r.right == "Tu l'as", h); bag[275241] = nil
  bag[29466] = 1; nav("pvpshop:other"); h = where(29466); check("monture déjà là : à part", h == MINE, h); bag[29466] = nil
end
-- Les autres pages : liste de souhaits et recherche d'équipement
wipe(w); w[275241] = true; w[272594] = true
ns:ShowHub("wish"); RunTimers()
local seal; for _, r in ipairs(hub.list) do if r.id == 275241 then seal = r end end
check("liste de souhaits : le rang nécessaire devant le prix", plain(seal.sub):find("^rang 13 · ") ~= nil, plain(seal.sub))
check("liste de souhaits : le sceau, son prix et le total", seal and plain(seal.sub):find("2650 honneur", 1, true) and ns._HeroFrame.line._text:find("^À farmer"), ns._HeroFrame.line._text)
ns:ShowHub("gear"); RunTimers(); hub.topTab = nil
seal = nil; for _, r in ipairs(ns._PlanLists.wish()) do if r.id == 275241 then seal = r end end
check("page Équipement : le sceau aussi", seal ~= nil and seal.right == "Sceau")
hub.planTab = "wish"; if ns._PlanList then local ok, e = pcall(ns._PlanList); check("liste de la page Équipement dessinée", ok, not ok and e or nil) end
check("action d'un objet hors de la base : pas d'erreur", not ns.SetPieceAction or pcall(ns.SetPieceAction, 275241))
ns:ShowHub("pvp"); RunTimers()
local home = read(); check("Mon JcJ : ce qu'il faut réunir, clic vers la vue", home["À réunir"] and home["À réunir"][1].title == "Honneur" and home["À réunir"][1].pct ~= nil)
home["À réunir"][1].onClick(); check("… ouvre À réunir", hub.page == "pvpshop" and hub.navButtons["pvpshop:goal"].active)
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") end
