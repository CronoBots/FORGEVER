local ADDON, ns = ...

-- Format : WFO2|classe|profil|niveau|nom|raceID|slot:itemID[:enchantID],…|itemID,itemID… (sacs, équipables)|toucher hors équipement mêlée/distance/sorts
-- raceID = identifiant Blizzard de la race (UnitRace), pour la faction et les traits raciaux sur le site.
-- Dernier champ (facultatif) : talents « répartition;build suivi;% en place;prochains points séparés par / ».
function ns:BuildExportString()
  local _, class = UnitClass("player")
  local key = self:GetProfileKey()
  local eq = {}
  for slot = 1, 18 do
    if slot ~= 4 then
      local link = GetInventoryItemLink("player", slot)
      local id = link and ns.GetItemID(link)
      if id then
        -- lien d'objet : item:ID:ENCHANTEMENT:… -> on exporte aussi l'enchantement porté
        local ench = ns.isStr(link) and link:match("item:%d+:(%d+)") or nil
        eq[#eq + 1] = slot .. ":" .. id .. ((ench and ench ~= "0") and (":" .. ench) or "")
      end
    end
  end
  local bags, seen = {}, {}
  for _, it in ipairs(self:ScanBags()) do
    if it.itemID and not seen[it.itemID] then
      seen[it.itemID] = true
      bags[#bags + 1] = tostring(it.itemID)
    end
  end
  local name = ((ns.PlayerFullName and ns:PlayerFullName()) or UnitName("player") or "?"):gsub("[|]", "")
  local _, _, raceID = UnitRace("player")
  -- Toucher hors équipement (talents, race), lu sur le personnage : « mêlée/distance/sorts » en %
  local function mod(f) if not f then return 0 end local ok, m = pcall(f); return (ok and type(m) == "number" and m > 0 and m < 30) and m or 0 end
  local hm, sm = mod(GetHitModifier), mod(GetSpellHitModifier)
  local hit = string.format("%g/%g/%g", hm, hm, sm)
  -- Talents (10e champ) : « répartition;build suivi;% en place;prochains points / … » (calculés en jeu)
  local tal = ""
  local okT, trees = pcall(self.TalentTrees, self)
  if okT and type(trees) == "table" and #trees > 0 then
    local per = {}
    for i, t in ipairs(trees) do per[i] = t.spent end
    local bname, pct, nxt = "", 0, {}
    local okB, builds = pcall(self.ClassBuilds, self)
    if okB and builds and #builds > 0 then
      -- Plan périmé remis sur les talents appris (sans message), puis build suivi : choisi, sinon le plus proche
      if self.TalentPlanSync then pcall(self.TalentPlanSync, self, trees, true) end
      local okF, fb = pcall(self.FollowedBuild, self, builds, trees)
      local b = (okF and fb) or builds[1]
      local okM, p = pcall(self.BuildMatch, self, b, trees)
      pct = okM and p or 0
      bname = b.name .. " " .. (b.split or "")
      local okS, seq = pcall(self.BuildSequence, self, b, trees)
      if okS and seq then
        -- Points manquants, regroupés par talent (« Frenzy 3→5 »)
        local last
        for i = 1, math.min(#seq, self:TalentBudget()) do
          local st = seq[i]
          if st.e.rank < st.rank then
            if last and last.e == st.e then last.to = st.rank
            elseif #nxt < 5 then last = { e = st.e, from = st.rank, to = st.rank }; nxt[#nxt + 1] = last end
          end
        end
        for i, x in ipairs(nxt) do nxt[i] = x.e.name .. " " .. (x.from == x.to and x.to or (x.from .. "→" .. x.to)) end
      end
    end
    local clean = function(x) return (tostring(x):gsub("[|;/\"\\]", " ")) end
    tal = table.concat(per, "/") .. ";" .. clean(bname:gsub("/", "-")) .. ";" .. string.format("%.0f", pct) .. ";"
    for i, x in ipairs(nxt) do nxt[i] = clean(x) end
    tal = tal .. table.concat(nxt, "/")
  end
  -- Origine de la spé, pour le site : A = détectée (talents, arme), C = choisie dans l'addon
  local src = self:HasOverride() and "C" or "A"
  return table.concat({ "WFO2", class or "?", key, UnitLevel("player") or 0, name, tonumber(raceID) or 0,
    table.concat(eq, ","), table.concat(bags, ","), hit, tal, src }, "|")
end

local exportFrame
function ns:ShowExport() self:ShowText("Exporter vers le site", "Le texte est déjà sélectionné : Ctrl+C pour copier, puis colle-le sur le site WOWFOREVER.", self:BuildExportString()) end

-- Fenêtre de texte à copier (export du site, poids au format Pawn…)
-- Liens vers les bases de données (le jeu ne peut pas ouvrir de navigateur : on les donne à copier)
function ns:ShowItemLinks(id)
  id = tonumber(id)
  if not id then return end
  self:ShowText("Liens de l'objet " .. id, "Ctrl+C pour copier, puis colle dans ton navigateur",
    "https://www.wowhead.com/forever/fr/item=" .. id .. "\nhttps://worldofwarcraft.judgehype.com/objet/" .. id .. "/")
end

function ns:ShowText(title, hintText, str)
  if not exportFrame then
    local f = CreateFrame("Frame", "WFOExportFrame", UIParent, "BasicFrameTemplateWithInset")
    f:SetSize(460, 220)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    tinsert(UISpecialFrames, "WFOExportFrame")
    local t = f.TitleText or ns.TrFS(f:CreateFontString(nil, "OVERLAY", "GameFontHighlight"))
    if not f.TitleText then t:SetPoint("TOP", 0, -5) end
    f.title = t

    local hint = ns.TrFS(f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"))
    hint:SetPoint("TOPLEFT", 16, -32)
    hint:SetWidth(420); hint:SetJustifyH("LEFT")
    f.hint = hint

    local sf = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", 16, -56)
    sf:SetPoint("BOTTOMRIGHT", -34, 16)
    local eb = CreateFrame("EditBox", nil, sf)
    eb:SetMultiLine(true)
    eb:SetFontObject(ChatFontNormal)
    eb:SetWidth(400)
    eb:SetAutoFocus(false)
    eb:SetScript("OnEscapePressed", function() f:Hide() end)
    sf:SetScrollChild(eb)
    f.eb = eb
    exportFrame = f
  end
  exportFrame.title:SetText(title)
  exportFrame.hint:SetText(hintText)
  exportFrame:Show()
  exportFrame.eb:SetText(str)
  exportFrame.eb:SetFocus()
  exportFrame.eb:HighlightText()
end

-- Synchronisation automatique avec le site : à chaque déconnexion ou /reload, le jeu écrit la sauvegarde de l'addon
-- (WTF\Account\…\SavedVariables\WowForeverOptimizer.lua). On y range l'export du personnage et celui de la guilde ;
-- le synchroniseur du PC (installé depuis le site, onglet Guilde → Réglages) les envoie à l'espace de guilde.
-- Lignes de la guilde séparées par « ^^ » : une seule ligne dans le fichier, facile à relire.
-- Objets vus en jeu dans un client français (survol, équipement, sacs) : nom officiel français et niveau requis.
-- Beaucoup d'objets propres à Forever n'ont ni l'un ni l'autre dans l'API Blizzard : le jeu, lui, les connaît.
local MAX_NOTED = 9000
function ns:NoteItem(link)
  if not (GetLocale and GetLocale() == "frFR") then return end
  local db = self.db or WFO_DB
  if not db then return end
  local id = tonumber(type(link) == "number" and link or (ns.isStr(link) and link:match("item:(%d+)")))
  if not id then return end
  db.syncItems = db.syncItems or {}
  if db.syncItems[id] then return end
  local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local ok, name, _, _, _, minLevel = pcall(GetInfo, id)
  if not (ok and ns.isStr(name) and name ~= "") then return end
  db.syncItemsN = (db.syncItemsN or 0)
  if db.syncItemsN >= MAX_NOTED then return end
  -- Apparence (cabine d'essayage du site) si le jeu a la garde-robe
  local app = 0
  if C_TransmogCollection and C_TransmogCollection.GetItemInfo then
    local okA, a = pcall(C_TransmogCollection.GetItemInfo, id)
    if okA and tonumber(a) then app = tonumber(a) end
  end
  db.syncItems[id] = name:gsub("[%^~\"\\]", "") .. "~" .. (tonumber(minLevel) or 0) .. "~" .. app
  db.syncItemsN = db.syncItemsN + 1
end

-- Collecte en arrière-plan (client français) : nom, niveau requis et apparence de tous les objets de la base,
-- une fois par version de la base, en reprenant où elle s'était arrêtée.
local SCAN_VERSION = 1
-- Douceur pour le serveur : un objet pas encore en mémoire du jeu coûte une requête au serveur. Des milliers de
-- requêtes en rafale peuvent faire déconnecter le client : au plus 2 requêtes par seconde, jamais en combat,
-- en instance ou quand la latence monte. Les objets déjà en mémoire, eux, sont lus sans rien demander.
local SERVER_PER_SEC, LOCAL_PER_SEC = 2, 40
function ns:StartItemNameScan()
  if not (GetLocale and GetLocale() == "frFR") or not ns.ITEMS_DB or not C_Timer or not C_Timer.NewTicker then return end
  local db = self.db or WFO_DB
  if not db or (db.syncScanV or 0) >= SCAN_VERSION then return end
  if self._nameScan then return end
  db.syncItems = db.syncItems or {}
  local ids = {}
  for id in pairs(ns.ITEMS_DB) do if not db.syncItems[id] then ids[#ids + 1] = id end end
  table.sort(ids)
  local i, retry, pass = 1, {}, 1
  local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local cached = C_Item and C_Item.IsItemDataCachedByID
  local ticker
  ticker = C_Timer.NewTicker(1, function()
    if InCombatLockdown and InCombatLockdown() then return end
    if IsInInstance and select(1, IsInInstance()) then return end
    if GetNetStats then
      local _, _, home, world = GetNetStats()
      if (tonumber(home) or 0) > 400 or (tonumber(world) or 0) > 400 then return end
    end
    local asked, read = 0, 0
    while asked < SERVER_PER_SEC and read < LOCAL_PER_SEC do
      local id = ids[i]
      if not id then
        -- Fin de la liste : nouveau passage pour les objets que le serveur n'avait pas encore envoyés
        if #retry > 0 and pass < 3 then ids, retry, i, pass = retry, {}, 1, pass + 1
        else db.syncScanV = SCAN_VERSION; ticker:Cancel(); self._nameScan = nil end
        return
      end
      i = i + 1
      read = read + 1
      local inCache = not cached or select(2, pcall(cached, id)) == true
      if inCache then
        local ok, name = pcall(GetInfo, id)
        if ok and ns.isStr(name) then pcall(self.NoteItem, self, id) else retry[#retry + 1] = id end
      else
        -- Une seule demande au serveur ; l'objet sera lu au passage suivant
        asked = asked + 1
        if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) else pcall(GetInfo, id) end
        retry[#retry + 1] = id
      end
    end
  end)
  self._nameScan = ticker
end

-- Marchand ouvert : coût de chaque objet équipable (or, et monnaies : honneur, marques, sceaux…) et grade JcJ requis
-- (ligne « rang » de la bulle d'aide, rouge si pas encore atteint). Client français seulement (textes de la bulle).
function ns:ScanMerchant()
  if not (GetLocale and GetLocale() == "frFR") or not GetMerchantNumItems then return end
  local db = self.db or WFO_DB
  if not db then return end
  db.syncVendor = db.syncVendor or {}
  local n = 0
  for i = 1, GetMerchantNumItems() or 0 do
    local link = GetMerchantItemLink and GetMerchantItemLink(i)
    local id = ns.isStr(link) and tonumber(link:match("item:(%d+)"))
    local equip = id and select(9, (C_Item and C_Item.GetItemInfo or GetItemInfo)(id))
    if id and ns.isStr(equip) and equip ~= "" then
      local _, _, price = GetMerchantItemInfo(i)
      local costs = {}
      for j = 1, (GetMerchantItemCostInfo and GetMerchantItemCostInfo(i)) or 0 do
        local _, value, clink, cname = GetMerchantItemCostItem(i, j)
        local name = cname or (ns.isStr(clink) and clink:match("%[(.-)%]")) or "?"
        costs[#costs + 1] = tostring(value or 0) .. ":" .. tostring(name):gsub("[%^~:/\"\\]", "")
      end
      local rank = ""
      if C_TooltipInfo and C_TooltipInfo.GetMerchantItem then
        local ok, info = pcall(C_TooltipInfo.GetMerchantItem, i)
        for _, l in ipairs(ok and info and info.lines or {}) do
          local t = l.leftText
          if ns.isStr(t) and t:lower():find("rang") and not t:find("^%+") then rank = t:gsub("[%^~\"\\]", ""); break end
        end
      end
      db.syncVendor[id] = tostring(tonumber(price) or 0) .. "~" .. table.concat(costs, "/") .. "~" .. rank
      n = n + 1
    end
  end
  return n
end

function ns:WriteSync()
  local db = self.db or WFO_DB
  if not db then return end
  db.syncChars = db.syncChars or {}
  local realm = (GetNormalizedRealmName and GetNormalizedRealmName()) or (GetRealmName and GetRealmName() or ""):gsub("[%s%-]", "")
  local full = ((ns.PlayerFullName and ns:PlayerFullName()) or UnitName("player") or "?") .. (realm ~= "" and ("-" .. realm) or "")
  -- Même nom que dans la liste de la guilde (prénom + nom sur Forever), pour que le site relie les deux
  if IsInGuild and IsInGuild() and ns.GuildMe then local okM, m = pcall(ns.GuildMe); if okM and ns.isStr(m) then full = m end end
  -- Une seule entrée par personnage : nom complet lu → l'ancienne entrée au prénom seul est retirée ; nom complet
  -- pas encore lu (liste de la guilde pas chargée) → l'entrée déjà gardée sous son nom complet est mise à jour
  if ns.FirstName then
    local first = ns.FirstName(full)
    if full:find(" ", 1, true) then
      for k in pairs(db.syncChars) do
        if k ~= full and not tostring(k):find(" ", 1, true) and ns.FirstName(k) == first then db.syncChars[k] = nil end
      end
    else
      local found, n = nil, 0
      for k in pairs(db.syncChars) do
        if tostring(k):find(" ", 1, true) and ns.FirstName(k) == first then found, n = k, n + 1 end
      end
      if n == 1 then full = found end
    end
  end
  local okC, code = pcall(self.BuildExportString, self)
  if okC and ns.isStr(code) and code:match("^WFO2|") then db.syncChars[full] = code:gsub("[\"\\]", "") end
  -- Équipement et sacs : noms français et niveaux requis
  for slot = 1, 19 do pcall(self.NoteItem, self, GetInventoryItemLink and GetInventoryItemLink("player", slot)) end
  local okB, bags = pcall(self.ScanBags, self)
  if okB and type(bags) == "table" then for _, it in ipairs(bags) do if it.itemID then pcall(self.NoteItem, self, it.itemID) end end end
  if self.GuildExport and IsInGuild and IsInGuild() then
    local okG, g = pcall(self.GuildExport, self)
    if okG and ns.isStr(g) and g:match("^WFOG2|") then db.syncGuild = g:gsub("[\"\\]", ""):gsub("\n", "^^") end
  end
  -- Code de guilde de la guilde de ce personnage (preuve d'appartenance lue par le synchroniseur pour se connecter
  -- au site de la guilde ; même guilde que la liste ci-dessus)
  if self.GuildKeyLine and IsInGuild and IsInGuild() then
    local okK, k = pcall(self.GuildKeyLine, self)
    db.syncGuildKey = okK and ns.isStr(k) and k:match("^WFOK1|") and k or nil
  end
  -- Banque de guilde : contenu et journal des dépôts / retraits
  if self.GuildBankExport then
    local okB2, gb = pcall(self.GuildBankExport, self)
    if okB2 and ns.isStr(gb) then db.syncBank = gb:gsub("[\"\\]", "") end
  end
  -- Hôtel des ventes, inventaires et monstres rares : envoyés au site par le synchroniseur
  local okA, ah = pcall(self.SyncAHString, self); if okA and ns.isStr(ah) then db.syncAH = ah end
  local okI, inv = pcall(self.SyncInvString, self); if okI and ns.isStr(inv) then db.syncInv = inv end
  local okR, rr = pcall(self.SyncRaresString, self); if okR and ns.isStr(rr) then db.syncRares = rr end
  db.syncAt = time()
end

local function clean(x) return (tostring(x or ""):gsub("[;|\"\\%^\n]", " ")) end

-- WFOA1|faction|heure du scan ^^ P;id;prix;quantité;jour:prix,jour:prix (14 jours)
function ns:SyncAHString()
  local db = self.db
  if not (db and db.ah) then return nil end
  local fg = UnitFactionGroup and UnitFactionGroup("player") or "?"
  local data
  for k, d in pairs(db.ah) do if k:sub(-#fg) == fg and (not data or (d.t or 0) > (data.t or 0)) then data = d end end
  if not (data and data.t and data.t > 0 and next(data.prices)) then return nil end
  local lines, n = { "WFOA1|" .. fg .. "|" .. data.t }, 0
  -- Le site refuse un envoi de plus de 900 000 caractères : on s'arrête avant (850 000), sinon tout l'envoi serait perdu
  local size = #lines[1]
  for id, p in pairs(data.prices) do
    n = n + 1
    if n > 6000 then break end
    local line = "P;" .. id .. ";" .. math.floor(p.p or 0) .. ";" .. (p.n or 0) .. ";" .. ((data.hist and data.hist[id]) or "")
    size = size + #line + 2
    if size > 850000 then break end
    lines[#lines + 1] = line
  end
  return table.concat(lines, "^^")
end

-- WFOI1 ^^ C;nom;classe;niveau;or;libres;places;libres banque;places banque;heure;heure banque;sacs;banque;porté (id:n,…)
function ns:SyncInvString()
  local inv = self.db and self.db.inv
  if not inv then return nil end
  local function list(t)
    local out = {}
    for id, c in pairs(t or {}) do out[#out + 1] = id .. ":" .. c end
    return table.concat(out, ",")
  end
  local lines = { "WFOI1" }
  local ids = {}
  for k, r in pairs(inv) do
    for _, t in ipairs({ r.bags or {}, r.bank or {}, r.worn or {} }) do for id in pairs(t) do ids[id] = true end end
    local name = ns.ShortName and ns.ShortName(k) or k
    lines[#lines + 1] = table.concat({ "C", clean(name), clean(r.class), r.level or 0, r.money or 0, r.free or 0, r.size or 0,
      r.bankFree or "", r.bankSize or "", r.t or 0, r.bankT or "", list(r.bags), list(r.bank), list(r.worn) }, ";")
  end
  -- Noms des objets (cache du jeu, sans requête au serveur) : N;id;qualité;nom
  if #lines > 1 then
    for id in pairs(ids) do
      local okN, name, _, q = pcall(GetItemInfo, id)
      if okN and ns.isStr(name) then lines[#lines + 1] = "N;" .. id .. ";" .. (tonumber(q) or 1) .. ";" .. clean(name) end
    end
  end
  return #lines > 1 and table.concat(lines, "^^") or nil
end

-- WFOR1 ^^ R;clé;nom;classification;zone;x;y;heure;vu par;nombre ^^ T;nom@zone;nom;;zone;x;y;heure;;nombre
function ns:SyncRaresString()
  local lines = { "WFOR1" }
  for key, r in pairs((self.db and self.db.rares) or {}) do
    lines[#lines + 1] = table.concat({ "R", clean(key), clean(r.name), clean(r.cls), clean(r.zone), r.x or "", r.y or "", r.t or 0, clean(r.by), r.n or 1 }, ";")
  end
  for key, r in pairs((self.db and self.db.treasures) or {}) do
    lines[#lines + 1] = table.concat({ "T", clean(key), clean(r.name), "", clean(r.zone), r.x or "", r.y or "", r.t or 0, "", r.n or 1 }, ";")
  end
  return #lines > 1 and table.concat(lines, "^^") or nil
end

