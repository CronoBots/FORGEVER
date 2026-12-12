-- FORGEVER — Jetons de palier 1 (« … corrompu… ») : un jeton tombe du boss, il s'échange contre une pièce d'ensemble. Dans
-- l'infobulle du jeton, les pièces qu'il donne (ta classe d'abord) et leur ensemble ; dans celle d'une pièce, le jeton qui
-- la donne. Un clic sur un jeton dans les listes de FORGEVER (jets de butin, historique des donjons) ouvre son ensemble
-- dans Équipement › Ensembles. Lignes d'infobulle : avec la source des objets (réglage des infobulles). Données :
-- ns.TOKEN_ITEMS (ItemsData.lua, pièce -> jeton, Wowhead Forever), ns.SET_CATALOG (EnsemblesData.lua).
local _, ns = ...

local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local byToken -- [jeton] = { pièces }, fait au premier besoin
local setOf -- [pièce] = ensemble du catalogue
local function mine() local _, c = UnitClass("player"); return c end
local function className(c) return (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[c or ""]) or c or "?" end

-- Pièces qu'un jeton donne : { { id, cls, set } }, celles de ta classe d'abord. id : un jeton ou une de ses pièces
function ns.TokenPieces(id)
  if not ns.TOKEN_ITEMS then return nil end
  if not byToken then
    byToken = {}
    for piece, token in pairs(ns.TOKEN_ITEMS) do byToken[token] = byToken[token] or {}; table.insert(byToken[token], piece) end
  end
  local token = byToken[id] and id or ns.TOKEN_ITEMS[id]
  local list = token and byToken[token]
  if not list then return nil end
  if not setOf then
    setOf = {}
    for _, s in ipairs(ns.SET_CATALOG or {}) do for _, i in ipairs(s.i or {}) do setOf[i] = s end end
  end
  local me, out = mine(), {}
  for _, p in ipairs(list) do
    local d = ns.DBItem and ns.DBItem(p)
    local cls
    for _, c in ipairs(CLASSES) do if d and (d.mask or 0) ~= 0 and ns.ClassAllowed(d, c) then cls = c; break end end
    out[#out + 1] = { id = p, cls = cls, set = setOf[p] }
  end
  table.sort(out, function(a, b)
    if (a.cls == me) ~= (b.cls == me) then return a.cls == me end
    if (a.cls or "") ~= (b.cls or "") then return (a.cls or "") < (b.cls or "") end
    return a.id < b.id
  end)
  return out, token
end
function ns.IsTierToken(id) ns.TokenPieces(0); return byToken and byToken[id] ~= nil or false end

local function setName(s)
  if not s then return nil end
  if ns.SetCatalogName then return ns.SetCatalogName(s) end
  return s.name and ns.Tr(s.name) or nil
end

-- Ouvre l'ensemble d'un jeton (ou d'une pièce) dans Équipement › Ensembles : celui de ta classe s'il y en a un
function ns.OpenTokenSets(id)
  local pieces = ns.TokenPieces(id)
  if not pieces then return false end
  local pick = pieces[1]
  if not ns.TOKEN_ITEMS[id] then -- (un jeton : la pièce de ta classe, sinon la première)
    for _, p in ipairs(pieces) do if p.cls == mine() then pick = p; break end end
  else
    for _, p in ipairs(pieces) do if p.id == id then pick = p end end
  end
  if not (pick and pick.set) then return false end
  ns:ShowHub("sets")
  local S = ns._SetsView
  if not S then return false end
  S.class, S.group, S.started, S.open = pick.cls or false, false, false, pick.set.id
  ns:ShowHub("sets")
  -- Jusqu'à l'ensemble ouvert
  local E = ns.HubEnv
  local hub = E and E.hub
  local L = hub and hub.list
  for i, d in ipairs(L or {}) do
    if d.key == "set:" .. pick.set.id then
      if hub.scroll and hub.scroll.SetVerticalScroll then pcall(hub.scroll.SetVerticalScroll, hub.scroll, math.max(0, (L.y[i] or 0) - 40)) end
      if ns._DrawRows then pcall(ns._DrawRows) end
      break
    end
  end
  return true
end

-- Infobulles : sur un jeton, ce qu'il donne ; sur une pièce, le jeton qui la donne
table.insert(ns.TOOLTIP_EXTRA, function(tip, id, _, head)
  if not (id and ns.opts and ns.opts.tooltip) then return end
  local pieces, token = ns.TokenPieces(id)
  if not pieces then return end
  if id == token then
    local me = mine()
    local others, seen, n = {}, {}, 0
    head()
    ns.TrAdd(tip, "|cffffd100" .. ns.Tr("S'échange contre") .. "|r")
    for _, p in ipairs(pieces) do
      if p.cls == me then
        n = n + 1
        ns.TrAdd2(tip, "   " .. ns:ItemLinkOrName(p.id), "|cff9a9a9a" .. (setName(p.set) or "") .. "|r", 1, 1, 1, 1, 1, 1)
      elseif p.cls and not seen[p.cls] then seen[p.cls] = true; others[#others + 1] = className(p.cls) end
    end
    if #others > 0 then ns.TrAdd(tip, "|cff9a9a9a" .. ns.Tr(n > 0 and "Aussi pour" or "Pour") .. " : " .. table.concat(others, ", ") .. "|r", 1, 1, 1, true) end
    if n == 0 then ns.TrAdd(tip, "|cff9a9a9a" .. ns.Tr("Pas pour ta classe") .. "|r") end
  else
    head()
    ns.TrAdd2(tip, "|cffffd100" .. ns.Tr("Tombe en jeton") .. "|r", ns:ItemLinkOrName(token), 1, 1, 1, 1, 1, 1)
  end
end)
