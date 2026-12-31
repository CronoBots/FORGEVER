local ADDON, ns = ...

-- Raccourcis (12/12/2026, ce que OneForAll offrait ; code propre à FORGEVER) :
--  * touches à choisir dans Options › Raccourcis › FORGEVER : ouvrir la fenêtre ou une de ses pages, cacher la discussion ;
--  * /rl : recharger l'interface ;
--  * /wfo où : la zone et tes coordonnées (réponse à ta commande) ;
--  * une version plus récente de FORGEVER chez au moins deux membres de ta guilde, ou chez un membre de ton groupe ou
--    de ton raid : un mot à l'écran, une fois.

ns.ConfortDefine("general", "Messages", {
  { key = "versionNotice", label = "Me dire quand une version plus récente existe", desc = "Vue chez deux membres de ta guilde, ou chez un membre de ton groupe ou de ton raid. Un mot à l'écran, une fois par session.", def = false,
    tip = "Un message invisible dit aussi ta version aux membres de ton groupe qui ont l'addon." },
})

-- Touches : page de la fenêtre (deuxième appui sur la même touche : fermée)
local PAGES = { gear = true, bags = true, ah = true, instances = true, profs = true, trainer = true, chars = true, settings = true, upgrades = true, pvp = true,
  talents = true, books = true, pets = true }
local PROF_TABS = { profplan = "plan", profcost = "cost", shopping = "list" }
function FORGEVER_Key(what)
  if what == "toggle" then
    if ns.OpenHereDungeon and ns.OpenHereDungeon() then return end -- (dans un donjon : sa fiche, si l'option est allumée)
    return ns:ToggleHub()
  end
  if what == "guild" then return ns.ToggleHubGuild and ns:ToggleHubGuild() end
  if what == "chat" then return ns.ToggleChat and ns:ToggleChat() end
  if what == "food" then return ns.FoodMenu and ns.FoodMenu() end
  if what == "item" then return ns.ShowItemSheet and ns:ShowItemSheet() end
  if what == "review" then
    if ns.ShowItemReview then return ns:ShowItemReview() end
    return ns.Notice(ns.FrEn("Le module Sacs est éteint : Réglages › Ce que tu utilises.", "The Bags module is off: Settings › What you use."))
  end
  if what == "profguide" then return ns.PlanGuideToggle and ns:PlanGuideToggle() end
  -- Métiers : monter son métier, coûts et bénéfices, liste de courses (deuxième appui : fermée)
  local tab = PROF_TABS[what]
  if tab then
    local hub = WFOHubFrame
    if hub and hub:IsShown() and hub.page == "profs" and hub.profTab == tab then hub:Hide() return end
    if not hub then ns:ShowHub("profs"); hub = WFOHubFrame end
    if not hub then return end
    hub.profTab = tab; if tab == "plan" then hub.planLine = false end
    return ns:ShowHub("profs")
  end
  if not PAGES[what] then return end
  local hub = WFOHubFrame
  if hub and hub:IsShown() and hub.page == what then hub:Hide() return end
  ns:ShowHub(what)
end
local NAMES = {
  { "TOGGLE", "Ouvrir ou fermer FORGEVER", "Open or close FORGEVER" },
  { "GEAR", "Équipement", "Gear" },
  { "UPGRADES", "Améliorations", "Upgrades" },
  { "BAGS", "Sacs et banque", "Bags and bank" },
  { "AH", "Hôtel des ventes", "Auction house" },
  { "INSTANCES", "Donjons et raids", "Dungeons and raids" },
  { "PVP", "JcJ", "PvP" },
  { "PROFS", "Métiers", "Professions" },
  { "TRAINER", "Sorts à apprendre", "Spells to learn" },
  { "CHARS", "Mes personnages", "My characters" },
  { "SETTINGS", "Réglages", "Settings" },
  { "GUILD", "Espace guilde", "Guild space" },
  { "CHAT", "Cacher ou montrer la discussion", "Hide or show the chat" },
  { "PROFPLAN", "Monter son métier", "Level a profession" },
  { "PROFGUIDE", "Guide de métier (montrer ou cacher)", "Profession guide (show or hide)" },
  { "PROFCOST", "Coûts et bénéfices", "Costs and profits" },
  { "SHOPPING", "Liste de courses", "Shopping list" },
  { "TALENTS", "Talents", "Talents" },
  { "BOOKS", "Livres de bibliothèque", "Library books" },
  { "PETS", "Familiers", "Pets" },
}
-- Touches nommées par d'autres fichiers à leur chargement (FicheObjet, TriObjets, ConfortRepas, ConfortDesenchant)
local OTHERS = {
  { "FORGEVER_ITEM", "Fiche de l'objet survolé", "Sheet of the hovered item" },
  { "FORGEVER_REVIEW", "Tes objets, par ce qu'il y a à en faire", "Your items, by what to do with them" },
  { "FORGEVER_FOOD", "Manger et boire (liste sous la souris)", "Eat and drink (list at the mouse)" },
  { "CLICK FORGEVERDesenchanter:LeftButton", "Désenchanter l'objet prêt (fenêtre ouverte)", "Disenchant the ready item (window open)" },
}
-- Au chargement, puis de nouveau quand la langue est choisie (ns.SetLanguage, Core.lua) : les fichiers sont lus avant, et
-- les touches restaient en français dans un jeu en anglais
function ns.BindingNames()
  for _, n in ipairs(NAMES) do _G["BINDING_NAME_FORGEVER_" .. n[1]] = ns.FrEn(n[2], n[3]) end
  for _, n in ipairs(OTHERS) do _G["BINDING_NAME_" .. n[1]] = ns.FrEn(n[2], n[3]) end
end
ns.BindingNames()

-- /rl
SLASH_FORGEVERRELOAD1 = "/rl"
SlashCmdList.FORGEVERRELOAD = function() ReloadUI() end

-- /wfo où : ta zone et tes coordonnées (texte ; Main.lua l'écrit en réponse à la commande)
function ns:WhereText()
  local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  local info = map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
  local zone = (info and ns.isStr(info.name) and info.name) or (GetZoneText and GetZoneText()) or "?"
  local sub = GetSubZoneText and GetSubZoneText() or ""
  local pos = map and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(map, "player")
  local x, y
  if pos and pos.GetXY then x, y = pos:GetXY() end
  local place = zone .. ((ns.isStr(sub) and sub ~= "" and sub ~= zone) and (" · " .. sub) or "")
  if ns.isNum(x) and ns.isNum(y) and (x > 0 or y > 0) then
    return string.format("%s : %.1f, %.1f", place, x * 100, y * 100)
  end
  return place .. " · " .. ns.Tr("pas de coordonnées ici")
end

-- Version plus récente chez au moins deux membres
local function parts(v) local t = {}; for n in tostring(v or ""):gmatch("%d+") do t[#t + 1] = tonumber(n) end; return t end
local function newer(a, b)
  local x, y = parts(a), parts(b)
  for i = 1, math.max(#x, #y) do
    local p, q = x[i] or 0, y[i] or 0
    if p ~= q then return p > q end
  end
  return false
end
ns._VersionNewer = newer
local told = false
local function myVersion()
  local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  local ok, v = pcall(meta or function() end, ADDON, "Version")
  return ok and ns.isStr(v) and v or ""
end
-- Une version publiée : des chiffres et des points (une version d'essai, « 3.10.0-beta », n'est jamais annoncée)
local function released(v) return ns.isStr(v) and #v <= 16 and v:match("^%d+[%d.]*$") ~= nil end
local function tell(best)
  if told or not best then return nil end
  told = true
  ns.Notice(ns.FrEn("FORGEVER " .. best .. " est sortie : mets-la à jour avec l'application CurseForge.",
    "FORGEVER " .. best .. " is out: update it with the CurseForge app."))
  return best
end
function ns:CheckNewerVersion()
  if told or not (ns.ConfortOn and ns:ConfortOn("versionNotice")) or not self.GuildMembers then return nil end
  local mine = myVersion()
  local ok, members = pcall(self.GuildMembers, self)
  if not ok or type(members) ~= "table" then return nil end
  local seen = {}
  for _, x in pairs(members) do if released(x.ver) then seen[x.ver] = (seen[x.ver] or 0) + 1 end end
  local best
  for v, n in pairs(seen) do if n >= 2 and newer(v, mine) and (not best or newer(v, best)) then best = v end end
  return tell(best)
end

-- Groupe et raid (12/12/2026, ce que OneForAll faisait aussi ; code propre à FORGEVER). Messages d'addon invisibles, sur
-- le canal du groupe, seulement si l'option est allumée : en rejoignant un groupe (ou quand il change, au plus une fois
-- par minute), « Q~ta version » ; celui qui a une version plus récente répond « V~sa version » après un court délai
-- au hasard (un seul répond : les autres l'ont entendu). Un membre du groupe suffit (le canal du groupe ne vient que de
-- lui). Pendant un boss, le jeu suspend ces messages : la question repart au prochain changement du groupe.
local VPREFIX = "WFOV"
local lastAsk, lastAnswer, heardV = {}, {}, {}
local function groupChannel() return ns.GroupChannel() end -- (Commun.lua)
local function vsend(text, ch)
  if not (ch and C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
  pcall(C_ChatInfo.SendAddonMessage, VPREFIX, text, ch)
end
local function vnow() return GetTime and GetTime() or 0 end
function ns.VersionAskGroup()
  if told or not (ns.ConfortOn and ns:ConfortOn("versionNotice")) then return false end
  local ch, mine = groupChannel(), myVersion()
  if not ch or mine == "" or vnow() - (lastAsk[ch] or -1e9) < 60 then return false end
  lastAsk[ch] = vnow()
  vsend("Q~" .. mine, ch)
  return true
end
-- Message reçu du groupe : rend la version annoncée, si elle est plus récente que la nôtre
function ns.VersionGroupMessage(text, channel)
  if not (ns.ConfortOn and ns:ConfortOn("versionNotice")) then return nil end
  if channel ~= "PARTY" and channel ~= "RAID" and channel ~= "INSTANCE_CHAT" then return nil end
  local kind, v = tostring(text):match("^(%a)~(.+)$")
  if kind ~= "Q" and kind ~= "V" then return nil end
  local mine = myVersion()
  if kind == "V" then heardV[v] = vnow() end
  -- (la question porte aussi la version de celui qui la pose : elle peut être plus récente que la nôtre)
  if released(v) and newer(v, mine) then return tell(v) end
  -- Une question d'une version plus ancienne : on répond, une fois par minute et par canal, si personne ne l'a déjà fait
  if kind == "Q" and released(mine) and newer(mine, v) and vnow() - (lastAnswer[channel] or -1e9) >= 60 then
    lastAnswer[channel] = vnow()
    local function go() if not (heardV[mine] and vnow() - heardV[mine] < 30) then vsend("V~" .. mine, channel) end end
    if C_Timer and C_Timer.After then C_Timer.After(1 + math.random() * 4, go) else go() end
  end
  return nil
end
do
  local gev, waiting = CreateFrame("Frame"), false
  for _, e in ipairs({ "GROUP_JOINED", "GROUP_ROSTER_UPDATE", "CHAT_MSG_ADDON" }) do pcall(gev.RegisterEvent, gev, e) end
  gev:SetScript("OnEvent", function(_, e, prefix, text, channel)
    if e ~= "CHAT_MSG_ADDON" then
      -- (un instant plus tard, une seule fois pour une rafale : le groupe vient de changer, ses membres arrivent)
      if not told and not waiting and C_Timer and C_Timer.After and ns.ConfortOn and ns:ConfortOn("versionNotice") then
        waiting = true
        C_Timer.After(3, function() waiting = false; pcall(ns.VersionAskGroup) end)
      end
      return
    end
    if told or not (ns.isStr(prefix) and prefix == VPREFIX and ns.isStr(text) and ns.isStr(channel)) then return end
    pcall(ns.VersionGroupMessage, text, channel)
  end)
  if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, VPREFIX) end
end
ns._VersionReset = function() told = false; lastAsk, lastAnswer, heardV = {}, {}, {} end -- (tests)
-- (relu quand le jeu met à jour la liste de la guilde, au plus une fois par minute)
local last = -1e9
local ev = CreateFrame("Frame")
pcall(ev.RegisterEvent, ev, "GUILD_ROSTER_UPDATE")
ev:SetScript("OnEvent", function()
  if told then ev:UnregisterAllEvents() return end
  local t = GetTime and GetTime() or 0
  if t - last < 60 then return end
  last = t
  pcall(ns.CheckNewerVersion, ns)
end)

---------------------------------------------------------------------------
-- Partager ses réglages : un texte à copier, qu'un autre joueur colle chez lui. Les réglages de FORGEVER changés par
-- rapport au départ, et depuis le 12/12/2026 la disposition : thème, menu, places et tailles des fenêtres (pas les
-- réglages du jeu, ni les listes). Profils nommés, choisis par personnage ; réglages envoyés à un joueur qui accepte.
-- (Ce que OneForAll offrait avec ses profils ; code propre à FORGEVER.)
---------------------------------------------------------------------------
ns.ConfortDefine("general", "Partager tes réglages", {
  { key = "settingsExport", kind = "action", button = "Copier…", label = "Copier tes réglages", desc = "Un texte à donner à un ami : collé chez lui, il retrouve tes réglages, ton thème, ton menu et la place de tes fenêtres.",
    run = function() ns:ExportSettings() end },
  { key = "settingsImport", kind = "action", button = "Coller…", label = "Reprendre les réglages d'un ami", desc = "Colle le texte qu'il t'a donné. L'interface se recharge ensuite.",
    run = function() ns:ImportSettings() end },
  { key = "settingsSend", kind = "action", button = "Envoyer…", label = "Envoyer tes réglages à un joueur", desc = "Il doit avoir FORGEVER et accepter. Chez lui, ils arrivent dans un profil à part.",
    run = function() ns:AskSendSettings() end },
  { key = "profileReceive", def = false, label = "Recevoir les réglages d'un joueur", desc = "On te demande d'abord. Ils arrivent dans un profil à part : rien ne change chez toi." },
}, 40)

-- Disposition gardée avec les réglages (clés de WFO_DB) : thème et couleur, pages cachées et ordre du menu, ordre de la
-- barre de la minicarte, place et taille de la fenêtre, barre d'infos, places des petites fenêtres et des fenêtres du jeu,
-- fenêtre du donjon, boutons de la minicarte
local LAYOUT = { "skin", "accent", "hiddenPages", "navOrder", "mmOrder", "hubPos", "hubScale", "hubHeight", "toolBar", "confortPos",
  "lootToastPos", "petTeachPos", "confortWin", "dungeonWin", "minimap", "minimapGuild", "minimapBar" }
local IS_LAYOUT = {}
for _, k in ipairs(LAYOUT) do IS_LAYOUT[k] = true end
ns.SETTINGS_LAYOUT = LAYOUT

local function scalar(v) local t = type(v); return t == "boolean" or t == "number" or t == "string" end
-- Copie d'une table de la sauvegarde : seulement des valeurs simples et des tables, 5 niveaux au plus
local function copy(v, depth)
  if type(v) ~= "table" then if scalar(v) then return v end return nil end -- (« coupé » compris)
  depth = depth or 0
  if depth > 5 then return nil end
  local t = {}
  for k, x in pairs(v) do
    if type(k) == "string" or type(k) == "number" then t[k] = copy(x, depth + 1) end
  end
  return t
end

-- Texte : « FORGEVER2;c.clé=valeur;o.clé=valeur;l.clé=valeur ». Valeur : b1 / b0, n<nombre>, s<texte>, t{…} pour une table
-- (paires clé:valeur séparées par des virgules). Les signes qui séparent sont écrits %XX dans les textes.
local function esc(s, set) return (s:gsub(set, function(c) return string.format("%%%02X", c:byte()) end)) end
local function unesc(s) return (s:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)) end
local TSEP = "[%%;=,:{}]"
local function ser(v, depth)
  local t = type(v)
  if t == "boolean" then return v and "b1" or "b0" end
  if t == "number" then if v ~= v or v == math.huge or v == -math.huge then return nil end return "n" .. tostring(v) end
  if t == "string" then return "s" .. esc(v, TSEP) end
  if t ~= "table" or depth > 5 then return nil end
  local keys = {}
  for k in pairs(v) do if type(k) == "string" or type(k) == "number" then keys[#keys + 1] = k end end
  table.sort(keys, function(a, b) if type(a) == type(b) then return a < b end return type(a) == "number" end)
  local parts = {}
  for _, k in ipairs(keys) do
    local sv = ser(v[k], depth + 1)
    if sv then parts[#parts + 1] = (type(k) == "number" and ("n" .. tostring(k)) or ("s" .. esc(k, TSEP))) .. ":" .. sv end
  end
  return "{" .. table.concat(parts, ",") .. "}"
end
-- Lecture d'une table écrite par ser : nil si le texte est abîmé (au plus 3000 valeurs, 6 niveaux)
local function deser(s)
  local pos, count = 1, 0
  local function val(depth)
    count = count + 1
    if count > 3000 or depth > 6 then error("x") end
    local c = s:sub(pos, pos)
    if c == "{" then
      pos = pos + 1
      local t = {}
      if s:sub(pos, pos) == "}" then pos = pos + 1 return t end
      while true do
        local k = val(depth + 1)
        if (type(k) ~= "string" and type(k) ~= "number") or s:sub(pos, pos) ~= ":" then error("x") end
        pos = pos + 1
        t[k] = val(depth + 1)
        local d = s:sub(pos, pos)
        pos = pos + 1
        if d == "}" then return t elseif d ~= "," then error("x") end
      end
    end
    local body = s:match("^[^,:{}]*", pos + 1)
    pos = pos + 1 + #body
    if c == "b" then return body == "1" end
    if c == "n" then local x = tonumber(body); if not x then error("x") end return x end
    if c == "s" then return unesc(body) end
    error("x")
  end
  local ok, v = pcall(val, 0)
  if ok and pos == #s + 1 then return v end
end
ns._SettingsSer, ns._SettingsDeser = function(v) return ser(v, 0) end, deser -- (tests)

local function enc(v)
  if v == true then return "b1" elseif v == false then return "b0" end
  if type(v) == "number" then return "n" .. v end
  if type(v) == "string" then return "s" .. esc(v, "[%%;=]") end
  if type(v) == "table" then local t = ser(v, 0); return t and ("t" .. t) end
end
local function dec(s)
  local t, v = s:sub(1, 1), s:sub(2)
  if t == "b" then return v == "1" end
  if t == "n" then return tonumber(v) end
  if t == "s" then return unesc(v) end
  if t == "t" then return deser(v) end
end
-- Réglage du confort qu'on peut partager : rangé par FORGEVER lui-même (pas un réglage du jeu, ni lu ailleurs)
local function shareable(k)
  local r = ns.ConfortRow(k)
  return r and not r.cvar and not r.get and not r.opt and r.kind ~= "action" and r.kind ~= "info" and r.kind ~= "text"
end
-- Contenu des places et des listes : une valeur du mauvais type (texte retouché) arrêtait le démarrage de l'addon, et
-- restait dans la sauvegarde
local POINT = { TOPLEFT = true, TOP = true, TOPRIGHT = true, LEFT = true, CENTER = true, RIGHT = true, BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true }
local function typed(v, t) return v == nil or type(v) == t end
local function each(t, ok)
  if t == nil then return true end
  if type(t) ~= "table" then return false end
  for _, x in pairs(t) do if not ok(x) then return false end end
  return true
end
local function spotOk(p, rp, x, y) return (p == nil or POINT[p] == true) and (rp == nil or POINT[rp] == true) and typed(x, "number") and typed(y, "number") end
local function pairOk(v) return type(v) == "table" and type(v[1]) == "number" and type(v[2]) == "number" end
local function placeOk(v) return type(v) == "table" and spotOk(v[1], v[2], v[3], v[4]) end
local function angleOk(v) return typed(v.angle, "number") end
local INSIDE = { minimap = angleOk, minimapGuild = angleOk, minimapBar = angleOk,
  hubPos = function(v) return placeOk(v) and v[1] ~= nil and v[2] ~= nil and v[3] ~= nil and v[4] ~= nil end,
  lootToastPos = pairOk,
  petTeachPos = function(v) return v.p ~= nil and v.rp ~= nil and v.x ~= nil and v.y ~= nil and spotOk(v.p, v.rp, v.x, v.y) end,
  dungeonWin = function(v) return spotOk(v.p, v.rp, v.x, v.y) end,
  confortPos = function(v) return each(v, placeOk) end,
  confortWin = function(v) return each(v.pos, pairOk) and each(v.scale, function(x) return type(x) == "number" and x > 0 end) end,
  toolBar = function(v) return (v.pos == nil or pairOk(v.pos)) and typed(v.items, "table") and typed(v.order, "table") end,
  navOrder = function(v) return each(v, function(x) return type(x) == "table" end) end,
}
-- Disposition reçue : le thème et la couleur sont des mots, la taille un nombre, le reste des tables
local function layoutOk(k, v)
  if k == "skin" or k == "accent" then return type(v) == "string" and #v <= 32 end
  if k == "hubHeight" then return type(v) == "number" and v >= 680 and v <= 1200 end
  if k == "hubScale" then return type(v) == "number" and v >= 0.5 and v <= 2 end
  return type(v) == "table" and (not INSIDE[k] or INSIDE[k](v))
end
-- Réglage du confort reçu : du même type que sa valeur de départ, ou l'un de ses choix (« automatique », ou une ville)
local function confortOk(k, v)
  local r = ns.ConfortRow(k)
  if r.def == nil or type(r.def) == type(v) then return true end
  for _, o in ipairs(type(r.options) == "table" and r.options or {}) do if o == v or (type(o) == "table" and o[1] == v) then return true end end
  return false
end
-- Partages avec la guilde : chacun décide des siens. Ni donnés, ni repris avec les réglages d'un autre joueur
local OWN = { mapShare = true, recordShare = true, guildBankShare = true, ahShare = true, shareErrors = true }
function ns.SettingsText()
  local keys = {}
  for k, v in pairs(ns.db and ns.db.confort or {}) do
    local e = type(k) == "string" and shareable(k) and enc(v)
    if e then keys[#keys + 1] = "c." .. k .. "=" .. e end
  end
  local def = ns.DEFAULT_OPTS or {}
  for k, v in pairs(ns.opts or {}) do
    local e = type(k) == "string" and def[k] ~= nil and not OWN[k] and v ~= def[k] and enc(v)
    if e then keys[#keys + 1] = "o." .. k .. "=" .. e end
  end
  for _, k in ipairs(LAYOUT) do
    local v = ns.db and ns.db[k]
    local e = v ~= nil and layoutOk(k, v) and enc(v)
    if e then keys[#keys + 1] = "l." .. k .. "=" .. e end
  end
  table.sort(keys)
  -- (« FORGEVER2 » depuis la 3.10 : le départ a changé, tout est coupé ; un texte « FORGEVER1 » vient d'avant)
  return "FORGEVER2;" .. table.concat(keys, ";")
end
-- Lit un texte de réglages : { {genre, clé, valeur} }, plus .layout (disposition, si le texte en a une), ou nil
function ns.ParseSettings(text)
  text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local head = text:sub(1, 10)
  if head ~= "FORGEVER1;" and head ~= "FORGEVER2;" then return nil end
  local out, def = {}, ns.DEFAULT_OPTS or {}
  -- Texte d'avant la 3.10 : ce qu'il ne dit pas était allumé au départ chez l'ami (ns.ON_BEFORE_3_10)
  out.before310 = head == "FORGEVER1;" or nil
  for part in text:sub(11):gmatch("[^;]+") do
    local kind, k, v = part:match("^([col])%.([%w_]+)=(.+)$")
    local val = v and dec(v)
    if val ~= nil and kind == "l" then
      if IS_LAYOUT[k] and layoutOk(k, val) then out.layout = out.layout or {}; out.layout[k] = val end
    elseif val ~= nil and ((kind == "c" and shareable(k) and confortOk(k, val)) or (kind == "o" and def[k] ~= nil and not OWN[k] and type(def[k]) == type(val))) then
      out[#out + 1] = { kind, k, val }
    end
  end
  return out
end
-- Disposition : celle du texte ; ce qu'il ne dit pas revient au départ (un texte sans disposition laisse la tienne)
local function applyLayout(layout)
  if not layout then return end
  for _, k in ipairs(LAYOUT) do ns.db[k] = copy(layout[k]) end
end
function ns.ApplySettings(list)
  local def = ns.DEFAULT_OPTS or {}
  -- Ce qui n'est pas dans le texte revient au départ : le résultat est bien celui de l'ami
  for k in pairs(ns.db.confort or {}) do if type(k) == "string" and shareable(k) then ns.db.confort[k] = nil end end
  for k, v in pairs(def) do if type(v) ~= "table" and not OWN[k] then ns.opts[k] = v end end
  if list.before310 then
    for _, k in ipairs(ns.ON_BEFORE_3_10 or {}) do
      if OWN[k] then -- (les tiens restent)
      elseif def[k] ~= nil then ns.opts[k] = true else ns.db.confort[k] = true end
    end
  end
  for _, x in ipairs(list) do
    if x[1] == "c" then ns.db.confort[x[2]] = x[3] else ns.opts[x[2]] = x[3] end
  end
  applyLayout(list.layout)
end
function ns:ExportSettings()
  ns:ShowText(ns.FrEn("Tes réglages", "Your settings"), ns.FrEn("Ctrl+C pour copier, puis donne ce texte à ton ami.", "Ctrl+C to copy, then give this text to your friend."), ns.SettingsText())
end
function ns:ImportSettings()
  ns.Ask({ text = ns.FrEn("Colle ici le texte des réglages (Ctrl+V).", "Paste the settings text here (Ctrl+V)."), edit = "", max = 0, accept = ns.FrEn("Reprendre", "Use them"),
    onAccept = function(t)
      local list = ns.ParseSettings(t)
      if not list then ns.Notice("Ce texte n'est pas un texte de réglages de FORGEVER.") return end
      ns.Ask({ text = string.format(ns.FrEn("Reprendre ces %d réglages ? Les tiens sont remplacés, puis l'interface se recharge.", "Use these %d settings? Yours are replaced, then the interface reloads."), #list),
        accept = ns.FrEn("Reprendre", "Use them"), onAccept = function() ns.ApplySettings(list); ReloadUI() end })
    end })
end

---------------------------------------------------------------------------
-- Profils : des jeux de réglages nommés ; chaque personnage choisit le sien (Réglages › Général › Profils).
-- Ceux du profil en place vivent dans les réglages (WFO_DB.confort, WFO_DB.opts, disposition) ; les autres sont gardés
-- dans WFO_DB.profiles[nom] = { c = réglages, o = options, l = disposition }. WFO_DB.profileOf[personnage] = nom
-- (et profileGuid[GUID], si la clé du personnage n'est pas encore connue au chargement). À la connexion d'un
-- personnage qui en a choisi un autre, les réglages en place sont rangés sous leur nom et les siens prennent la place.
---------------------------------------------------------------------------
local DEFAULT = "default"
local function profiles() ns.db.profiles = type(ns.db.profiles) == "table" and ns.db.profiles or {}; return ns.db.profiles end
local function choices() ns.db.profileOf = type(ns.db.profileOf) == "table" and ns.db.profileOf or {}; return ns.db.profileOf end
local function guids() ns.db.profileGuid = type(ns.db.profileGuid) == "table" and ns.db.profileGuid or {}; return ns.db.profileGuid end
local function live() return ns.isStr(ns.db.profileLive) and ns.db.profileLive or DEFAULT end
local function exists(name) return name == DEFAULT or name == live() or profiles()[name] ~= nil end
local function label(name) return name == DEFAULT and ns.FrEn("Par défaut", "Default") or name end
local function myGuid() local ok, g = pcall(UnitGUID or function() end, "player"); return ok and ns.isStr(g) and g or nil end

local function snapshot()
  local db, s = ns.db, { c = {}, o = {}, l = {} }
  for k, v in pairs(db.confort or {}) do if type(k) == "string" and scalar(v) then s.c[k] = v end end
  for k, d in pairs(ns.DEFAULT_OPTS or {}) do
    local v = ns.opts and ns.opts[k]
    if type(d) ~= "table" and type(v) == type(d) then s.o[k] = v end
  end
  for _, k in ipairs(LAYOUT) do s.l[k] = copy(db[k]) end
  return s
end
local function restore(s)
  local db = ns.db
  db.confort = db.confort or {}
  for k, v in pairs(db.confort) do if type(k) == "string" and scalar(v) then db.confort[k] = nil end end
  for k, v in pairs(type(s.c) == "table" and s.c or {}) do if type(k) == "string" and scalar(v) then db.confort[k] = v end end
  for k, d in pairs(ns.DEFAULT_OPTS or {}) do
    if type(d) ~= "table" then
      local v = type(s.o) == "table" and s.o[k]
      ns.opts[k] = (type(v) == type(d)) and v or d
    end
  end
  for _, k in ipairs(LAYOUT) do db[k] = copy(type(s.l) == "table" and s.l[k] or nil) end
end
-- Profil fait d'un texte de réglages (reçu d'un joueur) : son départ, ses réglages, sa disposition (sinon la tienne)
local function fromList(list)
  local s = { c = {}, o = {}, l = {} }
  for k, d in pairs(ns.DEFAULT_OPTS or {}) do
    if type(d) ~= "table" then s.o[k] = d end
    if OWN[k] and ns.opts and type(ns.opts[k]) == type(d) then s.o[k] = ns.opts[k] end -- (tes partages, pas les siens)
  end
  if list.before310 then
    for _, k in ipairs(ns.ON_BEFORE_3_10 or {}) do if OWN[k] then elseif s.o[k] ~= nil then s.o[k] = true else s.c[k] = true end end
  end
  for _, x in ipairs(list) do if x[1] == "c" then s.c[x[2]] = x[3] elseif x[1] == "o" then s.o[x[2]] = x[3] end end
  for _, k in ipairs(LAYOUT) do s.l[k] = copy(list.layout and list.layout[k] or (not list.layout and ns.db[k]) or nil) end
  return s
end
-- Les réglages en place passent au profil « name » ; ceux d'avant sont rangés sous leur nom
local function swap(name)
  local cur = live()
  if name == cur then return false end
  local p = profiles()
  p[cur] = snapshot()
  restore(p[name] or {})
  p[name] = nil -- (en place : ses valeurs vivent dans les réglages)
  ns.db.profileLive = name ~= DEFAULT and name or nil
  return true
end
-- Un profil par classe (22/12/2026, choix « Réglages séparés par classe ») : allumé, un personnage sans profil choisi prend
-- celui de sa classe, fait à sa première connexion d'une copie du profil par défaut. ns.db.profileClass[classe] = nom.
local function byClass() return ns.db.profileByClass == true end
local function classNames() ns.db.profileClass = type(ns.db.profileClass) == "table" and ns.db.profileClass or {}; return ns.db.profileClass end
-- (allumé : « Par défaut » choisi exprès est retenu, sinon la classe reprendrait la main)
local function setChoice(name)
  local v = (name ~= DEFAULT or byClass()) and name or nil
  if ns.charKey then choices()[ns.charKey] = v end
  local g = myGuid()
  if g then guids()[g] = v end
end
local freeName
-- Profil de la classe connectée, créé s'il manque ; nil si le jeu ne dit pas encore la classe
local function classProfile()
  local label, class = UnitClass("player")
  if not ns.isStr(class) then return nil end
  local name = classNames()[class]
  if name and exists(name) then return name end
  name = freeName(ns.isStr(label) and label or class)
  profiles()[name] = copy(live() ~= DEFAULT and profiles()[DEFAULT] or nil) or snapshot()
  classNames()[class] = name
  return name
end
local function wanted()
  local name = (ns.charKey and choices()[ns.charKey]) or (myGuid() and guids()[myGuid()]) or nil
  if name and not exists(name) then
    if ns.charKey then choices()[ns.charKey] = nil end
    if myGuid() then guids()[myGuid()] = nil end
    name = nil
  end
  if name then return name end
  if byClass() then return classProfile() or live() end
  return DEFAULT
end
-- Reprise de l'ancien addon (ImportOneForAll.lua) : un profil rangé sous son nom s'il n'existe pas encore, fait des
-- réglages en place et de ceux du profil de là-bas ; le choix du personnage, s'il n'en a pas fait ici (pris à la
-- prochaine connexion)
function ns._ProfileImport(name, c, o)
  if not (ns.isStr(name) and name ~= "") or exists(name) then return false end
  local s = snapshot()
  for k, v in pairs(type(c) == "table" and c or {}) do if type(k) == "string" and scalar(v) then s.c[k] = v end end
  for k, v in pairs(type(o) == "table" and o or {}) do if s.o[k] ~= nil and type(v) == type(s.o[k]) then s.o[k] = v end end
  profiles()[name] = s
  return true
end
function ns._ProfileChoose(name)
  if not (ns.charKey and ns.isStr(name) and exists(name)) or choices()[ns.charKey] ~= nil then return false end
  setChoice(name)
  return true
end
-- Au chargement (Main.lua, juste après la sauvegarde) : le profil de ce personnage prend la place
function ns:ApplyCharProfile()
  if not (ns.db and ns.opts) then return false end
  return swap(wanted())
end
function ns.CurrentProfile() return ns.db and live() or DEFAULT end
-- Noms des profils : « Par défaut » d'abord, puis les autres dans l'ordre alphabétique
function ns.ProfileNames()
  local out, seen = {}, { [DEFAULT] = true }
  for k in pairs(profiles()) do if ns.isStr(k) and not seen[k] then seen[k] = true; out[#out + 1] = k end end
  if not seen[live()] then out[#out + 1] = live() end
  table.sort(out, function(a, b) return a:lower() < b:lower() end)
  table.insert(out, 1, DEFAULT)
  return out
end
-- Nom proposé par le joueur : sans espaces autour, sans codes, 30 lettres au plus ; nil s'il ne va pas
local function cleanName(name)
  name = tostring(name or ""):gsub("[%c|]", ""):gsub("^%s+", ""):gsub("%s+$", "")
  if name == "" or #name > 90 then return nil end
  local low = name:lower()
  if low == DEFAULT or low == label(DEFAULT):lower() then return nil end
  return name
end
-- Nouveau profil : une copie des réglages en place, qui devient celui de ce personnage (rien ne change à l'écran)
function ns.NewProfile(name)
  name = cleanName(name)
  if not name or exists(name) then return nil end
  profiles()[live()] = snapshot()
  ns.db.profileLive = name
  setChoice(name)
  return name
end
function ns.RenameProfile(old, new)
  new = cleanName(new)
  if old == DEFAULT or not new or exists(new) or not exists(old) then return nil end
  if old == live() then ns.db.profileLive = new
  else local p = profiles(); p[new], p[old] = p[old], nil end
  for _, t in ipairs({ choices(), guids(), classNames() }) do for k, v in pairs(t) do if v == old then t[k] = new end end end
  return new
end
-- Supprimer : jamais « Par défaut » ni celui en place ; ceux qui s'en servaient reviennent à « Par défaut »
function ns.DeleteProfile(name)
  if name == DEFAULT or name == live() or not profiles()[name] then return false end
  profiles()[name] = nil
  for _, t in ipairs({ choices(), guids(), classNames() }) do for k, v in pairs(t) do if v == name then t[k] = nil end end end
  return true
end
-- Changer de profil : demandé, puis l'interface se recharge (tout repart avec les nouveaux réglages)
function ns.UseProfile(name)
  if not exists(name) then return false end
  if name == live() then setChoice(name) return true end
  ns.Ask({ text = string.format(ns.FrEn("Passer au profil « %s » ? L'interface se recharge.", "Switch to the « %s » profile? The interface reloads."), label(name)),
    accept = ns.FrEn("Changer", "Switch"), onAccept = function() setChoice(name); swap(name); ReloadUI() end })
  return true
end
-- Un nom libre à partir d'un autre (« Thrall », « Thrall 2 »…)
function freeName(base)
  base = cleanName(base) or ns.FrEn("Profil", "Profile")
  local name, i = base, 1
  while exists(name) do i = i + 1; name = base .. " " .. i end
  return name
end

local PROFILE_OPTS = { { DEFAULT, "Par défaut" } }
local function refreshOptions()
  for i = #PROFILE_OPTS, 1, -1 do PROFILE_OPTS[i] = nil end
  for i, n in ipairs(ns.ProfileNames()) do PROFILE_OPTS[i] = { n, label(n) } end
end
-- Allumer : tout de suite pour ce personnage, sans rien changer à l'écran (sa classe part d'une copie) ; une classe qui a
-- déjà ses réglages les reprend au rechargement. Couper : retour au profil par défaut, au rechargement aussi.
function ns.SetProfileByClass(on)
  if (on and true or false) == byClass() then return end
  ns.db.profileByClass = on and true or nil
  local _, class = UnitClass("player")
  local had = classNames()[class or ""]
  local go = wanted()
  if go == live() then return end
  if on and not had and live() == DEFAULT then swap(go)
  else ns.Notice("Ce sera en place au prochain rechargement de l'interface.") end
end
ns.ConfortDefine("general", "Profils", {
  { key = "profileByClass", def = false, noReset = true, label = "Des réglages pour chaque classe", desc = "Chaque classe garde les siens, à partir d'une copie de ceux d'aujourd'hui. Un personnage à qui tu as choisi un profil garde le sien.",
    get = function() return ns.db ~= nil and byClass() end, set = function(v) ns.SetProfileByClass(v) end },
  { key = "profile", kind = "choice", options = PROFILE_OPTS, def = DEFAULT, noReset = true, label = "Profil de ce personnage", desc = "Chaque personnage garde ses réglages, son thème et la place de ses fenêtres. En changer recharge l'interface.",
    get = function() if ns.db then refreshOptions() end return ns.CurrentProfile() end, set = function(v) ns.UseProfile(v) end },
  { key = "profileNew", kind = "action", button = "Nouveau…", label = "Nouveau profil", desc = "Une copie de tes réglages actuels, sous un autre nom, pour ce personnage.",
    run = function()
      ns.Ask({ text = ns.FrEn("Nom du nouveau profil :", "Name of the new profile:"), edit = "", max = 30, accept = ns.FrEn("Créer", "Create"),
        onAccept = function(t)
          local n = ns.NewProfile(t)
          if n then ns.Notice(string.format(ns.FrEn("Profil « %s » créé : c'est celui de ce personnage.", "Profile « %s » created: this character now uses it."), n))
          else ns.Notice("Ce nom est vide ou déjà pris.") end
        end })
    end },
  { key = "profileRename", kind = "action", button = "Renommer…", label = "Renommer ce profil", desc = "Celui de ce personnage. « Par défaut » garde son nom.",
    run = function()
      if live() == DEFAULT then ns.Notice("Le profil par défaut garde son nom : crée plutôt un nouveau profil.") return end
      local old = live()
      ns.Ask({ text = ns.FrEn("Nouveau nom du profil :", "New name of the profile:"), edit = old, max = 30, accept = ns.FrEn("Renommer", "Rename"),
        onAccept = function(t) if not ns.RenameProfile(old, t) then ns.Notice("Ce nom est vide ou déjà pris.") end end })
    end },
  { key = "profileDelete", kind = "action", button = "Supprimer…", label = "Supprimer un profil", desc = "Les personnages qui s'en servaient reviennent au profil par défaut.",
    run = function(btn)
      local list = {}
      for _, n in ipairs(ns.ProfileNames()) do if n ~= DEFAULT and n ~= live() then list[#list + 1] = { n, n } end end
      if #list == 0 or not ns._OpenChoiceMenu then ns.Notice("Aucun autre profil à supprimer : celui de ce personnage se change d'abord.") return end
      ns._OpenChoiceMenu(btn, list, function(n)
        ns.Ask({ text = string.format(ns.FrEn("Supprimer le profil « %s » ? Ses réglages sont perdus.", "Delete the « %s » profile? Its settings are lost."), n),
          accept = ns.FrEn("Supprimer", "Delete"), onAccept = function() ns.DeleteProfile(n) end })
      end)
    end },
}, 35)

---------------------------------------------------------------------------
-- Envoyer ses réglages à un joueur : messages d'addon invisibles, en chuchotement, seulement après ton clic.
-- « Q~n°~parts~nom » propose ; chez lui (s'il a allumé la réception), une question : « A~n° » il accepte, « N~n° » il
-- refuse ; alors le texte part en morceaux « D~n°~i~parts~morceau ». Il arrive dans un profil à part, jamais mis en
-- place tout seul. Sans réponse en une minute : abandon.
---------------------------------------------------------------------------
local PPREFIX, CHUNK, MAXPARTS = "WFOProfil", 200, 120
local LOCKED = Enum and Enum.SendAddonMessageResult and Enum.SendAddonMessageResult.AddOnMessageLockdown or 11
local outgoing, incoming
local function short(name) return tostring(name or ""):gsub("%-.*$", ""):lower() end
local function psend(text, target)
  if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return false end
  return pcall(C_ChatInfo.SendAddonMessage, PPREFIX, text, "WHISPER", target)
end
local function pnow() return GetTime and GetTime() or 0 end
local function after(d, fn) if C_Timer and C_Timer.After then C_Timer.After(d, fn) else fn() end end

function ns.SendSettings(target)
  -- (le nom du personnage seul : sur Forever, son nom de famille ne sert pas à lui écrire)
  target = tostring(target or ""):match("^%s*([^%s|~]+)")
  if not target then ns.Notice("Écris le nom du joueur.") return false end
  if outgoing and pnow() - outgoing.t < 60 then ns.Notice("Un envoi est déjà en cours : attends sa réponse.") return false end
  local text = ns.SettingsText()
  local n = math.ceil(#text / CHUNK)
  if n > MAXPARTS then ns.Notice("Tes réglages sont trop longs pour être envoyés : copie-les plutôt.") return false end
  local id = tostring(math.random(100000, 999999))
  outgoing = { id = id, target = target, text = text, n = n, t = pnow() }
  psend("Q~" .. id .. "~" .. n .. "~" .. label(live()):gsub("~", ""):sub(1, 60), target)
  ns.Notice(string.format(ns.FrEn("Réglages proposés à %s : il doit les accepter.", "Settings offered to %s: they must accept them."), target), true)
  local mine = outgoing
  after(60, function()
    if outgoing == mine and not mine.sent then
      outgoing = nil
      ns.Notice(string.format(ns.FrEn("Pas de réponse de %s : il lui faut FORGEVER, avec la réception des réglages allumée.",
        "No answer from %s: they need FORGEVER, with receiving settings turned on."), mine.target), true)
    end
  end)
  return true
end
function ns:AskSendSettings()
  local def = ""
  if UnitIsPlayer and UnitIsPlayer("target") then
    local ok, nm = pcall(UnitName, "target")
    if ok and ns.isStr(nm) then def = nm end
  end
  ns.Ask({ text = ns.FrEn("À quel joueur envoyer tes réglages ?", "Which player should get your settings?"), edit = def, max = 60, accept = ns.FrEn("Envoyer", "Send"),
    onAccept = function(t) ns.SendSettings(t) end })
end

-- Réception : les morceaux réunis forment un texte de réglages, rangé dans un profil nommé d'après l'expéditeur
local function received(inc)
  incoming = nil
  local list = ns.ParseSettings(table.concat(inc.parts))
  if not list then ns.Notice(string.format(ns.FrEn("Les réglages reçus de %s sont illisibles.", "The settings received from %s can't be read."), inc.who), true) return nil end
  local name = freeName(inc.who)
  profiles()[name] = fromList(list)
  ns.Notice(string.format(ns.FrEn("Tu as reçu les réglages de %s : choisis le profil « %s » dans Réglages › Général › Profils pour t'en servir.",
    "Settings from %s received: pick the « %s » profile in Settings › General › Profiles to use them."), inc.who, name), true)
  return name
end
function ns.ProfileMessage(text, sender)
  local kind, id, rest = tostring(text):match("^(%a)~(%d+)~?(.*)$")
  if not kind then return end
  local who = tostring(sender):gsub("%-.*$", "")
  if kind == "Q" then
    if not ns:ConfortOn("profileReceive") or (incoming and pnow() - incoming.t < 60) then return end
    local n, pname = rest:match("^(%d+)~(.*)$")
    n, pname = tonumber(n), ns.GuildClean(pname, 60)
    if not n or n < 1 or n > MAXPARTS then return end
    local offer = { id = id, from = sender, who = who, n = n, parts = {}, got = 0, t = pnow() }
    incoming = offer
    ns.Ask({ text = string.format(ns.FrEn("%s veut t'envoyer ses réglages (« %s »). Ils arriveront dans un profil à part : rien ne change chez toi.",
        "%s wants to send you their settings (« %s »). They will arrive in a separate profile: nothing changes for you."), who, pname or "?"),
      accept = ns.FrEn("Recevoir", "Receive"), cancel = ns.FrEn("Refuser", "Decline"),
      onAccept = function()
        if incoming ~= offer then return end
        offer.ok, offer.t = true, pnow()
        psend("A~" .. id, sender)
        -- (une minute sans rien recevoir : chaque morceau repousse l'abandon)
        local function watch()
          if incoming ~= offer then return end
          local left = offer.t + 60 - pnow()
          if left > 0.5 and offer.got > 0 and C_Timer and C_Timer.After then after(left, watch) return end
          incoming = nil
          ns.Notice(string.format(ns.FrEn("Réception des réglages de %s interrompue.", "Receiving settings from %s was interrupted."), who), true)
        end
        after(60, watch)
      end,
      onCancel = function() if incoming == offer then incoming = nil; psend("N~" .. id, sender) end end })
  elseif kind == "D" then
    local inc = incoming
    if not (inc and inc.ok and inc.id == id and short(sender) == short(inc.from)) then return end
    local i, n, part = rest:match("^(%d+)~(%d+)~(.*)$")
    i, n = tonumber(i), tonumber(n)
    if not (i and n == inc.n and i >= 1 and i <= n) or inc.parts[i] then return end
    inc.parts[i], inc.got, inc.t = part, inc.got + 1, pnow()
    if inc.got == inc.n then return received(inc) end
  elseif kind == "A" or kind == "N" then
    local o = outgoing
    if not (o and o.id == id and short(sender) == short(o.target)) then return end
    if kind == "N" then
      outgoing = nil
      ns.Notice(string.format(ns.FrEn("%s ne veut pas de tes réglages.", "%s declined your settings."), o.target), true)
      return
    end
    o.sent = true
    if o.going then return end
    o.going = true
    -- Un morceau à la fois : 8 de suite, puis un par seconde (le jeu refuse au-delà), et sa réponse est lue. Chat des
    -- addons verrouillé (boss, JcJ) : nouvel essai 10 s plus tard ; autre refus : 5 essais
    local i, tries = 1, 0
    local function step()
      if outgoing ~= o then return end
      if i > o.n then
        outgoing = nil
        ns.Notice(string.format(ns.FrEn("Réglages envoyés à %s.", "Settings sent to %s."), o.target), true)
        return
      end
      local ok, res = psend("D~" .. o.id .. "~" .. i .. "~" .. o.n .. "~" .. o.text:sub((i - 1) * CHUNK + 1, i * CHUNK), o.target)
      o.t = pnow()
      if not ok or res == false or (type(res) == "number" and res ~= 0) then
        tries = tries + 1
        if tries > 5 then
          outgoing = nil
          ns.Notice(string.format(ns.FrEn("Réglages pas envoyés à %s : le jeu refuse le message. Réessaie plus tard.",
            "Settings not sent to %s: the game refuses the message. Try again later."), o.target), true)
          return
        end
        after(res == LOCKED and 10 or tries, step)
        return
      end
      i, tries = i + 1, 0
      after(i <= 8 and 0.2 or 1, step)
    end
    after(0.2, step)
  end
end
do
  local pev = CreateFrame("Frame")
  pcall(pev.RegisterEvent, pev, "CHAT_MSG_ADDON")
  pev:SetScript("OnEvent", function(_, _, prefix, text, channel, sender)
    if not (ns.isStr(prefix) and prefix == PPREFIX and ns.isStr(text) and ns.isStr(channel) and channel == "WHISPER" and ns.isStr(sender)) then return end
    pcall(ns.ProfileMessage, text, sender)
  end)
  if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PPREFIX) end
end
ns._ProfileReset = function() outgoing, incoming = nil, nil end -- (tests)
