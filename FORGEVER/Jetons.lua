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

-- Purification d'un jeton corrompu chez Loren Ravenlock (mont Hyjal 68,6 47,6, PNJ 268044) : une quête par jeton, qui
-- demande deux objets de boss de donjon. Relevé sur Wowhead Forever le 20/12/2026 (fiches des quêtes et du PNJ, infobulles
-- des objets) : [jeton] = { quête, nom anglais, { objet, boss }, { objet, boss } }
local LOREN = { npc = 268044, map = 2482, x = 68.6, y = 47.6 }
local EYES = { { 285808, 10429 }, { 285868, 10363 } }               -- Pic Rochenoire : Rend Main-Noire, Drakkisath
local MANTLE = { { 285872, 10812 }, { 285873, 10440 } }             -- Stratholme : Balnazzar (« Dathrohan » dans le texte de la quête), baron Rivendare
local HEARTS = { { 285951, 262127 }, { 285952, 261809 } }           -- Terrasse du Façonneur : matriarche, Nanaya
local BLOOD = { { 285949, 11496 } }                                 -- Hache-tripes : Immol'thar
local JEWELS = { { 285953, -14324 } }                               -- Hache-tripes : coffre du tribut des Gordok
local FROST = { { 285960, 10508 }, { 285962, 1853 } }               -- Scholomance : Ras Murmegivre, Gandling
ns.TOKEN_QUESTS = {
  [279031] = { 98970, "The Eyes of the Spire", EYES }, [279032] = { 98974, "The Eyes of the Spire", EYES },
  [279033] = { 98969, "The Eyes of the Spire", EYES },
  [279028] = { 99004, "The Weight of the World", MANTLE }, [279029] = { 98979, "The Weight of the World", MANTLE },
  [279030] = { 98981, "The Weight of the World", MANTLE },
  [279024] = { 99020, "Heart of Flesh, Heart of Stone", HEARTS }, [279025] = { 99025, "Heart of Flesh, Heart of Stone", HEARTS },
  [279026] = { 99019, "Heart of Flesh, Heart of Stone", HEARTS },
  [279034] = { 99008, "Blood Pact", BLOOD }, [279035] = { 99010, "Blood Pact", BLOOD }, [279036] = { 99015, "Blood Pact", BLOOD },
  [279037] = { 99033, "A Kingly Tribute", JEWELS }, [279038] = { 99030, "A Kingly Tribute", JEWELS },
  [279039] = { 99027, "A Kingly Tribute", JEWELS },
  [279040] = { 99042, "The Path of Frost", FROST }, [279041] = { 99039, "The Path of Frost", FROST },
  [279042] = { 99036, "The Path of Frost", FROST },
}
ns.TOKEN_LOREN = LOREN
local function questDone(q)
  if not (q and C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted) then return false end
  local ok, v = pcall(C_QuestLog.IsQuestFlaggedCompleted, q)
  return ok and v == true
end
-- Lignes de la purification d'un jeton (infobulle du jeton et de ses pièces)
local function tokenQuestLines(tip, token)
  local t = ns.TOKEN_QUESTS[token or 0]
  if not t then return end
  local name = (t[1] and ns.QuestTitle and ns.QuestTitle(t[1], t[2])) or t[2]
  local state = questDone(t[1]) and ("|cff40ff40" .. ns.Tr("faite") .. "|r") or ""
  ns.TrAdd2(tip, "|cffffd100" .. ns.Tr("À purifier") .. "|r", name .. (state ~= "" and (" · " .. state) or ""), 1, 1, 1, 1, 1, 1)
  local parts = {}
  for _, r in ipairs(t[3]) do
    local who = r[2] < 0 and ns.Tr("coffre du tribut des Gordok") or (ns.NpcName and ns.NpcName(r[2])) or "?"
    parts[#parts + 1] = ns:ItemLinkOrName(r[1]) .. " (" .. who .. ")"
  end
  ns.TrAdd(tip, "|cff9a9a9a" .. ns.Tr("Apporte") .. " " .. table.concat(parts, ", ") .. "|r", 1, 1, 1, true)
  ns.TrAdd(tip, "|cff9a9a9a" .. string.format(ns.Tr("Chez Loren Ravenlock, mont Hyjal (%.1f, %.1f)"), LOREN.x, LOREN.y) .. "|r", 1, 1, 1, true)
end
ns._TokenQuestLines = tokenQuestLines -- (tests)

-- Infobulles : sur un jeton, ce qu'il donne ; sur une pièce, le jeton qui la donne
table.insert(ns.TOOLTIP_EXTRA, function(tip, id, _, head)
  if not (id and ns.opts and ns.opts.tooltip) or (ns.Yielded and ns.Yielded("tooltip")) then return end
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
    tokenQuestLines(tip, token)
  else
    head()
    ns.TrAdd2(tip, "|cffffd100" .. ns.Tr("Tombe en jeton") .. "|r", ns:ItemLinkOrName(token), 1, 1, 1, 1, 1, 1)
    tokenQuestLines(tip, token)
  end
end)
