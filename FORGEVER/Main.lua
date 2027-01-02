local ADDON, ns = ...

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")

-- Chaque événement n'invalide que ce qu'il change ; les mises à jour visibles sont regroupées (une par 0,2 s).
local EVENTS = {
  PLAYER_EQUIPMENT_CHANGED = "equip", UNIT_INVENTORY_CHANGED = "equip",
  BAG_UPDATE_DELAYED = "bags",
  PLAYER_LEVEL_UP = "level",
  PLAYER_TALENT_UPDATE = "profil", ACTIVE_TALENT_GROUP_CHANGED = "profil", PLAYER_SPECIALIZATION_CHANGED = "profil",
  CHARACTER_POINTS_CHANGED = "profil",
  -- Forever : talents sur l'arbre « Traits » du client moderne
  TRAIT_CONFIG_UPDATED = "profil", TRAIT_NODE_CHANGED = "profil", TRAIT_TREE_CURRENCY_INFO_UPDATED = "profil",
  PLAYER_REGEN_ENABLED = "combat",
  QUEST_COMPLETE = "quest", QUEST_ITEM_UPDATE = "quest",
  GET_ITEM_INFO_RECEIVED = "iteminfo",
  BANKFRAME_OPENED = "bank", PLAYERBANKSLOTS_CHANGED = "bank",
  ZONE_CHANGED_NEW_AREA = "zone", PLAYER_ENTERING_WORLD = "zone",
  QUEST_DETAIL = "questoffer",
  QUEST_TURNED_IN = "questdone", QUEST_ACCEPTED = "questdone",
}

-- Marchand : réparation et objets gris (réglages « Réparer » et « Vendre les objets gris »)
-- Pas assez d'or : un mot à l'écran, une fois par visite au marchand (OneForAll prévient de même)
local function RepairOwn(cost)
  if GetMoney() < cost then
    ns.NoticeAuto("repairSay", ns.Tr("Pas assez d'or pour réparer : ") .. ns.MoneyText(cost))
    return
  end
  RepairAllItems()
  ns.NoticeAuto("repairSay", "Réparation : " .. ns.MoneyText(cost))
end

local merchantOpen, selling = false, false
local function CanSell() return merchantOpen and not (InCombatLockdown and InCombatLockdown()) end

local function VendorValue(info)
  local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local ok, _, _, _, _, _, _, _, _, _, _, price = pcall(GetInfo, info.hyperlink or info.itemID)
  return ok and ns.isNum(price) and price or 0
end

-- Objets gris : vendus par petits groupes, jamais en combat ni une fois le marchand fermé. Chaque case est relue juste
-- avant la vente (l'objet a pu bouger) et seuls les objets vraiment partis sont annoncés.
local SELL_BATCH = 8
local keptSaid = {} -- objets de la liste « À vendre » gardés pour une quête : dit une fois
local function SellJunk()
  if selling or not (ns:Opt("sellJunk") and C_Container and CanSell()) then return end
  if IsShiftKeyDown and IsShiftKeyDown() then return end -- Maj maintenu : rien n'est vendu cette fois
  -- Un objet dont une quête a besoin, ou d'un de tes ensembles, n'est jamais vendu, même dans la liste « À vendre »
  -- (Commun.lua)
  local function junk(info)
    local mine = ns.ConfortIsJunk and ns.ConfortIsJunk(info.itemID) or false
    if not (info.quality == 0 or mine) then return false end
    local kept = ns.KeptItem(info.itemID)
    if kept and kept ~= "garder" and mine and not keptSaid[info.itemID] then
      keptSaid[info.itemID] = true
      ns.NoticeAuto("sellSay", (info.hyperlink or "Objet") .. (kept == "quest" and " : pas vendu, une de tes quêtes en a besoin." or " : pas vendu, il fait partie d'un de tes ensembles."))
    end
    return not kept
  end
  local queue = {}
  for bag = 0, (NUM_BAG_SLOTS or 4) do
    for s = 1, C_Container.GetContainerNumSlots(bag) or 0 do
      local info = C_Container.GetContainerItemInfo(bag, s)
      if info and junk(info) and not info.hasNoValue and not info.isLocked then
        local price = VendorValue(info)
        if price > 0 then queue[#queue + 1] = { bag = bag, slot = s, id = info.itemID, value = price * (info.stackCount or 1) } end
      end
    end
  end
  if #queue == 0 then return end
  selling = true
  -- Une erreur en route ne doit pas bloquer les ventes suivantes
  local function safe(fn) return function() if not pcall(fn) then selling = false end end end
  local finish = safe(function()
    selling = false
    local total, n = 0, 0
    for _, q in ipairs(queue) do
      local info = q.tried and C_Container.GetContainerItemInfo(q.bag, q.slot)
      if q.tried and not (info and info.itemID == q.id) then total, n = total + q.value, n + 1 end
    end
    if n > 0 then ns.NoticeAuto("sellSay", ns.N(n, "objet gris vendu", "objets gris vendus") .. " : " .. ns.MoneyText(total)) end
  end)
  local i, step = 1, nil
  step = safe(function()
    for _ = 1, SELL_BATCH do
      local q = queue[i]
      if not q or not CanSell() then i = #queue + 1; break end
      i = i + 1
      local info = C_Container.GetContainerItemInfo(q.bag, q.slot)
      if info and info.itemID == q.id and junk(info) and not info.isLocked then
        q.tried = true
        C_Container.UseContainerItem(q.bag, q.slot)
      end
    end
    if i <= #queue then C_Timer.After(0.3, step) else C_Timer.After(0.5, finish) end
  end)
  step()
end

local function OnMerchant()
  -- Maj maintenu en ouvrant le marchand : ni réparation ni vente cette fois (comme pour les objets gris)
  if ns:Opt("autoRepair") and not (IsShiftKeyDown and IsShiftKeyDown()) and CanMerchantRepair and CanMerchantRepair() and GetRepairAllCost then
    local cost, can = GetRepairAllCost()
    if can and cost and cost > 0 then
      -- Fonds de la guilde d'abord, quand le rang le permet. Plafond négatif : retrait illimité (maître de guilde).
      -- L'or de la banque n'est pas connu tant qu'elle n'a pas été ouverte : on essaie, puis on vérifie avant d'annoncer.
      local limit = CanGuildBankRepair and CanGuildBankRepair() and GetGuildBankWithdrawMoney and GetGuildBankWithdrawMoney()
      if ns.isNum(limit) and (limit < 0 or limit >= cost) then
        RepairAllItems(true)
        C_Timer.After(1, function()
          if not (merchantOpen and CanMerchantRepair()) then return end
          local rest, still = GetRepairAllCost()
          if still and rest and rest > 0 then RepairOwn(rest) -- la guilde n'a pas pu payer
          else ns.NoticeAuto("repairSay", "Réparation payée par la guilde : " .. ns.MoneyText(cost)) end
        end)
      else
        RepairOwn(cost)
      end
    end
  end
  SellJunk()
end

-- Progression du jour et fiche de guilde : elles comparent ton équipement à tous les objets du jeu (plusieurs dizaines
-- de ms). Faites une fois, 3 s après le dernier changement, jamais en combat (changement d'arme) ni avant que le
-- classement soit prêt à la connexion (ns:WarmRanks).
local recordDue, recordSeq, ranksReady = nil, 0, false -- recordDue : délai de l'envoi à la guilde (nil = rien à faire)
function ns:RecordSoon(sendDelay)
  recordDue = math.min(recordDue or 60, sendDelay or 30)
  recordSeq = recordSeq + 1
  local seq = recordSeq
  C_Timer.After(3, function()
    if seq ~= recordSeq or not recordDue or not ranksReady then return end
    if InCombatLockdown and InCombatLockdown() then return end -- repris à la fin du combat (Flush)
    ns:WarmCompare(function()
      -- (changé une fois de plus, ou combat commencé, pendant la préparation : repris par le prochain passage)
      if seq ~= recordSeq or not recordDue or (InCombatLockdown and InCombatLockdown()) then return end
      local delay = recordDue
      recordDue = nil
      ns:RecordProgress()
      -- (la fiche compare encore tout l'équipement quand ta spé principale n'est pas celle que tu joues : image suivante)
      C_Timer.After(0, function()
        if ns.GuildKey() then ns:UpdateMyRecord(); ns:GuildBroadcastMe(delay) end
        -- Pages qui lisent l'historique (sans effet si elles ne sont pas affichées)
        ns:RefreshHub("home"); ns:RefreshHub("chars")
      end)
    end)
  end)
end

local rereadId = 0 -- relecture différée de l'équipement : seule la dernière demandée compte
local dirty, pending = {}, false
local homeSeq = 0 -- accueil à refaire après un changement d'équipement : seul le dernier compte
local function Flush()
  pending = false
  local d = dirty
  dirty = {}
  -- Guerrier Fureur sans choix manuel : arme à deux mains ↔ deux armes change la spé suivie
  if d.equip and ns.WeaponStyleChanged and ns:WeaponStyleChanged() then d.profil = true end
  if d.level then ns:InvalidateCaches("level") end
  if d.level then pcall(ns.TrainerLevelUp, ns) end
  if d.profil then ns:InvalidateCaches("profil"); pcall(ns.SpecVariantHint, ns) end
  if d.equip then ns:InvalidateCaches("equip") end
  if d.bags then ns:InvalidateCaches("bags") end
  -- Les conversions de score se mesurent hors combat : ce qui a été calculé en combat (toucher, scores) est refait
  if d.combat and ns._combatScored then ns._combatScored = nil; ns:InvalidateCaches("equip") end
  if d.bags or d.combat then ns:CheckNewLoot() end
  if d.bags or d.equip or d.level or d.profil then ns:ScheduleBagArrows() end
  if d.equip or d.level then
    ns:UpdateCharacterSheet()
    -- Les infos d'un objet qu'on vient d'équiper arrivent parfois après : on refait la fiche un peu plus tard
    rereadId = rereadId + 1
    local id = rereadId
    local function again()
      if id ~= rereadId then return end -- une autre pièce a changé depuis : sa propre relecture suivra
      ns:InvalidateCaches("equip"); ns:UpdateCharacterSheet()
    end
    C_Timer.After(1.5, again)
    C_Timer.After(5, again)
  elseif d.profil then ns:UpdateCharacterSheet() end -- (étoiles et enchantements de l'autre spé)
  if d.quest then ns:CheckQuestRewards() end
  if d.questoffer then ns:CheckQuestOffer() end
  -- Quête acceptée ou rendue : progression des harmonisations (le jeu marque la quête terminée juste après)
  if d.questdone then C_Timer.After(1, function() ns:AttuneChanged() end) end
  if d.bags then ns:AttuneItems() end
  -- (plus de résumé du donjon dans la discussion en y entrant, demandé le 10/12/2026 : la fenêtre du donjon le montre)
  if d.equip or d.level or d.profil then ns:RecordSoon(30)
  elseif d.combat and recordDue then ns:RecordSoon(recordDue) end
  if d.equip or d.bags or d.level or d.profil or d.iteminfo then ns:RefreshGuide() end
  -- Banque ouverte : un objet sorti d'un sac de banque ne déclenche que BAG_UPDATE_DELAYED
  if (d.bank or d.bags) and BankFrame and BankFrame:IsShown() then ns:ScanBank() end
  local changed = d.equip or d.level or d.profil or d.bank or d.zone
  if changed or d.bags then
    ns:RefreshUI()
    -- Page reconstruite tout de suite après une action du joueur ; butin ramassé ou combat : regroupé, et après le combat
    if d.equip and ns.HubPage and ns.HubPage() == "home" and not (InCombatLockdown and InCombatLockdown()) then
      -- (l'accueil compare ta pièce à tout le jeu : préparé quelques objets par image, puis refait d'un coup, sans à-coup)
      homeSeq = homeSeq + 1
      local seq = homeSeq
      ns:WarmCompare(function()
        if seq ~= homeSeq then return end
        pcall(ns.BestInGame, ns, 1)
        C_Timer.After(0, function() if seq == homeSeq then ns:RefreshHub("home") end end)
      end)
    elseif changed and not (InCombatLockdown and InCombatLockdown()) then ns:RefreshHub()
    elseif changed or not ns.PageIgnoresBags() then
      ns:RefreshHubSoon()
      if d.iteminfo and ns.RefreshHubItems then ns:RefreshHubItems() end
    end
  elseif d.iteminfo then
    -- Noms d'objets chargés : lignes affichées remplies à nouveau, sans recalculer la page
    ns:RefreshUI()
    if ns.RefreshHubItems then ns:RefreshHubItems() end
  end
end

-- Action d'un autre addon refusée par le jeu : trente au plus, la plus ancienne cède sa place
function ns.NoteBlockedOther(addon, action)
  local db = ns.db
  if not db then return end
  if type(db.blockedOthers) ~= "table" then db.blockedOthers = {} end
  local list = db.blockedOthers
  local k = (ns.isStr(addon) and addon or "?") .. " · " .. (ns.isStr(action) and action or "?")
  local b = list[k]
  if type(b) ~= "table" then
    local n, oldK, oldT = 0, nil, math.huge
    for key, e in pairs(list) do
      n = n + 1
      local t = type(e) == "table" and tonumber(e.t) or 0
      if t < oldT then oldK, oldT = key, t end
    end
    if n >= 30 then list[oldK] = nil end
    b = { n = 0 }; list[k] = b
  end
  b.n, b.t = (tonumber(b.n) or 0) + 1, time()
  local ok, place, kind = pcall(GetInstanceInfo or function() end)
  b.kind = ok and ns.isStr(kind) and kind or nil -- (« pvp » : champ de bataille)
  b.place = ok and ns.isStr(place) and place or nil
end

-- Sauvegarde allégée à chaque connexion : rien de ce qui est encore lu n'est retiré
--  · erreurs notées il y a plus de 30 jours (et la marque « déjà signalée dans cette session », qui ne doit pas
--    survivre à la session) ; rapports d'erreurs déjà envoyés pour une ancienne version de l'addon
--  · actions bloquées d'une ancienne version, ou vues il y a plus de 30 jours
--  · sorties de guilde passées depuis plus de 30 jours (la guilde ne renvoie que les sorties à venir)
--  · recettes que plus aucun personnage ne connaît, pas relues depuis 30 jours (rouvrir le métier les recrée)
function ns:PruneSavedData()
  local db = self.db
  if not db then return end
  local old = time() - 30 * 86400
  if type(db.errLog) == "table" then
    for k, e in pairs(db.errLog) do
      if type(e) ~= "table" or (tonumber(e.t) or 0) < old then db.errLog[k] = nil else e._sentSession = nil end
    end
  end
  if type(db.errSent) == "table" and ns.WFOVersion then
    local v = ns.WFOVersion()
    if v ~= "?" then for k, sv in pairs(db.errSent) do if sv ~= v then db.errSent[k] = nil end end end
  end
  if type(db.blockedOurs) == "table" then
    local v = ns.WFOVersion()
    for k, b in pairs(db.blockedOurs) do
      if type(b) ~= "table" or (tonumber(b.t) or 0) < old or (v ~= "?" and b.v ~= v) then db.blockedOurs[k] = nil end
    end
  end
  if type(db.blockedOthers) == "table" then
    for k, b in pairs(db.blockedOthers) do
      if type(b) ~= "table" or (tonumber(b.t) or 0) < old then db.blockedOthers[k] = nil end
    end
  end
  for k, r in pairs(type(db.crafts) == "table" and db.crafts or {}) do
    if type(r) ~= "table" or (not ns.CraftKnown(r) and (tonumber(r.t) or 0) < old) then db.crafts[k] = nil end
  end
  for _, g in pairs(type(db.guild) == "table" and db.guild or {}) do
    if type(g) == "table" and type(g.events) == "table" then
      for id, e in pairs(g.events) do
        if type(e) ~= "table" or (tonumber(e.date) or 0) < old then g.events[id] = nil end
      end
    end
  end
end

-- Signature de l'équipement porté (les 19 liens) : ce qui change quand une pièce ou un enchantement change
local lastEquipSig
local equipParts = {}
local function equipSignature()
  for slot = 1, 19 do
    local ok, link = pcall(GetInventoryItemLink, "player", slot)
    equipParts[slot] = (ok and ns.isStr(link)) and link or ""
  end
  return table.concat(equipParts, "\31")
end
ns._EquipSignature = equipSignature

local function Mark(what)
  dirty[what] = true
  if not pending then
    pending = true
    C_Timer.After(0.2, Flush)
  end
end

f:SetScript("OnEvent", function(self, event, arg1, ...)
  if event == "ADDON_LOADED" and arg1 == ADDON then
    -- Première connexion sous le nom FORGEVER : reprise de la sauvegarde de l'ancien dossier (Core.lua)
    ns:LoadOldSave()
    ns:InitDB()
    -- Profil de réglages choisi pour ce personnage : en place avant que rien ne les lise (ConfortRaccourcis.lua)
    if ns.ApplyCharProfile then pcall(ns.ApplyCharProfile, ns) end
    -- Langue, puis les parties du choix d'utilisation (Mon personnage, Guilde) : avant tout affichage
    ns:ApplyLanguage()
    ns:RunModules()
  elseif event == "PLAYER_LOGIN" then
    if not ns.db then ns:InitDB() end
    if not ns.SessionUsageMode() then ns:ApplyLanguage(); ns:RunModules() end
    pcall(ns.AutoModules, ns) -- (module d'une seule classe décoché chez les autres : le nom du personnage est connu ici)
    ns:RefreshCharKey()
    -- Chacun à part (25/12/2026) : une erreur dans l'un, par exemple un réglage abîmé, n'empêche plus les suivants de démarrer
    for _, init in ipairs({ "InitTooltip", "InitOptions", "InitMinimap", "InitGuide" }) do
      local okI, errI = pcall(ns[init], ns)
      if not okI and geterrorhandler then geterrorhandler()(errI) end
    end
    for e in pairs(EVENTS) do
      -- Équipement des autres joueurs du groupe ou du raid : jamais transmis à l'addon (moins d'appels en raid)
      if not (e == "UNIT_INVENTORY_CHANGED" and self.RegisterUnitEvent and pcall(self.RegisterUnitEvent, self, e, "player")) then
        pcall(self.RegisterEvent, self, e)
      end
    end
    pcall(self.RegisterEvent, self, "START_LOOT_ROLL")
    -- Contrôle de l'API du jeu, en silence (résultat dans la sauvegarde ; /wfo verif l'affiche)
    C_Timer.After(20, function() pcall(ns.CheckGameAPI, ns, true) end)
    -- Anciens dossiers Mon personnage / Guilde / English (avant 3.9.4) : désactivés, une indication
    pcall(ns.RetireOldFolders, ns)
    ns.db.langHint = nil -- (ancienne indication « coche le module English », retirée en 3.9.4)
    -- Ancien dossier English encore coché : chargé après l'addon, il a recréé ses textes ; la langue est déjà choisie
    WFO_LOCALE = nil
    for _, ev in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "MERCHANT_SHOW", "MERCHANT_CLOSED", "CHAT_MSG_ADDON", "PLAYER_GUILD_UPDATE",
      "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_UPDATE", "CRAFT_SHOW", "CRAFT_UPDATE", "GUILD_TRADESKILL_UPDATE", "GUILD_RECIPE_KNOWN_BY_MEMBERS" }) do pcall(self.RegisterEvent, self, ev) end
    -- Repères : sacs à l'ouverture, fiche du personnage à l'affichage
    if CharacterFrame then CharacterFrame:HookScript("OnShow", function() ns:UpdateCharacterSheet() end) end
    if ContainerFrameUtil_EnumerateContainerFrames then
      pcall(function()
        for _, frame in ContainerFrameUtil_EnumerateContainerFrames() do
          frame:HookScript("OnShow", function() ns:ScheduleBagArrows() end)
        end
      end)
    end
    for i = 1, (NUM_CONTAINER_FRAMES or 13) do
      local cf = _G["ContainerFrame" .. i]
      if cf then cf:HookScript("OnShow", function() ns:ScheduleBagArrows() end) end
    end
    if ContainerFrameCombinedBags then
      ContainerFrameCombinedBags:HookScript("OnShow", function() ns:ScheduleBagArrows() end)
    end
    -- (Mon personnage seulement : voir plus bas)
    -- Mon personnage seulement : pas d'espace guilde (ni échanges avec la guilde)
    if ns:UsageMode() ~= "gear" then pcall(ns.GuildInit, ns) end
    ns.db.usageV2 = nil -- (ancien report du choix d'utilisation sur les dossiers, retiré en 3.9.4)
    -- Anciens relevés de mise au point (retirés en 3.9.1) : effacés de la sauvegarde
    -- (armoryView : vue armurerie large, retirée en 3.9.3)
    for _, k in ipairs({ "uiAudit", "uiAuditErr", "uiAuditRun", "pvpDiag", "guildTradeDiag", "talentDiag", "petDiag", "hitDiag", "armoryView" }) do ns.db[k] = nil end
    if ns.db.opts then ns.db.opts.devShots, ns.db.opts.ahAutoScan = nil, nil end
    ns.db.bgChat = nil -- (relevé du chat fermé en match, retiré avec les messages d'un clic, 22/12/2026)
    -- (les objets écartés du 24/12/2026 étaient rangés sous le nom de cet ancien relevé : déplacés avant de l'effacer)
    if type(ns.db.blocked) == "table" then
      for k, t in pairs(ns.db.blocked) do
        local ok = type(k) == "string" and type(t) == "table" and next(t) ~= nil
        if ok then for id, v in pairs(t) do if not (ns.isNum(id) and v == true) then ok = false end end end
        if ok then
          ns.db.itemsOff = type(ns.db.itemsOff) == "table" and ns.db.itemsOff or {}
          if type(ns.db.itemsOff[k]) ~= "table" then ns.db.itemsOff[k] = t end
        end
      end
    end
    ns.db.blocked = nil -- (ancien relevé de toutes les actions bloquées, de tous les addons)
    pcall(ns.PruneSavedData, ns)
    -- Erreurs notées avant que la guilde soit prête : rapport au développeur une minute après la connexion
    C_Timer.After(60, function() pcall(ns.ReportPendingErrors, ns) end)
    -- Premier lancement : fenêtre de bienvenue, une carte par fonction (Fonctions.lua)
    C_Timer.After(6, function() pcall(ns.AskUsageMode, ns) end)
    -- Première connexion après une mise à jour : les nouveautés (décidé avant que la bienvenue note un choix)
    pcall(ns.CheckUpdateNotes, ns)
    pcall(ns.InitNpcNames, ns)
    pcall(ns.InitBags, ns)
    pcall(ns.InitGuildBank, ns)
    pcall(ns.InitProfessions, ns)
    pcall(ns.InitPet, ns)
    pcall(ns.InitMana, ns)
    C_Timer.After(2, function()
      ns:CheckNewLoot() -- état initial des sacs (pas d'alerte au chargement)
      -- Classement de tous les objets préparé image par image, puis progression du jour
      ns:WarmRanks(function() ns:WarmCompare(function()
        ranksReady = true
        ns:RecordProgress()
        if recordDue then ns:RecordSoon(recordDue) end
      end) end)
    end)
    -- (talents lus : ils arrivent parfois quelques secondes après la connexion)
    if ns:UsageMode() ~= "guild" then C_Timer.After(4, function() pcall(ns.SpecVariantHint, ns) end) end
  elseif event == "AUCTION_HOUSE_SHOW" then
    C_Timer.After(0.1, function() ns:AttachAHButton(); ns:RefreshHub("ah") end)
  elseif event == "AUCTION_HOUSE_CLOSED" then
    C_Timer.After(0.1, function() ns:RefreshHub("ah") end)
  elseif event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
    -- Action réservée au joueur tentée par un addon. Seules les nôtres (base ou modules) nous concernent :
    -- celles des autres addons ne sont ni affichées ni envoyées (le jeu les signale déjà lui-même).
    local arg2 = ...
    -- (modules compris : FORGEVER_JcJ, FORGEVER_Guilde… n'étaient pas reconnus, 23/12/2026)
    local mine = arg1 == ADDON or (type(arg1) == "string" and (arg1:find("^FORGEVER_") ~= nil or arg1:find("^WowForeverOptimizer") ~= nil))
    -- (01/01/2027, « message d'erreur début de bg » : celui du jeu ne nomme personne. Le nom est gardé, en silence, dans la
    -- sauvegarde seulement : quel addon, quelle action, quand et où.)
    if ns.db and not mine then pcall(ns.NoteBlockedOther, arg1, arg2) end
    if ns.db and mine then
      ns.db.blockedOurs = ns.db.blockedOurs or {}
      local k = arg1:gsub("^WowForeverOptimizer_?", ""):gsub("^FORGEVER_", "") .. (arg1 == ADDON and "" or " · ") .. tostring(arg2)
      if arg1 == ADDON then k = tostring(arg2) end
      -- Comptée par version de l'addon : après une mise à jour, une action encore bloquée est signalée à nouveau
      local v, b = ns.WFOVersion(), ns.db.blockedOurs[k]
      if type(b) ~= "table" or b.v ~= v then b = { n = 0, v = v }; ns.db.blockedOurs[k] = b end
      b.n, b.t = b.n + 1, time()
      -- (valeurs du jeu touchées par un addon à cet instant : la cause, dans le rapport envoyé au développeur)
      local okT, taint = pcall(ns.TaintSuspects or function() return "" end)
      if okT and type(taint) == "string" and taint ~= "" then b.taint = taint:sub(1, 400) end
      if b.n == 1 then
        ns.NoticeAuto("blockedSay", "|cffff8000Action bloquée par le jeu|r (" .. k .. ") : un rapport est envoyé au développeur, rien à faire de ton côté.")
      end
      if ns.ReportError then pcall(ns.ReportError, ns, "B", k, "Action bloquée : " .. k, b.taint and ("touché : " .. b.taint) or "") end
    end
  elseif event == "CHAT_MSG_ADDON" then
    -- Message d'un autre joueur : jamais d'erreur Lua, même malformé
    if ns.db then pcall(ns.OnGuildMessage, ns, arg1, ...) end
  elseif event == "PLAYER_GUILD_UPDATE" then
    if ns.db and ns.GuildKey() then ns:RecordSoon(5) end
  elseif event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_LIST_UPDATE" or event == "TRADE_SKILL_UPDATE" or event == "CRAFT_SHOW" or event == "CRAFT_UPDATE" then
    -- (sur ce client, la liste des recettes arrive souvent juste après l'ouverture : relue à chaque mise à jour)
    if ns.db and not ns._recipeScanPending then
      ns._recipeScanPending = true
      C_Timer.After(1, function() ns._recipeScanPending = nil; pcall(ns.ScanRecipes, ns) end)
    end
  elseif event == "GUILD_RECIPE_KNOWN_BY_MEMBERS" then
    pcall(ns.OnGuildRecipeMembers, ns)
  elseif event == "GUILD_TRADESKILL_UPDATE" then
    if ns.db and ns.GuildKey() then C_Timer.After(0.5, function() pcall(ns.ReadGuildTradeSkills, ns) end) end
  elseif event == "MERCHANT_SHOW" then
    -- Prix à l'unité des objets vendus contre de l'or (coûts de fabrication, comparaison avec l'HV)
    C_Timer.After(0.5, function() pcall(ns.ScanMerchant, ns) end)
    merchantOpen = true
    if ns.db then pcall(OnMerchant) end
  elseif event == "MERCHANT_CLOSED" then
    merchantOpen = false
  elseif event == "START_LOOT_ROLL" then
    if ns.db then pcall(ns.AdviseRoll, ns, arg1) end
  elseif ns.db then
    local what = EVENTS[event]
    if event == "PLAYER_REGEN_ENABLED" and merchantOpen then pcall(SellJunk) end
    if event == "UNIT_INVENTORY_CHANGED" and arg1 ~= "player" then return end
    -- Le jeu envoie aussi UNIT_INVENTORY_CHANGED quand un objet entre dans un sac ou qu'une pile change : on ne
    -- recalcule l'équipement que si une pièce portée a vraiment changé (objet, enchantement, nom chargé)
    if what == "equip" then
      local sig = equipSignature()
      if event == "UNIT_INVENTORY_CHANGED" and sig == lastEquipSig then return end
      lastEquipSig = sig
    end
    -- Objet inconnu du jeu (réponse « échec ») : rien à remplir, et pas de nouvelle demande en boucle
    if what == "iteminfo" and select(1, ...) == false then return end
    -- (demandé par la recherche des bonnes affaires, des milliers à la suite : la page est remplie une fois à la fin)
    if what == "iteminfo" and ns._ahLoading and ns._ahLoading[arg1] then return end
    -- Noms d'objets chargés : utiles seulement si une fenêtre qui les affiche est ouverte
    if what == "iteminfo" and not ((ns.IsMainShown and ns:IsMainShown()) or (ns.IsHubShown and ns:IsHubShown())
      or (ns.IsGuideShown and ns:IsGuideShown())) then return end
    if what then Mark(what) end
  end
end)

function WFO_OnCompartmentClick()
  ns:ToggleHub()
end

---------------------------------------------------------------------------
-- Commandes
---------------------------------------------------------------------------
local HELP = {
  "|cffffd100/wfo|r : ouvrir / fermer la fenêtre (accueil, équipement, améliorations, hôtel des ventes…)",
  "|cffffd100/wfo hv|r : hôtel des ventes",
  "|cffffd100/wfo souhaits|r : liste de souhaits",
  "|cffffd100/wfo guilde|r : espace guilde (membres, dispos, sorties, métiers, accès)",
  "|cffffd100/wfo sortie MC samedi 21h note|r : créer une sortie (officiers)",
  "|cffffd100/wfo confort|r : les petites aides du jeu, dans Réglages",
  "|cffffd100/wfo crane|r : ajouter ta cible aux monstres à marquer dans cette zone (ou « /wfo crane Nom du monstre »)",
  "|cffffd100/wfo repas|r : la nourriture et les boissons de tes sacs, sous la souris",
  "|cffffd100/wfo farm|r : démarrer ou arrêter le compteur de farm (po gagnées, po par heure)",
  "|cffffd100/wfo peche|r : sortir ta canne, puis la ranger",
  "|cffffd100/wfo desenchanter|r : désenchanter tes sacs, un clic par objet",
  "|cffffd100/wfo metier|r : montrer ou cacher le guide de métier à l'écran",
  "|cffffd100/wfo courses|r : ta liste de courses (fabrications et composants)",
  "|cffffd100/wfo caisses|r, |cffffd100/wfo commissions|r : celles qui te coûtent le moins",
  "|cffffd100/wfo jets|r : les derniers jets de butin de ton groupe, et qui a gagné",
  "|cffffd100/wfo réaux|r : boss qui donnent encore un Réal de Terremine aujourd'hui",
  "|cffffd100/wfo livres|r : les livres de bibliothèque à trouver, et les récompenses · |cffffd100/wfo livres effacer|r : retirer tes marques",
  "|cffffd100/wfo partage|r : proposer tes quêtes à ton groupe (celles du donjon où tu es, sinon toutes)",
  "|cffffd100/wfo où|r : ta zone et tes coordonnées · |cffffd100/rl|r : recharger l'interface",
  "|cffffd100/wfo rangs|r : les sorts de tes barres à un rang dépassé, et où ils sont",
  "|cffffd100/wfo merci|r : les derniers buffs reçus d'autres joueurs",
  "Touches : Options du jeu › Raccourcis › FORGEVER (ouvrir la fenêtre, une page, cacher la discussion)",
  "|cffffd100/wfo analyse|r : lister les améliorations dans tes sacs",
  "|cffffd100/wfo equiper|r : équiper le meilleur set (hors combat)",
  "|cffffd100/wfo profil|r [clé / auto / liste] : choisir la spé",
  "|cffffd100/wfo poids|r : éditer les poids",
  "|cffffd100/wfo import|r STR=1, AGI=0.5, HIT=15 … : importer des poids",
  "|cffffd100/wfo cap|r melee / ranged / spell <n> : changer un plafond de toucher (%)",
  "|cffffd100/wfo cap|r exp / exptank <n> : changer l'objectif d'expertise (%, 0 = aucun)",
  "|cffffd100/wfo stats|r : stats brutes de l'objet survolé (débogage)",
  "|cffffd100/wfo maitre|r : sorts à apprendre chez ton maître de classe (et leur coût)",
  "|cffffd100/wfo harmo|r : harmonisations et clés, chaîne de quêtes étape par étape",
  "|cffffd100/wfo recettes|r : relire tes recettes maintenant et les partager avec la guilde",
  "|cffffd100/wfo lien 13404|r (ou [objet]) : liens Wowhead et JudgeHype à copier",
  "|cffffd100/wfo infobulle|r : activer / couper le score dans les infobulles",
  "|cffffd100/wfo chercher|r : meilleurs objets à aller chercher en jeu, emplacement par emplacement",
  "|cffffd100/wfo bis|r : la liste BiS (page Équipement)",
  "|cffffd100/wfo vendre|r : objets des sacs inutiles pour toutes tes spés",
  "|cffffd100/wfo options|r : options (flèches dans les sacs, fiche perso, quêtes, alertes…)",
  "|cffffd100/wfo zone|r : améliorations à obtenir dans la zone actuelle",
  "|cffffd100/wfo verrou|r <emplacement> : verrouiller / libérer (aussi Alt + clic droit sur la fiche perso)",
  "|cffffd100/wfo pawn|r : exporter les poids au format Pawn (import : /wfo import ( Pawn: v1: … ))",
  "|cffffd100/wfo sauver|r : enregistrer ce que tu portes pour ta spé · |cffffd100/wfo ensemble <spé>|r : remettre l'équipement d'une spé",
  "|cffffd100/wfo minimap|r : afficher / cacher le bouton FORGEVER de la minicarte",
  "|cffffd100/wfo guide|r : guide (progression, donjons, raids, quêtes, réputations, métiers et recettes…)",
  "|cffffd100/wfo donjon|r : améliorations du donjon où tu es, boss par boss",
  "|cffffd100/wfo donjons|r : quêtes et butin de chaque donjon et raid · |cffffd100/wfo avenir|r : objets des prochaines mises à jour",
  "|cffffd100/wfo sacs|r : sacs et banques de tes personnages",
  "|cffffd100/wfo progression|r, |cffffd100/wfo reputation|r : onglets du guide · |cffffd100/wfo metiers|r : recettes à apprendre",
  "|cffffd100/wfo verif|r : vérifier que le jeu fournit toutes les fonctions utilisées par l'addon",
  "|cffffd100/wfo notes|r : les nouveautés de cette version",
  "|cffffd100/wfo erreurs|r : erreurs de l'addon notées · |cffffd100/wfo erreurs effacer|r : les effacer",
  "|cffffd100/wfo assistant|r : réglages guidés, écran par écran · |cffffd100/wfo bug|r : signaler un problème (erreurs à copier) · |cffffd100/wfo memoire|r : mémoire de tes addons · |cffffd100/wfo idee|r : proposer une idée · |cffffd100/wfo discord|r, |cffffd100/wfo page|r : les liens de FORGEVER",
}

-- Aide en anglais (interface en anglais) : commandes anglaises, toutes acceptées aussi en français
local HELP_EN = {
  "|cffffd100/wfo|r: open / close the window (home, equipment, upgrades, auction house…)",
  "|cffffd100/wfo ah|r: Auction House page",
  "|cffffd100/wfo wishlist|r: wishlist",
  "|cffffd100/wfo guild|r: guild space (members, availability, events, professions, access)",
  "|cffffd100/wfo event MC saturday 9pm note|r: create an event (officers)",
  "|cffffd100/wfo comfort|r: small game helpers, in Settings",
  "|cffffd100/wfo skull|r: add your target to the monsters to mark in this zone (or “/wfo skull Monster name”)",
  "|cffffd100/wfo farm|r: start or stop the farm counter (gold earned, gold per hour)",
  "|cffffd100/wfo fishing|r: take out your fishing pole, then put it away",
  "|cffffd100/wfo disenchant|r: disenchant your bags, one click per item",
  "|cffffd100/wfo profession|r: show or hide the profession guide on screen",
  "|cffffd100/wfo shopping|r: your shopping list (crafts and reagents)",
  "|cffffd100/wfo crates|r, |cffffd100/wfo writs|r: the cheapest waylaid crates and craftsman's writs",
  "|cffffd100/wfo rolls|r: your group's latest loot rolls, and who won",
  "|cffffd100/wfo reals|r: bosses that can still give you an Undermine Real today",
  "|cffffd100/wfo books|r: library books still to find, and the rewards · |cffffd100/wfo books clear|r: remove your marks",
  "|cffffd100/wfo share|r: offer your quests to your group (the dungeon's you are in, otherwise all of them)",
  "|cffffd100/wfo scan|r: list the upgrades in your bags",
  "|cffffd100/wfo equip|r: equip the best set (out of combat)",
  "|cffffd100/wfo spec|r [key / auto / list]: choose the spec",
  "|cffffd100/wfo weights|r: edit the weights",
  "|cffffd100/wfo import|r STR=1, AGI=0.5, HIT=15 …: import weights",
  "|cffffd100/wfo cap|r melee / ranged / spell <n>: change a hit cap (%)",
  "|cffffd100/wfo stats|r: raw stats of the hovered item (debugging)",
  "|cffffd100/wfo trainer|r: spells to learn from your class trainer (and their cost)",
  "|cffffd100/wfo attune|r: attunements and keys, quest chain step by step",
  "|cffffd100/wfo recipes|r: read your recipes now and share them with the guild",
  "|cffffd100/wfo link 13404|r (or [item]): Wowhead and JudgeHype links to copy",
  "|cffffd100/wfo tooltip|r: turn the score in tooltips on / off",
  "|cffffd100/wfo find|r: best items to go get in game, slot by slot",
  "|cffffd100/wfo bis|r: the BiS list (Gear page)",
  "|cffffd100/wfo sell|r: bag items useless for all your specs",
  "|cffffd100/wfo options|r: options (bag arrows, character sheet, quests, alerts…)",
  "|cffffd100/wfo zone|r: upgrades to get in the current zone",
  "|cffffd100/wfo lock|r <slot>: lock / unlock (also Alt + right-click on the character sheet)",
  "|cffffd100/wfo pawn|r: export the weights in Pawn format (import: /wfo import ( Pawn: v1: … ))",
  "|cffffd100/wfo save|r: save what you are wearing for your spec · |cffffd100/wfo set <spec>|r: put a spec's gear back on",
  "|cffffd100/wfo minimap|r: show / hide the FORGEVER minimap button",
  "|cffffd100/wfo guide|r: guide (progress, dungeons, raids, quests, reputations, professions and recipes…)",
  "|cffffd100/wfo dungeon|r: upgrades in the dungeon you are in, boss by boss",
  "|cffffd100/wfo dungeons|r: quests and loot of every dungeon and raid · |cffffd100/wfo upcoming|r: items from upcoming updates",
  "|cffffd100/wfo bags|r: bags and banks of your characters",
  "|cffffd100/wfo progress|r, |cffffd100/wfo reputation|r: guide tabs · |cffffd100/wfo professions|r: recipes to learn",
  "|cffffd100/wfo check|r: check that the game provides every function the addon uses",
  "|cffffd100/wfo notes|r: what's new in this version",
  "|cffffd100/wfo choose|r: choose which parts of the addon to load · |cffffd100/wfo errors|r: addon errors (|cffffd100/wfo errors clear|r: clear them)",
  "|cffffd100/wfo wizard|r: guided setup, screen by screen · |cffffd100/wfo bug|r: report a problem (errors to copy) · |cffffd100/wfo memory|r: your addons' memory · |cffffd100/wfo idea|r: suggest an idea · |cffffd100/wfo discord|r, |cffffd100/wfo page|r: FORGEVER links",
}
-- Commandes anglaises → commande interne (les commandes françaises restent valables)
local CMD_EN = {
  wishlist = "souhaits", event = "sortie", comfort = "confort", choose = "choix", setup = "choix", welcome = "choix",
  upcoming = "avenir", future = "avenir", dungeons = "donjons", dungeon = "donjon", professions = "metiers",
  recipes = "recettes", find = "chercher", sell = "vendre", lock = "verrou", unlock = "verrou", save = "sauver",
  progress = "progression", reputations = "reputation", attunements = "harmo", attunement = "harmo", keys = "harmo",
  where = "ou", thanks = "merci", share = "partage", bank = "sacs", errors = "erreurs", wizard = "assistant", report = "rapport", weights = "poids", spec = "profil", profile = "profil",
  equip = "equiper", scan = "analyse", link = "lien", studio = "atelier", trainer = "maitre", tooltip = "infobulle", help = "aide",
  check = "verif",
}

local function HoveredLink()
  if ns._TipLink then return ns._TipLink(GameTooltip) end -- (Tooltip.lua : le plan, pas l'objet qu'il apprend à faire)
  if TooltipUtil and TooltipUtil.GetDisplayedItem then
    local ok, _, l = pcall(TooltipUtil.GetDisplayedItem, GameTooltip)
    if ok and ns.isStr(l) then return l end
  end
  local ok, _, l = pcall(GameTooltip.GetItem, GameTooltip)
  if ok and ns.isStr(l) then return l end
  return nil
end

-- Contrôle de l'API du jeu : chaque fonction et chaque événement du jeu que l'addon utilise existe-t-il dans ce
-- client ? Listes écrites par tools/forever_api/check_api.py (ApiList.lua). Fait en silence à chaque connexion
-- (quiet : sans les cadres 3D, que seul /wfo verif regarde), résultat gardé dans la sauvegarde (WFO_DB.apiCheck)
-- pour la correction ; /wfo verif l'affiche.
local apiFrame

-- Aperçus 3D : fonctions du jeu dont le nom parle de race ou de sexe, sur l'ancien modèle (DressUpModel) et sur le
-- personnage d'une scène (ModelScene, comme la cabine d'essayage). La documentation de Forever n'en a aucune pour
-- le sexe (SetCustomRace n'y est plus), mais elle oublie des fonctions qui existent : le client lui-même le dit.
-- Lecture seule : deux cadres cachés créés une fois, aucun modèle chargé.
local modelProbe
local function modelFunctions()
  if not modelProbe then
    modelProbe = {}
    local okD, dm = pcall(CreateFrame, "DressUpModel")
    if okD and type(dm) == "table" then pcall(dm.Hide, dm); modelProbe.dress = dm end
    local okS, ms = pcall(CreateFrame, "ModelScene")
    if okS and type(ms) == "table" then
      pcall(ms.Hide, ms)
      local okA, actor = pcall(ms.CreateActor, ms)
      if okA and actor then modelProbe.actor = actor end
    end
  end
  local function names(o)
    local mt = o and getmetatable(o)
    local idx = type(mt) == "table" and rawget(mt, "__index")
    if type(idx) ~= "table" then return nil end
    local out = {}
    for k, v in pairs(idx) do
      if type(k) == "string" and type(v) == "function"
        and (k:find("Race") or k:find("Sex") or k:find("Gender") or k:find("Custom")) then out[#out + 1] = k end
    end
    table.sort(out)
    return out
  end
  local res = { dress = names(modelProbe.dress), actor = names(modelProbe.actor) }
  if not res.dress and not res.actor then modelProbe = nil end -- (rien lu : nouvel essai au prochain contrôle)
  return res
end

function ns:CheckGameAPI(quiet)
  local function missing(names)
    local out = {}
    for _, name in ipairs(names or {}) do
      local t, k = name:match("^([%w_]+)%.([%w_]+)$")
      local v
      if t then
        local tbl = _G[t]
        v = type(tbl) == "table" and tbl[k] or nil
      else
        v = _G[name]
      end
      if type(v) ~= "function" then out[#out + 1] = name end
    end
    return out
  end
  -- Un événement inconnu du client refuse l'enregistrement (erreur) : c'est le test
  if not apiFrame then
    apiFrame = CreateFrame("Frame")
    apiFrame:SetScript("OnEvent", function() end) -- (désinscrit aussitôt ; rien à faire d'un événement reçu entre-temps)
  end
  local function missingEvents(names)
    local out = {}
    for _, e in ipairs(names or {}) do
      if not pcall(apiFrame.RegisterEvent, apiFrame, e) then out[#out + 1] = e end
    end
    apiFrame:UnregisterAllEvents()
    return out
  end
  local A = C_AddOns
  local r = {
    t = time(),
    v = (A and A.GetAddOnMetadata and A.GetAddOnMetadata(ADDON, "Version")) or "?",
    n = #(ns.API_USED or {}) + #(ns.API_EVENTS or {}),
    nOld = #(ns.API_FALLBACK or {}) + #(ns.API_EVENTS_FALLBACK or {}),
    miss = missing(ns.API_USED), missEv = missingEvents(ns.API_EVENTS),
    old = missing(ns.API_FALLBACK), oldEv = missingEvents(ns.API_EVENTS_FALLBACK),
  }
  if not quiet then
    local okM, m3d = pcall(modelFunctions)
    r.model3d = okM and m3d or { err = tostring(m3d):sub(1, 120) }
  end
  if self.db then self.db.apiCheck = r end
  return r
end

local function printGameAPI(r)
  local miss = #r.miss + #r.missEv
  if miss == 0 then
    ns.Print(string.format("Contrôle du jeu : %d fonctions et événements de Forever utilisés par l'addon, tous présents.", r.n))
  else
    ns.Print(string.format("|cffff8080Contrôle du jeu : %d / %d fonctions et événements de Forever absents de ce client|r (à signaler sur la page CurseForge de l'addon) :", miss, r.n))
    local names = {}
    for _, n in ipairs(r.miss) do names[#names + 1] = n end
    for _, n in ipairs(r.missEv) do names[#names + 1] = n end
    for i = 1, #names, 6 do ns.Print("|cffff8080" .. table.concat(names, ", ", i, math.min(#names, i + 5)) .. "|r") end
  end
  local old = #r.old + #r.oldEv
  ns.Print(string.format("|cff9d9d9dAnciennes fonctions essayées en secours : %d / %d présentes (leur absence est normale sur Forever).|r",
    r.nOld - old, r.nOld))
  local m = r.model3d
  if m then
    local function list(t) return t == nil and "?" or (#t == 0 and "aucune" or table.concat(t, ", ")) end
    ns.Print("|cff9d9d9dAperçus 3D, fonctions de race ou de sexe du jeu — modèle du personnage : " .. list(m.dress)
      .. " ; personnage de la scène : " .. list(m.actor) .. "." .. (m.err and (" (" .. m.err .. ")") or "") .. "|r")
  end
  -- Mémoire de FORGEVER et de chacun de ses modules chargés
  local okR, mem = pcall(ns.MemoryReport)
  if okR and mem then
    local parts = {}
    for _, x in ipairs(mem) do
      parts[#parts + 1] = ns.Tr(x[1]) .. " " .. (x[2] >= 1024 and string.format("%.1f Mo", x[2] / 1024) or string.format("%d Ko", math.floor(x[2] + 0.5)))
    end
    ns.Print("|cff9d9d9d" .. ns.Tr("Mémoire") .. " : " .. table.concat(parts, " · ") .. "|r")
  end
  -- Images des recettes et de leurs composants
  if ns.CheckRecipeIcons then
    local ok, n, bad = pcall(ns.CheckRecipeIcons, ns)
    if ok then
      ns.Print(#bad == 0 and string.format("|cff9d9d9dImages des recettes et des composants : %d, toutes données par le jeu.|r", n)
        or string.format("|cffff8080Images des recettes et des composants : %d sur %d manquent dans ce client|r : %s", #bad, n, table.concat(bad, ", ", 1, math.min(#bad, 12))))
    end
  end
  -- Carte de la guilde : continents, zones et entrées des donjons que le jeu fournit (membres en donjon placés à l'entrée)
  if ns.GuildMapIndex then
    local ok, idx = pcall(ns.GuildMapIndex, ns)
    if ok and type(idx) == "table" then
      local z = 0
      for _ in pairs(idx.zones or {}) do z = z + 1 end
      ns.Print(string.format("|cff9d9d9dCarte de la guilde : %d continents, %d zones, %d entrées de donjons et de raids.|r",
        #(idx.conts or {}), z, idx.entrances or 0))
    end
  end
end

local ALONE = {}
for w in ("hv ah guilde guild courses liste shopping list jets rolls repas manger food bis rares reaux réaux reals livres books partage donjon raid "
  .. "sacs banque bags talents talent souhaits wish discord page tri objets items place room notes metiers métiers maitre maître trainer "
  .. "reputation réputation rep progression guide avenir zone recettes harmonisations acces accès attune options config"):gmatch("%S+") do ALONE[w] = true end
SLASH_WFOPTIMIZER1 = "/wfo"
SLASH_WFOPTIMIZER2 = "/optimiseur"
SLASH_WFOPTIMIZER3 = "/forgever"
SlashCmdList.WFOPTIMIZER = function(msg)
  msg = strtrim(msg or "")
  local cmd, rest = msg:match("^(%S*)%s*(.-)$")
  cmd = (cmd or ""):lower()
  cmd = CMD_EN[cmd] or cmd

  -- Commande qui n'attend rien, suivie d'autres mots : ce sont des mots à chercher (« /wfo liste bis », « /wfo raid molten
  -- core »). Rien de trouvé : la commande, comme avant.
  -- (la phrase entière, sinon ce qui suit la commande : « raid molten core » est rangé sous « molten core »)
  local function found(q)
    if not (ns.SearchFor and ns.FindAnything) or q == "" then return false end
    local ok, l = pcall(ns.FindAnything, ns, q)
    return ok and type(l) == "table" and #l > 0 and ns:SearchFor(q) and true or false
  end
  local clears = (cmd == "livres" or cmd == "books") and (rest == "effacer" or rest == "clear" or rest == "reset")
  if rest ~= "" and ALONE[cmd] and not clears and (found(msg) or found(rest)) then return end
  if cmd == "" then
    -- (dans un donjon, si l'option est allumée : la fiche de ce donjon, DungeonWindow.lua)
    if not (ns.OpenHereDungeon and ns.OpenHereDungeon()) then ns:ToggleHub() end
  elseif cmd == "hv" or cmd == "ah" then
    ns:ShowHub("ah") -- le scan ne part que sur le bouton « Lire les prix »
  elseif cmd == "guilde" or cmd == "guild" then
    ns:ShowHub("guild")
  elseif cmd == "bienvenue" or cmd == "choix" or cmd == "fonctions" or cmd == "features" then -- (Fonctions.lua)
    ns:ShowWelcome()
  elseif cmd == "sortie" then
    ns:GuildCreateEvent(rest)
  elseif cmd == "confort" then
    ns:ShowSettings("butin")
  elseif cmd == "farm" or cmd == "farming" then -- (aussi le bouton de barre d'action, ConfortFarm.lua)
    ns:FarmToggle()
  elseif cmd == "peche" or cmd == "pêche" or cmd == "fishing" then -- (ConfortPeche.lua)
    ns:FishToggle()
  elseif cmd == "desenchanter" or cmd == "désenchanter" or cmd == "disenchant" or cmd == "de" then -- (ConfortDesenchant.lua)
    ns:DisenchantToggle()
  elseif cmd == "metier" or cmd == "métier" or cmd == "profession" then -- (PlanGuide.lua)
    ns:PlanGuideToggle()
  elseif cmd == "courses" or cmd == "liste" or cmd == "shopping" or cmd == "list" then -- liste de courses (HubMetiers.lua)
    ns:OpenCraftList()
  elseif cmd == "jets" or cmd == "rolls" then -- (ConfortJets.lua)
    ns:ShowRolls()
  elseif cmd == "crane" or cmd == "crâne" or cmd == "skull" then -- (ConfortCrane.lua)
    if ns.SkullCommand then ns.SkullCommand(rest) else ns.Print(ns.FrEn("Cette commande fait partie du module Monstres, qui est coupé (Réglages › Ce que tu utilises).", "This command belongs to the Monsters module, which is off (Settings › What you use).")) end
  elseif cmd == "repas" or cmd == "manger" or cmd == "food" then -- (ConfortRepas.lua)
    ns.FoodMenu()
  elseif cmd == "bis" then -- (31/12/2026 : la page BiS retirée, un seul endroit) Équipement, onglet « Liste BiS »
    ns:ShowHub("bislist")
  elseif cmd == "rares" then -- (module FORGEVER_Rares)
    ns:ShowHub("rares")
  elseif cmd == "reaux" or cmd == "réaux" or cmd == "reals" then
    ns:ShowHub("reals")
  elseif (cmd == "livres" or cmd == "books") and (rest == "effacer" or rest == "clear" or rest == "reset") then
    -- Livres marqués « rapporté » à la main (clic droit sur la page) : toutes les marques de ce personnage retirées
    local c, n = ns.ConfortChar and ns.ConfortChar(), 0
    for _ in pairs(c and c.booksMarked or {}) do n = n + 1 end
    if c then c.booksMarked = nil end
    local h = WFOHubFrame
    if h and h:IsShown() and h.page == "books" then ns:ShowHub("books") end
    ns.Print(n == 0 and "Aucun livre marqué à la main." or ns.FrEn(n .. " marque(s) de livre retirée(s).", n .. " book mark(s) removed."))
  elseif cmd == "livres" or cmd == "books" or cmd == "bibliotheque" or cmd == "bibliothèque" then -- (HubLivres.lua)
    ns:ShowHub("books")
  elseif cmd == "partage" or cmd == "partager" then -- (ConfortQuetes.lua : la fenêtre « Quêtes à partager »)
    if ns.OpenQuestShare then ns.OpenQuestShare() end
  elseif cmd == "caisses" or cmd == "commissions" or cmd == "crates" or cmd == "writs" then -- (HubCaisses.lua)
    if cmd == "commissions" or cmd == "writs" then ns:ShowHub(); if WFOHubFrame then WFOHubFrame.crateView = "writs" end end
    ns:ShowHub("crates")
  elseif cmd == "ou" or cmd == "où" then -- (ConfortRaccourcis.lua)
    ns.Print(ns:WhereText())
  elseif cmd == "rangs" or cmd == "ranks" then -- (ConfortBuffs.lua) : sorts de rang dépassé dans tes barres, et où
    for _, l in ipairs(ns:LowRankLines()) do ns.Print(l) end
  elseif cmd == "merci" then -- (ConfortBase.lua)
    for _, l in ipairs(ns:ThanksLines()) do ns.Print(l) end
  elseif cmd == "donjons" or cmd == "raids" or cmd == "instances" then
    -- « /wfo donjons brd » ou « /wfo donjons stratholme » : la fiche de ce donjon directement
    local zid = rest ~= "" and ns.InstanceByText and ns.InstanceByText(rest)
    if rest ~= "" and not zid then ns.Print(ns.Tr("Donjon inconnu :") .. " " .. rest .. ns.Tr(" (exemples : brd, strat, dme, smcath, zf, ubrs)")) end
    ns:ShowHub("instances")
    if zid and WFOHubFrame then WFOHubFrame.instSel, WFOHubFrame.instBoss = zid, false; ns:ShowHub("instances") end
  elseif cmd == "avenir" or cmd == "bientot" or cmd == "bientôt" then
    ns:ShowHub("upcoming")
  elseif cmd == "sacs" or cmd == "banque" or cmd == "bags" then
    ns:ShowHub("bags")
  elseif cmd == "toucher" or cmd == "hit" then
    local p = ns:GetProfile()
    local ht = p and p.hit or "ranged"
    local total, gear, extra, mod = ns:HitBreakdown(ht)
    local rb
    if GetCombatRatingBonus and _G.CR_HIT_RANGED then local ok, v = pcall(GetCombatRatingBonus, _G.CR_HIT_RANGED); rb = ok and ns.isNum(v) and v or nil end
    ns.Print(string.format("Toucher (%s) : %.2f %% = équipement %.2f %% + talents et effets %.2f %% · plafond %g %%", ht, total, gear, extra, p and ns:HitCap(p) or ns.db.caps[ht] or 0))
    ns.Print(string.format("|cff9d9d9dJeu : modificateur %s, bonus de combat %s|r", mod and string.format("%.2f %%", mod) or "?", rb and string.format("%.2f %%", rb) or "?"))
  elseif (cmd == "erreurs" or cmd == "errors") and (rest == "guilde" or rest == "guild") then
    local list = ns:GuildErrorReports()
    for i = 1, math.min(10, #list) do
      local r = list[i]
      ns.Print(string.format("|cffff8080%s|r %s · v%s · %s%s", ns.Date("%d/%m %H:%M", r.t or 0), ns.ShortName and ns.ShortName(r.who) or r.who, r.v or "?",
        r.msg, (r.n or 1) > 1 and (" (" .. r.n .. "×)") or ""))
      if r.where and r.where ~= "" then ns.Print("   |cff9d9d9d" .. r.where .. "|r") end -- (fichier et ligne, ou valeurs du jeu touchées)
    end
    ns.Print(#list == 0 and "Aucun rapport d'erreur reçu de la guilde." or (ns.N(#list, "rapport reçu de la guilde, gardé", "rapports reçus de la guilde, gardés") .. " dans la sauvegarde."))
  elseif (cmd == "erreurs" or cmd == "errors") and (rest == "effacer" or rest == "clear") then
    local log, n = ns.db.errLog or {}, 0
    for k in pairs(log) do log[k] = nil; n = n + 1 end -- (même table que celle où l'addon note : vidée sur place)
    ns.Print(n == 0 and "Aucune erreur de l'addon notée." or ns.FrEn(n .. " erreur(s) effacée(s).", n .. " error(s) cleared."))
  elseif cmd == "erreurs" or cmd == "errors" then
    local log, n = ns.db.errLog or {}, 0
    for msg, e in pairs(log) do
      n = n + 1
      if n <= 8 then ns.Print(string.format("|cffff8080%d×|r %s", e.n or 1, msg)) end
    end
    ns.Print(n == 0 and "Aucune erreur de l'addon notée." or (ns.N(n, "erreur notée", "erreurs notées") .. ", gardées pour la correction (aucune n'a gêné le jeu)."))
  elseif cmd == "verif" or cmd == "vérif" or cmd == "verifier" or cmd == "vérifier" then
    printGameAPI(ns:CheckGameAPI())
  elseif cmd == "atelier" then -- prototype d'essai : personnage 3D de chaque race et sexe (CharacterStudio.lua)
    ns:ShowCharacterStudio()
  elseif cmd == "objet" or cmd == "item" or cmd == "fiche" then -- (FicheObjet.lua)
    if ns.ShowItemSheet then ns:ShowItemSheet(rest) end
  elseif cmd == "tri" or cmd == "objets" or cmd == "items" then -- (TriObjets.lua : tes objets, par ce qu'il y a à en faire)
    -- (module FORGEVER_Sacs décoché : dit, plutôt qu'une commande muette)
    if ns.ShowItemReview then ns:ShowItemReview() else ns.Print(ns.FrEn("Le module Sacs est éteint : Réglages › Ce que tu utilises.", "The Bags module is off: Settings › What you use.")) end
  elseif cmd == "place" or cmd == "room" then -- (ConfortSacs.lua : faire de la place)
    if ns.ShowMakeRoom then ns:ShowMakeRoom() else ns.Print(ns.FrEn("Le module Sacs est éteint : Réglages › Ce que tu utilises.", "The Bags module is off: Settings › What you use.")) end
  elseif cmd == "captures" or cmd == "photos" or cmd == "screenshots" then -- (Captures.lua)
    ns.PageShots()
  elseif cmd == "talents" or cmd == "talent" then
    ns:ShowHub("talents")
  elseif cmd == "souhaits" or cmd == "wish" then
    ns:ShowHub("wish")
  elseif cmd == "ancien" or cmd == "classic" then
    ns:ToggleMain()
  elseif cmd == "assistant" then
    ns:ShowSetupGuide()
  elseif cmd == "discord" or cmd == "page" then
    ns:ShowLink(cmd)
  elseif cmd == "idee" or cmd == "idée" or cmd == "idea" then
    ns:ShowIdea()
  elseif cmd == "memoire" or cmd == "mémoire" or cmd == "memory" then
    ns:ShowMemory()
  elseif cmd == "bug" or cmd == "rapport" then
    ns:ShowBugReport()
  elseif cmd == "notes" or cmd == "nouveautes" or cmd == "nouveautés" then
    ns:ShowUpdateNotes()
  elseif cmd == "aide" or cmd == "help" then
    for _, l in ipairs(ns.LANG == "en" and HELP_EN or HELP) do ns.Print(l) end
  elseif cmd == "analyse" or cmd == "scan" then
    ns:ShowReport()
  elseif cmd == "equiper" or cmd == "équiper" or cmd == "equip" then
    ns:EquipBest()
  elseif cmd == "poids" or cmd == "weights" then
    ns:ToggleWeights()
  elseif cmd == "profil" or cmd == "spec" then
    local arg = rest:upper()
    if arg == "" or arg == "LISTE" or arg == "LIST" then
      local _, class = UnitClass("player")
      ns.Print("Profils disponibles (actuel : " .. ns:GetProfile().name .. ") :")
      for _, key in ipairs(ns.PROFILE_ORDER) do
        local p = ns.PROFILES[key]
        if p.class == class or p.class == nil then ns.Print("  " .. key .. " — " .. p.name) end
      end
      ns.Print("  AUTO — détection automatique")
    elseif arg == "AUTO" then
      ns:SetOverride(nil)
      ns.Print("Détection automatique : " .. ns:GetProfile().name)
    elseif ns:SetOverride(arg) then
      ns.Print("Profil : " .. ns.PROFILES[arg].name)
    else
      ns.Print("Profil inconnu. Tape /wfo profil liste")
    end
  elseif cmd == "guide" then
    ns:ShowGuide()
  elseif cmd == "progression" or cmd == "progress" then
    ns:ShowGuide("progress")
  elseif cmd == "metiers" or cmd == "métiers" then
    ns:ShowHub("learn")
  elseif cmd == "reputation" or cmd == "réputation" or cmd == "rep" then
    ns:ShowGuide("rep")
  elseif cmd == "donjon" or cmd == "raid" then
    -- Fenêtre du donjon (module Mon personnage), sinon le résumé dans la discussion
    if ns.UpdateDungeonWindow then ns:UpdateDungeonWindow(true) else ns:InstanceSummary(true) end
  elseif cmd == "zone" then
    local list, zone = ns:ZoneUpgrades(8)
    if #list == 0 then ns.Print("Aucune amélioration à obtenir ici (" .. (zone ~= "" and zone or "zone inconnue") .. ").") end
    for _, x in ipairs(list) do
      ns.Print(string.format("%s |cff00ff00+%.1f (+%.0f %%)|r — %s", ns:ItemLinkOrName(x.d.id), x.gain, x.pct, ns:SourceText(x.d)))
    end
  elseif cmd == "verrou" or cmd == "lock" then
    local slot = ns.SLOT_ALIASES[rest:lower()] or tonumber(rest)
    if slot and ns.SLOT_NAMES[slot] then ns:ToggleLock(slot)
    else ns.Print("Emplacements : tete, cou, epaules, dos, torse, poignets, mains, taille, jambes, pieds, doigt1, doigt2, bijou1, bijou2, md, mg, distance") end
  elseif cmd == "pawn" then
    ns:ShowText("Poids au format Pawn", "Ctrl+C pour copier. Utilisable dans Pawn et dans les autres addons compatibles.", ns:PawnString())
  elseif cmd == "sauver" or cmd == "save" then
    ns:SaveEquipmentSet()
  elseif cmd == "ensemble" or cmd == "set" then
    -- « /wfo ensemble survie » : met l'équipement de cette spé (utilisable dans une macro)
    local q, names, hit = ns.Fold(rest), {}, nil
    for _, x in ipairs(ns:GearSets()) do
      names[#names + 1] = x.name
      if q ~= "" and ns.Fold(x.name) == q then hit = x.key break end -- (le nom exact d'abord)
      if q ~= "" and not hit and (ns.Fold(x.name):find(q, 1, true) or ns.Fold(ns.Tr(x.name)):find(q, 1, true)) then hit = x.key end
    end
    if hit then ns:WearGearSet(hit)
    elseif rest:find("%s") and found(msg) then return -- (« set de raid » : des mots à chercher)
    else ns.Print("Quelle spé ? /wfo ensemble " .. table.concat(names, " · ")) end
  elseif cmd == "minimap" then
    -- « /wfo minimap » : le bouton FORGEVER (un seul depuis le 19/12/2026)
    ns.opts.minimap = not ns.opts.minimap
    ns:UpdateMinimapButton()
  elseif cmd == "import" and ns:IsPawnString(rest) then
    local weights, count = ns:ParsePawn(rest)
    if count == 0 then ns.Print("Chaîne Pawn illisible.") return end
    -- Pawn donne des valeurs par point : le toucher, la critique… sont ramenés à la valeur de 1 %
    for stat in pairs(ns.PERCENT_STATS) do if weights[stat] then weights[stat] = weights[stat] * ns:RatingPerPercent(stat) end end
    local key = ns:GetProfileKey()
    ns:SetWeights(key, weights)
    ns.Print(count .. " poids Pawn pris en compte pour " .. ns.PROFILES[key].name .. ".")
    ns:RefreshUI()
  elseif cmd == "import" then
    local weights, count = ns:ParseWeights(rest)
    if count == 0 then
      ns.Print("Rien à importer. Exemple : /wfo import STR=1, AGI=0.55, CRIT=13, HIT=15")
    else
      local key = ns:GetProfileKey()
      ns:SetWeights(key, weights)
      ns.Print(count .. " poids pris en compte pour " .. ns.PROFILES[key].name .. ".")
      ns:RefreshUI()
    end
  elseif cmd == "cap" then
    local kind, val = rest:match("^(%a+)%s+([%d%.]+)$")
    kind = kind and kind:lower()
    if kind and ns.DEFAULT_CAPS[kind] and tonumber(val) then
      ns.db.caps[kind] = tonumber(val)
      ns:InvalidateCaches("equip")
      if kind == "exp" or kind == "exptank" then
        ns.Print(ns.FrEn("Objectif d'expertise", "Expertise goal") .. (kind == "exptank" and ns.FrEn(" (tank)", " (tank)") or "") .. " : " .. val .. " %")
      else
        ns.Print("Plafond de toucher " .. kind .. " : " .. val .. " %")
      end
      ns:RefreshUI()
    else
      ns.Print(string.format("Plafonds actuels : mêlée %s %%, distance %s %%, sorts %s %%. Ex. : /wfo cap spell 16",
        ns.db.caps.melee, ns.db.caps.ranged, ns.db.caps.spell))
      ns.Print(string.format(ns.FrEn("Objectif d'expertise : %s %%, tank %s %% (0 = aucun). Ex. : /wfo cap exp 6.5", "Expertise goal: %s%%, tank %s%% (0 = none). E.g. /wfo cap exp 6.5"),
        tostring(ns.db.caps.exp or 0), tostring(ns.db.caps.exptank or 0)))
      ns.Print(string.format(ns.FrEn("Deux armes : %s %% de plus pour les coups blancs (dw). Contre un joueur : mêlée %s %%, distance %s %%, sorts %s %% (pvpmelee, pvpranged, pvpspell).",
        "Dual wield: %s%% more for white hits (dw). Against a player: melee %s%%, ranged %s%%, spells %s%% (pvpmelee, pvpranged, pvpspell)."),
        tostring(ns.db.caps.dw or 0), tostring(ns.db.caps.pvpmelee or 0), tostring(ns.db.caps.pvpranged or 0), tostring(ns.db.caps.pvpspell or 0)))
    end
  elseif cmd == "maitre" or cmd == "maître" or cmd == "trainer" then
    ns:ShowHub("trainer")
  elseif cmd == "harmo" or cmd == "harmonisations" or cmd == "acces" or cmd == "accès" or cmd == "attune" then
    ns:ShowHub("attune")
  elseif cmd == "recettes" then
    -- Le jeu ne donne les recettes que fenêtre ouverte, et seul le joueur peut l'ouvrir : rappel, puis annuaire
    ns.Print("Ouvre une fois chacune de tes fenêtres de métier : tes recettes sont lues et partagées à ce moment-là.")
    ns:AutoScanRecipes(true)
    ns:QueryGuildTradeSkills()
  elseif cmd == "lien" or cmd == "link" then
    local id = tonumber(rest) or (rest and ns.GetItemID(rest))
    if id then ns:ShowItemLinks(id) elseif rest ~= "" and found(rest) then return else ns.Print("Exemple : /wfo lien 13404 ou /wfo lien [objet]") end
  elseif cmd == "harvest" or cmd == "recolte" then
    -- Relevé des noms du client dans sa langue (zones, cartes, classes, races) : lancé une fois avec le jeu en
    -- français et une fois en anglais, il sert à compléter la traduction (rangé dans la sauvegarde, par langue)
    local loc = GetLocale and GetLocale() or "?"
    local h = { areas = {}, maps = {}, classes = {}, races = {}, t = time() }
    if C_Map and C_Map.GetAreaInfo then
      for id = 1, 20000 do
        local ok, n = pcall(C_Map.GetAreaInfo, id)
        if ok and ns.isStr(n) and n ~= "" then h.areas[id] = n end
      end
    end
    if C_Map and C_Map.GetMapInfo then
      for id = 1, 3000 do
        local ok, mi = pcall(C_Map.GetMapInfo, id)
        if ok and type(mi) == "table" and ns.isStr(mi.name) then h.maps[id] = mi.name end
      end
    end
    for _, fn in ipairs({ "LocalizedClassList" }) do
      if _G[fn] then
        local ok, t = pcall(_G[fn], false); if ok and type(t) == "table" then for k, v in pairs(t) do h.classes[k] = v end end
        local okF, tf = pcall(_G[fn], true); if okF and type(tf) == "table" then for k, v in pairs(tf) do h.classes[k .. "_F"] = v end end
      end
    end
    if C_CreatureInfo and C_CreatureInfo.GetRaceInfo then
      for id = 1, 40 do
        local ok, r = pcall(C_CreatureInfo.GetRaceInfo, id)
        if ok and type(r) == "table" and ns.isStr(r.raceName) then h.races[r.clientFileString or id] = r.raceName end
      end
    end
    ns.db.harvest = ns.db.harvest or {}
    ns.db.harvest[loc] = h
    local na, nm = 0, 0
    for _ in pairs(h.areas) do na = na + 1 end
    for _ in pairs(h.maps) do nm = nm + 1 end
    DEFAULT_CHAT_FRAME:AddMessage(string.format("|cff33ccff[FORGEVER]|r %s : %d zones, %d cartes relevées. Tape /reload pour les enregistrer.", loc, na, nm))
  elseif cmd == "stats" then
    local link = HoveredLink()
    if not link then ns.Print("Survole un objet puis retape /wfo stats (via une macro ou un raccourci).") return end
    local t, raw = ns:GetItemStatTable(link)
    -- Objet de la base intégrée : ses stats viennent de la base, les stats brutes sont lues quand même sur le
    -- client (contrôle des stats non reconnues)
    if not raw then
      local GetStats = (C_Item and C_Item.GetItemStats) or GetItemStats
      local ok, r = pcall(GetStats, link)
      if ok and type(r) == "table" then raw = r end
    end
    ns.Print("Stats brutes de " .. link .. " :")
    for k, v in pairs(raw or {}) do
      ns.Print(string.format("  %s = %s%s", k, tostring(v), ns.STAT_KEYS[k] and "" or "  |cffff8800(non reconnue)|r"))
    end
    local info = ns.ItemInfo(link)
    if info and info.db and t then
      local s = {}
      for k, v in pairs(t) do s[#s + 1] = k .. "=" .. tostring(v) end
      table.sort(s)
      ns.Print("  Base de l'addon : " .. (#s > 0 and table.concat(s, ", ") or "aucune stat"))
    end
    local s = ns:ScoreItem(link)
    if s then ns.Print(string.format("  Score : %.1f", s)) end
  elseif cmd == "infobulle" or cmd == "tooltip" then
    ns.opts.tooltip = not ns.opts.tooltip
    ns.Print("Score dans les infobulles : " .. (ns.opts.tooltip and "activé" or "désactivé"))
    ns:RefreshUI()
  elseif cmd == "options" or cmd == "config" then
    ns:OpenOptions()
  elseif cmd == "chercher" then
    local best = ns:BestInGame(3)
    local any = false
    for _, r in ipairs(best) do
      for i, x in ipairs(r.list) do
        any = true
        ns.Print(string.format("%s %s : %s |cff00ff00+%.1f (+%.0f %%)|r — %s", i == 1 and "|cffffd100" .. (ns.SLOT_NAMES[r.group.slots[1]] or r.group.key) .. "|r" or "   ",
          "", ns:ItemLinkOrName(x.d.id), x.gain, x.pct, ns:SourceText(x.d)))
      end
    end
    if not any then ns.Print("Tu portes déjà le meilleur objet disponible en jeu à chaque emplacement.") end
  elseif cmd == "vendre" or cmd == "junk" then
    local junk = ns:JunkItems()
    if #junk == 0 then ns.Print("Aucun objet inutile dans tes sacs.") end
    for _, it in ipairs(junk) do ns.Print("Inutile : " .. it.link) end
  elseif cmd == "" or cmd == "aide" or cmd == "help" or cmd == "?" then
    for _, l in ipairs(ns.LANG == "en" and HELP_EN or HELP) do ns.Print(l) end
  elseif #msg >= 3 and ns.SearchFor and ns:SearchFor(msg) then
    -- (30/12/2026) pas une commande : ce sont des mots à chercher, « /wfo potion de mana », « /wfo scholomance »
  else
    ns.Print(string.format("Commande « %s » inconnue. Tape /wfo aide pour la liste.", cmd))
  end
end

-- Toucher apporté par les effets actifs (buffs, auras de groupe) : il change le plafond, donc la valeur du toucher
-- des objets. Quand il change hors combat, les scores sont recalculés (au plus une fois par seconde).
do
  local hf, pending, last = CreateFrame("Frame"), false, nil
  -- (toucher en mêlée, toucher des sorts et expertise ensemble : avant le 24/12/2026 seul le premier était suivi, un
  -- effet de toucher des sorts ou d'expertise laissait les anciens scores)
  local function hitNow()
    local sum, any = 0, false
    for i, fn in ipairs({ GetHitModifier or false, GetSpellHitModifier or false, GetExpertisePercent or false }) do
      if fn then
        local ok, m = pcall(fn)
        if ok and ns.isNum(m) then sum, any = sum + m * (100 ^ (i - 1)), true end
      end
    end
    return any and sum or nil
  end
  ns._HitWatchNow = hitNow
  pcall(hf.RegisterUnitEvent or hf.RegisterEvent, hf, "UNIT_AURA", "player")
  pcall(hf.RegisterEvent, hf, "PLAYER_REGEN_ENABLED") -- effet gagné ou perdu pendant le combat
  hf:SetScript("OnEvent", function(_, _, unit)
    if unit and unit ~= "player" then return end
    if pending or (InCombatLockdown and InCombatLockdown()) or not ns.db then return end
    pending = true
    C_Timer.After(1, function()
      pending = false
      local m = hitNow()
      if m and last and math.abs(m - last) > 0.05 then
        ns:InvalidateCaches("equip")
        if ns.RefreshHubSoon then pcall(ns.RefreshHubSoon, ns) end
      end
      last = m or last
    end)
  end)
end
if ns._loadAt and debugprofilestop then ns._loadMs = debugprofilestop() - ns._loadAt end -- (fin du chargement)
