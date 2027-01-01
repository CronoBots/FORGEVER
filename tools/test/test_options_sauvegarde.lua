-- Options : chaque réglage est gardé au rechargement ; une valeur abîmée ou disparue rend celle de départ, sans erreur et sans
-- toucher à la sauvegarde ; les boutons des réglages marchent aussi quand leur aide est coupée (01/01/2027)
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
if os.getenv("FAKE") then end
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
local rows = {}
local function add(r) if r.key then rows[#rows + 1] = r end for _, m in ipairs(r.more or {}) do add(m) end end
for _, g in ipairs(ns.CONFORT_ROWS) do for _, r in ipairs(g.rows) do add(r) end end
local function choices(r) local o = type(r.options) == "function" and r.options() or r.options; local l = {}; for i, x in ipairs(o or {}) do l[i] = type(x) == "table" and x[1] or x end return l end
local function done(t) for e, w in pairs(ERR) do local l, n = {}, 0; for k in pairs(w) do n = n + 1; if #l < 5 then l[#l + 1] = k end end; print("ERREUR", e:sub(1, 170), "|", n, table.concat(l, ", ")) end print("fini", t, #rows) end

local fails = 0
local function BAD(...) fails = fails + 1; print("ÉCHEC ", ...) end
local want, n = {}, 0
for _, r in ipairs(rows) do if not r.key:find("^page:") and not r.key:find("^addon:") and not r.key:find("^module:") and not r.run and r.kind ~= "button" and not r.cvar and r.key ~= "lang" and not r.key:find("^profile") then
  local was = ns:Confort(r.key); local v; if type(was) == "boolean" then v = not was elseif r.options then local c = choices(r); v = c[#c] == was and c[1] or c[#c] end
  if v ~= nil then WHERE = r.key .. " valeur"; rp(ns.SetConfort, ns, r.key, v); if ns:Confort(r.key) ~= v then BAD("non pris", r.key, tostring(v), tostring(ns:Confort(r.key))) else want[r.key] = v; n = n + 1 end end
end end
-- (ce qui a été changé par une autre option en chemin)
for k, v in pairs(want) do if ns:Confort(k) ~= v then print("CHANGÉ PAR UNE AUTRE", k, tostring(v), tostring(ns:Confort(k))); want[k] = nil end end
WHERE = "rechargement"; FireEvent("PLAYER_LOGOUT")
ns = LoadAddon("FORGEVER"); FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()

for k, v in pairs(want) do if ns:Confort(k) ~= v then BAD("perdu au rechargement", k, tostring(v), tostring(ns:Confort(k))) end end
if n < 400 then BAD("trop peu de réglages essayés", n) end
-- Taille réglée à la main (le coin de la fenêtre du donjon) : hors de la liste, mais gardée
ns:SetConfort("dwScale", 103); if ns:Confort("dwScale") ~= 103 then BAD("taille réglée à la main perdue", tostring(ns:Confort("dwScale"))) end
-- valeurs abîmées
for _, bad in ipairs({ "n'importe quoi", 99999, -5, {}, true }) do
  rows = {}; for _, g in ipairs(ns.CONFORT_ROWS) do for _, r in ipairs(g.rows) do add(r) end end
  local t = ns.db.confort; for _, r in ipairs(rows) do if not r.get and not r.set and not r.opt and not r.cvar and r.key and not r.key:find(":") and not r.run then t[r.key] = bad end end
  WHERE = "abîmée " .. tostring(bad); FireEvent("PLAYER_LOGOUT")
  ns = LoadAddon("FORGEVER"); FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers() 
  fire(); fire()
  local kept = {}; for _, r in ipairs(rows) do if r.options and not r.get and not r.opt then local v, ok = ns:Confort(r.key), false; for _, c in ipairs(choices(r)) do if c == v or type(c) == "number" and type(v) == "number" and v > 0 and v <= c * 2 then ok = true end end; if not ok then kept[#kept + 1] = r.key .. "=" .. tostring(v) end end end
  if #kept > 0 then BAD("valeur hors choix gardée", tostring(bad), table.concat(kept, " ")) end
  if ns.db.confort.arrowSize ~= bad then BAD("sauvegarde touchée", tostring(bad)) end
  for _, pg in ipairs({ "settings", "home", "gear", "bags" }) do local ok, e = rp(ns.ShowHub, ns, pg); if not ok then note(e) end end; fire(); WFOHubFrame:Hide()
end
rows = {}; for _, g in ipairs(ns.CONFORT_ROWS) do for _, r in ipairs(g.rows) do add(r) end end
for _, r in ipairs(rows) do if r.run then WHERE = r.key .. " (aide coupée)"; if r.parent then rp(ns.SetConfort, ns, r.parent, false) end; local ok, e = rp(r.run, CreateFrame("Button")); if not ok then note(e) end; fire() end end
for e, w in pairs(ERR) do BAD("erreur", e:sub(1, 170), (next(w))) end
print((fails == 0 and "OK     " or "ÉCHEC  ") .. n .. " réglages gardés, 5 sauvegardes abîmées, tous les boutons ; " .. fails .. " défaut(s)")
os.exit(fails == 0 and 0 or 1)
