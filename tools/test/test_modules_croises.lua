-- Modules croisés (26/12/2026 : « contrôle tout ce qui est lié, module l'un à l'autre, savoir si un module désactivé ne
-- perturbe pas un autre ») : chaque module coupé seul, puis chaque paire, puis tout sauf un. À chaque fois TOUTES les
-- pages s'ouvrent, tous les réglages se dessinent, les événements courants passent — sans erreur, et aucune page
-- d'un module coupé ne reste proposée (menu, recherche).
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why):sub(1, 900)) or "")); if not ok then fails = fails + 1 end end
local ERR = {}
GetMoney = GetMoney or function() return 123456 end
local ALL_PAIRS = os.getenv("TOUTES_LES_PAIRES") == "1" -- (contrôle complet à la main : 66 sessions, deux minutes)
geterrorhandler = function() return function(e) ERR[#ERR + 1] = tostring(e) end end
local EVENTS = { { "PLAYER_ENTERING_WORLD" }, { "ZONE_CHANGED_NEW_AREA" }, { "BAG_UPDATE", 0 }, { "BAG_UPDATE_DELAYED" }, { "QUEST_LOG_UPDATE" }, { "UPDATE_FACTION" },
  { "PLAYER_TARGET_CHANGED" }, { "UPDATE_MOUSEOVER_UNIT" }, { "NAME_PLATE_UNIT_ADDED", "nameplate1" }, { "PLAYER_REGEN_DISABLED" }, { "PLAYER_REGEN_ENABLED" },
  { "MERCHANT_SHOW" }, { "MERCHANT_CLOSED" }, { "GUILD_ROSTER_UPDATE" }, { "GROUP_ROSTER_UPDATE" }, { "UNIT_PET", "player" }, { "PLAYER_LEVEL_UP", 60 },
  { "CHAT_MSG_LOOT", "x" }, { "UPDATE_BATTLEFIELD_STATUS", 1 }, { "PLAYER_MONEY" }, { "UNIT_INVENTORY_CHANGED", "player" }, { "PLAYER_EQUIPMENT_CHANGED", 1 } }
local function session(off)
  MODULES_OFF = off
  WFO_DB, ERR, EVENT_FRAMES = nil, {}, {}
  WFOHubFrame, WFOAuctionPanel, WFOAuctionTab = nil, nil, nil
  local ns = LoadAddon("FORGEVER")
  local logged = {}
  local log = ns.LogError
  ns.LogError = function(self, msg, ...) logged[#logged + 1] = tostring(msg); if log then return log(self, msg, ...) end end
  FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
  local function try(label, fn) local ok, e = pcall(fn); if not ok then ERR[#ERR + 1] = label .. " : " .. tostring(e) end end
  -- toutes les pages connues, celles du menu de la guilde comprises
  local pages, seen = {}, {}
  local function add(k) if type(k) == "string" and k ~= "-" and not seen[k] then seen[k] = true; pages[#pages + 1] = k end end
  for k in pairs(ns.HubEnv and ns.HubEnv.PAGE_FUNCS or {}) do add(k) end
  for _, g in ipairs({ true, false }) do
    for _, e in ipairs(ns.NavOrdered(g) or {}) do for _, k in ipairs(type(e[4]) == "table" and e[4] or {}) do add(k) end end
  end
  for _, s in ipairs({ "settings", "settings:perso", "settings:guild" }) do add(s) end
  table.sort(pages)
  for _, p in ipairs(pages) do try("page " .. p, function() ns:ShowHub(p); RunTimers() end) end
  for _, e in ipairs(EVENTS) do try("événement " .. e[1], function() FireEvent(e[1], e[2]); RunTimers() end) end
  try("recherche", function() for _, q in ipairs({ "étoffe", "rare", "quête", "guilde", "sac", "bis", "jcj", "héritage", "familier" }) do
    for _, x in ipairs((ns:FindAnything(q))) do if type(x.open) == "function" then x.open(); RunTimers() end end end end)
  try("infobulle d'objet", function() if ns.ItemUsageLines then ns.ItemUsageLines(2589) end end)
  try("accueil", function() ns:ShowHub("home"); RunTimers() end)
  -- chaque sorte d'objectif : ses étapes, sa page, ses endroits sur la carte (01/01/2027)
  local G = ns.Goals
  ns:SetConfort("goals", true); RunTimers()
  for i = #G.list(), 1, -1 do table.remove(G.list(), i) end
  for _, g in ipairs({ { "item", 18832 }, { "ench", 5 }, { "ench", 1 }, { "prof", 197 }, { "rep", 529 }, { "cls", "class" }, { "cls", "pet" }, { "arme", 200 }, { "tal", "plan" }, { "craft", 18455 },
    { "cq", 8151 }, { "pet", 7434 }, { "her", 736 } }) do
    if G.kinds[g[1]] or g[1] == "item" then
      local goal = { kind = g[1], id = g[2] }
      table.insert(G.list(), goal)
      try("objectif " .. g[1], function()
        local o = G.steps(goal)
        assert(type(o) == "table" and type(o.title) == "string" and type(o.steps) == "table", "étapes illisibles")
        for _, s in ipairs(G.allSteps(o)) do assert(type(s.text) == "string" and s.text ~= "", "étape sans texte") end
        G.sheet(goal); G.sheet(goal); G.mapSpots(1448); G.go(goal, true)
      end)
      table.remove(G.list())
    end
  end
  for _, e in ipairs(logged) do ERR[#ERR + 1] = "noté : " .. e end
  -- aucune page d'un module coupé au menu
  local ghost = {}
  local PM = ns.HubEnv and ns.HubEnv.HX and ns.HubEnv.HX.PAGE_MODULE or {}
  for _, g in ipairs({ true, false }) do
    for _, e in ipairs(ns.NavOrdered(g) or {}) do
      for _, k in ipairs(type(e[4]) == "table" and e[4] or {}) do if PM[k] and off and off[PM[k]] and ns.PageOn(k) then ghost[#ghost + 1] = k end end
    end
  end
  -- … ni dans la recherche de l'en-tête
  for _, q in ipairs({ "familiers", "rares", "hauts faits", "héritage", "réputations", "quêtes de classe", "bis", "jcj" }) do
    for _, x in ipairs((ns:FindAnything(q))) do
      if x.kind == "Page" and type(x.open) == "function" then
        x.open(); RunTimers()
        local k = WFOHubFrame and WFOHubFrame.page
        if PM[k] and off and off[PM[k]] then ghost[#ghost + 1] = "recherche→" .. tostring(k) end
      end
    end
  end
  return ns, ghost
end
local M = {}
for _, m in ipairs(FORGEVER_MODULES) do M[#M + 1] = m end
table.sort(M)
-- Les paires de modules qui se parlent (relevé du 26/12/2026 : tools/… xref) ; les autres paires : TOUTES_LES_PAIRES=1
local LINKED = { ["FORGEVER_Bis+FORGEVER_JcJ"] = true, ["FORGEVER_Heritage+FORGEVER_Quetes"] = true, ["FORGEVER_Guilde+FORGEVER_JcJ"] = true,
  ["FORGEVER_Familiers+FORGEVER_Rares"] = true, ["FORGEVER_Guilde+FORGEVER_HautsFaits"] = true, ["FORGEVER_HV+FORGEVER_Sacs"] = true,
  ["FORGEVER_Monstres+FORGEVER_Rares"] = true }
local cases = { { "tous cochés", nil } }
for i, a in ipairs(M) do
  cases[#cases + 1] = { a:gsub("FORGEVER_", "") .. " coupé", { [a] = true } }
  for j = i + 1, #M do if ALL_PAIRS or LINKED[a .. "+" .. M[j]] then cases[#cases + 1] = { a:gsub("FORGEVER_", "") .. " et " .. M[j]:gsub("FORGEVER_", "") .. " coupés", { [a] = true, [M[j]] = true } } end end
  local allBut = {}
  for _, b in ipairs(M) do if b ~= a then allBut[b] = true end end
  cases[#cases + 1] = { a:gsub("FORGEVER_", "") .. " seul", allBut }
end
-- PART=2/5 : une combinaison sur cinq (chacune repart de zéro) ; cinq parts lancées ensemble font tout l'essai, plus vite
local part, parts = (os.getenv("PART") or "1/1"):match("^(%d+)/(%d+)$")
part, parts = tonumber(part), tonumber(parts)
assert(part and parts and part >= 1 and part <= parts, "PART : attendu « 2/5 »")
local mine = {}
for i, c in ipairs(cases) do if (i - 1) % parts == part - 1 then mine[#mine + 1] = c end end
cases = mine
assert(#cases > 0, "aucune combinaison dans cette part")
local bad = 0
for _, c in ipairs(cases) do
  local _, ghost = session(c[2])
  if #ERR > 0 or #ghost > 0 then
    bad = bad + 1
    check(c[1] .. " : aucune erreur, aucune page fantôme", false, table.concat(ERR, " | ") .. (#ghost > 0 and (" || au menu : " .. table.concat(ghost, " ")) or ""))
  end
end
check(#cases .. " combinaisons de modules : toutes les pages, les événements et la recherche passent", bad == 0, bad)
MODULES_OFF = nil
print(fails == 0 and "MODULES CROISÉS OK" or (fails .. " ÉCHEC(S)")); os.exit(fails == 0 and 0 or 1)
