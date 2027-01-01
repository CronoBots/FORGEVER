-- Confort (Confort.lua, ConfortBase.lua, HubConfort.lua) : chaque aide ne travaille que si son option est active, 
-- même si un autre addon d'aide est installé (FORGEVER le remplace), laisse la main avec Maj, et ne prend jamais une décision à la place du joueur
-- (récompense à choisir, invitation d'un inconnu au même prénom qu'un ami…).
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
NOW = 1000
function GetTime() return NOW end
SHIFT, ALT, CTRL, COMBAT = false, false, false, false
IsShiftKeyDown = function() return SHIFT end
IsAltKeyDown = function() return ALT end
IsControlKeyDown = function() return CTRL end
InCombatLockdown = function() return COMBAT end
local CVARS = { autoLootDefault = "1", cameraDistanceMaxZoomFactor = "1.9" }
C_CVar = { GetCVar = function(n) return CVARS[n] end, GetCVarBool = function(n) return CVARS[n] == "1" end, SetCVar = function(n, v) CVARS[n] = tostring(v) return true end }
HandleModifiedItemClick = function() end
hooksecurefunc = function(a, b, c)
  if type(a) == "string" then local old = _G[a]; _G[a] = function(...) local r = old(...); b(...); return r end
  else local old = a[b]; a[b] = function(...) local r = old(...); c(...); return r end end
end
-- Forever : la zone de saisie s'ouvre par ChatFrameUtil.ActivateChat
local CHAT_OPENED = {}
ChatFrameUtil = { ActivateChat = function() end }
do
  local hook = hooksecurefunc
  function hooksecurefunc(o, n, f) if o == ChatFrameUtil and n == "ActivateChat" then CHAT_OPENED[#CHAT_OPENED + 1] = f elseif hook then return hook(o, n, f) end end
end
ns = LoadAddon("FORGEVER")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end

-- OneForAll installé : ses réglages sont repris une fois, et FORGEVER fait le travail
OneForAllDB = { qol = { autoAccept = true, cameraZoom = false, durabilityPct = 40, thanksBuff = true } }
-- Données du personnage chez OneForAll : liste de réapprovisionnement, liste de souhaits (rangée sous son GUID)
OneForAllCharDB = { restock = { [11285] = 2428 } }
OneForAllDB.runTracker = { rollsNoGreen = true } -- réglage de la fenêtre de ses donjons, pas dans ses options
OneForAllDB.chars = { ["Player-1-TEST"] = { wish = { [252605] = true } }, ["Player-1-AUTRE"] = { wish = { [19019] = true } } }
local oldGUID = UnitGUID
UnitGUID = function(u) if u == "player" then return "Player-1-TEST" end return oldGUID(u) end
local OFA = true
C_AddOns = C_AddOns or {}
local oldLoaded = C_AddOns.IsAddOnLoaded
C_AddOns.IsAddOnLoaded = function(n) if n == "OneForAll" then return OFA end return oldLoaded and oldLoaded(n) end
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
check("réglages de OneForAll repris", ns:Confort("autoAccept") == true and ns:Confort("cameraZoom") == false and ns:Confort("durabilityPct") == 40)
check("accepter les quêtes : FORGEVER le fait, même si OneForAll aussi", ns:ConfortOn("autoAccept"))
check("OneForAll : liste de réapprovisionnement du personnage reprise", (ns.ConfortChar().restock or {})[11285] == 2428)
check("OneForAll : liste de souhaits du personnage reprise", ns:Wishlist()[252605] == true)
check("OneForAll : pas celle d'un autre personnage", not ns:Wishlist()[19019])
check("OneForAll : reprise faite une seule fois", ns.ConfortChar().ofaCharSeen == true)
check("OneForAll : « masquer les objets verts » des jets repris", ns:Confort("rollNoGreen") == true)
check("option changée chez lui ensuite : sans effet ici", (function() OneForAllDB.qol.autoAccept = false; ns:ConfortRefresh(); return ns:ConfortOn("autoAccept") end)())
OFA = false; ns:ConfortRefresh()
check("sans OneForAll : les options reprises marchent ici", ns:ConfortOn("autoAccept") and ns:ConfortOn("thanksBuff"))

-- Page Réglages : les aides y sont, chacune dans son sujet
local hub
ns:ShowHub("confort"); hub = WFOHubFrame
check("ancienne adresse « confort » : les réglages", hub.page == "settings" and not hub.navGuild, hub.page)
local v = hub.settingsView
local function shown(f) return f and f._shown end
check("page affichée sans erreur", v and shown(v) and v.rows[1] and shown(v.rows[1]), hub.free and hub.free._text)
local nOpt = 0
for _, g in ipairs(ns.CONFORT_ROWS) do
  local cat = false
  for _, c in ipairs(ns.CONFORT_CATS) do if c.key == g.cat then cat = true end end
  check("famille connue : " .. g.title, cat)
  for _, r in ipairs(g.rows) do
    nOpt = nOpt + 1
    if not (r.key and r.label and r.label ~= "") then check("option complète", false, r.key) end
    for _, m in ipairs({ r, unpack(r.more or {}) }) do
      if m.kind == "choice" then
        local ok = false
        for _, o in ipairs(m.options) do if o[1] == m.def then ok = true end end
        if not ok then check("choix de départ présent dans la liste : " .. m.key, false) end
      elseif m.kind == "action" and not m.run then check("action définie : " .. m.key, false) end
    end
    if r.parent and not ns.ConfortRow(r.parent) then check("option mère connue : " .. r.key, false) end
  end
end
print("options :", nOpt)
for _, side in ipairs({ "perso", "guild" }) do
  ns:ShowHub("settings:" .. side)
  for _, c in ipairs(ns.CONFORT_CATS) do
    if c.side == "all" or (c.side or "perso") == side then
      ns._ConfortPage.cat, ns._ConfortPage.off, ns._ConfortPage.shut = c.key, 0, false
      ns:ShowHub("settings")
      check("sujet « " .. c.label .. " » (" .. side .. ") affiché", shown(v) and (hub.free._text or "") == "" and shown(v.rows[1]) and ns._ConfortPage.cat == c.key and #ns._ConfortRows(c.key) > 1, hub.free._text)
    end
  end
end
ns:ShowHub("settings:perso"); ns:ShowSettings("autoTurnIn") -- (la page défile jusqu'à elle)
local row
for _, r in ipairs(v.rows) do if r.x and r.x.key == "autoTurnIn" then row = r end end
check("ligne « Rendre les quêtes » trouvée", row ~= nil)
row._scripts.OnClick(row)
check("clic : option activée", ns:Confort("autoTurnIn") == true)
check("recherche : « duels » trouve l'option dans tous les sujets", #ns._ConfortRows("butin", "duels") >= 2)

-- Quêtes
local did = {}
AcceptQuest = function() did.accept = (did.accept or 0) + 1 end
CompleteQuest = function() did.complete = (did.complete or 0) + 1 end
GetQuestReward = function(i) did.reward = i end
GetQuestID = function() return 42 end
GetTitleText = function() return "Les loups" end
GetNumQuestItems = function() return 0 end
IsQuestCompletable = function() return true end
QuestFrame = CreateFrame("Frame"); QuestFrame:Show()
C_QuestLog = C_QuestLog or {}
C_QuestLog.IsQuestTrivial = function(id) return id == 7 end
C_QuestLog.IsRepeatableQuest = function() return false end
FireEvent("QUEST_DETAIL"); check("quête acceptée", did.accept == 1)
C_QuestLog.IsRepeatableQuest = function() return true end
local before = { did.accept, did.complete, did.reward }
for _, e in ipairs({ "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE" }) do FireEvent(e) end
RunTimers(); check("quête répétable ouverte directement : laissée au joueur", did.accept == before[1] and did.complete == before[2] and did.reward == before[3])
C_QuestLog.IsRepeatableQuest = function() return false end
SHIFT = true; FireEvent("QUEST_DETAIL"); SHIFT = false
check("Maj maintenu : à la main", did.accept == 1)
GetQuestID = function() return 7 end; FireEvent("QUEST_DETAIL"); GetQuestID = function() return 42 end
check("quête grise : pas prise", did.accept == 1)
ns:SetConfort("questShiftOnly", true); FireEvent("QUEST_DETAIL"); check("seulement avec Maj : rien sans Maj", did.accept == 1)
ns:SetConfort("questShiftOnly", false)
QuestFlagsPVP = function() return true end; FireEvent("QUEST_DETAIL"); QuestFlagsPVP = nil
check("quête qui active le PvP : laissée au joueur (question du jeu)", did.accept == 1)
GetQuestMoneyToGet = function() return 5000 end; FireEvent("QUEST_PROGRESS"); GetQuestMoneyToGet = nil
check("quête qui coûte de l'or : pas rendue sans toi", did.complete == nil)
FireEvent("QUEST_PROGRESS"); check("quête terminée : rendue", did.complete == 1)
local CHOICES = 0
GetNumQuestChoices = function() return CHOICES end
GetNumQuestLogChoices = function() return CHOICES end
FireEvent("QUEST_COMPLETE"); RunTimers(); check("récompense unique : prise", did.reward == 0)
did.reward = nil; CHOICES = 3; FireEvent("QUEST_COMPLETE"); RunTimers()
check("récompense à choisir : laissée au joueur", did.reward == nil)
-- annoncée en retard : la relecture voit le choix
CHOICES = 0; FireEvent("QUEST_COMPLETE"); CHOICES = 2; RunTimers()
check("choix annoncé en retard : rien n'est pris au hasard", did.reward == nil)

-- Butin rapide
local looted = 0
GetNumLootItems = function() return 3 end
LootSlot = function() looted = looted + 1 end
FireEvent("LOOT_READY"); FireEvent("LOOT_OPENED")
check("butin : tout demandé une seule fois", looted == 3, looted)
FireEvent("LOOT_CLOSED"); CVARS.autoLootDefault = "0"; looted = 0; FireEvent("LOOT_READY")
check("butin automatique coupé : le joueur choisit", looted == 0, looted)

-- Invitations : le bon joueur, pas un inconnu au même prénom
local accepted, popup = 0, nil
AcceptGroup = function() accepted = accepted + 1 end
StaticPopup_Hide = function(w) popup = w end -- (jamais appelé : la fenêtre du jeu reste à lui)
C_FriendList = { GetNumFriends = function() return 1 end, GetFriendInfoByIndex = function() return { name = "Orizine Hurlesang" } end, IsFriend = function(g) return g == "Player-1-AMI" end }
IsGuildMember = function() return false end
local function invite(name, guid) FireEvent("PARTY_INVITE_REQUEST", name, false, true, false, false, false, guid) end
invite("Orizine Hurlesang"); check("option coupée : rien", accepted == 0)
ns:SetConfort("inviteOn", true)
invite("Orizine Fendlaroche"); check("même prénom, autre nom : refusé", accepted == 0)
invite("Orizine Hurlesang"); check("ami : accepté", accepted == 1 and popup ~= "PARTY_INVITE")
FireEvent("GROUP_JOINED"); check("dans le groupe : sa fenêtre laissée au jeu (elle part seule au bout d'une minute)", popup == nil)
invite("Inconnu Total", "Player-1-AMI"); check("ami reconnu à son identifiant", accepted == 2)
SHIFT = true; invite("Orizine Hurlesang"); SHIFT = false; check("Maj : fenêtre habituelle", accepted == 2)

-- Mot-clé
local invited
C_PartyInfo = C_PartyInfo or {}; C_PartyInfo.InviteUnit = function(n) invited = n end
IsInGroup = function() return false end
ns:SetConfort("keywordOn", true)
FireEvent("CHAT_MSG_WHISPER", "invite moi", "Orizine Hurlesang"); check("phrase : pas d'invitation", invited == nil)
FireEvent("CHAT_MSG_WHISPER", " INV ", "Orizine Hurlesang"); check("mot-clé d'un ami : invité", invited == "Orizine Hurlesang")
invited = nil; FireEvent("CHAT_MSG_WHISPER", "inv", "Vendeur Dor"); check("mot-clé d'un inconnu : ignoré", invited == nil)

-- Remerciements
local function settle() local t = NOW; RunTimers(); NOW = t + 5 end -- (les minuteries lointaines ne font pas avancer l'heure)
local emotes = {}
C_ChatInfo = C_ChatInfo or {}; C_ChatInfo.PerformEmote = function(e, n) emotes[#emotes + 1] = e .. ":" .. n end
UnitNameFromGUID = function(g) return g == "Player-1-PRETRE" and "Godan" or nil end
C_UnitAuras = C_UnitAuras or {}
local CASTER = "Player-1-PRETRE"
C_UnitAuras.GetAuraCasterGUID = function() return CASTER end
local function buff(dur, id) FireEvent("UNIT_AURA", "player", { isFullUpdate = false, addedAuras = { { isHelpful = true, auraInstanceID = id or 1, duration = dur, expirationTime = NOW + dur, name = "Robustesse" } } }) end
FireEvent("PLAYER_ENTERING_WORLD"); buff(1800); settle(); check("juste après un chargement : rien", #emotes == 0)
NOW = NOW + 20; buff(1800, 2); settle(); check("buff d'un inconnu : merci", emotes[1] == "THANK:Godan", emotes[1])
NOW = NOW + 20; buff(1800, 3); settle(); check("une seule fois toutes les 5 minutes", #emotes == 1)
NOW = NOW + 400; buff(15, 4); settle(); check("effet court : rien", #emotes == 1)
CASTER = UnitGUID("player"); buff(1800, 5); settle(); check("ton propre buff : rien", #emotes == 1)

-- Liste « À vendre » et réapprovisionnement
local JUNK = 2589
C_Item = C_Item or {}
local COUNT = { [2589] = 5, [2512] = 150 }
C_Item.GetItemCount = function(id) return COUNT[id] or 0 end
GetItemCount = C_Item.GetItemCount
GetMouseButtonClicked = function() return "RightButton" end
local LINK = "|cffffffff|Hitem:2589::::::::60:::::|h[Étoffe de lin]|h|r"
HandleModifiedItemClick(LINK); check("clic sans Alt : rien", not ns.ConfortIsJunk(JUNK))
ALT = true; HandleModifiedItemClick(LINK); ALT = false
check("Alt + clic droit : à vendre", ns.ConfortIsJunk(JUNK) and not ns.KeptItem(JUNK))
ALT = true; HandleModifiedItemClick(LINK); ALT = false
check("encore une fois : à garder", not ns.ConfortIsJunk(JUNK) and ns.KeptItem(JUNK) == "garder")
ALT = true; HandleModifiedItemClick(LINK); ALT = false
check("une troisième : plus de marque", not ns.ConfortIsJunk(JUNK) and not ns.KeptItem(JUNK))
C_Item.GetItemQualityByID = function() return 0 end
ALT = true; HandleModifiedItemClick(LINK); ALT = false
check("objet gris : tout de suite à garder", not ns.ConfortIsJunk(JUNK) and ns.KeptItem(JUNK) == "garder")
C_Item.GetItemQualityByID = nil; ns.CONFORT_LISTS.junk.add(JUNK)
check("dans la liste « À vendre » : plus à garder", ns.ConfortIsJunk(JUNK) and not ns.KeptItem(JUNK))
ns:ShowConfortList("junk")
check("fenêtre de la liste ouverte", FORGEVERConfortList and shown(FORGEVERConfortList) and shown(FORGEVERConfortList.rows[1]))
ns.CONFORT_LISTS.restock.add(2512); ns.CONFORT_LISTS.restock.amount(2512, 400)
ns:ShowConfortList("restock")
check("quantité à garder enregistrée", ns.CONFORT_LISTS.restock.amount(2512) == 400)
local orders = {}
C_MerchantFrame = { GetItemInfo = function() return { name = "Flèche", price = 10, stackCount = 200, numAvailable = -1, isPurchasable = true, hasExtendedCost = false } end }
GetMerchantNumItems = function() return 1 end
GetMerchantItemID = function() return 2512 end
GetMerchantItemMaxStack = function() return 200 end
GetMoney = function() return 100000 end
BuyMerchantItem = function(i, n) orders[#orders + 1] = n; COUNT[2512] = COUNT[2512] + n end
FireEvent("MERCHANT_SHOW"); RunTimers(); RunTimers()
local total = 0
for _, n in ipairs(orders) do total = total + n end
check("acheté exactement ce qui manquait (250)", total == 250 and COUNT[2512] == 400, total)
orders = {}; FireEvent("MERCHANT_SHOW"); RunTimers(); check("rien à racheter", #orders == 0)

-- Source des prix : les siens, puis ceux des autres addons d'enchères installés ; « Un autre addon d'enchères » les fait
-- passer en premier. Aucun addon n'est nommé dans le choix (12/12/2026).
Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(_, id) return id == 2589 and 120 or nil end } } }
TSM_API = { GetCustomPriceValue = function(k, s) return k == "DBMinBuyout" and (s == "i:2589" and 90 or s == "i:2592" and 300) or nil end }
check("prix automatique : les autres addons d'enchères, l'un puis l'autre", ns:AHPrice(2589) == 120 and ns:AHPrice(2592) == 300)
ns:SetConfort("ahSource", "other"); check("autre addon choisi : ses prix d'abord", ns:AHPrice(2589) == 120 and ns:AHPrice(2592) == 300)
ns:SetConfort("ahSource", "tsm"); check("ancien choix d'un addon précis : compris comme « un autre addon »", ns:AHPrice(2592) == 300)
ns:SetConfort("ahSource", "wfo"); check("seulement FORGEVER : aucun prix d'ailleurs", ns:AHPrice(2589) == nil)
do
  local row, named = ns.ConfortRow("ahSource"), false
  for _, o in ipairs(row.options) do if o[2]:find("Auctionator") or o[2]:find("TradeSkillMaster") then named = true end end
  check("choix de la source : aucun addon nommé", not named and not row.desc:find("Auctionator") and row.fromOfa("tsm") == "other")
  local A, T = Auctionator, TSM_API
  Auctionator, TSM_API = nil, nil
  ns:SetConfort("ahSource", "other")
  check("autre addon choisi mais absent : on le dit", (row.note() or ""):find("Aucun autre addon d'enchères") ~= nil)
  Auctionator, TSM_API = A, T
end
ns:SetConfort("ahSource", "auto")

-- Caméra : valeur du jeu remise quand on coupe
ns:SetConfort("cameraZoom", true); check("caméra reculée", CVARS.cameraDistanceMaxZoomFactor == "4")
ns:SetConfort("cameraZoom", false); check("caméra : valeur d'avant remise", CVARS.cameraDistanceMaxZoomFactor == "1.9", CVARS.cameraDistanceMaxZoomFactor)

-- Discussion
check("texte copié sans les codes du jeu", ns._ConfortReadable("|cffffd100Salut|r |Hitem:1|h[Épée]|h |TInterface\\x:0|t!") == "Salut [Épée] !", ns._ConfortReadable("|cffffd100Salut|r |Hitem:1|h[Épée]|h |TInterface\\x:0|t!"))
-- Flèches : l'historique du jeu, sans rien écrire dans la zone de saisie (un message rappelé resterait sinon « celui d'un addon »)
do
  local mode, wrote = {}, 0
  local function newBox(n) return { SetAltArrowKeyMode = function(_, v) mode[n] = v end, SetAttribute = function() wrote = wrote + 1 end, SetText = function() wrote = wrote + 1 end } end
  ChatFrame1EditBox = newBox(1)
  ns:SetConfort("chatHistory", false); ns:SetConfort("chatHistory", true)
  check("flèches : l'historique du jeu répond sans Alt", mode[1] == false and wrote == 0)
  check("fenêtre de chuchotement ouverte plus tard : branchée par la fonction que le jeu appelle", #CHAT_OPENED >= 1)
  local later = newBox(2)
  for _, f in ipairs(CHAT_OPENED) do f(later) end
  check("fenêtre de chuchotement : flèches aussi", mode[2] == false and wrote == 0)
  ns:SetConfort("chatHistory", false)
  check("option coupée : réglage du jeu remis", mode[1] == true)
  ns:SetConfort("chatHistory", true)
  ChatFrame1EditBox = nil
end

-- Liens et chuchotements : les fonctions de Forever (ChatFrameUtil), sans les anciens noms
do
  local oldI, oldO, oldS, oldG = ChatEdit_InsertLink, ChatFrame_OpenChat, ChatFrame_SendTell, ChatEdit_GetActiveWindow
  ChatEdit_InsertLink, ChatFrame_OpenChat, ChatFrame_SendTell, ChatEdit_GetActiveWindow = nil, nil, nil, nil
  local writing, got, open, to = false, nil, nil, nil
  ChatFrameUtil = {
    InsertLink = function(l) if writing then got = l return true end return false end,
    OpenChat = function(x) open = x end, SendTell = function(w) to = w end,
    GetActiveWindow = function() return { Insert = function(_, x) got = x end } end,
  }
  check("lien : la zone de saisie ouverte le reçoit", not ns.InsertLink("[Épée]") and (function() writing = true return ns.InsertLink("[Épée]") end)() and got == "[Épée]")
  ns.WhisperReady("Thrallia", "Salut"); check("chuchotement prêt, pas envoyé", to == "Thrallia" and got == "Salut")
  ns.OpenChat("x"); check("discussion ouverte avec le texte", open == "x")
  ChatFrameUtil, ChatEdit_InsertLink, ChatFrame_OpenChat, ChatFrame_SendTell, ChatEdit_GetActiveWindow = nil, oldI, oldO, oldS, oldG
end

-- Page rouverte : une aide déjà active n'est pas relancée
do
  local runs = 0
  ns.ConfortWhen("durability", function() runs = runs + 1 end)
  local n = runs
  ns:ConfortRefresh(); ns:ConfortRefresh()
  check("page rouverte : rien n'est relancé", runs == n, runs - n)
  ns:SetConfort("durabilityPct", 30)
end

-- Quantité tapée, puis ligne réutilisée par un autre objet : elle va à l'objet du début de la saisie
do
  local L, win = ns.CONFORT_LISTS.restock, _G.FORGEVERConfortList
  for id in pairs(L.ids()) do L.remove(id) end
  for id, n in pairs({ [100] = 5, [200] = 6, [300] = 7 }) do L.add(id); L.amount(id, n) end
  if win:IsShown() then win:Hide() end
  ns:ShowConfortList("restock")
  local r = win.rows[2]
  local e = r.edit
  check("2e ligne : 2e objet", r.id == 200, r.id)
  e._scripts.OnEditFocusGained(e)
  L.remove(100); r.id = 300 -- ligne du dessus retirée : celle-ci montre le suivant
  e:SetText("40"); e._scripts.OnEditFocusLost(e)
  check("saisie donnée au bon objet", L.amount(200) == 40 and L.amount(300) == 7, tostring(L.amount(200)) .. " " .. tostring(L.amount(300)))
  r.id = 200; e._scripts.OnEditFocusGained(e); L.remove(200); e:SetText("9"); e._scripts.OnEditFocusLost(e)
  check("objet retiré pendant la saisie : il ne revient pas", L.ids()[200] == nil)
end

-- Mot-clé tapé puis clic ailleurs : la page est redessinée, la saisie est gardée
do
  ns:ShowSettings("keywordOn")
  local box
  local function seek(f)
    for _, w in ipairs(rawget(f, "ctl") or {}) do if w.r and w.r.key == "keyword" then box = w end end
  end
  for _, r in ipairs(hub.settingsView.rows) do seek(r) end
  check("zone du mot-clé trouvée", box ~= nil)
  if box then
    local e = box.edit
    e._scripts.OnEditFocusGained(e); e:SetText("groupe"); box.r = false
    e._scripts.OnEditFocusLost(e)
    check("mot-clé gardé après un clic ailleurs", ns:Confort("keyword") == "groupe", ns:Confort("keyword"))
    ns:SetConfort("keyword", "inv")
  end
end

-- Rien n'est écouté quand tout est coupé
for _, g in ipairs(ns.CONFORT_ROWS) do for _, r in ipairs(g.rows) do if not r.kind and not r.opt and not r.cvar then ns:SetConfort(r.key, false) end end end
did = {}; FireEvent("QUEST_DETAIL"); FireEvent("QUEST_PROGRESS")
check("tout coupé : aucune aide ne travaille", did.accept == nil and did.complete == nil)

do
  local page
  local real = ns.ShowHub
  ns.ShowHub = function(_, p) page = p end
  SlashCmdList.WFOPTIMIZER("confort"); local fr = page; page = nil
  SlashCmdList.WFOPTIMIZER("comfort"); ns.ShowHub = real
  check("/wfo confort et /wfo comfort ouvrent la page", fr == "settings:perso" and page == "settings:perso" and ns._ConfortPage.cat == "butin", tostring(fr) .. " " .. tostring(page))
end
print(fails == 0 and "CONFORT OK" or (fails .. " ÉCHEC(S)"))
os.exit(fails == 0 and 0 or 1)
