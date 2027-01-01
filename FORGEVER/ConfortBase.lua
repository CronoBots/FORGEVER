local ADDON, ns = ...

-- Confort : butin, marchands, quêtes, invitations, remerciements, discussion, usure, caméra, messages d'erreur.
-- Une aide = ses options (ns.ConfortDefine) + son code (ns.ConfortEvent / ns.ConfortWhen). Comportements étudiés dans
-- OneForAll (GPL-3), écrits ici pour FORGEVER. Aucune action en combat, Maj maintenu suspend les automatismes.

local WHO = { { "friendsguild", "Amis et guilde" }, { "friends", "Amis" }, { "guild", "Guilde" }, { "all", "Tout le monde" } }
local DUEL_WHO = { { "friendsguild", "Amis et guilde" }, { "friends", "Amis" }, { "guild", "Guilde" }, { "none", "Personne" } }
local JUNK_KEYS = {
  { "alt-right", "Alt + clic droit" }, { "ctrl-right", "Ctrl + clic droit" }, { "ctrl-alt-right", "Ctrl + Alt + clic droit" },
  { "alt-left", "Alt + clic gauche" }, { "ctrl-alt-left", "Ctrl + Alt + clic gauche" },
  { "shift-alt-right", "Maj + Alt + clic droit" }, -- (proposé aussi par OneForAll, pour qui a déjà Alt + clic droit pris)
}

ns.ConfortDefine("butin", "Butin", {
  -- (« Ramasser tout le butin d'un clic » retiré le 20/12/2026 : c'est le réglage « Butin automatique » du jeu, Échap ›
  -- Options › Contrôles ; demandé : « supprime ce qui est faisable dans les réglages du jeu »)
  { key = "quickLoot", label = "Butin plus rapide", desc = "Avec le butin automatique du jeu, prend tout d'un coup.", def = false, ofa = "quickLoot" },
})
ns.ConfortDefine("butin", "Marchands", {
  { key = "autoRepair", opt = "autoRepair", label = "Réparer automatiquement", desc = "Chez le marchand, avec les fonds de la guilde si ton rang le permet. Maj maintenu en ouvrant le marchand : pas cette fois." },
  { key = "sellJunk", opt = "sellJunk", label = "Vendre les objets gris", desc = "Et ceux de ta liste « À vendre », jamais un objet dont une quête a besoin. Maj maintenu en ouvrant le marchand : rien n'est vendu." },
  { key = "junkList", parent = "sellJunk", kind = "action", button = "Liste…", label = "Liste « À vendre »", desc = "Objets vendus avec les gris, pour ce personnage.",
    run = function() ns:ShowConfortList("junk") end },
  { key = "restock", label = "Se réapprovisionner chez les marchands", desc = "Rachète ce qui manque : flèches, eau, composants… Une quantité à garder par objet, pour ce personnage.", def = false, ofa = "restock",
    more = { { key = "restockList", kind = "action", button = "Liste…", run = function() ns:ShowConfortList("restock") end } } },
  { key = "buyBack", label = "Racheter un objet vendu par erreur", desc = "Une petite carte à côté du marchand, seulement si l'objet t'améliorait, sert à une quête ou vaut bien plus à l'hôtel des ventes.", def = false },
  { key = "buyBackSkill", parent = "buyBack", label = "Aussi ce qui fait encore monter ton métier", desc = "Un matériau dont une de tes recettes donne encore des points, ou un outil de ton métier.", def = false },
})
ns.ConfortDefine("butin", "Marquer un objet", {
  { key = "junkKey", kind = "choice", options = JUNK_KEYS, def = "alt-right", ofa = "junkKey", label = "Clic pour marquer un objet de tes sacs",
    desc = "Une première fois : à vendre. Encore une : à garder. Encore une : plus de marque." },
  { key = "markSigns", label = "Signe sur les objets marqués", desc = "Un cadenas sur ceux à garder, une pièce sur ceux à vendre, et une ligne dans leur infobulle.", def = true, changed = function() if ns.ScheduleBagArrows then ns:ScheduleBagArrows() end end },
  { key = "keepList", kind = "action", button = "Liste…", label = "Liste « À garder »", desc = "Jamais vendus, ni proposés à la vente ou à jeter, pour ce personnage.",
    run = function() ns:ShowConfortList("keep") end },
})
-- (module FORGEVER_HV décoché : les réglages de son onglet sont cachés, rien ne les lirait)
local function noHV() return ns.AttachAHTab == nil end
ns.ConfortDefine("hv", "Hôtel des ventes", {
  { key = "ahTab", hide = noHV, opt = "ahTab", label = "Onglet dans l'hôtel des ventes", desc = "L'onglet « FORGEVER » sous la fenêtre du jeu : vendre, acheter, bonnes affaires, tes enchères." },
  { key = "ahGameLook", hide = noHV, parent = "ahTab", label = "Dessiné comme l'hôtel des ventes du jeu", desc = "Cadre, fonds, lignes, onglets et boutons du jeu. Sinon, le style de FORGEVER. Change à la prochaine ouverture de l'hôtel des ventes après un /reload.", def = true },
  { key = "ahOpen", hide = noHV, parent = "ahTab", label = "Ouvrir directement cet onglet", desc = "Dès que tu parles à un commissaire-priseur.", def = false },
  { key = "ahShopHint", hide = noHV, parent = "ahTab", label = "Rappel de ta liste de courses", desc = "Quand il te manque des composants : leur nombre sur l'onglet, et un bouton « Mes courses » sous la fenêtre du jeu. Rien ne s'ouvre tout seul.", def = true },
  { key = "ahChart", hide = noHV, parent = "ahTab", label = "Graphique des prix sur 30 jours", desc = "À la place des offres d'un objet : son prix le plus bas jour par jour, et heure par heure aujourd'hui.", def = false },
  { key = "ahOutbid", label = "Enchère dépassée", desc = "Un mot à l'écran, avec l'objet, quand un autre joueur passe devant ta mise à l'hôtel des ventes.", def = false },
  { key = "ahRecipeSay", label = "Recettes manquantes en vente", desc = "Après une lecture des prix, un mot à l'écran quand des recettes de tes métiers que tu ne connais pas sont en vente.", def = false },
  { key = "ahUndercut", label = "Prix proposé quand tu vends", desc = "À prix égal, la dernière mise en vente part en premier : le même prix suffit.", kind = "choice", def = "same",
    options = { { "same", "Le plus bas en vente" }, { "copper", "1 cuivre de moins" }, { "p1", "1 % de moins" }, { "p5", "5 % de moins" } } },
  -- Fabriquer pour revendre (onglet de l'HV, Métiers › Coûts et bénéfices) : sous ce bénéfice par objet, la recette n'y est pas
  { key = "profitMin", label = "Bénéfice minimum pour revendre", desc = "Par objet fabriqué. En dessous, la recette ne compte pas parmi celles qui rapportent.", kind = "choice", def = 10000,
    options = { { 100, "1 pièce d'argent" }, { 1000, "10 pièces d'argent" }, { 5000, "50 pièces d'argent" }, { 10000, "1 pièce d'or" }, { 50000, "5 pièces d'or" } } },
  -- Aucun autre addon n'est nommé devant le joueur (12/12/2026) : un seul choix pour les addons d'enchères installés
  -- (« auctionator » et « tsm » d'avant deviennent « other », voir plus bas et ns:AHPriceInfo)
  { key = "ahSource", label = "Prix utilisés par FORGEVER", desc = "Automatique : le plus récent, qu'il vienne de toi, de ta guilde ou d'un autre addon d'enchères installé.", kind = "choice", def = "auto", ofa = "ahSource",
    fromOfa = function(v) return (v == "auctionator" or v == "tsm") and "other" or v end,
    options = { { "auto", "Automatique" }, { "wfo", "Seulement FORGEVER" }, { "other", "Un autre addon d'enchères" } },
    note = function()
      if ns:Confort("ahSource") == "other" and not ns.AHSourceLoaded("other") then return "|cffffd100Aucun autre addon d'enchères n'est actif : FORGEVER garde ses prix|r" end
    end },
  -- Scan complet d'un autre addon lu au passage (Auction.lua, 13/12/2026)
  { key = "ahFullScan", label = "Reprendre le scan complet d'un autre addon d'enchères", desc = "Quand il lit tout l'hôtel des ventes, FORGEVER reprend ces prix à jour : pas besoin de relire.", def = false },
})
-- Choix d'avant le 12/12/2026, quand chaque addon d'enchères avait le sien
ns.ConfortAtStart(function()
  local s = ns.db and ns.db.confort
  if s and (s.ahSource == "auctionator" or s.ahSource == "tsm") then s.ahSource = "other" end
  -- « Hôtel des ventes, écurie, tabard et champs de bataille » d'avant le 20/12/2026 : coupé en quatre, ton choix gardé pour chacun
  if s and s.gossipOther == true and s.gossipStable == nil then s.gossipStable, s.gossipTabard, s.gossipBattle = true, true, true end
end)
ns.ConfortDefine("quetes", "Automatique", {
  { key = "autoAccept", label = "Accepter les quêtes", desc = "Sauf les quêtes grises et répétables. Maj maintenu : à la main.", def = false, ofa = "autoAccept" },
  { key = "autoTurnIn", label = "Rendre les quêtes terminées", desc = "S'il n'y a pas de récompense à choisir. Maj maintenu : à la main.", def = false, ofa = "autoTurnIn" },
  { key = "questShiftOnly", label = "Seulement avec Maj maintenu", desc = "L'inverse : les quêtes ne se prennent et ne se rendent seules que si tu tiens Maj.", def = false, ofa = "questShiftOnly" },
})
ns.ConfortDefine("carte", "Voyages", {
  { key = "flightMapNow", label = "Ouvrir directement la carte des vols", desc = "Au maître de vol, sans passer par son dialogue (sauf s'il a une quête).", def = false, ofa = "flightMapNow", ofaDef = true },
})
ns.ConfortDefine("quetes", "Passer le dialogue des PNJ de service", {
  { key = "gossipVendor", label = "Marchands", desc = "Quand le PNJ n'a que ce service et aucune quête pour toi.", def = false, ofa = "gossipVendor" },
  { key = "gossipTrainer", label = "Maîtres de classe et de métier", desc = "Ouvre tout de suite la liste de ce qu'ils enseignent.", def = false, ofa = "gossipTrainer" },
  { key = "gossipBank", label = "Banque et banque de guilde", desc = "Ouvre tout de suite le coffre.", def = false, ofa = "gossipBank" },
  { key = "gossipOther", label = "Hôtel des ventes", desc = "Ouvre tout de suite sa fenêtre.", def = false, ofa = "gossipAuction" },
  { key = "gossipStable", label = "Maîtres des écuries", desc = "Ouvre tout de suite l'écurie.", def = false, ofa = "gossipStable" },
  { key = "gossipTabard", label = "Vendeurs de tabards", desc = "Ouvre tout de suite la fenêtre du tabard.", def = false, ofa = "gossipTabard" },
  { key = "gossipBattle", label = "Maîtres de guerre", desc = "Ouvre tout de suite l'inscription aux champs de bataille.", def = false, ofa = "gossipBattle" },
})
ns.ConfortDefine("social", "Invitations et duels", {
  { key = "inviteOn", label = "Accepter les invitations en groupe", desc = "Maj maintenu : la fenêtre habituelle.", def = false, ofa = "inviteOn",
    more = { { key = "inviteMode", kind = "choice", options = WHO, def = "friendsguild", ofa = "inviteMode", ofaDef = "friendsguild" } } },
  { key = "keywordOn", label = "Inviter sur un mot-clé", desc = "Invite qui te chuchote exactement ce mot.", def = false, ofa = "keywordOn",
    more = { { key = "keywordMode", kind = "choice", options = WHO, def = "friendsguild", ofa = "keywordMode", ofaDef = "friendsguild" },
      { key = "keyword", kind = "text", max = 12, width = 70, def = "inv", ofa = "keyword", ofaDef = "inv" } } },
  { key = "duelOn", label = "Refuser les duels, sauf de", desc = "Les autres demandes sont refusées sans fenêtre.", def = false, ofa = "duelOn",
    more = { { key = "duelMode", kind = "choice", options = DUEL_WHO, def = "friendsguild", ofa = "duelMode", ofaDef = "friendsguild",
      fromOfa = function(v) return v == "off" and "none" or v end } } },
})
-- (reprise : qol.thanksText de OneForAll, vide = /thank ; une commande d'émote = celle-là ; /e ou du texte : pas repris)
local OFA_EMOTE = { thank = "THANK", bow = "BOW", salute = "SALUTE", wave = "WAVE", cheer = "CHEER", love = "LOVE" }
local function ofaEmoteCmd(v)
  local cmd = type(v) == "string" and v:match("^%s*/(%a+)%s*$")
  cmd = cmd and cmd:lower()
  if not cmd or cmd == "e" or cmd == "emote" or cmd == "me" then return nil end
  return cmd
end
local EMOTES = { { "THANK", "Remercier" }, { "BOW", "S'incliner" }, { "SALUTE", "Saluer" }, { "WAVE", "Faire signe" }, { "CHEER", "Acclamer" }, { "LOVE", "Aimer" },
  { "OWN", "Une émote à toi (écrite à côté)" } }
ns.ConfortDefine("combat", "Remerciements", {
  { key = "returnBuff", label = "Rendre la pareille d'un clic", desc = "Quelqu'un te renforce : une petite fenêtre te propose de lui lancer ton buff. Hors combat, et jamais en raid.", def = false,
    hide = function() return not (ns.CanReturnBuff and ns.CanReturnBuff()) end },
  { key = "thanksBuff", label = "Remercier ceux qui te renforcent", desc = "Une émote au joueur hors de ton groupe qui te lance un buff de plus de 2 minutes (une fois toutes les 5 minutes).", def = false, ofa = "thanksBuff",
    more = { { key = "thanksEmote", kind = "choice", options = EMOTES, def = "THANK", ofa = "thanksText",
        fromOfa = function(v) local c = ofaEmoteCmd(v); return c and (OFA_EMOTE[c] or "OWN") or nil end },
      { key = "thanksOwn", kind = "text", max = 16, width = 90, def = "hug", ofa = "thanksText",
        fromOfa = function(v) local c = ofaEmoteCmd(v); return c and not OFA_EMOTE[c] and c or nil end } } },
})
ns.ConfortDefine("social", "Fenêtre de discussion", {
  { key = "copyChat", label = "Bouton « Copier la discussion »", desc = "Ouvre le texte de la fenêtre pour le copier avec Ctrl+C.", def = false, ofa = "copyChat" },
  { key = "chatHistory", label = "Derniers messages avec les flèches", desc = "Flèche haut dans la zone de saisie : tes derniers messages, dans leur canal.", def = false, ofa = "chatHistory", ofaDef = true },
  { key = "chatHide", label = "Bouton « Cacher la discussion »", desc = "Un petit bouton à côté de la discussion la cache et la remontre.", def = false, ofa = "chatHide", ofaDef = true },
  { key = "chatAutoHide", label = "Cacher la discussion après", desc = "Sans nouveau message. Un message ou la touche Entrée la fait revenir.", kind = "choice", def = 0, ofa = "chatAutoHide",
    options = { { 0, "Jamais" }, { 10, "10 secondes" }, { 20, "20 secondes" }, { 30, "30 secondes" }, { 60, "1 minute" }, { 180, "3 minutes" } } },
})
ns.ConfortDefine("cadres", "À l'écran", {
  { key = "cameraZoom", label = "Reculer davantage la caméra", desc = "La distance maximale que le jeu autorise.", def = false, ofa = "cameraZoom" },
})
ns.ConfortDefine("combat", "Messages d'erreur", {
  { key = "hideErrors", label = "Cacher les messages d'erreur rouges", desc = "« Hors de portée », « Pas assez de rage »… Les messages utiles restent (sacs pleins, journal de quêtes plein).", def = false, ofa = "hideErrors" },
})
ns.ConfortDefine("equip", "Usure", {
  { key = "durability", label = "Équipement bientôt cassé", desc = "Un message quand une pièce passe sous ce seuil d'usure.", def = false, ofa = "durability",
    more = { { key = "durabilityPct", kind = "choice", def = 20, ofa = "durabilityPct", ofaDef = 20,
      options = { { 10, "10 %" }, { 20, "20 %" }, { 30, "30 %" }, { 40, "40 %" }, { 50, "50 %" } } } } },
})

---------------------------------------------------------------------------
-- Outils communs
---------------------------------------------------------------------------
local function str(v) return ns.isStr(v) and v or nil end
local function num(v) return ns.isNum(v) and v or nil end
local function now() return GetTime and GetTime() or 0 end
local function calm() return not (InCombatLockdown and InCombatLockdown()) end
local function itemID(link) local l = str(link); return l and tonumber(l:match("item:(%d+)")) or nil end
local function containerInfo(bag, slot)
  local f = C_Container and C_Container.GetContainerItemInfo
  return f and f(bag, slot) or nil
end
local function eachBagSlot(fn)
  local slots = C_Container and C_Container.GetContainerNumSlots
  if not slots then return end
  for bag = 0, (NUM_BAG_SLOTS or 4) do
    for s = 1, slots(bag) or 0 do
      local i = containerInfo(bag, s)
      if i and fn(i, bag, s) then return end
    end
  end
end
ns.ConfortEachBagSlot = eachBagSlot
local function itemCount(id)
  local f = (C_Item and C_Item.GetItemCount) or GetItemCount
  local ok, n = pcall(f or function() end, id)
  return ok and num(n) or 0
end
ns.ConfortItemCount = itemCount

-- Ami ou membre de la guilde ? Par l'identifiant du joueur d'abord ; par le nom complet ensuite. Deux joueurs de
-- Forever peuvent avoir le même prénom : un prénom seul ne suffit jamais.
local function plain(n) n = str(n); return n and n:gsub("%-", " "):gsub("%s+$", ""):lower() or nil end
local function isFriend(name, guid)
  if guid then
    local ok, r = pcall((C_FriendList and C_FriendList.IsFriend) or function() end, guid)
    if ok and r then return true end
    ok, r = pcall((C_BattleNet and C_BattleNet.GetGameAccountInfoByGUID) or function() end, guid)
    if ok and r then return true end
  end
  local want, L = plain(name), C_FriendList
  if want and L and L.GetNumFriends and L.GetFriendInfoByIndex then
    for i = 1, L.GetNumFriends() or 0 do
      local info = L.GetFriendInfoByIndex(i)
      if info and plain(info.name) == want then return true end
    end
  end
  return false
end
local function isGuild(name, guid)
  if not (IsInGuild and IsInGuild()) then return false end
  if guid and IsGuildMember then
    local ok, r = pcall(IsGuildMember, guid)
    if ok and r then return true end
  end
  local want = plain(name)
  if want and GetNumGuildMembers and GetGuildRosterInfo then
    for i = 1, GetNumGuildMembers() or 0 do
      if plain((GetGuildRosterInfo(i))) == want then return true end
    end
  end
  return false
end
local function allowed(mode, name, guid)
  guid = str(guid)
  if mode == "all" then return true end
  if mode == "none" then return false end
  if (mode == "friends" or mode == "friendsguild") and isFriend(name, guid) then return true end
  return (mode == "guild" or mode == "friendsguild") and isGuild(name, guid)
end
ns._ConfortAllowed = allowed -- (tests)

---------------------------------------------------------------------------
-- Butin plus rapide : tout est demandé d'un coup quand le butin automatique du jeu s'applique
---------------------------------------------------------------------------
local lootAt
ns.ConfortEvent("quickLoot", { "LOOT_READY", "LOOT_OPENED" }, function()
  if not (GetNumLootItems and LootSlot) then return end
  local cv = (C_CVar and C_CVar.GetCVarBool) or GetCVarBool
  local ok, auto = pcall(cv or function() end, "autoLootDefault")
  auto = ok and auto and true or false
  -- Touche « Butin automatique » réglée sur « aucune » : le jeu la dit toujours enfoncée, elle ne compte pas
  local key = GetModifiedClick and GetModifiedClick("AUTOLOOTTOGGLE") ~= "NONE" and IsModifiedClick and IsModifiedClick("AUTOLOOTTOGGLE") and true or false
  if auto == key then return end
  -- Une fois par fenêtre de butin : sacs pleins, le serveur renvoie le butin et tout serait redemandé en boucle
  if lootAt and now() - lootAt < 10 then return end
  local n = GetNumLootItems() or 0
  if n == 0 then return end
  lootAt = now()
  for i = n, 1, -1 do pcall(LootSlot, i) end
end)
ns.ConfortEvent("quickLoot", "LOOT_CLOSED", function() lootAt = nil end)

---------------------------------------------------------------------------
-- Objets marqués « À vendre » (vendus avec les gris, Main.lua) ou « À garder » (Commun.lua, ns.KeptItem), et
-- réapprovisionnement
---------------------------------------------------------------------------
local function junk() local c = ns.ConfortChar(); c.junk = c.junk or {}; return c.junk end
local function stock() local c = ns.ConfortChar(); c.restock = c.restock or {}; return c.restock end
local function keep() local c = ns.ConfortChar(); c.never = c.never or {}; return c.never end -- (aussi ce que « Sacs pleins » ne propose pas)
function ns.ConfortIsJunk(id) return id and junk()[id] and true or false end
function ns.ConfortIsKept(id) return id and ns.db and ns.PersoLoaded() and keep()[id] and true or false end
-- Tous les objets qui portent cette marque (« junk » ou « keep ») : { numéro, … }
function ns.ConfortMarked(mark)
  local out = {}
  if not (ns.db and ns.PersoLoaded()) then return out end
  for id, on in pairs(mark == "keep" and keep() or mark == "junk" and junk() or {}) do if on and ns.isNum(id) then out[#out + 1] = id end end
  return out
end
-- mark : « junk », « keep » ou rien. Un objet n'a jamais les deux marques.
function ns.ConfortMark(id, mark)
  junk()[id] = mark == "junk" or nil
  keep()[id] = mark == "keep" or nil
  if ns.ScheduleBagArrows then ns:ScheduleBagArrows() end
end
-- À vendre, puis à garder, puis plus rien. Un objet gris part déjà chez le marchand : il n'y a qu'à le garder.
function ns:ConfortCycleMark(id)
  local link = self:ItemLinkOrName(id)
  local ok, q = pcall((C_Item and C_Item.GetItemQualityByID) or function() end, id)
  local canSell = self:ConfortOn("sellJunk") and not (ok and q == 0)
  if ns.ConfortIsKept(id) then ns.ConfortMark(id); ns.Notice(link .. " : plus de marque.")
  elseif canSell and not ns.ConfortIsJunk(id) then ns.ConfortMark(id, "junk"); ns.Notice(link .. " : à vendre. Le prochain marchand te l'achètera.")
  else ns.ConfortMark(id, "keep"); ns.Notice(link .. " : à garder. Jamais vendu.") end
end
if type(HandleModifiedItemClick) == "function" then
  hooksecurefunc("HandleModifiedItemClick", function(link)
    if not (ns.db and ns.PersoLoaded() and ns:ConfortOn("junkKey")) then return end
    local want = ns:Confort("junkKey")
    local function down(f) return f and f() and true or false end
    -- Les touches doivent être exactement celles choisies (Maj + Alt n'est pas Alt seul)
    if down(IsAltKeyDown) ~= (want:find("alt", 1, true) ~= nil) or down(IsControlKeyDown) ~= (want:find("ctrl", 1, true) ~= nil)
      or down(IsShiftKeyDown) ~= (want:find("shift", 1, true) ~= nil) then return end
    local btn = GetMouseButtonClicked and GetMouseButtonClicked()
    if btn ~= (want:find("right", 1, true) and "RightButton" or "LeftButton") then return end
    local id = itemID(link)
    if id and itemCount(id) > 0 then ns:ConfortCycleMark(id) end -- seulement ce que tu as dans tes sacs
  end)
end

-- Listes d'objets affichées par la page Réglages : { titre, aide, ids(), add(id), remove(id), amount(id[, n]) }
ns.CONFORT_LISTS = {
  junk = { title = "Liste « À vendre »", hint = "Vendus avec les objets gris, pour ce personnage.", empty = "Aucun objet. Dépose ici un objet de tes sacs, ou fais Alt + clic droit dessus.",
    ids = function() return junk() end, add = function(id) ns.ConfortMark(id, "junk") end, remove = function(id) ns.ConfortMark(id) end },
  keep = { title = "Liste « À garder »", hint = "Jamais vendus, ni proposés à la vente ou à jeter.", empty = "Aucun objet. Dépose ici un objet de tes sacs, ou fais deux fois Alt + clic droit dessus.",
    ids = function() return keep() end, add = function(id) ns.ConfortMark(id, "keep") end, remove = function(id) ns.ConfortMark(id) end },
  restock = { title = "Se réapprovisionner", hint = "Combien en garder sur toi. Le marchand complète ce qui manque.", empty = "Aucun objet. Dépose ici un objet de tes sacs.",
    ids = function() return stock() end,
    add = function(id) if not stock()[id] then stock()[id] = math.max(1, itemCount(id)) end end,
    remove = function(id) stock()[id] = nil end,
    amount = function(id, n) if n then stock()[id] = math.max(1, math.min(9999, n)) end return stock()[id] end },
  -- (24/12/2026) objets écartés de tes conseils d'équipement (Core.lua, ns:SetBlocked)
  blocked = { title = "Objets écartés", hint = "Ces objets ne te sont plus conseillés. × : de nouveau conseillé. Pour tout un boss ou un donjon : clic droit sur le boss, page Donjons.", empty = "Aucun objet. Ouvre la fiche d'un objet et choisis « Ne plus me le conseiller ».",
    ids = function() return ns:Blocked() end,
    add = function(id) ns:SetBlocked(id, true); if ns.RefreshHub then ns:RefreshHub() end end,
    remove = function(id) ns:SetBlocked(id, false); if ns.RefreshHub then ns:RefreshHub() end end },
}

local merchantOpen = false
local function shopOpen() return merchantOpen or (MerchantFrame ~= nil and MerchantFrame:IsShown()) end
local function merchantItem(i)
  local CM = C_MerchantFrame
  if CM and CM.GetItemInfo then
    local ok, t = pcall(CM.GetItemInfo, i)
    if ok and type(t) == "table" then return t.name, t.price, t.stackCount, t.numAvailable, t.isPurchasable, t.hasExtendedCost end
  elseif GetMerchantItemInfo then
    local name, _, price, per, left, can, _, ext = GetMerchantItemInfo(i)
    return name, price, per, left, can, ext
  end
end
-- Achat : le jeu compte en objets, au plus GetMerchantItemMaxStack par demande. On demande une fois, on attend que les
-- sacs bougent, puis on redemande seulement ce qui manque encore : jamais plus que la quantité voulue.
local function buy(i, id, amount, done)
  local start, tries = itemCount(id), 0
  local cap = num(GetMerchantItemMaxStack and GetMerchantItemMaxStack(i))
  if not cap or cap < 1 then cap = 20 end
  local ordered = 0
  local function step()
    local got = itemCount(id) - start
    if got >= amount or tries >= 10 or not shopOpen() then return done(math.max(0, got)) end
    tries = tries + 1
    ordered = math.min(cap, amount - got)
    BuyMerchantItem(i, ordered)
    local last, still = got, 0
    C_Timer.NewTicker(0.3, function(t)
      local g = itemCount(id) - start
      if g ~= last then last, still = g, 0 else still = still + 1 end
      if g >= got + ordered then t:Cancel(); step()
      elseif still >= (g > got and 16 or 8) or not shopOpen() then -- (une partie est arrivée : le reste peut tarder)
        t:Cancel()
        if g == got then done(math.max(0, g)) else step() end -- rien n'est venu : refusé, on s'arrête là
      end
    end, 40)
  end
  step()
end
local function restock(retry)
  local list = stock()
  if not next(list) or not merchantOpen or ns.ConfortPaused() or not BuyMerchantItem or not calm() then return end
  local n = (GetMerchantNumItems and GetMerchantNumItems()) or 0
  if n == 0 then
    if not retry then C_Timer.After(0.6, function() restock(true) end) end
    return
  end
  local cash, queue = GetMoney and GetMoney() or 0, {}
  for i = 1, n do
    local id = GetMerchantItemID and GetMerchantItemID(i) or itemID(GetMerchantItemLink and GetMerchantItemLink(i))
    local want = id and list[id]
    if want then
      local name, price, per, left, can, ext = merchantItem(i)
      per = math.max(1, num(per) or 1)
      local need = want - itemCount(id)
      if need > 0 and not ext and can ~= false and num(price) and price > 0 then
        local each = price / per
        need = math.min(need, math.floor(cash / each))
        if num(left) and left >= 0 then need = math.min(need, left * per) end
        if need > 0 then cash = cash - need * each; queue[#queue + 1] = { i = i, id = id, n = need, each = each, name = name } end
      end
    end
  end
  local k, bought = 0, {}
  local function nextOne()
    k = k + 1
    local q = queue[k]
    if not q then
      if #bought > 0 then ns.NoticeAuto("restockSay", "Réapprovisionnement : " .. table.concat(bought, ", ")) end
      return
    end
    buy(q.i, q.id, q.n, function(got)
      if got > 0 then bought[#bought + 1] = got .. "× " .. ns:ItemLinkOrName(q.id) .. " (" .. ns.MoneyText(math.floor(got * q.each + 0.5)) .. ")" end
      nextOne()
    end)
  end
  nextOne()
end
ns._ConfortRestock = restock
-- Le marchand ouvert vend-il cet objet (à l'or) ? Sa place dans sa liste. Puis l'achat, sur un clic du joueur (guide de métier)
function ns.MerchantSlot(id)
  if not (shopOpen() and id) then return nil end
  for i = 1, (GetMerchantNumItems and GetMerchantNumItems()) or 0 do
    if (GetMerchantItemID and GetMerchantItemID(i) or itemID(GetMerchantItemLink and GetMerchantItemLink(i))) == id then
      local _, price, _, _, can, ext = merchantItem(i)
      if not ext and can ~= false and num(price) and price > 0 then return i end
    end
  end
end
function ns.MerchantBuy(id, amount, done)
  local i = ns.MerchantSlot(id)
  amount = math.floor(tonumber(amount) or 0)
  if not i or amount < 1 or not calm() or not BuyMerchantItem then return false end
  local _, price, per, left = merchantItem(i)
  local each = price / math.max(1, num(per) or 1)
  amount = math.min(amount, math.floor(((GetMoney and GetMoney()) or 0) / each))
  if num(left) and left >= 0 then amount = math.min(amount, left * math.max(1, num(per) or 1)) end
  if amount < 1 then return false end
  buy(i, id, amount, done or function() end)
  return true
end
ns.ConfortEvent("restock", "MERCHANT_SHOW", function()
  merchantOpen = true
  -- Après la réparation et la vente des objets gris : l'or est à jour
  C_Timer.After(1.2, function() if ns:ConfortOn("restock") then restock() end end)
end)
ns.ConfortEvent("restock", "MERCHANT_CLOSED", function() merchantOpen = false end)

---------------------------------------------------------------------------
-- Quêtes : prendre et rendre
---------------------------------------------------------------------------
local function questPaused()
  local shift = ns.ConfortPaused()
  if ns:Confort("questShiftOnly") then return not shift end
  return shift
end
local turnedIn = {} -- titre → heure : une quête rendue à l'instant n'est pas reprise (répétables)
local function repeatable(id)
  local f = C_QuestLog and C_QuestLog.IsRepeatableQuest
  local ok, r = pcall(f or function() end, id)
  return id and ok and r and true or false
end
local function grey(id, level, trivial)
  if trivial then return true end
  local f = C_QuestLog and C_QuestLog.IsQuestTrivial
  local ok, r = pcall(f or function() end, id)
  if id and ok and r then return true end
  return num(level) and level > 0 and level < (UnitLevel("player") or 60) - 12 or false
end
-- Marques d'honneur (Goulet, Arathi, Alterac) : une quête qui les prend reste à rendre à la main
local MARKS = { [20558] = true, [20559] = true, [20560] = true }
local function takesMarks()
  for i = 1, (GetNumQuestItems and GetNumQuestItems()) or 0 do
    if MARKS[itemID(GetQuestItemLink and GetQuestItemLink("required", i)) or 0] then return true end
  end
  return false
end
ns.ConfortEvent("autoAccept", "QUEST_DETAIL", function()
  local id = GetQuestID and GetQuestID()
  if questPaused() or not AcceptQuest or grey(id) or repeatable(id) then return end
  -- Quête qui active le JcJ : le jeu demande confirmation, c'est toi qui décides
  local okP, pvp = pcall(QuestFlagsPVP or function() end)
  if okP and pvp then return end
  AcceptQuest()
end)
ns.ConfortEvent("autoAccept", "QUEST_ACCEPT_CONFIRM", function()
  if questPaused() or not ConfirmAcceptQuest then return end
  ConfirmAcceptQuest()
end)
ns.ConfortEvent("autoTurnIn", "QUEST_PROGRESS", function()
  if questPaused() or not (IsQuestCompletable and IsQuestCompletable() and CompleteQuest) then return end
  if repeatable(GetQuestID and GetQuestID()) then return end -- (don d'objets : seulement si tu le décides)
  if takesMarks() then ns.NoticeAuto("turnInSay", "Cette quête prend tes marques d'honneur : rends-la à la main si tu le veux."); return end
  -- Quête qui coûte de l'or : rendue à la main, jamais en payant sans toi
  local okM, money = pcall(GetQuestMoneyToGet or function() end)
  if okM and num(money) and money > 0 then return end
  CompleteQuest()
end)
local function choices()
  local n = GetNumQuestChoices and GetNumQuestChoices() or 0
  local id = GetQuestID and GetQuestID() or 0
  local ok, log = pcall(GetNumQuestLogChoices or function() end, id, true)
  return math.max(n, ok and num(log) or 0), id
end
ns.ConfortEvent("autoTurnIn", "QUEST_COMPLETE", function()
  if questPaused() or not GetQuestReward then return end
  local n, id = choices()
  if n > 1 or repeatable(id) then return end -- une récompense à choisir, ou une quête répétable : c'est toi qui décides
  local title = GetTitleText and GetTitleText()
  -- Un instant plus tard, tout est relu : une récompense annoncée en retard n'est jamais prise au hasard
  C_Timer.After(0.3, function()
    if questPaused() or not ns:ConfortOn("autoTurnIn") or not (QuestFrame and QuestFrame:IsShown()) then return end
    local n2, id2 = choices()
    if id2 ~= id or n2 ~= n or (GetTitleText and GetTitleText()) ~= title then return end
    if title then turnedIn[title] = now() end
    GetQuestReward(GetNumQuestChoices and GetNumQuestChoices() or 0)
  end)
end)
local function justDone(title) return title and turnedIn[title] and now() - turnedIn[title] < 60 end
ns.ConfortEvent({ "autoAccept", "autoTurnIn" }, "QUEST_GREETING", function()
  if questPaused() then return end
  if ns:ConfortOn("autoTurnIn") and GetNumActiveQuests then
    for i = 1, GetNumActiveQuests() or 0 do
      local title, complete = GetActiveTitle(i)
      local id = GetActiveQuestID and GetActiveQuestID(i)
      if complete and not repeatable(id) and not justDone(title) then SelectActiveQuest(i); return end
    end
  end
  if ns:ConfortOn("autoAccept") and GetNumAvailableQuests then
    for i = 1, GetNumAvailableQuests() or 0 do
      local trivial, _, rep, _, id
      if GetAvailableQuestInfo then trivial, _, rep, _, id = GetAvailableQuestInfo(i) end
      if not rep and not grey(id, nil, trivial) then SelectAvailableQuest(i); return end
    end
  end
end)

-- Dialogue des PNJ : raccourci vers leur seul service. Reconnu à l'icône de la réponse (celles du jeu).
local SERVICES = {
  { "gossipVendor", { [132060] = true }, { "vendor" } },
  { "gossipTrainer", { [132058] = true }, { "trainer" } },
  { "gossipBank", { [132050] = true }, { "banker", "guildbank" } },
  { "gossipOther", {}, { "auction" } },
  { "gossipStable", {}, { "stable" } },
  -- (icônes du jeu, Interface\\GossipFrame : 132051 BattleMasterGossipIcon, 132056 TabardGossipIcon, dans l'ordre de leurs noms)
  { "gossipTabard", { [132056] = true }, { "tabard" } },
  { "gossipBattle", { [132051] = true }, { "battlemaster" } },
}
local GOSSIP_KEYS = { "autoAccept", "autoTurnIn", "flightMapNow", "gossipVendor", "gossipTrainer", "gossipBank", "gossipOther", "gossipStable", "gossipTabard", "gossipBattle" }
local function noGossipQuests()
  local G = C_GossipInfo
  return #(G.GetAvailableQuests and G.GetAvailableQuests() or {}) == 0 and #(G.GetActiveQuests and G.GetActiveQuests() or {}) == 0
end
local function isIcon(o, icons, words)
  if icons[o.icon] then return true end
  local p = str(o.icon)
  p = p and p:lower()
  for _, w in ipairs(words) do if o.type == w or (p and p:find(w, 1, true)) then return true end end
  return false
end
ns.ConfortEvent(GOSSIP_KEYS, "GOSSIP_SHOW", function()
  local G = C_GossipInfo
  if not G then return end
  if not ns.ConfortPaused() and G.GetOptions and G.SelectOption and noGossipQuests() then
    local opts = G.GetOptions() or {}
    if ns:ConfortOn("flightMapNow") then
      for _, o in ipairs(opts) do
        if isIcon(o, { [132057] = true }, { "taxi" }) and o.gossipOptionID then G.SelectOption(o.gossipOptionID); return end
      end
    end
    if #opts == 1 and opts[1].gossipOptionID then
      for _, sv in ipairs(SERVICES) do
        if ns:ConfortOn(sv[1]) and isIcon(opts[1], sv[2], sv[3]) then G.SelectOption(opts[1].gossipOptionID); return end
      end
    end
  end
  if questPaused() then return end
  local function once(q) return q.questID and not q.repeatable and (num(q.frequency) or 0) == 0 and not repeatable(q.questID) end
  if ns:ConfortOn("autoTurnIn") and G.GetActiveQuests then
    for _, q in ipairs(G.GetActiveQuests() or {}) do
      if q.isComplete and once(q) and not justDone(q.title) then G.SelectActiveQuest(q.questID); return end
    end
  end
  if ns:ConfortOn("autoAccept") and G.GetAvailableQuests then
    for _, q in ipairs(G.GetAvailableQuests() or {}) do
      if once(q) and not grey(q.questID, q.questLevel, q.isTrivial) then G.SelectAvailableQuest(q.questID); return end
    end
  end
end)

---------------------------------------------------------------------------
-- Invitations, mot-clé, duels
---------------------------------------------------------------------------
ns.ConfortEvent("inviteOn", "PARTY_INVITE_REQUEST", function(_, name, _, _, _, _, _, guid)
  if ns.ConfortPaused() or not AcceptGroup or not str(name) then return end
  if not allowed(ns:Confort("inviteMode"), name, guid) then return end
  AcceptGroup()
  ns.NoticeAuto("inviteSay", "Invitation de " .. name .. " acceptée.")
end)
ns.ConfortEvent("keywordOn", "CHAT_MSG_WHISPER", function(_, text, sender, ...)
  text, sender = str(text), str(sender)
  if not (text and sender) then return end
  local kw = strtrim(tostring(ns:Confort("keyword") or "")):lower()
  if kw == "" or strtrim(text):lower() ~= kw then return end
  if not allowed(ns:Confort("keywordMode"), sender, (select(10, ...))) then return end
  if IsInGroup and IsInGroup() and not ((UnitIsGroupLeader and UnitIsGroupLeader("player")) or (UnitIsGroupAssistant and UnitIsGroupAssistant("player"))) then return end
  local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
  if invite then pcall(invite, sender) end
end)
ns.ConfortEvent("duelOn", "DUEL_REQUESTED", function(_, name)
  if not (str(name) and CancelDuel) or allowed(ns:Confort("duelMode"), name) then return end
  CancelDuel()
  ns.NoticeAuto("duelSay", "Duel de " .. name .. " refusé.")
end)

---------------------------------------------------------------------------
-- Remercier ceux qui te renforcent : buff de plus de 2 minutes, posé à l'instant par un joueur hors de ton groupe
---------------------------------------------------------------------------
local THANK_MIN, THANK_FRESH, THANK_AGAIN, THANK_GAP, THANK_WAIT = 120, 3, 300, 3, 180 -- (THANK_WAIT : au-delà, on ne remercie plus)
local thanked, lastThank, quietUntil = {}, 0, 0
ns._ThanksLog = {}
-- /wfo merci : les derniers buffs reçus de joueurs hors de ton groupe, pendant cette connexion (lignes de texte ;
-- Main.lua les écrit en réponse à la commande)
function ns:ThanksLines()
  local log, out = ns._ThanksLog, {}
  if #log == 0 then
    out[1] = ns:ConfortOn("thanksBuff") and ns.FrEn("Aucun buff reçu d'un autre joueur depuis ta connexion.", "No buff from another player since you logged in.")
      or ns.FrEn("Les remerciements sont coupés (Réglages › Social).", "Thanks are off (Settings › Social).")
    return out
  end
  for i = 1, math.min(10, #log) do
    local x = log[i]
    out[#out + 1] = date("%H:%M", x.at) .. "  " .. x.who .. " · " .. x.spell .. (x.done and "" or ns.FrEn("  (déjà remercié)", "  (already thanked)"))
  end
  return out
end
local function groupGUID(guid)
  local n, unit = 4, "party"
  if IsInRaid and IsInRaid() then n, unit = 40, "raid" end
  for i = 1, n do if ns.SafeGUID(unit .. i) == guid then return true end end
  return false
end
local function nameOf(guid)
  -- (deuxième valeur : le nom de famille sur Forever)
  local ok, n, sur = pcall(UnitNameFromGUID or function() end, guid)
  if not (ok and str(n)) then sur = nil; ok, n = pcall(function() return (select(6, GetPlayerInfoByGUID(guid))) end) end
  n = ok and str(n)
  n = n and n ~= "" and n:match("^([^%-]+)") or nil
  return n, n and str(sur) and sur ~= "" and not n:find(" ", 1, true) and n .. " " .. sur or n
end
local function thank(guid, name, till)
  if not ns:ConfortOn("thanksBuff") then return end
  local t = now()
  till = till or t + THANK_WAIT
  -- (émotes fermées par le jeu pendant certains combats, comme la discussion : on attend la fin, trois minutes au plus ;
  -- ns.Restricted compte aussi le combat ordinaire)
  if ns.Restricted() or t - lastThank < THANK_GAP then
    if t < till then C_Timer.After(THANK_GAP, function() thank(guid, name, till) end) else thanked[guid] = nil end
    return
  end
  lastThank = t
  local emote = C_ChatInfo and C_ChatInfo.PerformEmote or DoEmote
  local which = ns:Confort("thanksEmote")
  -- Émote écrite par toi (« hug », « /bisou »…) : sans la barre, en majuscules comme les jetons du jeu
  if which == "OWN" then which = (tostring(ns:Confort("thanksOwn") or "")):gsub("^%s*/", ""):gsub("%s+", ""):upper() end
  if emote and which ~= "" then pcall(emote, which, name) end
end
local function considerBuff(a)
  if type(a) ~= "table" or not calm() then return end
  local id, dur, exp, good = num(a.auraInstanceID), num(a.duration), num(a.expirationTime), a.isHelpful
  if (issecretvalue and issecretvalue(good)) or not good or not (id and dur and exp) or dur <= THANK_MIN then return end
  if math.abs((exp - dur) - now()) > THANK_FRESH then return end
  local ok, guid = pcall((C_UnitAuras and C_UnitAuras.GetAuraCasterGUID) or function() end, "player", id)
  guid = ok and str(guid) or ns.SafeGUID(str(a.sourceUnit))
  if not guid or not guid:match("^Player%-") or guid == ns.SafeGUID("player") then return end
  local name, full = nameOf(guid)
  if not name then return end
  if ns.BuffReceived then ns.BuffReceived(guid, name, full, a) end
  if not ns:ConfortOn("thanksBuff") or groupGUID(guid) then return end
  -- Journal des derniers buffs reçus (/wfo merci), remercié ou non
  local log = ns._ThanksLog
  table.insert(log, 1, { who = full or name, spell = str(a.name) or "?", at = time(), done = not (thanked[guid] and now() - thanked[guid] < THANK_AGAIN) })
  if #log > 20 then table.remove(log) end
  if thanked[guid] and now() - thanked[guid] < THANK_AGAIN then return end
  thanked[guid] = now()
  C_Timer.After(1, function() thank(guid, name) end)
end
ns.ConfortEvent({ "thanksBuff", "returnBuff" }, "UNIT_AURA", function(_, unit, info)
  if unit ~= "player" or type(info) ~= "table" or not calm() or now() < quietUntil then return end
  local full = info.isFullUpdate
  if (issecretvalue and issecretvalue(full)) or full then return end
  for _, a in ipairs(type(info.addedAuras) == "table" and info.addedAuras or {}) do considerBuff(a) end
  local get = C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID
  for _, id in ipairs(get and type(info.updatedAuraInstanceIDs) == "table" and info.updatedAuraInstanceIDs or {}) do
    local ok, a = pcall(get, "player", id)
    if ok then considerBuff(a) end
  end
end)
-- Après un écran de chargement, le jeu redonne tous les buffs : on attend qu'il ait fini
ns.ConfortEvent({ "thanksBuff", "returnBuff" }, "PLAYER_ENTERING_WORLD", function() quietUntil = now() + 6 end)

---------------------------------------------------------------------------
-- Discussion : copier, flèches, cacher, taille du texte
---------------------------------------------------------------------------
local function chatFrames(fn)
  for i = 1, (NUM_CHAT_WINDOWS or 10) do
    local f = rawget(_G, "ChatFrame" .. i)
    if type(f) == "table" then fn(f, i) end
  end
end
-- Texte sans les codes du jeu ; les liens gardent leur nom
local function readable(t)
  t = str(t)
  if not t then return nil end
  t = t:gsub("|H.-|h(.-)|h", "%1"):gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|K.-|k", "?")
  return (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("||", "|"))
end
ns._ConfortReadable = readable
local copyWindow
function ns:CopyChat(chat)
  chat = chat or SELECTED_CHAT_FRAME or DEFAULT_CHAT_FRAME
  if not (type(chat) == "table" and chat.GetNumMessages and chat.GetMessageInfo) then return end
  local lines, n = {}, chat:GetNumMessages() or 0
  for i = math.max(1, n - 299), n do
    local ok, t = pcall(chat.GetMessageInfo, chat, i)
    local line = ok and readable(t)
    if line then lines[#lines + 1] = line end
  end
  if not copyWindow then
    local f = CreateFrame("Frame", "FORGEVERCopyChat", UIParent, "BackdropTemplate")
    f:SetSize(620, 420); f:SetPoint("CENTER"); f:SetFrameStrata("FULLSCREEN_DIALOG"); f:EnableMouse(true)
    f:SetMovable(true); f:SetClampedToScreen(true); f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    if ns.Theme and ns.Theme.panel then ns.Theme.panel(f, ns._Tones().deep) -- (style Battle.net)
    elseif f.SetBackdrop then
      f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
      f:SetBackdropColor(0.05, 0.06, 0.09, 0.97); f:SetBackdropBorderColor(0.25, 0.3, 0.4, 1)
    end
    local title = ns.TrFS(f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")); title:SetPoint("TOPLEFT", 16, -14); title:SetText("Copier la discussion")
    local hint = ns.TrFS(f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")); hint:SetPoint("LEFT", title, "RIGHT", 12, -1); hint:SetText("Ctrl+C copie le texte choisi · Échap ferme")
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton"); close:SetPoint("TOPRIGHT", -2, -2)
    local sf = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate"); sf:SetPoint("TOPLEFT", 16, -44); sf:SetPoint("BOTTOMRIGHT", -34, 14)
    local eb = CreateFrame("EditBox", nil, sf)
    eb:SetMultiLine(true); eb:SetAutoFocus(false); eb:SetFontObject(ChatFontNormal or GameFontHighlightSmall); eb:SetWidth(560); eb:SetMaxLetters(0)
    eb:SetScript("OnEscapePressed", function() f:Hide() end)
    eb:SetScript("OnTextChanged", function(self, user) if user then self:SetText(f.full or ""); self:HighlightText() end end)
    sf:SetScrollChild(eb)
    if UISpecialFrames then table.insert(UISpecialFrames, "FORGEVERCopyChat") end
    f.eb, f.sf = eb, sf
    copyWindow = f
  end
  local f = copyWindow
  f.full = table.concat(lines, "\n")
  f.eb:SetText(f.full); f:Show(); f.eb:SetFocus(); f.eb:HighlightText()
  C_Timer.After(0, function() f.sf:SetVerticalScroll(f.sf:GetVerticalScrollRange() or 0) end)
end
local copyButtons = {}
ns.ConfortWhen("copyChat", function(on)
  chatFrames(function(cf, i)
    local b = copyButtons[i]
    if not b and on then
      b = CreateFrame("Button", nil, cf)
      b:SetSize(18, 18); b:SetPoint("TOPRIGHT", cf, "TOPRIGHT", 2, 2); b:SetFrameLevel((cf:GetFrameLevel() or 1) + 10)
      local t = b:CreateTexture(nil, "ARTWORK"); t:SetAllPoints(); t:SetTexture("Interface\\Buttons\\UI-GuildButton-PublicNote-Up")
      b:SetAlpha(0.35)
      b:SetScript("OnEnter", function(self) self:SetAlpha(1); GameTooltip:SetOwner(self, "ANCHOR_LEFT"); ns.TrAdd(GameTooltip, "Copier la discussion", 1, 1, 1); GameTooltip:Show() end)
      b:SetScript("OnLeave", function(self) self:SetAlpha(0.35); GameTooltip:Hide() end)
      b:SetScript("OnClick", function() ns:CopyChat(cf) end)
      copyButtons[i] = b
    end
    if b then b:SetShown(on) end
  end)
end)

-- Le jeu ouvre la zone de saisie avec ChatFrameUtil.ActivateChat ; ChatEdit_ActivateChat n'en est que l'ancien nom
-- (Blizzard_DeprecatedChatInfo), que le jeu n'appelle jamais lui-même
local function onChatOpened(fn)
  if type(ChatFrameUtil) == "table" and type(ChatFrameUtil.ActivateChat) == "function" then hooksecurefunc(ChatFrameUtil, "ActivateChat", fn)
  elseif type(ChatEdit_ActivateChat) == "function" then hooksecurefunc("ChatEdit_ActivateChat", fn) end
end

-- Derniers messages avec les flèches : l'historique du jeu (32 lignes, avec leur canal : « /g bonjour »), que Forever
-- ne montre d'habitude qu'avec Alt. Rien n'est écrit dans la zone de saisie : un message rappelé reste le tien, le jeu
-- ne le prend pas pour celui d'un addon.
local arrowBoxes = {}
local function arrows(eb)
  if type(eb) ~= "table" or not eb.SetAltArrowKeyMode then return end
  if not (arrowBoxes[eb] or ns:ConfortOn("chatHistory")) then return end
  arrowBoxes[eb] = true
  eb:SetAltArrowKeyMode(not ns:ConfortOn("chatHistory"))
end
local historyHook = false
ns.ConfortWhen("chatHistory", function(on)
  for i = 1, (NUM_CHAT_WINDOWS or 10) do arrows(rawget(_G, "ChatFrame" .. i .. "EditBox")) end
  -- Une fenêtre de chuchotement reçoit sa zone de saisie plus tard
  if on and not historyHook then historyHook = true; onChatOpened(arrows) end
end)

-- Cacher la discussion : ses fenêtres, onglets et boutons deviennent transparents et ne prennent plus la souris ; rien
-- n'est caché ni remontré. Cachées (Hide/Show) depuis l'addon, ses fenêtres et leur zone de saisie passaient au nom de
-- FORGEVER (Blizzard_ChatFrameBase/Shared/ChatFrameEditBox.lua : OnShow change le canal, OnHide la dernière zone active) :
-- une commande tapée ensuite (/cast, /use…) pouvait être bloquée par le jeu. Seul ce qui était visible est touché, et
-- chaque morceau retrouve son état (sauf si le jeu l'a changé entre-temps).
local hidden, saved, byTimer, hideButton, hideTimer, hideHook = false, { alpha = {}, mouse = {} }, false, nil, nil, false
local function chatParts()
  local out, seen = {}, {}
  local function add(f)
    if type(f) ~= "table" or not f.SetAlpha or seen[f] then return end
    seen[f] = true
    -- (un morceau posé dans une fenêtre déjà prise devient transparent avec elle)
    local parent = f.GetParent and f:GetParent()
    if not seen[parent] then out[#out + 1] = f end
  end
  chatFrames(function(_, i)
    for _, s in ipairs({ "", "Tab", "ButtonFrame", "EditBox" }) do add(rawget(_G, "ChatFrame" .. i .. s)) end
  end)
  for _, n in ipairs({ "GeneralDockManager", "QuickJoinToastButton" }) do add(rawget(_G, n)) end
  return out
end
-- Souris coupée sur un morceau et tout ce qu'il contient (boutons, liens, molette) ; jamais sur un cadre protégé du jeu
local function mouseOff(f, depth)
  if type(f) ~= "table" or depth > 6 or (f.IsProtected and f:IsProtected()) then return end
  if f.IsMouseEnabled and f:IsMouseEnabled() then saved.mouse[#saved.mouse + 1] = { f, "click" }; f:EnableMouse(false) end
  if f.IsMouseWheelEnabled and f:IsMouseWheelEnabled() then saved.mouse[#saved.mouse + 1] = { f, "wheel" }; f:EnableMouseWheel(false) end
  if f.GetChildren then for _, c in ipairs({ f:GetChildren() }) do mouseOff(c, depth + 1) end end
end
local function setHidden(on, timed)
  if on == hidden then return end
  hidden, byTimer = on, on and timed or false
  if on then
    saved = { alpha = {}, mouse = {} }
    for _, f in ipairs(chatParts()) do
      local a = f:IsShown() and f:GetAlpha() or 0
      if a > 0 then
        saved.alpha[#saved.alpha + 1] = { f, a }
        f:SetAlpha(0)
        mouseOff(f, 0)
      end
    end
  else
    for _, s in ipairs(saved.alpha) do if s[1]:GetAlpha() == 0 then s[1]:SetAlpha(s[2]) end end
    for _, s in ipairs(saved.mouse) do
      if s[2] == "click" then s[1]:EnableMouse(true) else s[1]:EnableMouseWheel(true) end
    end
    saved = { alpha = {}, mouse = {} }
  end
  if hideButton then hideButton.icon:SetDesaturated(on) end
end
function ns:ToggleChat() setHidden(not hidden) end
function ns.ChatHidden() return hidden end
-- (une seule minuterie : chaque ligne reçue note seulement l'heure, et l'échéance attend ce qu'il reste)
local lastLine = 0
local function restartTimer(rest)
  if hideTimer then hideTimer:Cancel(); hideTimer = nil end
  local s = ns:ConfortOn("chatAutoHide") and tonumber(ns:Confort("chatAutoHide")) or 0
  if s <= 0 then return end
  if not rest then lastLine = GetTime() end
  hideTimer = C_Timer.NewTimer(rest or s, function()
    hideTimer = nil
    local left = s - (GetTime() - lastLine)
    if left > 0.05 and left <= s then restartTimer(left) return end
    local eb = ns.ActiveChat()
    local over = ChatFrame1 and ChatFrame1.IsMouseOver and ChatFrame1:IsMouseOver()
    if (eb and eb.HasFocus and eb:HasFocus()) or over then restartTimer() else setHidden(true, true) end
  end)
end
local function chatActivity()
  if not ns:ConfortOn("chatAutoHide") then return end
  if byTimer then setHidden(false) end
  lastLine = GetTime()
  if not hideTimer then restartTimer() end
end
local function hookChat()
  if hideHook then return end
  hideHook = true
  -- (pas le journal de combat, la fenêtre 2 : ses lignes tombent sans cesse et rouvriraient la discussion)
  chatFrames(function(cf, i) if i ~= 2 and cf.AddMessage then hooksecurefunc(cf, "AddMessage", chatActivity) end end)
  onChatOpened(function() if hidden then setHidden(false) end; chatActivity() end)
end
ns.ConfortWhen("chatHide", function(on)
  if on and not hideButton then
    local b = CreateFrame("Button", "FORGEVERChatButton", UIParent)
    b:SetSize(22, 22)
    local menu = rawget(_G, "ChatFrameMenuButton")
    if type(menu) == "table" then b:SetPoint("BOTTOM", menu, "TOP", 0, 4) else b:SetPoint("TOPRIGHT", ChatFrame1 or UIParent, "TOPLEFT", -6, 0) end
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints(); b.icon:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-Chat-Up")
    b:SetScript("OnClick", function() ns:ToggleChat() end)
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      ns.TrAdd(GameTooltip, hidden and "Montrer la discussion" or "Cacher la discussion", 1, 1, 1)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    hideButton = b
  end
  if on then hookChat() end
  if hideButton then hideButton:SetShown(on) end
  if not on and hidden and not byTimer then setHidden(false) end
end)
ns.ConfortWhen("chatAutoHide", function(on, v)
  if on and (tonumber(v) or 0) > 0 then hookChat(); restartTimer()
  else
    if hideTimer then hideTimer:Cancel(); hideTimer = nil end
    if hidden and byTimer then setHidden(false) end
  end
end)

-- Taille du texte de la discussion : réglage retiré le 20/12/2026 (le jeu le fait, clic droit sur l'onglet › Taille de la
-- police). La taille choisie avant reste, le jeu la garde ; la note des tailles d'origine n'a plus d'usage.
ns.ConfortAtStart(function() local c = ns.ConfortChar(); if c then c.chatFont = nil end end)

---------------------------------------------------------------------------
-- Caméra, messages d'erreur, usure
---------------------------------------------------------------------------
ns.ConfortWhen("cameraZoom", function(on)
  local c, name = ns.db, "cameraDistanceMaxZoomFactor"
  if on then
    if not c.cameraOld then c.cameraOld = ns.ConfortGetCVar(name) end
    ns.ConfortSetCVar(name, "4")
    -- Valeur trop haute pour ce client : celle d'avant est restée, on prend le maximum classique
    if tonumber(ns.ConfortGetCVar(name) or 0) ~= 4 then ns.ConfortSetCVar(name, "2.6") end
  elseif c.cameraOld then
    ns.ConfortSetCVar(name, c.cameraOld); c.cameraOld = nil
  end
end)

local KEEP = { "ERR_INV_FULL", "ERR_BAG_FULL", "ERR_LOOT_NO_SPACE", "ERR_QUEST_LOG_FULL", "ERR_ITEM_MAX_COUNT", "ERR_NOT_ENOUGH_MONEY" }
local keep, errHook, errOn = nil, false, false
ns.ConfortWhen("hideErrors", function(on)
  local f = UIErrorsFrame
  if not (type(f) == "table" and f.UnregisterEvent) then return end
  errOn = on
  if on then
    f:UnregisterEvent("UI_ERROR_MESSAGE")
    -- Le jeu ou un autre addon peut réécouter l'événement : retiré de nouveau tant que l'option est active
    if not errHook then
      errHook = true
      hooksecurefunc(f, "RegisterEvent", function(self, e) if errOn and e == "UI_ERROR_MESSAGE" then self:UnregisterEvent(e) end end)
    end
  else f:RegisterEvent("UI_ERROR_MESSAGE") end
end)
ns.ConfortEvent("hideErrors", "UI_ERROR_MESSAGE", function(_, a, b)
  local m = str(a) or str(b)
  if not keep then
    keep = {}
    for _, k in ipairs(KEEP) do local v = rawget(_G, k); if str(v) then keep[v] = true end end
  end
  if m and keep[m] and UIErrorsFrame then UIErrorsFrame:AddMessage(m, 1, 0.1, 0.1) end
end)

-- Pièces déjà signalées (par lien) : une pièce retirée puis remise (canne à pêche, ensembles) ne relance pas
-- l'alerte ; elle sort de la liste une fois réparée
local warned = {}
local function durability()
  if not GetInventoryItemDurability then return end
  local limit = (tonumber(ns:Confort("durabilityPct")) or 20) / 100
  local low, fresh = 1, false
  for slot = 1, 19 do
    local cur, max = GetInventoryItemDurability(slot)
    if num(cur) and num(max) and max > 0 then
      local r = cur / max
      low = math.min(low, r)
      local link = GetInventoryItemLink and GetInventoryItemLink("player", slot) or slot
      if r <= limit then
        if not warned[link] then fresh = true end
        warned[link] = true
      elseif r > limit + 0.05 then warned[link] = nil end
    end
  end
  if fresh then
    local t = low <= 0 and "Une pièce de ton équipement est cassée : va la réparer." or
      "Ton équipement est usé (durabilité la plus basse : " .. math.floor(low * 100 + 0.5) .. " %)."
    if UIErrorsFrame and UIErrorsFrame.AddMessage then UIErrorsFrame:AddMessage(ns.Tr(t), 1, 0.35, 0.3) end
    if PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then pcall(PlaySound, SOUNDKIT.RAID_WARNING) end
  end
end
ns.ConfortWhen("durability", function(on) warned = {}; if on then C_Timer.After(3, durability) end end)
ns.ConfortEvent("durability", "UPDATE_INVENTORY_DURABILITY", durability)
