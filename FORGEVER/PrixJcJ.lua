local ADDON, ns = ...

-- Prix JcJ des pièces d'équipement (honneur, marques, sceaux), lus chez le vendeur JcJ quand tu l'ouvres, puis montrés
-- dans l'infobulle avec sa source (score dans les infobulles, ou « D'où vient l'objet »). Gardés pour tous tes personnages.
local function costs()
  ns.db.pvpCosts = type(ns.db.pvpCosts) == "table" and ns.db.pvpCosts or {}
  return ns.db.pvpCosts
end
-- Le reste de l'étal (montures, potions, tabards…) : objet → prix, dès qu'il se paie en honneur ou en marques, pour la page
-- « Récompenses » de l'onglet JcJ
local parse
local function shop()
  ns.db.pvpShop = type(ns.db.pvpShop) == "table" and ns.db.pvpShop or {}
  return ns.db.pvpShop
end
-- (rend vrai s'il a manqué le nom d'une monnaie : à relire)
local function read()
  if not (ns.db and GetMerchantNumItems and GetMerchantItemCostInfo and GetMerchantItemCostItem and GetMerchantItemLink) then return end
  local t, again
  for i = 1, GetMerchantNumItems() or 0 do
    local link = GetMerchantItemLink(i)
    local id = ns.isStr(link) and tonumber(link:match("item:(%d+)") or "")
    local d = id and ns.DBItem and ns.DBItem(id)
    local n = id and (GetMerchantItemCostInfo(i) or 0) or 0
    local gear = d and ((d.src or ""):sub(1, 1) == "p" or d.pvpOld)
    -- Ce que ce personnage ne peut pas encore utiliser (rang, niveau, monte) : dit par le jeu à l'étal, gardé par
    -- personnage ; « à ta portée » ne s'écrit plus pour ces objets-là (une monture au rang 0, 24/12/2026)
    if id and ns.charKey then
      local usable
      if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
        local okI, info = pcall(C_MerchantFrame.GetItemInfo, i)
        if okI and type(info) == "table" then usable = info.isUsable end
      elseif GetMerchantItemInfo then
        local okI, _, _, _, _, _, _, can = pcall(GetMerchantItemInfo, i)
        if okI then usable = can end
      end
      if usable ~= nil then
        ns.db.pvpShopLocked = type(ns.db.pvpShopLocked) == "table" and ns.db.pvpShopLocked or {}
        local mine = ns.db.pvpShopLocked[ns.charKey]
        if type(mine) ~= "table" then mine = {}; ns.db.pvpShopLocked[ns.charKey] = mine end
        mine[id] = (usable == false or usable == 0) and true or nil
      end
    end
    if id and ns.isNum(n) and n > 0 then
      local parts, missing = {}, false
      for j = 1, n do
        local ok, _, value, clink, cname = pcall(GetMerchantItemCostItem, i, j)
        if ok and ns.isNum(value) and value > 0 then
          local name = ns.isStr(cname) and cname or (ns.isStr(clink) and clink:match("%[(.-)%]")) or nil
          if name then parts[#parts + 1] = value .. " " .. name else missing = true end
        elseif not ok then missing = true end
      end
      local text = table.concat(parts, " + ")
      -- (marque pas encore chargée par le jeu : un prix amputé ne remplace pas le vrai, 25/12/2026)
      if missing then again = true
      elseif #parts > 0 and gear then
        t = t or costs()
        local fresh = t[id] == nil
        t[id] = text
        if fresh and d.pvpOld and ns.DBForget then ns.DBForget(id); if ns.InvalidateCaches then pcall(ns.InvalidateCaches, ns, "equip") end end
      elseif #parts > 0 and parse(text) then shop()[id] = text end
    end
  end
  return again
end
local f = CreateFrame("Frame")
for _, e in ipairs({ "MERCHANT_SHOW", "MERCHANT_UPDATE", "MERCHANT_CLOSED" }) do pcall(f.RegisterEvent, f, e) end
-- Lecture incomplète : refaite une seconde après, trois fois au plus, tant que le vendeur est ouvert
local open, tries, waiting = false, 0, false
local function look()
  local ok, again = pcall(read)
  if not (ok and again) or waiting or tries >= 3 or not (C_Timer and C_Timer.After) then return end
  tries, waiting = tries + 1, true
  C_Timer.After(1, function()
    waiting = false
    if not open then return end
    look()
    if ns.RefreshHubSoon then ns:RefreshHubSoon("pvpshop") end
  end)
end
f:SetScript("OnEvent", function(_, e)
  if e == "MERCHANT_CLOSED" then open = false; return end
  if e == "MERCHANT_SHOW" then tries = 0 end
  open = true
  look()
end)

---------------------------------------------------------------------------
-- Ce qu'il faut farmer pour une récompense JcJ (22/12/2026, « rien ne me dit ce que je dois farmer comme marque/honneur si je
-- les ajoute à mes souhaits ») : son prix, ce que tu as, ce qu'il te manque.
---------------------------------------------------------------------------
local WSG, AB, AV, DI = 20558, 20559, 20560, 274895 -- marques d'honneur (objets du client Forever)
local HONOR = 1792 -- (« Points d'honneur », CurrencyTypes)
local BG = {
  [WSG] = { "Goulet", "Warsong", "Goulet des Chanteguerres", "Warsong Gulch", { "chanteguerres", "warsong" } },
  [AB] = { "Arathi", "Arathi", "Bassin d'Arathi", "Arathi Basin", { "arathi" } },
  [AV] = { "Alterac", "Alterac", "Vallée d'Alterac", "Alterac Valley", { "alterac" } },
  [DI] = { "Sombrelances", "Darkspear", "Îles des Sombrelances", "Darkspear Islands", { "sombrelance", "darkspear" } },
}
local ORDER = { WSG, AB, AV, DI }
-- Prix des pièces « Premier » par emplacement : { honneur, marque, nombre }. Relevés en jeu chez les vendeurs le 22/12/2026
-- (33 pièces, sans exception à la règle) ; les autres pièces du même emplacement sont données au même prix, avec « ~ »
-- jusqu'à ce que le vendeur soit ouvert.
local BLUE = {
  INVTYPE_HEAD = { 9000, AV, 15 }, INVTYPE_NECK = { 7500, DI, 10 }, INVTYPE_SHOULDER = { 6350, AB, 10 }, INVTYPE_CLOAK = { 4500, AB, 10 },
  INVTYPE_CHEST = { 9350, AB, 15 }, INVTYPE_ROBE = { 9350, AB, 15 }, INVTYPE_WRIST = { 4500, WSG, 10 }, INVTYPE_HAND = { 7500, WSG, 10 },
  INVTYPE_WAIST = { 6000, AB, 10 }, INVTYPE_LEGS = { 9000, WSG, 15 }, INVTYPE_FEET = { 7500, DI, 10 },
}
local ONE, OFF = { 12000, DI, 10 }, { 10500, DI, 10 }
local ARMS = {
  INVTYPE_2HWEAPON = { 22500, AV, 20 }, INVTYPE_WEAPON = ONE, INVTYPE_WEAPONMAINHAND = ONE, INVTYPE_WEAPONOFFHAND = ONE,
  INVTYPE_RANGED = ONE, INVTYPE_RANGEDRIGHT = ONE, INVTYPE_SHIELD = OFF, INVTYPE_HOLDABLE = OFF,
}
-- Prix lu chez le vendeur (« 20 Marque d'honneur de la vallée d'Alterac + 22500 Points d'honneur ») ; nil s'il contient autre
-- chose (une monnaie sans nom reprise d'ailleurs, un sceau) : montré tel quel
function parse(s)
  local c = { marks = {} }
  for part in (s .. " + "):gmatch("(.-) %+ ") do
    local n, name = part:match("^(%d+) (.+)$")
    n = tonumber(n or "")
    if not n then return nil end
    if ns.IsHonorName(name) then c.honor = (c.honor or 0) + n
    else
      local low, hit = name:lower(), nil
      for _, id in ipairs(ORDER) do for _, w in ipairs(BG[id][5]) do if low:find(w, 1, true) then hit = id end end end
      if not hit then return nil end
      c.marks[#c.marks + 1] = { hit, n }
    end
  end
  return (c.honor or #c.marks > 0) and c or nil
end
-- Armure épique (23/12/2026, « les sceaux doivent être affichés ») : la pièce bleue de la même famille (« Chain »…), plus le
-- sceau de l'emplacement, payé en honneur seulement. { objet, honneur } : fiches Wowhead Forever des huit sceaux, lues le
-- 23/12/2026 (mêmes montants que les coûts 11584 à 11592 du client) ; le vendeur ouvert donne le prix à jour.
local CHEST = { 275238, 2650 }
local SEAL = {
  INVTYPE_HEAD = { 275241, 2650 }, INVTYPE_SHOULDER = { 275229, 2250 }, INVTYPE_CHEST = CHEST, INVTYPE_ROBE = CHEST, INVTYPE_WRIST = { 275240, 1200 },
  INVTYPE_HAND = { 275239, 2250 }, INVTYPE_WAIST = { 275244, 1500 }, INVTYPE_LEGS = { 275242, 2650 }, INVTYPE_FEET = { 275243, 1500 },
}
local SEAL_LOC = {} -- sceau → emplacement
for loc, s in pairs(SEAL) do if loc ~= "INVTYPE_ROBE" then SEAL_LOC[s[1]] = loc end end
local function count(id) -- (sacs, banque et pièces portées)
  local ok, n = pcall((C_Item and C_Item.GetItemCount) or GetItemCount, id, true)
  return ok and ns.isNum(n) and n or 0
end
local function flat(loc) return loc == "INVTYPE_ROBE" and "INVTYPE_CHEST" or loc end
local blues -- « emplacement:famille » → pièces bleues
local function blueOf(d, en)
  if not blues then
    blues = {}
    for id, n in pairs(ns.ITEMS_NAME or {}) do
      local fam = ns.isStr(n) and n:match("^Premier (%S+) ")
      local b = fam and ns.DBItem(id)
      if b and b.q == 3 and SEAL[b.loc] then
        local k = flat(b.loc) .. ":" .. fam
        blues[k] = blues[k] or {}; table.insert(blues[k], b)
      end
    end
    for _, l in pairs(blues) do table.sort(l, function(x, y) return x.id < y.id end) end
  end
  local fam = en:match("^Premier .-'s (%S+) ")
  local best
  for _, b in ipairs(fam and blues[flat(d.loc) .. ":" .. fam] or {}) do
    if b.fac == 0 or d.fac == 0 or b.fac == d.fac then
      if count(b.id) > 0 then return b end
      best = best or b
    end
  end
  return best
end
ns._PvPBlueOf = function(d) return blueOf(d, ns.ITEMS_NAME[d.id]) end -- (tests)
local function sealPrice(s)
  local raw = ns.db and type(ns.db.pvpShop) == "table" and ns.db.pvpShop[s[1]]
  local c = ns.isStr(raw) and parse(raw)
  return c and c.honor or s[2]
end
-- Déjà acheté (23/12/2026, « ne pas me reproposer ce que j'ai déjà, par exemple les sceaux si je possède déjà les épiques ») :
-- « have » : l'objet est à toi ; « epic » : sa version épique l'est, le sceau ou la pièce bleue ne servent plus ; nil : non.
-- Une monture apprise n'est plus dans les sacs : la collection du jeu le dit.
local epics -- pièces épiques « Premier » : { d }
local function epicsWorn()
  if not epics then
    epics = {}
    for id, n in pairs(ns.ITEMS_NAME or {}) do
      local d = ns.isStr(n) and n:find("^Premier .-'s ") and ns.DBItem(id)
      if d and (d.q or 0) >= 4 and SEAL[d.loc] then epics[#epics + 1] = d end
    end
  end
  local locs, from = {}, {}
  for _, d in ipairs(epics) do
    if count(d.id) > 0 then
      locs[flat(d.loc)] = true
      local fam = ns.ITEMS_NAME[d.id]:match("^Premier .-'s (%S+) ")
      if fam then from[flat(d.loc) .. ":" .. fam] = true end
    end
  end
  return locs, from
end
local function mountKnown(id)
  local M = C_MountJournal
  if not (M and M.GetMountFromItem and M.GetMountInfoByID) then return false end
  local ok, m = pcall(M.GetMountFromItem, id)
  if not (ok and ns.isNum(m)) then return false end
  local r = { pcall(M.GetMountInfoByID, m) }
  return r[1] and r[12] == true
end
function ns.PvPOwned(id)
  if count(id) > 0 or mountKnown(id) then return "have" end
  local loc = SEAL_LOC[id]
  local d = not loc and ns.DBItem(id)
  local n = d and d.q == 3 and SEAL[d.loc] and ns.ITEMS_NAME and ns.ITEMS_NAME[id]
  local fam = ns.isStr(n) and n:match("^Premier (%S+) ")
  if not (loc or fam) then return nil end
  local locs, from = epicsWorn()
  if loc and locs[flat(loc)] or fam and from[flat(d.loc) .. ":" .. fam] then return "epic" end
end
-- Acheté une fois pour toutes ? Une potion ou un bandage encore dans tes sacs se rachète : son prix reste utile.
function ns.PvPOwnedOnce(id)
  if ns.PvPOwned(id) ~= "have" then return false end
  local ok, n = pcall(function() return C_Item.GetItemMaxStackSizeByID(id) end)
  return not (ok and ns.isNum(n) and n > 1)
end
-- Les huit sceaux : { id, loc, honor }
function ns.PvPSeals()
  local t = {}
  for id, loc in pairs(SEAL_LOC) do t[#t + 1] = { id = id, loc = loc, honor = sealPrice(SEAL[loc]) } end
  table.sort(t, function(a, b) return a.id < b.id end)
  return t
end
-- { honor, marks = { { marque, nombre } }, est = prix d'une pièce du même emplacement, seal = { sceau, honneur } et blue = pièce bleue
-- à améliorer, hasSeal, hasBlue : déjà à toi, et déduits du prix ; raw = texte
-- du vendeur } ; nil : pas une récompense JcJ ; {} : prix pas encore relevé
function ns.PvPCost(d, other) -- (other : préparé pour un autre personnage, rien n'est déduit)
  if not (d and ns.isStr(d.src) and d.src:sub(1, 1) == "p") then return nil end
  local raw = ns.db and type(ns.db.pvpCosts) == "table" and ns.db.pvpCosts[d.id]
  local c = ns.isStr(raw) and parse(raw) or nil
  if c then c.raw = raw; return c end
  local en = ns.ITEMS_NAME and ns.ITEMS_NAME[d.id]
  local r
  if ns.isStr(en) and en:find("^Premier ") and (d.q or 0) >= 4 and SEAL[d.loc] then
    local s, b = SEAL[d.loc], blueOf(d, en)
    local p = b and ns.PvPCost(b) or { honor = BLUE[d.loc][1], marks = { { BLUE[d.loc][2], BLUE[d.loc][3] } }, est = true }
    local hasSeal, hasBlue = not other and count(s[1]) > 0, not other and b ~= nil and count(b.id) > 0
    return { honor = (hasBlue and 0 or p.honor or 0) + (hasSeal and 0 or sealPrice(s)), marks = hasBlue and {} or p.marks or {}, est = not hasBlue and p.est or nil,
      seal = { s[1], sealPrice(s) }, blue = b, blueCost = p, hasSeal = hasSeal, hasBlue = hasBlue }
  end
  if ns.isStr(en) and en:find("^Premier ") then
    if (d.q or 0) >= 4 then r = ARMS[d.loc]; 
    else r = BLUE[d.loc] end
  end
  if raw and not r then return { raw = raw } end
  if not r then return {} end
  return { honor = r[1], marks = { { r[2], r[3] } }, est = true }
end
local function haveHonor()
  local ok, x = pcall(function() return C_CurrencyInfo.GetCurrencyInfo(HONOR) end)
  return ok and type(x) == "table" and ns.isNum(x.quantity) and x.quantity or 0
end
-- (banque comprise)
local haveMarks = count
local function short(id) return ns.FrEn(BG[id][1], BG[id][2]) end
local function long(id) return ns.FrEn(BG[id][3], BG[id][4]) end
local OKC, NOC = "|cff40ff40", "|cffffa64d"
local function part(have, need, what, other)
  if other then return ns.BigNum(need) .. " " .. what end -- (préparé pour un autre personnage : ses réserves ne sont pas connues ici)
  if have >= need then return OKC .. ns.BigNum(need) .. "|r " .. what end -- (assez : « 19 412/2 650 » ne disait rien de plus que le vert)
  return NOC .. ns.BigNum(have) .. "/" .. ns.BigNum(need) .. "|r " .. what
end
-- Refusé par le vendeur à ta dernière visite (rang, niveau ou monte) : dit par le jeu à l'étal
local function lockedFor(id)
  local t = ns.db and ns.charKey and ns.db.pvpShopLocked
  t = type(t) == "table" and t[ns.charKey]
  return type(t) == "table" and t[id] and true or nil
end
-- Assez d'honneur et de marques pour l'acheter ? nil : prix jamais relevé (faux aussi pour un objet que le vendeur te refuse)
local function enough(c)
  if not c or not (c.honor or c.marks) then return nil end
  if c.locked then return false end
  if (c.honor or 0) > haveHonor() then return false end
  for _, m in ipairs(c.marks or {}) do if haveMarks(m[1]) < m[2] then return false end end
  return true
end
ns._PvPEnough = enough
function ns.PvPCanBuy(d) return enough(ns.PvPCost(d)) end
-- Ce que tu as : honneur, puis chaque marque ; et les marques, pour un choix : { objet, nom court }
function ns.PvPPurse()
  local t = { ns.BigNum(haveHonor()) .. " " .. ns.FrEn("honneur", "honor") }
  for _, id in ipairs(ORDER) do t[#t + 1] = short(id) .. " " .. haveMarks(id) end
  return table.concat(t, " · ")
end
function ns.PvPMarks() local t = {}; for _, id in ipairs(ORDER) do t[#t + 1] = { id, ns.FrEn("Marques ", "Marks: ") .. short(id) } end return t end
-- Une ligne de liste : « 14 300/22 500 honneur · 15/20 marques Alterac »
local costText
function ns.PvPCostShort(d, other) return costText(ns.PvPCost(d, other), other) end
-- Objets de l'étal qui ne sont pas des pièces d'équipement JcJ : { id, c = prix, text, ok = assez pour l'acheter }
function ns.PvPShop()
  local t = {}
  for id, raw in pairs(ns.db and type(ns.db.pvpShop) == "table" and ns.db.pvpShop or {}) do
    local c = not SEAL_LOC[id] and ns.isStr(raw) and parse(raw) -- (les sceaux ont leur ligne, au rang voulu)
    if c then 
      local ok, n = pcall(function() return C_Item.GetItemMaxStackSizeByID(id) end)
      c.locked = lockedFor(id)
      t[#t + 1] = { id = id, c = c, text = costText(c), ok = enough(c), locked = c.locked, stack = ok and ns.isNum(n) and n or 1 }
    end
  end
  table.sort(t, function(a, b) return a.id < b.id end)
  return t
end
function costText(c, other)
  if not c then return nil end
  if not (c.honor or c.marks) then return c.raw or ns.FrEn("prix : ouvre le vendeur JcJ une fois", "price: open the PvP vendor once") end
  local t = {}
  if c.seal and c.hasSeal and c.hasBlue then return ns.FrEn("Tu as la pièce bleue et le sceau : utilise le sceau", "You have the blue piece and the seal: use the seal") end
  if c.honor then t[1] = part(haveHonor(), c.honor, ns.FrEn("honneur", "honor"), other) end
  for _, m in ipairs(c.marks) do t[#t + 1] = part(haveMarks(m[1]), m[2], ns.FrEn("marques ", "marks ") .. short(m[1]), other) end
  if c.seal then
    t[#t + 1] = c.hasBlue and ns.FrEn("tu as la bleue, il reste le sceau", "you have the blue, only the seal is left")
      or c.hasSeal and ns.FrEn("tu as le sceau, il reste la bleue", "you have the seal, only the blue is left") or ns.FrEn("pièce bleue + sceau", "blue piece + seal")
  end
  return (c.est and "~ " or "") .. table.concat(t, " · ")
end
ns._PvPCostText = costText
-- Le détail : une ligne par chose à farmer, avec ce qui manque
function ns.PvPCostLines(d, other)
  local c = ns.PvPCost(d, other)
  if not c or (not other and ns.PvPOwnedOnce(d.id)) then return nil end -- (déjà à toi : plus rien à farmer)
  if not (c.honor or c.marks) then
    return { c.raw or ns.FrEn("Prix pas encore relevé : ouvre une fois le vendeur JcJ, il sera gardé.", "Price not read yet: open the PvP vendor once, it will be kept.") }
  end
  local t = {}
  if c.seal then
    local function step(ok, a, b) t[#t + 1] = (ok and OKC or NOC) .. a .. "|r" .. (ok and " · " .. ns.FrEn("tu l'as", "you have it") or " · " .. b) end
    step(c.hasBlue, ns.FrEn("Pièce bleue", "Blue piece"), ns._PvPCostText(c.blueCost, true))
    -- (il ne manque que le sceau : son prix est la ligne d'après)
    step(c.hasSeal, ns.FrEn("Sceau", "Seal"), c.hasBlue and ns.FrEn("à acheter", "to buy") or ns.BigNum(c.seal[2]) .. " " .. ns.FrEn("honneur", "honor"))
    if c.hasBlue and c.hasSeal then t[#t + 1] = ns.FrEn("Utilise le sceau pour améliorer ta pièce.", "Use the seal to upgrade your piece."); return t end
  end
  local function line(have, need, what, wins)
    local s = part(have, need, what, other)
    local miss = need - have
    if not other and miss > 0 then
      s = s .. " · " .. string.format(ns.FrEn("il t'en manque %s", "%s to go"), ns.BigNum(miss))
      -- (3 marques par victoire, 1 par défaite)
      if wins then local w = math.ceil(miss / 3); s = s .. string.format(w > 1 and ns.FrEn(" (%d victoires)", " (%d wins)") or ns.FrEn(" (%d victoire)", " (%d win)"), w) end
    end
    t[#t + 1] = s
  end
  if c.honor then line(haveHonor(), c.honor, ns.FrEn("points d'honneur", "honor points")) end
  for _, m in ipairs(c.marks) do line(haveMarks(m[1]), m[2], ns.FrEn("marques : ", "marks: ") .. long(m[1]), true) end
  if c.est then
    t[#t + 1] = "|cff9d9d9d" .. ns.FrEn("Prix des pièces du même emplacement ; ouvre le vendeur JcJ pour le confirmer.", "Price of pieces for the same slot; open the PvP vendor to confirm it.") .. "|r"
  end
  return t
end
-- Prix de n'importe quelle récompense JcJ : pièce, sceau, ou objet de l'étal ; nil : autre chose
function ns.PvPItemCost(id, other)
  local d = ns.DBItem(id)
  local c = d and ns.PvPCost(d, other)
  if c then return c end
  local loc = SEAL_LOC[id]
  if loc then return { honor = sealPrice(SEAL[loc]), marks = {}, sealFor = loc } end
  local raw = ns.db and type(ns.db.pvpShop) == "table" and ns.db.pvpShop[id]
  local shopCost = ns.isStr(raw) and parse(raw) or nil
  if shopCost and not other then shopCost.locked = lockedFor(id) end
  return shopCost
end
-- Tout ce que tu veux, ensemble (23/12/2026, « si j'ajoute un sceau à mes souhaits, me dire combien d'honneur et de marques je
-- dois avoir avec les autres pièces ») : { honor, marks = { [marque] = nombre }, list = { { id, c, have } }, n = prix connus }.
-- Un sceau ou une pièce bleue voulus, ou déjà là, ne sont comptés qu'une fois : l'épique qui s'en sert ne les redemande pas.
function ns.PvPWant(ids, other)
  local w = { honor = 0, marks = {}, list = {}, n = 0 }
  local free, epics = {}, {}
  local function add(honor, marks)
    w.honor = w.honor + (honor or 0)
    for _, m in ipairs(marks or {}) do w.marks[m[1]] = (w.marks[m[1]] or 0) + m[2] end
  end
  local function has(id) if free[id] == nil then free[id] = other and 0 or count(id) end return free[id] end
  for _, id in ipairs(ids) do
    local c = ns.PvPItemCost(id, other)
    if c then
      local e = { id = id, c = c, have = not other and ns.PvPOwned(id) ~= nil }
      w.list[#w.list + 1] = e
      if c.honor or c.marks then
        w.n = w.n + 1
        if c.seal then epics[#epics + 1] = e
        elseif not e.have then add(c.honor, c.marks); free[id] = has(id) + 1 end
      end
    end
  end
  for _, e in ipairs(epics) do
    if not e.have then
      local s, b = e.c.seal, e.c.blue
      if has(s[1]) > 0 then free[s[1]] = free[s[1]] - 1 else add(s[2]) end
      if b and has(b.id) > 0 then free[b.id] = free[b.id] - 1 else add(e.c.blueCost.honor, e.c.blueCost.marks) end
    end
  end
  return w
end
-- Rang JcJ qu'il faut pour l'acheter (pièce ou sceau) ; 0 : aucun
function ns.PvPNeedRank(id)
  local d = ns.DBItem(id)
  if d and ns.isStr(d.src) and d.src:sub(1, 1) == "p" then return ns:PvPRankRequired(d) or 0 end
  local loc = SEAL_LOC[id]
  return loc and ns:PvPRankRequired({ src = "p", loc = loc, q = 4, cls = 4 }) or 0
end
-- Le plus haut rang demandé par ce qui te manque encore ; 0 : aucun
function ns.PvPWantRank(w)
  local top = 0
  for _, e in ipairs(w.list) do if not e.have then top = math.max(top, ns.PvPNeedRank(e.id)) end end
  return top
end
function ns.PvPWantOf(wish, other)
  local ids = {}
  for id in pairs(wish or {}) do ids[#ids + 1] = id end
  table.sort(ids)
  return ns.PvPWant(ids, other)
end
-- Une ligne par monnaie : { id (false : honneur), name, need, have } ; dans l'ordre honneur, puis marques
function ns.PvPWantCoins(w, other)
  local t = {}
  if w.honor > 0 then t[1] = { id = false, name = ns.FrEn("Honneur", "Honor"), need = w.honor, have = other and 0 or haveHonor() } end
  for _, id in ipairs(ORDER) do
    if w.marks[id] then t[#t + 1] = { id = id, name = ns.FrEn("Marques : ", "Marks: ") .. long(id), need = w.marks[id], have = other and 0 or haveMarks(id) } end
  end
  return t
end
-- Tout ce qui manque encore pour plusieurs pièces à la fois ; nil : moins de deux prix connus (least : autre minimum)
function ns.PvPCostTotal(items, other, least)
  local ids = {}
  for _, d in ipairs(items) do ids[#ids + 1] = d.id end
  local w = ns.PvPWant(ids, other)
  if w.n < (least or 2) then return nil end
  local t = {}
  for _, x in ipairs(ns.PvPWantCoins(w, other)) do
    local miss = x.need - x.have
    if miss > 0 then t[#t + 1] = ns.BigNum(miss) .. " " .. (x.id and ns.FrEn("marques ", "marks ") .. short(x.id) or ns.FrEn("honneur", "honor")) end
  end
  if #t == 0 then return ns.FrEn("Tu as de quoi prendre toutes tes pièces JcJ", "You can afford all your PvP pieces") end
  return ns.FrEn("À farmer : ", "To farm: ") .. table.concat(t, " · ")
end

table.insert(ns.TOOLTIP_EXTRA, function(tip, id, _, head, _, _, page)
  if not ns.db or not (ns:ConfortOn("bossDrops") or ns:Opt("tooltip") ~= false) then return end
  local d = id and ns.DBItem(id)
  local p = d and ns.PvPCost(d)
  if not (p and (p.honor or p.raw)) then return end -- (prix inconnu : rien dans l'infobulle)
  if not ns:PlanForKey() and ns.PvPOwnedOnce(id) then return end -- (déjà à toi : son prix ne sert plus)
  local c = ns.PvPCostShort(d)
  -- Sur une page de l'addon, la ligne « rang 13 requis, tu es rang 11 » n'est pas dans l'infobulle : le rang va avec le prix
  local need = ns:PvPRankRequired(d)
  if need > ns:PvPRank() and page and page.has and page.has.source then c = c .. " · " .. NOC .. ns.FrEn("rang ", "rank ") .. need .. "|r" end
  head()
  tip:AddDoubleLine(ns.Tr("Prix JcJ"), c, 1, 0.82, 0, 1, 1, 1)
end)
