local ADDON, ns = ...

-- Raccourcis (12/12/2026, ce que OneForAll offrait ; code propre à FORGEVER) :
--  * touches à choisir dans Options › Raccourcis › FORGEVER : ouvrir la fenêtre ou une de ses pages, cacher la discussion ;
--  * /rl : recharger l'interface ;
--  * /wfo où : la zone et tes coordonnées (réponse à ta commande) ;
--  * une version plus récente de FORGEVER chez au moins deux membres de ta guilde, ou chez un membre de ton groupe ou
--    de ton raid : un mot à l'écran, une fois.

ns.ConfortDefine("social", "Mises à jour", {
  { key = "versionNotice", label = "Me dire quand une version plus récente existe", desc = "Vue chez deux membres de ta guilde, ou chez un membre de ton groupe ou de ton raid. Un mot à l'écran, une fois par session.", def = false,
    tip = "Un message invisible dit aussi ta version aux membres de ton groupe qui ont l'addon." },
}, 90)

-- Touches : page de la fenêtre (deuxième appui sur la même touche : fermée)
local PAGES = { gear = true, bags = true, ah = true, instances = true, profs = true, trainer = true, chars = true, settings = true, upgrades = true, pvp = true }
local PROF_TABS = { profplan = "plan", profcost = "cost", shopping = "list" }
function FORGEVER_Key(what)
  if what == "toggle" then return ns:ToggleHub() end
  if what == "guild" then return ns.ToggleHubGuild and ns:ToggleHubGuild() end
  if what == "chat" then return ns.ToggleChat and ns:ToggleChat() end
  if what == "games" then return ns.ShowGuildGames and ns:ShowGuildGames() end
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
  { "GAMES", "Jeux de la guilde", "Guild games" },
  { "PROFPLAN", "Monter son métier", "Level a profession" },
  { "PROFGUIDE", "Guide de métier (montrer ou cacher)", "Profession guide (show or hide)" },
  { "PROFCOST", "Coûts et bénéfices", "Costs and profits" },
  { "SHOPPING", "Liste de courses", "Shopping list" },
}
for _, n in ipairs(NAMES) do _G["BINDING_NAME_FORGEVER_" .. n[1]] = ns.FrEn(n[2], n[3]) end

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
local function groupChannel()
  if not (IsInGroup and IsInGroup()) then return nil end
  if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
  return IsInRaid and IsInRaid() and "RAID" or "PARTY"
end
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
-- Partager ses réglages : un texte à copier, qu'un autre joueur colle chez lui (ce que OneForAll appelait profils).
-- Seuls les réglages de FORGEVER changés par rapport au départ ; ni ceux du jeu, ni les listes, ni les places.
---------------------------------------------------------------------------
ns.ConfortDefine("general", "Partager tes réglages", {
  { key = "settingsExport", kind = "action", button = "Copier…", label = "Copier tes réglages", desc = "Un texte à donner à un ami : collé chez lui, il retrouve tes réglages.",
    run = function() ns:ExportSettings() end },
  { key = "settingsImport", kind = "action", button = "Coller…", label = "Reprendre les réglages d'un ami", desc = "Colle le texte qu'il t'a donné. L'interface se recharge ensuite.",
    run = function() ns:ImportSettings() end },
}, 40)

local function enc(v)
  if v == true then return "b1" elseif v == false then return "b0" end
  if type(v) == "number" then return "n" .. v end
  if type(v) == "string" then return "s" .. (v:gsub("[%%;=]", function(c) return string.format("%%%02X", c:byte()) end)) end
end
local function dec(s)
  local t, v = s:sub(1, 1), s:sub(2)
  if t == "b" then return v == "1" end
  if t == "n" then return tonumber(v) end
  if t == "s" then return (v:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)) end
end
-- Réglage du confort qu'on peut partager : rangé par FORGEVER lui-même (pas un réglage du jeu, ni lu ailleurs)
local function shareable(k)
  local r = ns.ConfortRow(k)
  return r and not r.cvar and not r.get and not r.opt and r.kind ~= "action" and r.kind ~= "info" and r.kind ~= "text"
end
function ns.SettingsText()
  local keys = {}
  for k, v in pairs(ns.db and ns.db.confort or {}) do
    local e = type(k) == "string" and shareable(k) and enc(v)
    if e then keys[#keys + 1] = "c." .. k .. "=" .. e end
  end
  local def = ns.DEFAULT_OPTS or {}
  for k, v in pairs(ns.opts or {}) do
    local e = type(k) == "string" and def[k] ~= nil and v ~= def[k] and enc(v)
    if e then keys[#keys + 1] = "o." .. k .. "=" .. e end
  end
  table.sort(keys)
  -- (« FORGEVER2 » depuis la 3.10 : le départ a changé, tout est coupé ; un texte « FORGEVER1 » vient d'avant)
  return "FORGEVER2;" .. table.concat(keys, ";")
end
-- Lit un texte de réglages : { {genre, clé, valeur} }, ou nil s'il n'en est pas un
function ns.ParseSettings(text)
  text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local head = text:sub(1, 10)
  if head ~= "FORGEVER1;" and head ~= "FORGEVER2;" then return nil end
  local out, def = {}, ns.DEFAULT_OPTS or {}
  -- Texte d'avant la 3.10 : ce qu'il ne dit pas était allumé au départ chez l'ami (ns.ON_BEFORE_3_10)
  out.before310 = head == "FORGEVER1;" or nil
  for part in text:sub(11):gmatch("[^;]+") do
    local kind, k, v = part:match("^([co])%.([%w_]+)=(.+)$")
    local val = v and dec(v)
    if val ~= nil and ((kind == "c" and shareable(k)) or (kind == "o" and def[k] ~= nil and type(def[k]) == type(val))) then
      out[#out + 1] = { kind, k, val }
    end
  end
  return out
end
function ns.ApplySettings(list)
  local def = ns.DEFAULT_OPTS or {}
  -- Ce qui n'est pas dans le texte revient au départ : le résultat est bien celui de l'ami
  for k in pairs(ns.db.confort or {}) do if type(k) == "string" and shareable(k) then ns.db.confort[k] = nil end end
  for k, v in pairs(def) do if type(v) ~= "table" then ns.opts[k] = v end end
  if list.before310 then
    for _, k in ipairs(ns.ON_BEFORE_3_10 or {}) do
      if def[k] ~= nil then ns.opts[k] = true else ns.db.confort[k] = true end
    end
  end
  for _, x in ipairs(list) do
    if x[1] == "c" then ns.db.confort[x[2]] = x[3] else ns.opts[x[2]] = x[3] end
  end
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
