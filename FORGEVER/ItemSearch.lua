local ADDON, ns = ...

-- Recherche d'objets (12/12/2026, ce que Syndicator offrait, d'après sa page publique ; code propre à FORGEVER).
-- Sert partout où l'on cherche un objet de ses personnages : « Sacs et banque », banque de guilde, tous les personnages.
--  * un mot : le nom, puis le type, le sous-type et l'emplacement tels que le jeu les écrit dans sa langue
--    (« armure », « potion », « tête »… : le début d'un mot suffit, à partir de 3 lettres) ;
--  * mots réservés, en français ou en anglais : qualité (gris, blanc, vert, bleu, violet, légendaire), « lqe » (lié quand
--    équipé), « lqu » (lié quand utilisé), « lie » (lié quand ramassé), « ensemble », « équipement », « camelote » ;
--  * sinon, une phrase de l'infobulle de l'objet (« réputation », « utiliser », « châsse »…), à partir de 4 lettres ;
--  * niveau d'objet des armes et armures : « 60 », « >50 » (50 et plus), « <40 » (40 et moins), « 50-60 » ;
--  * « & » et, « | » ou, « ! » sauf : « tete&>50 », « potion|elixir », « !camelote ».

local NOT_GEAR = { INVTYPE_BAG = true, INVTYPE_QUIVER = true, INVTYPE_AMMO = true, INVTYPE_BODY = true, INVTYPE_TABARD = true,
  INVTYPE_NON_EQUIP_IGNORE = true, INVTYPE_NON_EQUIP = true }

local QUALITY = {
  gris = 0, grise = 0, mediocre = 0, poor = 0, grey = 0, gray = 0,
  blanc = 1, blanche = 1, commun = 1, common = 1, white = 1,
  vert = 2, verte = 2, inhabituel = 2, uncommon = 2, green = 2,
  bleu = 3, bleue = 3, rare = 3, blue = 3,
  violet = 4, violette = 4, epique = 4, epic = 4, purple = 4,
  legendaire = 5, legendary = 5, orange = 5,
  artefact = 6, artifact = 6,
  heritage = 7, heirloom = 7,
}
local BIND = { lqe = 2, boe = 2, ["lie quand equipe"] = 2, lqu = 3, bou = 3, ["lie quand utilise"] = 3,
  lqr = 1, bop = 1, lie = 1, soulbound = 1, ["lie quand ramasse"] = 1 }
local WORDS = { ensemble = "set", ensembles = "set", set = "set", sets = "set", ["equipment set"] = "set",
  equipement = "gear", gear = "gear", equipable = "gear",
  camelote = "junk", junk = "junk", ["a vendre"] = "junk" }

local function info(id)
  local ok, name, _, quality, ilvl, _, itype, isub, _, loc, _, _, _, _, bind = pcall((C_Item and C_Item.GetItemInfo) or GetItemInfo, id)
  if not ok then return nil end
  return name, quality, ilvl, itype, isub, loc, bind
end

local function isGear(loc) return ns.isStr(loc) and loc ~= "" and not NOT_GEAR[loc] end

local function itemLevel(id, loc, ilvl)
  if not isGear(loc) then return nil end
  if C_Item and C_Item.GetDetailedItemLevelInfo then
    local ok, l = pcall(C_Item.GetDetailedItemLevelInfo, id)
    if ok and ns.isNum(l) and l > 0 then return l end
  end
  return ns.isNum(ilvl) and ilvl or nil
end

-- Mots du type, du sous-type et de l'emplacement, dans la langue du jeu : « armure tissu tete »
local typeCache = {}
local function typeWords(id, itype, isub, loc)
  local w = typeCache[id]
  if w then return w end
  local parts = {}
  for _, s in ipairs({ itype, isub, ns.isStr(loc) and loc ~= "" and _G[loc] or nil }) do
    if ns.isStr(s) and s ~= "" then parts[#parts + 1] = ns.Fold(s) end
  end
  if #parts == 0 then return " " end -- (objet pas encore connu du client : redemandé la fois suivante)
  w = " " .. table.concat(parts, " "):gsub("[%p]", " ") .. " "
  typeCache[id] = w
  return w
end

-- Texte de l'infobulle (sans le nom), lu une fois par objet ; pas gardé tant que le client ne connaît pas l'objet
local tipCache = {}
local function tipWords(id)
  local w = tipCache[id]
  if w then return w end
  if not (C_TooltipInfo and C_TooltipInfo.GetItemByID) then return "" end
  local ok, data = pcall(C_TooltipInfo.GetItemByID, id)
  if not ok or type(data) ~= "table" or type(data.lines) ~= "table" or #data.lines < 2 then return "" end
  local parts = {}
  for k, l in ipairs(data.lines) do
    if k > 1 and type(l) == "table" then
      if ns.isStr(l.leftText) then parts[#parts + 1] = l.leftText end
      if ns.isStr(l.rightText) then parts[#parts + 1] = l.rightText end
    end
  end
  w = " " .. ns.Fold(table.concat(parts, " ")) .. " "
  tipCache[id] = w
  return w
end

-- Objets des ensembles (gestionnaire d'équipement du jeu et ensembles de l'addon), relus au plus toutes les 2 s
local setIds, setT
local function inSet(id)
  local t = GetTime and GetTime() or 0
  if not setIds or not setT or t - setT > 2 then
    setT = t
    local ok, ids = pcall(function() return ns.EquipmentSetItemIDs and ns:EquipmentSetItemIDs() or {} end)
    setIds = ok and ids or {}
  end
  return setIds[id] and true or false
end

local function term(s)
  s = strtrim(s)
  local neg = false
  while s:sub(1, 1) == "!" do neg = not neg; s = strtrim(s:sub(2)) end
  if s == "" then return nil end
  local t = { neg = neg }
  local a, b = s:match("^(%d+)%s*%-%s*(%d+)$")
  if a then t.kind, t.a, t.b = "lvl", tonumber(a), tonumber(b)
  elseif s:match("^%d+$") then t.kind, t.a, t.b = "lvl", tonumber(s), tonumber(s)
  elseif s:match("^>=?%s*%d+$") then t.kind, t.a, t.b = "lvl", tonumber(s:match("%d+")), math.huge
  elseif s:match("^<=?%s*%d+$") then t.kind, t.a, t.b = "lvl", 0, tonumber(s:match("%d+"))
  elseif QUALITY[s] then t.kind, t.a = "quality", QUALITY[s]
  elseif BIND[s] then t.kind, t.a = "bind", BIND[s]
  elseif WORDS[s] then t.kind = WORDS[s]; t.text = s
  else t.kind, t.text = "text", s end
  return t
end

local parsed, nParsed = {}, 0
local function parse(q)
  local p = parsed[q]
  if p then return p end
  p = {}
  for alt in q:gmatch("[^|]+") do
    local all = {}
    for part in alt:gmatch("[^&]+") do local t = term(part); if t then all[#all + 1] = t end end
    if #all > 0 then p[#p + 1] = all end
  end
  nParsed = nParsed + 1
  if nParsed > 200 then wipe(parsed); nParsed = 0 end
  parsed[q] = p
  return p
end

local function test(t, id, fname, it)
  if t.kind == "text" then
    if fname:find(t.text, 1, true) then return true end
    if #t.text < 3 then return false end
    it.name = it.name or { info(id) }
    local _, _, _, itype, isub, loc = unpack(it.name)
    if typeWords(id, itype, isub, loc):find(" " .. t.text, 1, true) then return true end
    return #t.text >= 4 and tipWords(id):find(t.text, 1, true) ~= nil
  end
  it.name = it.name or { info(id) }
  local _, quality, ilvl, _, _, loc, bind = unpack(it.name)
  if t.kind == "lvl" then
    local l = itemLevel(id, loc, ilvl)
    return l ~= nil and l >= t.a and l <= t.b
  elseif t.kind == "quality" then return quality == t.a
  elseif t.kind == "bind" then return bind == t.a
  elseif t.kind == "set" then return inSet(id) or fname:find(t.text, 1, true) ~= nil
  elseif t.kind == "gear" then return isGear(loc)
  elseif t.kind == "junk" then
    if ns.ConfortIsKept and ns.ConfortIsKept(id) then return false end
    return quality == 0 or (ns.ConfortIsJunk and ns.ConfortIsJunk(id) and true or false)
  end
  return false
end

-- id : numéro de l'objet ; name : son nom (déjà connu de l'appelant, ou nil) ; q : la recherche, déjà passée par ns.Fold
function ns.ItemMatches(id, name, q)
  if not q or q == "" then return true end
  id = tonumber(id)
  if not id then return false end
  local fname = ns.Fold(name or "")
  -- (cas le plus courant : un mot du nom, sans rien de spécial)
  if fname ~= "" and fname:find(q, 1, true) and not q:find("[&|!]") then return true end
  local it = {}
  for _, all in ipairs(parse(q)) do
    local ok = true
    for _, t in ipairs(all) do
      local r = test(t, id, fname, it)
      if t.neg then r = not r end
      if not r then ok = false; break end
    end
    if ok then return true end
  end
  return false
end
