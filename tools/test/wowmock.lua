-- Simulation minimale de l'API WoW (client Forever) pour exécuter l'addon hors jeu
date = os.date
local unpack = table.unpack
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
tinsert, tremove = table.insert, table.remove
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
UISpecialFrames, SlashCmdList = {}, {}
CHAT = {}
SCREEN = {} -- mots affichés à l'écran (ns.Notice)
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) CHAT[#CHAT + 1] = m end }
-- Lua 5.1 du jeu : un calcul en pause (coroutine.yield) ne peut pas l'être à l'intérieur d'un pcall ou d'un xpcall
-- (« attempt to yield across metamethod/C-call boundary ») ; Lua 5.4 le permet, le test doit donc le refuser lui-même
-- (la pile du calcul en pause est lue : pcall et xpcall eux-mêmes ne changent pas, les piles d'erreurs restent celles du jeu)
do
  local rawPcall, rawXpcall, rawYield = pcall, xpcall, coroutine.yield
  coroutine.yield = function(...)
    local l = 2
    while true do
      local i = debug.getinfo(l, "f")
      if not i then break end
      if i.func == rawPcall or i.func == rawXpcall then error("attempt to yield across metamethod/C-call boundary", 2) end
      l = l + 1
    end
    return rawYield(...)
  end
end

local Frame = {}
Frame.__index = function(self, k)
  local v = rawget(Frame, k)
  if v then return v end
  if k == "Text" or k == "TitleText" or k == "isFallback" or k == "WFOArrow" or k == "WFOIlvl" or k == "WFOEnch" or k == "WFOLock" or k == "WFOPip" or k == "size" or k == "EnumerateValidItems" or k == "GetBagID" or k == "SetupMenu" or k == "GenerateMenu" or k == "rewardsFrame" or k == "grid" or k == "searchBox" or k == "gquery" or k == "gtab" or k == "names" or k == "data" or k == "active" or k == "filterSlot" or k == "category" or k == "page" or k == "label" or k == "SetBackdrop" or k == "SetEnabled" or k == "query" or k == "lookMine" or k == "tmogView" or k == "tmogSel" or k == "tmogFilter" or k == "tmogType" then return nil end
  if k:match("^Get") or k:match("^Is") then return function() return 0 end end
  return function(s) return s end
end
function Frame.new(name) local f = setmetatable({ _scripts = {}, _hooks = {}, _shown = false, _events = {}, _name = name }, Frame); if name then _G[name] = f end; return f end
function Frame:Show() self._shown = true; local h = self._scripts.OnShow; if h then h(self) end; for _, x in ipairs(self._hooks.OnShow or {}) do x(self) end end
-- Comme en jeu : OnHide part quand un cadre montré se ferme (25/12/2026)
function Frame:Hide()
  local was = self._shown
  self._shown = false
  if was ~= true then return end
  local h = self._scripts.OnHide; if h then h(self) end
  for _, x in ipairs(self._hooks.OnHide or {}) do x(self) end
end
function Frame:IsShown() return self._shown end
function Frame:SetShown(v) if v then self:Show() else self:Hide() end end
function Frame:SetScript(n, fn) self._scripts[n] = fn end
function Frame:GetScript(n) return self._scripts[n] end
function Frame:HookScript(n, fn) self._hooks[n] = self._hooks[n] or {}; table.insert(self._hooks[n], fn) end
function Frame:RegisterEvent(e) self._events[e] = true; EVENT_FRAMES[self] = true end
-- Désinscription comme en jeu (un cadre désinscrit ne reçoit plus l'événement)
function Frame:UnregisterEvent(e) self._events[e] = nil end
function Frame:UnregisterAllEvents() for e in pairs(self._events) do self._events[e] = nil end end
function Frame:RegisterUnitEvent(e, ...)
  self._events[e] = true; EVENT_FRAMES[self] = true
  local u = rawget(self, "_units") or {}; rawset(self, "_units", u); u[e] = { ... }
end
function Frame:CreateFontString() return Frame.new() end
-- (comme dans le jeu : une texture neuve est visible tant qu'on ne la cache pas — 31/12/2026, le bandeau blanc des tuiles
-- de « Mes personnages » passait les tests parce qu'ici tout naissait caché)
function Frame:CreateTexture() local t = Frame.new(); t._shown = true; return t end
function Frame:SetText(t) self._text = t end
-- Image avec un masque : la recadrer est une erreur, comme en jeu (page Familiers, 22/12/2026)
function Frame:SetMask(m) rawset(self, "_mask", m and m ~= "" or nil) end
function Frame:AddMaskTexture() rawset(self, "_mask", true) end
function Frame:RemoveMaskTexture() rawset(self, "_mask", nil) end
function Frame:SetTexCoord() if rawget(self, "_mask") then error("Texture:SetTexCoord(): Cannot set tex coords when texture has mask.", 2) end end
function Frame:GetText() return self._text or "" end
function Frame:GetStringHeight() return 100 end
function Frame:GetEffectiveAlpha() return 1 end
function Frame:GetChecked() return self._checked end
function Frame:SetChecked(v) self._checked = v end
function Frame:GetID() return self._id or 0 end
function Frame:SetAtlas() return true end
EVENT_FRAMES = {}
_G.MockFrame = Frame
-- (parent gardé, comme en jeu : GetParent le rend, SetParent le change)
function CreateFrame(_, name, parent) local f = Frame.new(name); if type(parent) == "table" then rawset(f, "_parent", parent) end; return f end
function Frame:GetParent() return rawget(self, "_parent") end
function Frame:SetParent(p) rawset(self, "_parent", type(p) == "table" and p or nil) end
-- Couche et niveau d'affichage, comme en jeu : verrouillés (SetFixedFrameStrata, SetFixedFrameLevel), ils ne changent plus
function Frame:SetFrameStrata(s) if rawget(self, "_fixS") ~= true then rawset(self, "_strata", s) end end
function Frame:GetFrameStrata() return rawget(self, "_strata") or "MEDIUM" end
function Frame:SetFixedFrameStrata(v) rawset(self, "_fixS", v and true or false) end
function Frame:HasFixedFrameStrata() return rawget(self, "_fixS") == true end
function Frame:SetFrameLevel(n) if rawget(self, "_fixL") ~= true then rawset(self, "_level", n) end end
function Frame:GetFrameLevel() return rawget(self, "_level") or 0 end
function Frame:SetFixedFrameLevel(v) rawset(self, "_fixL", v and true or false) end
function Frame:HasFixedFrameLevel() return rawget(self, "_fixL") == true end
UIParent = Frame.new()
GameTooltip = Frame.new()
-- Comme en jeu : les cadres reçoivent l'événement dans l'ordre où ils se sont inscrits. La liste est relevée avant
-- l'envoi (un cadre inscrit pendant l'envoi en sautait un autre au hasard : tests instables).
local frameOrder, frameSeq = setmetatable({}, { __mode = "k" }), 0
function FireEvent(e, ...)
  local list = {}
  for f in pairs(EVENT_FRAMES) do if f._events[e] then list[#list + 1] = f end end
  table.sort(list, function(a, b) return (frameOrder[a] or 0) < (frameOrder[b] or 0) end)
  for _, f in ipairs(list) do if f._events[e] and f._scripts.OnEvent then f._scripts.OnEvent(f, e, ...) end end
end
setmetatable(EVENT_FRAMES, { __newindex = function(t, f, v)
  if not frameOrder[f] then frameSeq = frameSeq + 1; frameOrder[f] = frameSeq end
  rawset(t, f, v)
end })

-- Minuteries : exécutées par RunTimers()
TIMERS = {}
-- Minuteries : horloge virtuelle, exécutées dans l'ordre de leur échéance (comme en jeu)
NOW, TIMER_SEQ = 0, 0
C_Timer = { After = function(d, fn) TIMER_SEQ = TIMER_SEQ + 1; table.insert(TIMERS, { t = NOW + (tonumber(d) or 0), s = TIMER_SEQ, fn = fn }) end }
-- Minuteur répété : rappelle fn toutes les d secondes jusqu'à :Cancel()
C_Timer.NewTicker = function(d, fn)
  local tk = { cancelled = false }
  function tk:Cancel() self.cancelled = true end
  local function tick() if tk.cancelled then return end fn(tk); if not tk.cancelled then C_Timer.After(d, tick) end end
  C_Timer.After(d, tick)
  return tk
end
function RunTimers()
  local n = 0
  while #TIMERS > 0 and n < 200 do
    local best = 1
    for i = 2, #TIMERS do
      local a, b = TIMERS[i], TIMERS[best]
      if a.t < b.t or (a.t == b.t and a.s < b.s) then best = i end
    end
    local tm = table.remove(TIMERS, best)
    if tm.t > NOW then NOW = tm.t end
    tm.fn(); n = n + 1
  end
end

-- Joueur
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
function UnitClass() return "Chasseur", PLAYER.class end
function UnitName() return PLAYER.name, PLAYER.surname end
function UnitLevel() return PLAYER.level end
function UnitFactionGroup() return PLAYER.faction end
function UnitRace() return "Orc", "Orc", 2 end
function GetRealmName() return "Hurlesang" end
function InCombatLockdown() return false end
function GetSpecialization() return nil end
function CanDualWield() return true end
CR_HIT, CR_CRIT = 6, 9
function GetCombatRating(id) return 20 end
function GetCombatRatingBonus(id) if id == CR_HIT then return 2 else return 20/14 end end
function GetHitModifier() return 0 end
function GetSpellHitModifier() return 0 end

-- Objets : liens « |Hitem:ID:ENCH:…|h » ; stats client pour les objets hors base
function LINK(id, ench, suffix) return string.format("|cff0070dd|Hitem:%d:%s:::::%s:::60:::::|h[Objet %d]|h|r", id, ench or "", suffix or "", id) end
CLIENT_STATS = {}
INSTANT = {}
function GetItemInfoInstant(link)
  local id = tonumber(link) or tonumber(tostring(link):match("item:(%d+)")) -- (numéro ou lien, comme en jeu)
  local loc = INSTANT[id]
  if not loc and WFO_NS and WFO_NS.DBItem then local d = WFO_NS.DBItem(id); loc = d and d.loc end
  return id, "Armor", "Misc", loc or "INVTYPE_NON_EQUIP_IGNORE" -- (valeur du client moderne pour un objet non équipable)
end
function GetItemStats(link) local id = tonumber(link:match("item:(%d+)")); return CLIENT_STATS[id] or {} end
function GetItemInfo(id) return nil end
C_Item = { GetItemStats = GetItemStats, GetItemInfoInstant = GetItemInfoInstant, GetItemInfo = GetItemInfo, RequestLoadItemDataByID = function() end }
EQUIPPED = {}
function GetInventoryItemLink(_, slot) return EQUIPPED[slot] end
function GetInventoryItemQuality() return 3 end
BAGS = { [0] = {} }
C_Container = {
  GetContainerNumSlots = function(b) return BAGS[b] and 16 or 0 end,
  GetContainerItemInfo = function(b, s) local l = BAGS[b] and BAGS[b][s]; return l and { hyperlink = l, isBound = true } or nil end,
}
C_TooltipInfo = { GetBagItem = function() return { lines = {} } end }
C_Map = { GetAreaInfo = function(id) return id ~= 16597 and id ~= 16871 and "Zone" .. id or nil end }
C_QuestLog = { GetTitleForQuestID = function(id) return nil end }
function PlaySound() end
SOUNDKIT = {}
function GetNumQuestChoices() return #QUEST_CHOICES end
QUEST_CHOICES = {}
function GetQuestItemLink(_, i) return QUEST_CHOICES[i] end
Enum = { TooltipDataType = { Item = 0 } }
TOOLTIP_POSTCALLS = {}
TooltipDataProcessor = { AddTooltipPostCall = function(_, fn) table.insert(TOOLTIP_POSTCALLS, fn) end }
TooltipUtil = { GetDisplayedItem = function(t) return nil, t._link end }
Settings = { RegisterCanvasLayoutCategory = function() return { ID = 1 } end, RegisterAddOnCategory = function() end, OpenToCategory = function() end }

-- setfenv (Lua 5.1 du jeu) imité en 5.4 : l'environnement de la fonction appelante remplace son _ENV
function setfenv(level, env)
  local f = debug.getinfo(level + 1, "f").func
  for i = 1, 255 do
    local n = debug.getupvalue(f, i)
    if not n then break end
    if n == "_ENV" then debug.setupvalue(f, i, env) break end
  end
  return f
end
LOADED_ADDONS = LOADED_ADDONS or { FORGEVER = true }
-- Dossiers présents dans Interface\AddOns ; ENABLED_ADDONS : ceux cochés (anciens dossiers d'avant 3.9.4 :
-- voir test_one_addon.lua)
INSTALLED_ADDONS = INSTALLED_ADDONS or { FORGEVER = true }
ADDON_STATE = {}
C_AddOns = C_AddOns or {}
C_AddOns.GetAddOnInfo = function(n)
  if INSTALLED_ADDONS[n] then return n, n, "", true, nil end
  return nil, nil, nil, false, "MISSING"
end
C_AddOns.GetAddOnEnableState = function(n)
  local s = ADDON_STATE[n]
  if s then return s.on and 2 or 0 end
  if ENABLED_ADDONS and ENABLED_ADDONS[n] then return 2 end
  return (MODULE_LOADED and MODULE_LOADED[n]) and 2 or 0 -- (module chargé : coché)
end
C_AddOns.EnableAddOn = function(n, c) ADDON_STATE[n] = { on = true, char = c } end
C_AddOns.DisableAddOn = function(n, c) ADDON_STATE[n] = { on = false, char = c } end
-- (ordre du jeu : FORGEVER_JcJ dépend de FORGEVER_Guilde s'il est là, OptionalDeps)
FORGEVER_MODULES = { "FORGEVER_Guilde", "FORGEVER_HV", "FORGEVER_JcJ", "FORGEVER_HautsFaits", "FORGEVER_Heritage", "FORGEVER_Quetes", "FORGEVER_Familiers", "FORGEVER_Sacs", "FORGEVER_Rares", "FORGEVER_Monstres", "FORGEVER_Bis" }
-- Module chargé à la demande (les langues, FORGEVER_Lang_xx) ; décoché (MODULES_OFF) ou absent : refusé, comme dans le jeu
LOADED_ON_DEMAND = {}
C_AddOns.LoadAddOn = function(n)
  if MODULES_OFF and MODULES_OFF[n] then return false, "DISABLED" end
  local toc = tostring(n):find("^FORGEVER_Lang_") and io.open(n .. "/" .. n .. ".toc")
  if not toc then return false, "MISSING" end
  for line in toc:lines() do if line:match("%.lua\r?$") then assert(loadfile(n .. "/" .. line:gsub("\r", "")))(n, {}) end end
  toc:close()
  LOADED_ADDONS[n] = true; LOADED_ON_DEMAND[#LOADED_ON_DEMAND + 1] = n
  return true
end
function LoadAddon(dir)
  local ns = {}
  -- Les tests jouent un joueur qui avait déjà l'addon (sauvegarde d'avant la 3.10) : ce qui était allumé au départ le
  -- reste (Core.lua, ns:InitDB). Un tout nouveau joueur, qui part avec tout coupé : NEW_PLAYER = true avant LoadAddon
  if WFO_DB == nil and not NEW_PLAYER then WFO_DB = { optsV = 10 } end
  -- (l'addon ne crée plus WFO_NS depuis 3.9.4 : gardé ici pour GetItemInfoInstant ci-dessus)
  WFO_NS = ns
  if LOAD_READS then
    local cur = "?"
    LOAD_READS.file = function(f) cur = f end
    setmetatable(ns, { __index = function(_, k) LOAD_READS[#LOAD_READS + 1] = { key = k, file = cur } end })
  end
  -- Un seul dossier : base, « Mon personnage », « Guilde » et textes anglais ; les parties choisies se lancent à
  -- ADDON_LOADED (ns:RunModules), selon WFO_DB.usageMode
  for line in io.lines(dir .. "/FORGEVER.toc") do
    if line:match("%.lua$") then
      local chunk = assert(loadfile(dir .. "/" .. line))
      if LOAD_READS then LOAD_READS.file(line) end
      chunk("FORGEVER", ns)
    end
  end
  -- Modules de FORGEVER (dossiers à côté, chargés après lui comme dans le jeu ; FORGEVER_NS : la table partagée) ;
  -- MODULES_OFF = { FORGEVER_JcJ = true } : module décoché dans la liste des addons du jeu
  -- LOAD_READS : ce que les fichiers de FORGEVER ont cherché dans la table sans le trouver pendant leur chargement
  -- (test_modules_off : rien d'un module, chargé après eux)
  if LOAD_READS then setmetatable(ns, nil) end
  for _, m in ipairs(FORGEVER_MODULES) do
    local toc = io.open(m .. "/" .. m .. ".toc")
    INSTALLED_ADDONS[m] = toc ~= nil or nil
    MODULE_LOADED = MODULE_LOADED or {}
    MODULE_LOADED[m] = (toc and not (MODULES_OFF and MODULES_OFF[m])) and true or nil
    LOADED_ADDONS = LOADED_ADDONS or {}
    LOADED_ADDONS[m] = MODULE_LOADED[m]
    if toc and not (MODULES_OFF and MODULES_OFF[m]) then
      for line in toc:lines() do
        if line:match("%.lua$") then assert(loadfile(m .. "/" .. line))(m, {}) end
      end
    end
    if toc then toc:close() end
  end
  -- Sans GetLocale imité, les tests tournent comme sur un client français (langue « automatique » → français) ;
  -- un test qui imite GetLocale avant LoadAddon garde la détection réelle
  if not GetLocale then ns.ClientLanguage = function() return "fr" end end
  if ns.Notice then
    local notice = ns.Notice
    ns.Notice = function(m, ...)
      if m == ns then m = ... end
      SCREEN[#SCREEN + 1] = ns.Tr(tostring(m))
      return notice(m)
    end
  end
  -- Messages qui arrivaient tout seuls (ns.NoticeAuto, 20/12/2026) : montrés en jeu seulement option allumée ; ici passés à ns.Notice pour
  -- que les essais vérifient encore leur texte (le vrai, muet, reste dans ns._NoticeAutoReal : test_messages_au_clic)
  if type(ns.NoticeAuto) == "function" then
    local real = ns.NoticeAuto
    ns._NoticeAutoReal = real
    ns.NoticeAuto = function(key, m) real(key, m); if not ns:ConfortOn(key) then return ns.Notice(m) end end
  end
  -- Questions de l'addon (sa propre fenêtre, ns.Ask) : la dernière est gardée pour les essais
  if type(ns.Ask) == "function" then local ask = ns.Ask; ns.Ask = function(o) LAST_ASK = o; return ask(o) end end
  return ns
end
C_AddOns = C_AddOns or {}
C_AddOns.IsAddOnLoaded = function(n) return LOADED_ADDONS[n] or false end
Minimap = MockFrame.new("Minimap")
function GetCursorPosition() return 0, 0 end
function IsShiftKeyDown() return false end
function IsAltKeyDown() return false end
function GetRealZoneText() return "Zone2557" end
function GetLootRollItemLink(id) return ROLL_LINK end
C_EquipmentSet = { GetEquipmentSetIDs = function() return { 1 } end, GetItemIDs = function() return { [1] = 8309 } end,
  GetEquipmentSetID = function() return nil end, CreateEquipmentSet = function() end }
function strsplit(sep, s) local t = {} for x in (s .. sep):gmatch("(.-)" .. sep:gsub("%-", "%%-")) do t[#t + 1] = x end return table.unpack(t) end
function UnitGUID() return MOUSE_GUID end
function IsInInstance() return true end
function IsControlKeyDown() return false end
function GetFactionInfoByID(id) return "Faction" .. id, "", 6 end
function GetNumQuestRewards() return 0 end
Enum.TooltipDataType.Unit = 2
function GetProfessions() return 1, 2 end
function GetProfessionInfo(i) if i == 1 then return "Travail du cuir", "", 245, 300 else return "Dépeçage", "", 280, 300 end end
function IsPlayerSpell(id) return id % 2 == 0 end
function GetFactionInfoByID(id) return "Faction" .. id, "", 6, 9000, 21000, 12500 end
_G.unpack = table.unpack
time = os.time
RAID_CLASS_COLORS = { HUNTER = { r = 0.67, g = 0.83, b = 0.45 } }
function GetCoinTextureString(c) return c .. "c" end
function UnitFactionGroup() return PLAYER.faction end
AH_RESULTS = {}
C_AuctionHouse = {
  SendBrowseQuery = function(q) AH_QUERY = q; C_Timer.After(0, function() FireEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED") end) end,
  GetBrowseResults = function() return AH_RESULTS end,
  HasFullBrowseResults = function() return true end,
}
Enum.AuctionHouseFilter = { UsableOnly = 1, UncommonQuality = 2 }
Enum.ItemClass = { Weapon = 2, Armor = 4 }
-- Guilde
SENT = {}
C_ChatInfo = { RegisterAddonMessagePrefix = function() return true end,
  SendAddonMessage = function(prefix, msg, chan) assert(#msg <= 255, "message trop long " .. #msg); SENT[#SENT + 1] = { prefix, msg, chan } end }
function GetNormalizedRealmName() return "Hurlesang" end
function IsInGuild() return true end
function GetGuildInfo() return "Les Forever", "Officier", 1 end
GUILD_ROSTER = {
  { "Drakotan-Hurlesang", "Officier", 1, 60, "", "Orgrimmar", "", "", true, 0, "HUNTER" },
  { "Thrallia-Hurlesang", "Membre", 3, 60, "", "Orgrimmar", "", "", true, 0, "PRIEST" },
  { "Petithrall-Hurlesang", "Reroll", 4, 42, "", "", "", "", false, 0, "WARRIOR" },
  { "Sansaddon-Hurlesang", "Membre", 3, 58, "", "", "", "", false, 0, "MAGE" },
}
function GetNumGuildMembers() return #GUILD_ROSTER end
function GetGuildRosterInfo(i) return table.unpack(GUILD_ROSTER[i]) end
C_GuildInfo = { GuildRoster = function() end }
function GetItemCount(id) return (id == 12344 or id == 11000) and 1 or 0 end
C_QuestLog = C_QuestLog or {}
C_QuestLog.IsQuestFlaggedCompleted = function(id) return id == 7848 end
StaticPopupDialogs = {}
function StaticPopup_Show(k) LAST_POPUP = k end
-- Rechargement proposé par l'addon (sa fenêtre de question)
function RELOAD_ASKED() return LAST_ASK ~= nil and tostring(LAST_ASK.text):find("rechargée", 1, true) ~= nil end
math.randomseed(1)
function GetTime() return os.clock() end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end

-- Texte d'un bouton de la barre : « Nom : choix en cours » pour des choix en boutons (comme l'ancienne liste)
function ToolText(b)
  if rawget(b, "segs") and rawget(b, "segW") then
    local cur = ""
    for _, x in ipairs(b.segs) do if x._shown and x.active then cur = x.text._text end end
    local l = b.segLabel._shown and b.segLabel._text or ""
    return (l ~= "" and (l .. " : ") or "") .. cur
  end
  return b.text._text
end
-- Choisir dans une liste déroulante de l'addon : clic sur son bouton, puis sur le choix dont le nom commence par « label »
function PickChoice(btn, label)
  -- (choix en boutons, 5 au plus : le bouton dont le nom commence par « label »)
  if rawget(btn, "segs") and rawget(btn, "segW") then
    for _, b in ipairs(btn.segs) do
      if b._shown and tostring(b.text._text):gsub("^|c%x%x%x%x%x%x%x%x", ""):find(label, 1, true) == 1 then b._scripts.OnClick(b) return true end
    end
    error("choix absent des boutons : " .. label, 2)
  end
  btn._scripts.OnClick(btn)
  for _, b in ipairs(WFOChoiceMenu.items) do
    if b._shown and not b.header and tostring(b.t._text):gsub("^|c%x%x%x%x%x%x%x%x", ""):find(label, 1, true) == 1 then b._scripts.OnClick(b) return true end
  end
  error("choix absent de la liste : " .. label, 2)
end
-- Réglages du côté affiché : les titres de leurs groupes (« Général / Langue »), et chaque ligne par sa clé et son option
function SettingsShown(ns)
  local heads, keys, seen = {}, {}, {}
  ns._EachSetting(function(r, c)
    keys[r.key] = r
    if r.opt then keys[r.opt] = r end
    if not seen[c.label] then seen[c.label] = true; heads[#heads + 1] = c.label end
  end)
  return table.concat(heads, " / "), keys
end

-- Une police du jeu
CreateFont = CreateFont or function(name) local f = CreateFrame("Frame"); if name then _G[name] = f end return f end
