-- Banc d'essai de toutes les options (01/01/2027, « refais un tour de fiabilité de toutes les options ») : chacune est
-- coupée, allumée, essayée avec chacun de ses choix pendant que les événements du jeu arrivent, puis coupée. Aucune erreur,
-- même avalée par l'addon ; rien ne reste après coupure (cadre, minuterie, écoute). Lancé par test_options_banc_1 à 4.
-- PARTS, PART : la part des options de ce lancement ; ALLON : toutes les autres allumées
ERR, WHERE = {}, "chargement"
local rp = pcall
local function note(e) e = tostring(e); if (e:find("FORGEVER", 1, true)) and (e:find("attempt to", 1, true) or e:find("bad argument", 1, true) or e:find("stack overflow", 1, true) or e:find("no field", 1, true)) then local k = e:gsub("^.*FORGEVER", "FORGEVER"); ERR[k] = ERR[k] or {}; ERR[k][WHERE] = (ERR[k][WHERE] or 0) + 1 end end
pcall = function(f, ...) local r = table.pack(rp(f, ...)); if not r[1] then note(r[2]) end return table.unpack(r, 1, r.n) end
dofile("tools/test/wowmock.lua")
NEW_PLAYER = not ALLON
PLAYER = { class = CLASS or "HUNTER", level = LEVEL or 60, faction = SIDE or "Horde", name = "Banc" }
local function def(n, f) if _G[n] == nil then _G[n] = f end end
local function defin(t, n, f) _G[t] = _G[t] or {}; if rawget(_G[t], n) == nil then _G[t][n] = f end end
def("GetContainerItemID", function() return 13404 end); defin("C_Container", "GetContainerItemID", function() return 13404 end)
def("SetItemButtonQuality", function() end); def("GetCursorInfo", function() end); def("GetMoney", function() return 123456 end)
def("UnitXP", function() return 100 end); def("UnitXPMax", function() return 1000 end); def("GetXPExhaustion", function() return 50 end)
def("GetNetStats", function() return 1, 1, 30, 40 end); def("GetFramerate", function() return 60 end)
def("UnitExists", function(u) return u == "player" or u == "target" end); def("UnitHealth", function() return 50 end); def("UnitHealthMax", function() return 100 end)
def("UnitName", function() return "Banc" end); def("UnitIsDead", function() return false end); def("UnitAffectingCombat", function() return false end)
defin("C_CurrencyInfo", "GetCurrencyInfo", function(id) return { name = "Monnaie", quantity = 3, iconFileID = 1, maxQuantity = 0, discovered = true } end)
defin("C_Item", "GetItemCount", function() return 1 end); def("GetItemCount", function() return 1 end)
defin("C_LootHistory", "GetNumItems", function() return 0 end)
defin("C_LootHistory", "GetSortedDropsForEncounter", function() return {} end); defin("C_LootHistory", "GetSortedInfoForDrop", function() end); defin("C_LootHistory", "GetAllEncounterInfos", function() return {} end)
def("SetItemButtonCount", function() end); def("SetItemButtonTexture", function() end); defin("C_CurrencyInfo", "GetCurrencyListSize", function() return 2 end)
defin("C_CurrencyInfo", "GetCurrencyListInfo", function(i) return { name = "M" .. i, quantity = 2, isHeader = i == 1, iconFileID = 1, currencyID = 1900 + i } end); defin("C_CurrencyInfo", "GetCurrencyListLink", function(i) return "|Hcurrency:" .. (1900 + i) .. "|h" end)
defin("C_Item", "GetItemIconByID", function() return 134400 end); defin("C_Item", "GetItemNameByID", function(i) return "Objet " .. tostring(i) end)
def("SetItemButtonDesaturated", function() end)
def("EnumerateFrames", function() return nil end)
MockFrame.GetChildren = function() end; MockFrame.GetPoint = function(f) return "CENTER", UIParent, "CENTER", 0, 0 end; GameTooltipText = MockFrame.new and MockFrame.new() or CreateFrame("Frame"); GameTooltipText.GetFont = function() return "Fonts\\x.ttf", 12, "" end
C_Timer.NewTimer = C_Timer.NewTimer or function(d, fn) local t = { Cancel = function(s) s.cancelled = true end }; C_Timer.After(d, function() if not t.cancelled then fn(t) end end); return t end
ALL_FRAMES = {}; local cf = CreateFrame; CreateFrame = function(...) local f = cf(...); ALL_FRAMES[f] = true; local i = debug.getinfo(2, "Sl"); rawset(f, "_born", (i and i.short_src:gsub("^.*FORGEVER", "FORGEVER") or "?") .. ":" .. (i and i.currentline or 0)); return f end
LIVE = {}; local nt = C_Timer.NewTicker; C_Timer.NewTicker = function(d, fn) local i = debug.getinfo(2, "Sl"); local t = nt(d, fn); LIVE[t] = i.short_src:gsub("^.*FORGEVER", "FORGEVER") .. ":" .. i.currentline; return t end
GetTime = function() return NOW end
MockFrame.SetShown = function(s, v) if v then s:Show() else s:Hide() end end
ns = LoadAddon("FORGEVER"); FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
if ns.LogError then local le = ns.LogError; ns.LogError = function(s, m, ...) note(m); return le(s, m, ...) end end
geterrorhandler = function() return note end
local ARGS = { UNIT_AURA = { "player" }, UNIT_HEALTH = { "player" }, UNIT_POWER_UPDATE = { "player", "MANA" }, NAME_PLATE_UNIT_ADDED = { "nameplate1" }, NAME_PLATE_UNIT_REMOVED = { "nameplate1" }, CHAT_MSG_LOOT = { "x" }, CHAT_MSG_ADDON = { "x", "y", "GUILD", "z" }, GET_ITEM_INFO_RECEIVED = { 13404, true }, PLAYER_LEVEL_UP = { 60 }, QUEST_ACCEPTED = { 4102 }, QUEST_TURNED_IN = { 4102, 1, 1 }, QUEST_REMOVED = { 4102 }, ADDON_LOADED = { "Autre" }, PLAYER_EQUIPMENT_CHANGED = { 1 }, UI_ERROR_MESSAGE = { 1, "x" }, UI_INFO_MESSAGE = { 1, "x" }, START_LOOT_ROLL = { 1, 60 }, ENCOUNTER_END = { 1, "x", 1, 5, 1 }, ENCOUNTER_START = { 1, "x", 1, 5 }, CVAR_UPDATE = { "x", "1" }, MODIFIER_STATE_CHANGED = { "LSHIFT", 1 }, PLAYER_LOGOUT = false, PLAYER_LOGIN = false }
local function fire()
  local evs = {}; for f in pairs(EVENT_FRAMES) do for e in pairs(f._events) do evs[e] = true end end
  for e in pairs(evs) do local a = ARGS[e]; if a ~= false then
    if not a then if e:find("^UNIT_") then a = { "player", 1, 75 } elseif e:find("^CHAT_MSG") then a = { "bonjour", "Qui-Royaume", "", "", "", "", 0, 0, "", 0, 1, "Player-1-1" } else a = {} end end
    for f in pairs(EVENT_FRAMES) do if f._events[e] and f._scripts.OnEvent then local ok, err = rp(f._scripts.OnEvent, f, e, table.unpack(a)); if not ok then note(err) end end end end end
  local stop, n = NOW + 2, 0
  while #TIMERS > 0 and n < 300 do local b = 1; for i = 2, #TIMERS do if TIMERS[i].t < TIMERS[b].t then b = i end end; if TIMERS[b].t > stop then break end
    local t = table.remove(TIMERS, b); NOW = math.max(NOW, t.t); n = n + 1; local ok, err = rp(t.fn); if not ok then note(err) end end
  NOW = math.max(NOW, stop)
  for f in pairs(ALL_FRAMES) do local u = f._scripts.OnUpdate; if u and f._shown then local ok, err = rp(u, f, 0.3); if not ok then note(err) end end end
end
local function snap() local s, t, e = {}, {}, {}
  for f in pairs(ALL_FRAMES) do if f._shown and not f._parent or f._shown and f._parent == UIParent then s[f] = true end end
  for k, src in pairs(LIVE) do if not k.cancelled then t[src] = (t[src] or 0) + 1 end end
  for f in pairs(EVENT_FRAMES) do for ev in pairs(f._events) do if not ev:find("AUCTION") and not ev:find("COMMODITY") and not ev:find("^ITEM_SEARCH_RESULTS") then -- (écoutés tant que l'hôtel des ventes est ouvert, ouvert ou non selon l'ordre des événements)
      e[(f._born or "?") .. " " .. ev] = (e[(f._born or "?") .. " " .. ev] or 0) + 1 end end end
  return s, t, e end
WHERE = "départ"; fire(); fire()
PORTRAIT = function(f) return tostring(f._born):find("HubPerso.lua", 1, true) ~= nil end -- (le lecteur de portraits, invisible)
local rows = {}
local function add(r, g) if r.key then rows[#rows + 1] = r end for _, m in ipairs(r.more or {}) do add(m) end end
for _, g in ipairs(ns.CONFORT_ROWS) do for _, r in ipairs(g.rows) do add(r, g) end end
LEFT = {}
-- (normaux : portrait caché d'un PNJ, note « rechargement à faire » d'un module, minuterie de la barre d'infos qui se replie,
-- petite fenêtre des suggestions, arrivée pendant l'essai)
OKLEFT = { ["module:perso"] = true, ["module:guild"] = true, profileByClass = true, infoBarPinned = true, infoBarBG = true }
if ALLON then WHERE = "tout allumer"; for _, r in ipairs(rows) do if not r.key:find("^page:") and not r.run and r.kind ~= "button" and type(ns:Confort(r.key)) == "boolean" then local ok, err = rp(ns.SetConfort, ns, r.key, true); if not ok then note(err) end end end; fire() end
local t0, runs = os.clock(), 0
for idx, r in ipairs(rows) do if idx % PARTS == PART and not r.key:find("^page:") then
  local key = r.key
  if r.kind == "button" or r.run then
    WHERE = key .. " (clic)"; if r.parent then pcall(ns.SetConfort, ns, r.parent, NOPARENT ~= true) end if r.run then local ok, err = rp(r.run, CreateFrame("Button")); if not ok then note(err) end end runs = runs + 1; fire()
  elseif r.key ~= "resetAll" then
    local was = ns:Confort(key)
    if r.parent then WHERE = key .. " (parent)"; if not ns:ConfortOn(r.parent) then PARENT = r.parent; ns:SetConfort(r.parent, true) end end
    local vals = {}
    if r.options then local o = type(r.options) == "function" and r.options() or r.options; for i, x in ipairs(o) do vals[#vals + 1] = type(x) == "table" and x[1] or x end
    elseif type(was) == "boolean" or was == nil then vals = { true } 
    elseif type(was) == "number" then vals = { r.min or 0, r.max or 100, was } end
    if type(was) == "boolean" then ns:SetConfort(key, false); fire() end
    local s0, tk0, e0 = snap()
    for _, v in ipairs(vals) do WHERE = key .. "=" .. tostring(v); runs = runs + 1; local ok, err = rp(ns.SetConfort, ns, key, v); if not ok then note(err) end
      if v == true then rp(ns.SetConfort, ns, key, false); rp(ns.SetConfort, ns, key, true) end -- (coupée et rallumée d'affilée)
      fire() end
    if type(was) == "boolean" then
      WHERE = key .. " (coupée)"; rp(ns.SetConfort, ns, key, false); fire()
      local s1, tk1, e1 = snap(); local l = {}
      for f in pairs(s1) do if not s0[f] and not tostring(f._born):find("Commun.lua:713") and f ~= rawget(_G, "WFOLieux_suggest") and f._name ~= "WFOLieux_suggest" and not PORTRAIT(f) then l[#l + 1] = "cadre " .. tostring(f._born) .. " " .. tostring(f._name or "") end end
      for k, c in pairs(tk1) do if c > (tk0[k] or 0) then l[#l + 1] = "minuterie " .. k end end
      for k, c in pairs(e1) do if c > (e0[k] or 0) then l[#l + 1] = "évén. " .. k end end
      if l[1] then table.sort(l); LEFT[key] = table.concat(l, " ; ", 1, math.min(4, #l)) .. (#l > 4 and " … " .. #l or "") end
    end
    WHERE = key .. " (remise)"; rp(ns.SetConfort, ns, key, was)
    if PARENT then rp(ns.SetConfort, ns, PARENT, false); PARENT = nil end
  end
end end
for e, w in pairs(ERR) do local l, n = {}, 0; for k in pairs(w) do n = n + 1; if #l < 5 then l[#l + 1] = k end end; print("ÉCHEC  erreur :", e:sub(1, 170), "|", n, table.concat(l, ", ")) end
local fails = 0
for e in pairs(ERR) do fails = fails + 1 end
for k, v in pairs(LEFT) do if not OKLEFT[k] then fails = fails + 1; print("ÉCHEC  reste après coupure : " .. k .. " · " .. v) end end
if runs < 150 then fails = fails + 1; print("ÉCHEC  trop peu d'essais : " .. runs) end
-- (témoin : une vraie faute serait vue)
ERR = {}; WHERE = "témoin"; pcall(function() error("FORGEVER/x.lua:1: attempt to index a nil value") end)
if not next(ERR) then fails = fails + 1; print("ÉCHEC  le banc ne voit plus les erreurs") end
print((fails == 0 and "OK     " or "ÉCHEC  ") .. runs .. " essais sur " .. #rows .. " options, " .. fails .. " défaut(s)")
os.exit(fails == 0 and 0 or 1)
