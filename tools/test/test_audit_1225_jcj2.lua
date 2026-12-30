-- Audit du 25/12/2026, seconde vague : JcJ (rang dit partout où une pièce hors de portée est montrée, objet refusé par le
-- vendeur, prix amputé, pièce déjà à toi, rangs des ensembles). Cas de référence : chasseur orc 60, Maîtrise des bêtes, rang 11.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h", ""):gsub("|h", "")) end
local RANK, HONOR, BAG = 11, 2000, {}
C_MajorFactions = { GetMajorFactionProgressionInfo = function(id) if id == 2800 then return { renownLevel = RANK, renownReputationEarned = 500, renownLevelThreshold = 2500,
  currentWeekProgressiveMaxLevel = 12, maxLevel = 14 } end end }
C_CurrencyInfo = C_CurrencyInfo or {}
C_CurrencyInfo.GetCurrencyInfo = function(id) return id == 1792 and { quantity = HONOR, name = "Points d'honneur" } or nil end
local count0 = C_Item.GetItemCount
C_Item.GetItemCount = function(id, ...) return BAG[id] or (count0 and count0(id, ...)) or 0 end
local function rowById(id) for _, r in ipairs(WFOHubFrame.list) do if r.id == id then return r end end end
local function tip(id, owner)
  local t = { out = {} }
  function t:GetTooltipData() return {} end
  function t:AddLine(l) self.out[#self.out + 1] = clean(l) end
  function t:AddDoubleLine(a, b) self.out[#self.out + 1] = clean(a) .. " || " .. clean(b) end
  function t:GetName() return "WFOTestTip" end
  if owner then t.GetOwner = function() return owner end end
  t.GetItem = function() return "x", "|cff0070dd|Hitem:" .. id .. "::::::::60:::::|h[" .. tostring(ns.ITEMS_NAME[id]) .. "]|h|r" end
  ns._OnTooltipItem(t)
  return t.out
end
local function lineOf(out, word) for _, l in ipairs(out) do if l:find(word, 1, true) then return l end end end
ns:ShowHub("bis"); RunTimers()
local HELM, BLUEHELM, SEALHEAD, BOW, KODO, AXE = 272531, 272491, 275241, 272594, 29466, 272601

-- 1. Tableau BiS : chaque case d'une récompense de rang dit son rang, dans les trois listes
do
  local n, bad, late = 0, nil, 0
  for _, l in ipairs({ "pvp", "pre", "raid" }) do
    ns.ShowBis("HUNTER_BM", l); RunTimers()
    local D = ns._BisDoll()
    for _, r in ipairs(ns.BisBoard("HUNTER_BM", l).rows) do
      for _, x in ipairs(r.items) do if ns:PvPRankRequired(x.d) > 11 then late = late + 1 end end
    end
    -- (mannequin : la provenance, rang compris, est au survol de chaque case et de chaque autre choix)
    local all = {}
    for _, b in pairs(D.cells) do all[#all + 1] = b end
    for _, b in ipairs(D.picks) do all[#all + 1] = b end
    for _, b in ipairs(all) do
      local d = b._shown and b.data and ns.DBItem(b.data.id)
      local need = d and ns:PvPRankRequired(d) or 0
      if need > 0 then
        n = n + 1
        local s = tostring(b.from)
        if not clean(s):find("rang " .. need, 1, true) or (s:find("ffa64d", 1, true) ~= nil) ~= (need > 11) then bad = b.data.id .. " " .. s end
      end
    end
  end
  check("BiS : le rang dans chaque case JcJ (" .. n .. " cases, " .. late .. " pièces au-dessus du rang 11)", n > 3 and late > 0 and not bad, bad)
end

-- 2. Infobulle : « Meilleur : » dit le rang ; sur une page, le rang est à côté du prix
do
  local keep = EQUIPPED[1]
  ns:SetBisMode("pvp") -- (chasseur en liste JcJ : le cas du propriétaire)
  EQUIPPED[1] = LINK(BLUEHELM); ns:InvalidateCaches("equip")
  local best = lineOf(tip(BLUEHELM), "Meilleur : ")
  check("« Meilleur : » : le rang 13 à côté du nom", best and best:find("(rang 13)", 1, true), best)
  RANK = 13; ns:InvalidateCaches("equip")
  best = lineOf(tip(BLUEHELM), "Meilleur : ")
  check("rang atteint : plus de mention", not (best and best:find("(rang", 1, true)), best)
  RANK = 11; ns:InvalidateCaches("equip")
  EQUIPPED[1] = keep; ns:InvalidateCaches("equip")
  local hub = { GetName = function() return "WFOHubFrame" end }
  local owner = { tipHas = { source = true, best = true, craft = true, sell = true, bis = true }, GetParent = function() return hub end }
  local l = lineOf(tip(BOW, owner), "Prix JcJ")
  check("infobulle sur une page : le rang avec le prix", l and l:find("rang 14", 1, true), l)
end

-- 3. Objet refusé par le vendeur : ni « à ta portée », ni « à prendre » sur l'accueil
local cost, link, usable = { { 8000, "Points d’honneur" }, { 30, "Marque d'honneur du bassin d'Arathi" } }, "|Hitem:" .. KODO .. "::|h[Kodo]|h", false
GetMerchantNumItems = function() return 1 end
GetMerchantItemLink = function() return link end
GetMerchantItemCostInfo = function() return #cost end
GetMerchantItemCostItem = function(_, j) return 1, cost[j][1], nil, cost[j][2] end
C_MerchantFrame = { GetItemInfo = function() return { name = "x", isUsable = usable } end }
local w, kept = ns:Wishlist(), {}
for k in pairs(w) do kept[k] = true end
wipe(w)
do
  HONOR, BAG[20559], w[KODO] = 20000, 40, true
  local function home() ns:ShowHub("home"); RunTimers(); for _, r in ipairs(ns._HomeTodo and ns._HomeTodo() or WFOHubFrame.list) do if r.key == "todo:pvp" then return r end end end
  FireEvent("MERCHANT_SHOW"); RunTimers()
  ns._ShopOpen("goal"); RunTimers()
  local r = rowById(KODO)
  check("À réunir : refusé par le vendeur, avec l'explication", r and r.right == "refusé par le vendeur" and r.extraTip ~= nil, r and r.right)
  check("la règle de l'accueil ne le compte plus", ns._PvPEnough(ns.PvPItemCost(KODO)) == false)
  check("accueil : pas de récompense à prendre", home() == nil)
  ns._ShopOpen("other"); RunTimers()
  r = rowById(KODO)
  check("Autres objets : refusé par le vendeur, en orange", r and r.right == "refusé par le vendeur" and r.rightColor[1] == 1, r and r.right)
  usable = true
  FireEvent("MERCHANT_SHOW"); RunTimers()
  ns._ShopOpen("goal"); RunTimers()
  check("accepté à la visite suivante : à ta portée", rowById(KODO).right == "à ta portée" and rowById(KODO).extraTip == nil, rowById(KODO).right)
  check("accueil : une récompense à prendre", home() ~= nil)
  check("et compté comme achetable", ns._PvPEnough(ns.PvPItemCost(KODO)) == true)
  wipe(w)
end

-- 4. Marque pas encore chargée : le prix connu reste, et l'étal est relu
do
  link, cost = "|Hitem:" .. AXE .. "::|h[Arme]|h", { { 22500, "Points d’honneur" }, { 20, "Marque d’honneur de la vallée d’Alterac" } }
  FireEvent("MERCHANT_SHOW"); RunTimers()
  local full = ns.db.pvpCosts[AXE]
  cost[2][2] = nil
  FireEvent("MERCHANT_SHOW")
  check("nom de la marque manquant : le prix entier reste", full and full:find("Alterac", 1, true) and ns.db.pvpCosts[AXE] == full, ns.db.pvpCosts[AXE])
  ns.db.pvpCosts[AXE] = nil
  FireEvent("MERCHANT_SHOW")
  check("jamais lu : rien d'écrit", ns.db.pvpCosts[AXE] == nil)
  cost[2][2] = "Marque d’honneur de la vallée d’Alterac"
  RunTimers()
  check("relu une seconde après", ns.db.pvpCosts[AXE] == full, ns.db.pvpCosts[AXE])
  cost[2][2] = nil; ns.db.pvpCosts[AXE] = nil
  FireEvent("MERCHANT_SHOW"); FireEvent("MERCHANT_CLOSED")
  cost[2][2] = "Marque d’honneur de la vallée d’Alterac"
  RunTimers()
  check("vendeur fermé entre-temps : pas de relecture", ns.db.pvpCosts[AXE] == nil)
end

-- 5. Équipement › Souhaits : le sceau dit son rang
do
  HONOR, w[SEALHEAD] = 3000, true
  ns:ShowHub("gear"); RunTimers()
  local function seal() for _, r in ipairs((ns._PlanLists.wish())) do if r.id == SEALHEAD then return clean(r.sub) end end end
  check("sceau de tête : rang 13", tostring(seal()):find("rang 13", 1, true), seal())
  RANK = 13
  check("rang atteint : plus de mention", not tostring(seal()):find("rang", 1, true), seal())
  RANK = 11; wipe(w)
end

-- 6. Ensembles : les rangs de Forever, tels que les pièces les demandent
do
  for _, s in ipairs(ns.SET_CATALOG) do
    local blue, epic = s.sub == "Rangs 7 à 10 (rare)", s.sub == "Rangs 12 et 13 (épique)"
    if blue or epic then
      local lo, hi = 99, 0
      for _, id in ipairs(s.i) do local r = ns:PvPRankRequired(ns.DBItem(id)); lo, hi = math.min(lo, r), math.max(hi, r) end
      if blue and hi ~= 0 or epic and (lo ~= 9 or hi ~= 13) then check("ensemble " .. s.id .. " : rangs " .. lo .. " à " .. hi, false) end
    end
  end
  ns:ShowHub("sets"); ns._SetsView.tier = "pvpe"; ns:ShowHub("sets"); RunTimers()
  local n, bad = 0, nil
  for _, r in ipairs(WFOHubFrame.list) do if r.key and r.key:find("^set:") then n = n + 1; if not r.sub:find("Rangs 9 à 13 (épique)", 1, true) then bad = r.sub end end end
  check("ensembles épiques : rangs 9 à 13 (" .. n .. ")", n > 0 and not bad, bad)
  ns._SetsView.tier = false
end

-- 7. Pièce déjà à toi : ni prix, ni « À farmer »
do
  check("pas à toi : le prix dans l'infobulle", lineOf(tip(HELM), "Prix JcJ") ~= nil and ns.PvPCostLines(ns.DBItem(HELM)) ~= nil)
  BAG[HELM] = 1
  check("à toi : plus de prix ni de « À farmer »", lineOf(tip(HELM), "Prix JcJ") == nil and ns.PvPCostLines(ns.DBItem(HELM)) == nil)
  check("préparé pour un autre personnage : le détail reste", ns.PvPCostLines(ns.DBItem(HELM), true) ~= nil)
  BAG[HELM] = nil
end

-- 8. Anglais : « overall », plus « en all » ; rang et ensembles traduits
do
  local keepL, keepC = ns.LANG, ns.Confort
  ns.Confort = function(self, k) if k == "tipMode" then return "both" end return keepC(self, k) end
  ns:InvalidateCaches("equip")
  local fr = table.concat(tip(HELM), "\n")
  check("français : « en tout »", fr:find("en tout)", 1, true), fr)
  ns.LANG = "en"; ns:InvalidateCaches("equip")
  local en = table.concat(tip(HELM), "\n")
  check("anglais : « overall »", en:find("overall)", 1, true) and not en:find("en all", 1, true) and not en:find("en tout", 1, true), en)
  ns.LANG, ns.Confort = keepL, keepC
  ns:InvalidateCaches("equip")
end
for k in pairs(kept) do w[k] = true end
print(fails == 0 and "AUDIT JCJ, SECONDE VAGUE : TOUT OK" or (fails .. " échec(s)"))
if fails > 0 then error(fails .. " échec(s)") end
