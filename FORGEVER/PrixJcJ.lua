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
local function read()
  if not (ns.db and GetMerchantNumItems and GetMerchantItemCostInfo and GetMerchantItemCostItem and GetMerchantItemLink) then return end
  local t
  for i = 1, GetMerchantNumItems() or 0 do
    local link = GetMerchantItemLink(i)
    local id = ns.isStr(link) and tonumber(link:match("item:(%d+)") or "")
    local d = id and ns.DBItem and ns.DBItem(id)
    local n = id and (GetMerchantItemCostInfo(i) or 0) or 0
    local gear = d and (d.src or ""):sub(1, 1) == "p"
    if id and ns.isNum(n) and n > 0 then
      local parts = {}
      for j = 1, n do
        local ok, _, value, clink, cname = pcall(GetMerchantItemCostItem, i, j)
        if ok and ns.isNum(value) and value > 0 then
          local name = ns.isStr(cname) and cname or (ns.isStr(clink) and clink:match("%[(.-)%]")) or nil
          if name then parts[#parts + 1] = value .. " " .. name end
        end
      end
      local text = table.concat(parts, " + ")
      if #parts > 0 and gear then t = t or costs(); t[id] = text
      elseif #parts > 0 and parse(text) then shop()[id] = text end
    end
  end
end
local f = CreateFrame("Frame")
for _, e in ipairs({ "MERCHANT_SHOW", "MERCHANT_UPDATE" }) do pcall(f.RegisterEvent, f, e) end
f:SetScript("OnEvent", function() pcall(read) end)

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
-- { honor, marks = { { marque, nombre } }, est = prix d'une pièce du même emplacement, seal = pièce bleue puis sceau, raw = texte
-- du vendeur } ; nil : pas une récompense JcJ ; {} : prix pas encore relevé
function ns.PvPCost(d)
  if not (d and ns.isStr(d.src) and d.src:sub(1, 1) == "p") then return nil end
  local raw = ns.db and type(ns.db.pvpCosts) == "table" and ns.db.pvpCosts[d.id]
  local c = ns.isStr(raw) and parse(raw) or nil
  if c then c.raw = raw; return c end
  local en = ns.ITEMS_NAME and ns.ITEMS_NAME[d.id]
  local r, seal
  if ns.isStr(en) and en:find("^Premier ") then
    if (d.q or 0) >= 4 then r = ARMS[d.loc]; if not r then r, seal = BLUE[d.loc], true end
    else r = BLUE[d.loc] end
  end
  if raw and (seal or not r) then return { raw = raw } end
  if not r then return {} end
  return { honor = r[1], marks = { { r[2], r[3] } }, est = true, seal = seal }
end
local function haveHonor()
  local ok, x = pcall(function() return C_CurrencyInfo.GetCurrencyInfo(HONOR) end)
  return ok and type(x) == "table" and ns.isNum(x.quantity) and x.quantity or 0
end
-- (banque comprise)
local function haveMarks(id)
  local ok, n = pcall((C_Item and C_Item.GetItemCount) or GetItemCount, id, true)
  return ok and ns.isNum(n) and n or 0
end
local function short(id) return ns.FrEn(BG[id][1], BG[id][2]) end
local function long(id) return ns.FrEn(BG[id][3], BG[id][4]) end
local OKC, NOC = "|cff40ff40", "|cffffa64d"
local function part(have, need, what, other)
  if other then return ns.BigNum(need) .. " " .. what end -- (préparé pour un autre personnage : ses réserves ne sont pas connues ici)
  return (have >= need and OKC or NOC) .. ns.BigNum(have) .. "/" .. ns.BigNum(need) .. "|r " .. what
end
-- Assez d'honneur et de marques pour l'acheter ? nil : prix pas connu en entier (jamais relevé, ou un sceau en plus)
local function enough(c)
  if not c or c.seal or not (c.honor or c.marks) then return nil end
  if (c.honor or 0) > haveHonor() then return false end
  for _, m in ipairs(c.marks or {}) do if haveMarks(m[1]) < m[2] then return false end end
  return true
end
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
function ns.PvPCostShort(d, other) return costText(ns.PvPCost(d), other) end
-- Objets de l'étal qui ne sont pas des pièces d'équipement JcJ : { id, c = prix, text, ok = assez pour l'acheter }
function ns.PvPShop()
  local t = {}
  for id, raw in pairs(ns.db and type(ns.db.pvpShop) == "table" and ns.db.pvpShop or {}) do
    local c = ns.isStr(raw) and parse(raw)
    if c then t[#t + 1] = { id = id, c = c, text = costText(c), ok = enough(c) } end
  end
  table.sort(t, function(a, b) return a.id < b.id end)
  return t
end
function costText(c, other)
  if not c then return nil end
  if not (c.honor or c.marks) then return c.raw or ns.FrEn("prix : ouvre le vendeur JcJ une fois", "price: open the PvP vendor once") end
  local t = {}
  if c.honor then t[1] = part(haveHonor(), c.honor, ns.FrEn("honneur", "honor"), other) end
  for _, m in ipairs(c.marks) do t[#t + 1] = part(haveMarks(m[1]), m[2], ns.FrEn("marques ", "marks ") .. short(m[1]), other) end
  if c.seal then t[#t + 1] = ns.FrEn("puis un sceau", "then a seal") end
  return (c.est and "~ " or "") .. table.concat(t, " · ")
end
-- Le détail : une ligne par chose à farmer, avec ce qui manque
function ns.PvPCostLines(d, other)
  local c = ns.PvPCost(d)
  if not c then return nil end
  if not (c.honor or c.marks) then
    return { c.raw or ns.FrEn("Prix pas encore relevé : ouvre une fois le vendeur JcJ, il sera gardé.", "Price not read yet: open the PvP vendor once, it will be kept.") }
  end
  local t = {}
  if c.seal then t[1] = ns.FrEn("D'abord la pièce bleue du même emplacement :", "First the blue piece for the same slot:") end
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
  if c.seal then t[#t + 1] = ns.FrEn("Puis le sceau de l'emplacement : prix pas encore relevé.", "Then the seal for that slot: price not read yet.") end
  if c.est then
    t[#t + 1] = "|cff9d9d9d" .. ns.FrEn("Prix des pièces du même emplacement ; ouvre le vendeur JcJ pour le confirmer.", "Price of pieces for the same slot; open the PvP vendor to confirm it.") .. "|r"
  end
  return t
end
-- Tout ce qui manque encore pour plusieurs pièces à la fois ; nil : moins de deux prix connus
function ns.PvPCostTotal(items, other)
  local honor, marks, n = 0, {}, 0
  for _, d in ipairs(items) do
    local c = ns.PvPCost(d)
    if c and (c.honor or c.marks) then
      n = n + 1; honor = honor + (c.honor or 0)
      for _, m in ipairs(c.marks) do marks[m[1]] = (marks[m[1]] or 0) + m[2] end
    end
  end
  if n < 2 then return nil end
  local t = {}
  honor = honor - (other and 0 or haveHonor())
  if honor > 0 then t[1] = ns.BigNum(honor) .. " " .. ns.FrEn("honneur", "honor") end
  for _, id in ipairs(ORDER) do
    local m = (marks[id] or 0) - (other and 0 or marks[id] and haveMarks(id) or 0)
    if m > 0 then t[#t + 1] = m .. " " .. ns.FrEn("marques ", "marks ") .. short(id) end
  end
  if #t == 0 then return ns.FrEn("Tu as de quoi prendre toutes tes pièces JcJ", "You can afford all your PvP pieces") end
  return ns.FrEn("À farmer : ", "To farm: ") .. table.concat(t, " · ")
end

table.insert(ns.TOOLTIP_EXTRA, function(tip, id, _, head)
  if not ns.db or not (ns:ConfortOn("bossDrops") or ns:Opt("tooltip") ~= false) then return end
  local d = id and ns.DBItem(id)
  local p = d and ns.PvPCost(d)
  if not (p and (p.honor or p.raw)) then return end -- (prix inconnu : rien dans l'infobulle)
  local c = ns.PvPCostShort(d)
  head()
  tip:AddDoubleLine(ns.Tr("Prix JcJ"), c, 1, 0.82, 0, 1, 1, 1)
end)
