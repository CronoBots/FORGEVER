local ADDON, ns = ...

-- Reprise des données de ton ancien addon (OneForAll), une seule fois, pour ne rien perdre en le supprimant (12/12/2026).
-- Confort.lua reprend déjà ses réglages d'aides, sa liste de réapprovisionnement et la liste de souhaits du personnage ;
-- ici, tout le reste que FORGEVER sait garder. Règles :
--  * seulement quand OneForAll est chargé (ses sauvegardes ne sont lues que là) ;
--  * chaque partie une seule fois : marque du compte (WFO_DB.ofaImport) ou du personnage (ConfortChar().ofaImport) ;
--  * rien de ce que FORGEVER a déjà n'est remplacé ni retiré : on complète ;
--  * un seul message à l'écran (ns.Notice), jamais dans la discussion ;
--  * chaque partie dans un pcall, chaque champ vérifié (des joueurs ont d'anciennes versions de OneForAll).
-- Les formats de OneForAll (GPL-3) ont été lus pour savoir où chercher ; aucun code n'en vient.

local function tbl(v) return type(v) == "table" and v or nil end
local function str(v) return type(v) == "string" and v ~= "" and v or nil end
local function int(v) v = tonumber(v); return v and v == v and math.floor(v) or nil end
local function now() return time() end
local function report(err)
  local h = geterrorhandler and geterrorhandler()
  if h then pcall(h, err) end
end

local function ofaLoaded()
  local f = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
  local ok, v = pcall(f or function() end, "OneForAll")
  return ok and v and type(OneForAllDB) == "table" and true or false
end
local function A() return tbl(OneForAllDB) or {} end      -- sauvegarde du compte
local function C() return tbl(OneForAllCharDB) or {} end  -- sauvegarde du personnage
local function qol() return tbl(A().qol) or {} end
local function myGUID()
  local ok, g = pcall(UnitGUID or function() end, "player")
  return ok and str(g) or nil
end
local function myClass() local _, c = UnitClass("player"); return c end
local function mySide()
  local f = UnitFactionGroup and UnitFactionGroup("player")
  return f == "Alliance" and "A" or (f == "Horde" and "H") or nil
end
local function realm() return (GetRealmName and GetRealmName()) or "" end
local function spellName(id) return id and ns.SpellNameOf and ns.SpellNameOf(id) or nil end

-- Résumé : morceaux du message (« 12 courses de donjon »), dans la langue de l'interface
local got
local function note(n, one, many) if (n or 0) > 0 then got[#got + 1] = ns.N(n, ns.Tr(one), ns.Tr(many)) end end
local function noteIf(done, what) if done then got[#got + 1] = ns.Tr(what) end end

---------------------------------------------------------------------------
-- Réglages qui sont des options de FORGEVER (ns.opts) : seulement ceux que le joueur a allumés là-bas
---------------------------------------------------------------------------
-- (un réglage de là-bas peut en allumer plusieurs ici : sa valeur des objets donnait aussi les flèches des sacs, des
-- récompenses de quête et des autres spés ; sa carte de guilde montrait les membres et envoyait ta position)
local OPTS = { autoRepair = "autoRepair", sellJunk = "sellJunk", ahScan = "ahTab", bisTip = "tooltipBis", lootFeed = "lootToast",
  profCdAlert = "cdAlert", gearValue = { "tooltip", "bagArrows", "questReward", "setArrows" }, runTracker = "dungeonWindow",
  guildMap = { "mapPins", "mapShare" } }
-- Valeur de départ de OneForAll quand le joueur n'y a pas touché (QoL.lua et Core.lua de OneForAll 6.15.0) : il s'en
-- servait sans l'avoir réglée, comme pour la reprise des autres réglages (Confort.lua, ofaDef)
local OPT_DEF = { gearValue = true, bisTip = true, ahScan = true, profCdAlert = true, lootFeed = true, runTracker = true, guildMap = true }
local function setOpt(to, v)
  local row = ns.ConfortRow and ns.ConfortRow(to)
  if row and row.opt == to and ns.SetConfort then ns:SetConfort(to, v)
  else ns.opts[to] = v; if ns.OptionsChanged then pcall(ns.OptionsChanged) end end
end
local function importOpts()
  local q, n = qol(), 0
  if not ns.opts then return end
  for from, list in pairs(OPTS) do
    local v = q[from]
    if v == nil then v = OPT_DEF[from] end
    for _, to in ipairs(type(list) == "table" and list or { list }) do
      if v == true and not ns.opts[to] then setOpt(to, true); n = n + 1 end
    end
  end
  -- Son bouton caché sur la minicarte : celui de FORGEVER aussi
  if q.mmHide == true and ns.opts.minimap ~= false then setOpt("minimap", false); n = n + 1 end
  note(n, "réglage", "réglages")
end

---------------------------------------------------------------------------
-- Listes d'objets du personnage : à vendre, à garder, ignorés quand les sacs sont pleins, rangs de sorts gardés
---------------------------------------------------------------------------
local function importItemLists()
  local c = ns.ConfortChar()
  c.junk, c.never, c.bagsNoOpen, c.keepRank = c.junk or {}, c.never or {}, c.bagsNoOpen or {}, c.keepRank or {}
  local nj, nk, no, nr = 0, 0, 0, 0
  -- (un objet n'a jamais les deux marques « à vendre » et « à garder » : celle qu'il a déjà ici reste)
  for id, on in pairs(tbl(C().junkList) or {}) do
    id = int(id)
    if id and on and not c.junk[id] and not c.never[id] then c.junk[id] = true; nj = nj + 1 end
  end
  for id, on in pairs(tbl(qol().bagsNever) or {}) do
    id = int(id)
    if id and on and not c.never[id] and not c.junk[id] then c.never[id] = true; nk = nk + 1 end
  end
  for id, on in pairs(tbl(qol().bagsIgnore) or {}) do
    id = int(id)
    if id and on and not c.bagsNoOpen[id] then c.bagsNoOpen[id] = true; no = no + 1 end
  end
  for id, on in pairs(tbl(qol().lowRankKeep) or {}) do
    id = int(id)
    if id and on and not c.keepRank[id] then c.keepRank[id] = true; nr = nr + 1 end
  end
  note(nj, "objet à vendre", "objets à vendre")
  note(nk, "objet à garder", "objets à garder")
  note(no, "objet ignoré quand tes sacs sont pleins", "objets ignorés quand tes sacs sont pleins")
  note(nr, "rang gardé", "rangs gardés")
  if (nj + nk) > 0 and ns.ScheduleBagArrows then pcall(ns.ScheduleBagArrows, ns) end
end
-- Là-bas, « à garder », « ignorés quand les sacs sont pleins » et les rangs gardés valaient pour tout le compte : tes
-- autres personnages déjà connus ici les reçoivent aussi (ceux qui se connectent plus tard les ont par importItemLists)
-- Réglages du jeu que OneForAll avait changés : la valeur d'avant lui est connue, pas à FORGEVER (qui note la valeur du
-- moment en allumant l'option, déjà celle de OneForAll). Couper l'option ici rend alors la vraie valeur du jeu.
local function importOrigins()
  local q, db = qol(), ns.db
  -- Lueur des herbes et des filons : réglages du jeu d'avant (OneForAllDB.qol.nodeGlowCVars, false = rien à rendre)
  local glow = tbl(q.nodeGlowCVars)
  if glow then
    local base, mine = db.confortGlowVars or {}, ns.ConfortChar().glowVars
    for name, v in pairs(glow) do
      if ns.isStr(name) and v ~= false and v ~= nil then
        base[name] = tostring(v)
        if mine and mine[name] ~= nil then mine[name] = tostring(v) end
      end
    end
    if next(base) then db.confortGlowVars = base end
  end
  -- Recul de la caméra (OneForAllDB.qol.cameraOrig)
  local cam = q.cameraOrig
  if (ns.isStr(cam) or ns.isNum(cam)) and ns:ConfortOn("cameraZoom") then db.cameraOld = tostring(cam) end
  -- Étincelles des objets de quête : là-bas, couper l'option remet la valeur du jeu, « 0 » (corrigé en 6.2.10)
  if ns:ConfortOn("questSparkles") and db.confortSpark == "1" then db.confortSpark = "0" end
  -- Places libres sur le sac à dos et carte transparente en marchant : là-bas l'addon les faisait lui-même, ici ce sont
  -- les réglages du jeu ; allumés là-bas, ils le sont ici
  if ns.SetConfort then
    if q.bagSlots == true and C_CVar and C_CVar.SetCVar then pcall(C_CVar.SetCVar, "displayFreeBagSlots", "1") end
    if q.mapFade == true and not ns:ConfortOn("mapFade") then ns:SetConfort("mapFade", true) end
  end
end
-- Places : fenêtres du jeu déplacées ou agrandies (qol.windowPos, windowScale), objets reçus, cartes des buffs, minuteur
-- de vol, bouton de la minicarte, taille de la fenêtre principale, langue choisie
local function importPlaces()
  local q, db, a, n = qol(), ns.db, A(), 0
  local pos, sc = tbl(q.windowPos) or {}, tbl(q.windowScale) or {}
  db.confortWin = tbl(db.confortWin) or {}
  local w = db.confortWin
  w.pos, w.scale = w.pos or {}, w.scale or {}
  for name, p in pairs(pos) do
    -- (là-bas, coin haut gauche à l'échelle de la fenêtre ; ici en unités de l'écran)
    local x, y, k = tonumber(type(p) == "table" and p[1]), tonumber(type(p) == "table" and p[2]), tonumber(sc[name]) or 1
    if ns.isStr(name) and x and y and w.pos[name] == nil then w.pos[name] = { math.floor(x * k + 0.5), math.floor(y * k + 0.5) }; n = n + 1 end
  end
  for name, k in pairs(sc) do
    k = tonumber(k)
    if ns.isStr(name) and k and k >= 0.5 and k <= 1.5 and w.scale[name] == nil then w.scale[name] = k; n = n + 1 end
  end
  -- Objets reçus : là-bas le milieu, ici le bord gauche de la poignée (260 de large)
  local lf = tbl(q.lootFeedPos)
  if lf and tonumber(lf[1]) and tonumber(lf[2]) and db.lootToastPos == nil then db.lootToastPos = { math.floor(lf[1] - 130), math.floor(lf[2]) }; n = n + 1 end
  -- Cartes des buffs et minuteur de vol : leur milieu, depuis le coin bas gauche de l'écran
  local bp = tbl(q.buffPopupPos)
  if bp and tonumber(bp[1]) and tonumber(bp[2]) and db.buffCards == nil then db.buffCards = { p = "CENTER", rp = "BOTTOMLEFT", x = bp[1], y = bp[2] }; n = n + 1 end
  local fp = tbl(q.flightPos)
  db.confortPos = tbl(db.confortPos) or {}
  if fp and tonumber(fp[1]) and tonumber(fp[2]) and db.confortPos.vol == nil then db.confortPos.vol = { "CENTER", "BOTTOMLEFT", fp[1], fp[2] }; n = n + 1 end
  -- Bouton de la minicarte : à la place du sien, s'il n'a jamais été déplacé ici
  local ang = tonumber(a.minimapAngle)
  if ang and type(db.minimap) == "table" and (db.minimap.angle == nil or db.minimap.angle == 210) then db.minimap.angle = ang % 360; n = n + 1 end
  -- Taille de la fenêtre principale (de 60 % à ce que l'écran permet, réglée à l'ouverture)
  local ws = tonumber(tbl(a.window) and a.window.scale)
  if ws and ws > 0 and math.abs(ws - 1) > 0.01 and db.hubScale == nil then db.hubScale = math.max(0.6, math.min(1.5, ws)); n = n + 1 end
  -- Opacité de la fenêtre (de 70 à 100 %, la plus proche des choix d'ici). Sa place n'est pas reprise : la fenêtre
  -- d'ici est plus grande, elle s'ouvre au milieu de l'écran
  local wa = tonumber(tbl(a.window) and a.window.alpha)
  if wa and wa > 0 and wa < 0.995 and (db.confort or {}).hubAlpha == nil and ns.SetConfort then
    local best
    for _, v in ipairs({ 100, 95, 90, 85, 80, 70 }) do if not best or math.abs(v - wa * 100) < math.abs(best - wa * 100) then best = v end end
    ns:SetConfort("hubAlpha", best); n = n + 1
  end
  -- Langue choisie là-bas, quand ce n'est pas celle du jeu (prise en compte au prochain chargement de l'interface)
  local lang = a.language == "frFR" and "fr" or (a.language == "enUS" and "en") or nil
  if lang and db.lang == nil and ns.ClientLanguage and (ns.ClientLanguage() == "fr" or ns.ClientLanguage() == "en") and ns.ClientLanguage() ~= lang then db.lang = lang; db.langV2 = true; n = n + 1 end
  noteIf(n > 0, "la place de tes fenêtres")
end
-- Clés d'accès que tu as eues là-bas (CharDB.attuneItems[objet]) : elles comptent encore, même utilisées ou détruites
local function importKeys()
  local list, c, n = tbl(C().attuneItems), ns.ConfortChar(), 0
  if not list then return end
  local keys = {}
  for _, a in ipairs(ns.ATTUNEMENTS or {}) do for _, it in ipairs(a.items or {}) do keys[it] = true end end
  c.keysHad = c.keysHad or {}
  for id, on in pairs(list) do
    id = int(id)
    if id and on and keys[id] and not c.keysHad[id] then c.keysHad[id] = true; n = n + 1 end
  end
  note(n, "clé d'accès", "clés d'accès")
end
local function importAccountLists()
  local q, db = qol(), ns.db
  local keys = {}
  for k in pairs(tbl(db.confortChar) or {}) do keys[k] = true end
  for k in pairs(tbl(db.chars) or {}) do keys[k] = true end
  local n = 0
  for key in pairs(keys) do
    if ns.isStr(key) and key ~= ns.charKey and key ~= "?" then
      db.confortChar = db.confortChar or {}
      local c = db.confortChar[key] or {}
      local before = n
      for _, x in ipairs({ { q.bagsNever, "never", "junk" }, { q.bagsIgnore, "bagsNoOpen" }, { q.lowRankKeep, "keepRank" } }) do
        for id, on in pairs(tbl(x[1]) or {}) do
          id = int(id)
          if id and on then
            c[x[2]] = c[x[2]] or {}
            if not c[x[2]][id] and not (x[3] and c[x[3]] and c[x[3]][id]) then c[x[2]][id] = true; n = n + 1 end
          end
        end
      end
      if n > before then db.confortChar[key] = c end
    end
  end
  noteIf(n > 0, "tes listes d'objets pour tes autres personnages")
end

-- Enchantements étoilés là-bas (« ench:s<sort> » ou « ench:i<objet> » dans la liste de souhaits) : l'enchantement visé
-- de son emplacement ici (ns.db.enchantWish[clé][emplacement] = effet), si tu n'en vises pas déjà un
local ENCH_SLOT_ORDER = { 1, 2, 3, 15, 5, 9, 10, 7, 8, 16, 17, 11, 12, 18 }
local function importEnchantWishes(list, key)
  if not (list and key and ns.EnchantBySpell) then return 0 end
  local n = 0
  for id, on in pairs(list) do
    local kind, num
    if type(id) == "string" then kind, num = id:match("^ench:([si])(%d+)$") end
    num = tonumber(num)
    local e
    if on and kind == "s" then e = ns.EnchantBySpell(num)
    elseif on and kind == "i" and ns.EnchantByItem then e = ns.EnchantByItem(num) end
    if e and e.effect and e.effect > 0 then
      for _, slot in ipairs(ENCH_SLOT_ORDER) do
        if e.slots and e.slots[slot] then
          ns.db.enchantWish = tbl(ns.db.enchantWish) or {}
          ns.db.enchantWish[key] = tbl(ns.db.enchantWish[key]) or {}
          if ns.db.enchantWish[key][slot] == nil then ns.db.enchantWish[key][slot] = e.effect; n = n + 1 end
          break
        end
      end
    end
  end
  return n
end
ns._OfaEnchantWishes = importEnchantWishes -- (tests)
-- Liste de souhaits d'avant les fiches par personnage de OneForAll (OneForAllCharDB.wishlist)
local function importOldWishlist()
  local old = tbl(C().wishlist)
  if not (old and ns.Wishlist) then return end
  local w, n = ns:Wishlist(), 0
  for id, on in pairs(old) do
    id = int(id)
    if id and on and not w[id] then w[id] = true; n = n + 1 end
  end
  note(n, "objet de ta liste de souhaits", "objets de ta liste de souhaits")
end

---------------------------------------------------------------------------
-- Rappels de buffs : sorts surveillés et délai, armes (huile, pierre, poison), consommables par famille
---------------------------------------------------------------------------
local WARN = { 0, 30, 60, 120, 300 }
local function warnOf(s)
  s = tonumber(s)
  if not s then return nil end
  local best
  for _, w in ipairs(WARN) do if not best or math.abs(w - s) < math.abs(best - s) then best = w end end
  return best
end
-- Famille d'un consommable, comme les cartes de ConfortBuffs.lua : plat, flacon, élixir par caractéristique
local FAMILY = { SPFIRE = "SPDMG", SPFROST = "SPDMG", SPHOLY = "SPDMG", SPNAT = "SPDMG", SPSHA = "SPDMG", SPARC = "SPDMG", RAP = "AP" }
local function familyOf(id)
  local row = ns.CONSUMABLES and ns.CONSUMABLES[id]
  local kind, stats = (type(row) == "string" and row or ""):match("^(%l)|%d+|([^|]*)|")
  if kind == "f" then return "food" elseif kind == "l" then return "flask" end
  if kind == "e" then
    local first = stats:match("^(%u[%u%d]*)=")
    return "e:" .. (FAMILY[first] or first or "?")
  end
end
local function importBuffs()
  local cdb = C()
  local list, ids = tbl(cdb.buffReminders), tbl(cdb.buffIDs)
  if not list then list, ids = tbl(qol().buffReminders), tbl(qol().buffIDs) end -- (avant ses listes par personnage)
  if not list then return end
  ids = ids or {}
  local c = ns.ConfortChar()
  c.buffs, c.buffsExtra, c.buffPick = c.buffs or {}, c.buffsExtra or {}, c.buffPick or {}
  -- Sorts proposés par FORGEVER à ce personnage, par nom (le buff de groupe compte avec le simple)
  local byName = {}
  local ok, entries = pcall(ns._BuffEntries or function() return {} end)
  for _, e in ipairs(ok and type(entries) == "table" and entries or {}) do
    for _, l in ipairs({ e.cast or {}, e.same or {} }) do
      for _, id in ipairs(l) do local nm = spellName(id); if nm and not byName[nm] then byName[nm] = e.key end end
    end
  end
  local n = 0
  -- Où et avec quelle spé ce buff est rappelé (OneForAllCharDB.buffWhere / buffSpecs, même clé que la liste) :
  -- lieux 1 monde, 2 donjon, 4 raid, 8 JcJ (15 : partout) ; spés : un bit par arbre, l'ours du druide (8) va avec le
  -- félin (2) ; tous : rien à garder
  local where, specs = tbl(cdb.buffWhere) or {}, tbl(cdb.buffSpecs) or {}
  c.buffWhere, c.buffSpecs = c.buffWhere or {}, c.buffSpecs or {}
  local function placeOf(name, key)
    local w = int(where[name])
    if w and w > 0 and w % 16 ~= 15 and c.buffWhere[key] == nil then c.buffWhere[key] = w % 16 end
    local m = int(specs[name])
    if m and m > 0 then
      if math.floor(m / 8) % 2 == 1 then m = (m % 8) + ((math.floor(m / 2) % 2 == 1) and 0 or 2) end
      m = m % 8
      if m > 0 and m ~= 7 and c.buffSpecs[key] == nil then c.buffSpecs[key] = m end
    end
  end
  local function put(key, sec)
    if key ~= nil and c.buffs[key] == nil and sec then c.buffs[key] = sec; n = n + 1; return true end
  end
  local items = false
  local raw = ns.db.confort or {}
  for name, sec in pairs(list) do
    sec = warnOf(sec)
    local raw = ids[name]
    local item = int(type(raw) == "string" and raw:match("^i(%d+)"))
    local hand = type(name) == "string" and name:match("@(%a%a)$")
    if item or hand then
      local key = hand == "mh" and "main" or (hand == "oh" and "off") or (item and familyOf(item))
      if key and put(key, sec) and item and c.buffPick[key] == nil then c.buffPick[key] = item end
      if key then placeOf(name, key); items = true end
    else
      local sid = int(raw)
      local key = byName[spellName(sid) or ""] or (type(name) == "string" and byName[name])
      if key then put(key, sec); placeOf(name, key)
      elseif sid then
        -- Sort que FORGEVER ne propose pas : ajouté comme ceux qu'on glisse depuis le grimoire
        c.buffsExtra[sid] = true
        put("x" .. sid, sec)
        placeOf(name, "x" .. sid)
      end
    end
  end
  -- Huiles, plats et élixirs rappelés là-bas : le clic sur la carte les utilise ici aussi, et ils sont rappelés partout
  -- comme là-bas (le lieu choisi pour chacun est gardé dans buffWhere)
  if items and ns.SetConfort then
    if raw.buffItems == nil then ns:SetConfort("buffItems", true) end
    if raw.buffInst == nil then ns:SetConfort("buffInst", false) end
  end
  note(n, "rappel de buff", "rappels de buffs")
end

---------------------------------------------------------------------------
-- Ensembles d'équipement à ton nom (« n:Nom »), poids des caractéristiques gardés sous un nom
---------------------------------------------------------------------------
local SET_SLOTS = {}
for _, s in ipairs({ 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }) do SET_SLOTS[s] = true end
-- Spé de là-bas (s1-s3 : un arbre de ta classe, s4 : l'ours du druide) → profil de FORGEVER pour cet arbre
local function profileOfTree(i)
  i = int(i)
  if not (i and ns.ClassProfileKeys and ns._TreeOfKey) then return nil end
  for _, k in ipairs(ns:ClassProfileKeys()) do
    local t = ns._TreeOfKey(k)
    if tostring(k):find("BEAR", 1, true) then t = 4 end
    if t == i then return k end
  end
end
local function importGearSets()
  local src = tbl(C().gearSets)
  if not src then return end
  ns.db.gearSets = ns.db.gearSets or {}
  ns.db.gearSets[ns.charKey] = ns.db.gearSets[ns.charKey] or {}
  local mine, n = ns.db.gearSets[ns.charKey], 0
  for k, set in pairs(src) do
    set = tbl(set)
    -- (liste { name, items } ; très anciennes versions : [nom] = { items })
    local name = set and (str(set.name) or (type(k) == "string" and str(k)))
    local items = set and tbl(set.items)
    if name and items and mine["n:" .. name] == nil then
      local s, count = {}, 0
      for slot, it in pairs(items) do
        slot = int(slot)
        local link = type(it) == "string" and it:match("item:%d+[%-%d:]*") and it or nil
        if slot and SET_SLOTS[slot] and link then s[slot] = link; count = count + 1 end
      end
      -- (son icône choisie là-bas : une texture ou un numéro de fichier, comme « Nom et icône » ici)
      local icon = str(set.icon) or int(set.icon)
      -- Lié à une seule spé là-bas : rangé comme l'ensemble de cette spé (flèche bleue, spé changée en le mettant),
      -- sous son nom ; la place est déjà prise, ou un jeu de poids : un ensemble à ton nom
      local spec
      for key, on in pairs(tbl(set.specs) or {}) do
        local i = on and type(key) == "string" and key:match("^s(%d)$")
        if i then spec = (spec == nil) and profileOfTree(i) or false end
      end
      local at = (spec and mine[spec] == nil) and spec or ("n:" .. name)
      if count > 0 and mine[at] == nil then mine[at] = { s = s, t = now(), icon = icon, name = at == spec and name or nil }; n = n + 1 end
    end
  end
  if n > 0 and ns._SetsTouched then pcall(ns._SetsTouched, ns) end
  note(n, "ensemble d'équipement", "ensembles d'équipement")
end

-- Poids : même nom de caractéristique, ou une autre échelle (esquive, parade, blocage : par 1 % là-bas, par point ici)
local SAME = { str = "STR", agi = "AGI", sta = "STA", int = "INT", spi = "SPI", ap = "AP", rap = "RAP", fap = "FAP", heal = "HEAL",
  mp5 = "MP5", armor = "ARMOR", bv = "BLOCKVAL", def = "DEF", fire = "SPFIRE", frost = "SPFROST", shadow = "SPSHA", arcane = "SPARC",
  nature = "SPNAT", holy = "SPHOLY", hit = "HIT", shit = "HIT", crit = "CRIT", scrit = "CRIT", haste = "HASTE", shaste = "HASTE", exp = "EXP" }
local PER_PCT = { dodge = { "DODGE", 12 }, parry = { "PARRY", 15 }, block = { "BLOCK", 5 } }
local function weightsOf(w)
  local out = {}
  local function put(k, v)
    v = tonumber(v)
    if v and v ~= 0 and (out[k] == nil or v > out[k]) then out[k] = math.floor(v * 1000 + 0.5) / 1000 end
  end
  for k, v in pairs(w) do
    if SAME[k] then put(SAME[k], v)
    elseif PER_PCT[k] and tonumber(v) then put(PER_PCT[k][1], tonumber(v) / PER_PCT[k][2])
    elseif k == "sp" then put("SP", v); put("SPDMG", v) end
  end
  put("DPS", tonumber(w.dpsmelee) or tonumber(w.dps) or tonumber(w.dpsranged))
  return next(out) and out or nil
end
local function importWeights()
  local cdb = C()
  local list, active = tbl(cdb.gearProfiles), int(cdb.gearProfile)
  local found = {}
  for i, p in ipairs(list or {}) do
    p = tbl(p)
    local w = p and (tbl(p.w) or (i == active and tbl(cdb.gearCustom)))
    if w then found[#found + 1] = { str(p.name) or ns.Tr("Poids de ton ancien addon"), w } end
  end
  if #found == 0 and tbl(cdb.gearCustom) then found[1] = { ns.Tr("Poids de ton ancien addon"), cdb.gearCustom } end
  if #found == 0 then return end
  ns.db.weightProfiles = tbl(ns.db.weightProfiles) or {}
  local mine, n = ns.db.weightProfiles, 0
  for _, f in ipairs(found) do
    local w = weightsOf(f[2])
    if w and mine[f[1]] == nil then mine[f[1]] = { w = w, class = myClass(), t = now() }; n = n + 1 end
  end
  note(n, "jeu de poids", "jeux de poids")
end
-- Spé choisie à la main là-bas (OneForAllCharDB.gearSpec : un arbre, ou « custom » = son jeu de poids actif) et les
-- spés montrées en plus dans l'infobulle (gvOther : « s1 »…)
local function importGearSpec()
  local cdb = C()
  local pick = cdb.gearSpec
  local gk = ns.TalentGroupKey and ns:TalentGroupKey()
  if int(pick) and gk and ns.db.override and ns.db.override[gk] == nil then
    local key = profileOfTree(pick)
    if key then pcall(ns.SetOverride, ns, key) end
  elseif pick == "custom" and ns.GetProfileKey then
    local list, active = tbl(cdb.gearProfiles) or {}, int(cdb.gearProfile)
    local p = active and tbl(list[active])
    local name = (p and str(p.name)) or ns.Tr("Poids de ton ancien addon")
    local saved = tbl(ns.db.weightProfiles) and ns.db.weightProfiles[name]
    local key = ns:GetProfileKey()
    if saved and tbl(saved.w) and ns.db.weights and ns.db.weights[key] == nil then
      local copy = {}
      for k, v in pairs(saved.w) do copy[k] = v end
      ns:SetWeights(key, copy)
      noteIf(true, "tes poids choisis")
    end
  end
  local other = tbl(cdb.gvOther)
  if other and ns.opts and ns.ClassProfileKeys then
    local want = {}
    for key, on in pairs(other) do local i = on and type(key) == "string" and key:match("^s(%d)$"); local k = i and profileOfTree(i); if k then want[k] = true end end
    local c = ns.ConfortChar()
    if next(want) and not ns.opts.tooltipSpecs and not (c.tipSpecsHidden and next(c.tipSpecsHidden)) then
      c.tipSpecsHidden = {}
      for _, k in ipairs(ns:ClassProfileKeys()) do if not want[k] then c.tipSpecsHidden[k] = true end end
      setOpt("tooltipSpecs", true)
    end
  end
end

---------------------------------------------------------------------------
-- Historique des donjons : courses, record de chaque donjon, boss vaincus, butin des jets
---------------------------------------------------------------------------
local DUNGEON = { hall = 16919, rfc = 2437, lordaeron = 16611, deadmines = 1581, wc = 718, sfk = 209, bfd = 719, excavation = 16732,
  stockade = 717, dalaran = 16544, gnomeregan = 721, rfk = 491, drowned = 16550, rfd = 722, kroldok = 16842, uldaman = 1337, zf = 1176,
  maraudon = 2100, alcaz = 16620, st = 1477, brd = 1584, blackmaw = 16554, scholo = 2057, shapers = 16667, barrow = 16871,
  hyjal = 16597, onyxia = 2159 }
local WING = { smgy = { 796, 1 }, smlib = { 796, 2 }, smarm = { 796, 3 }, smcath = { 796, 4 }, dme = { 2557, 1 }, dmw = { 2557, 2 },
  dmn = { 2557, 3 }, lbrs = { 1583, 1 }, ubrs = { 1583, 2 }, stratlive = { 2017, 1 }, stratud = { 2017, 2 } }
-- Stratholme en une seule course dans les anciennes versions : la partie où il y a eu le plus de boss
local STRAT_UD = { ["magistrate barthilas"] = true, ["stonespine"] = true, ["baroness anastari"] = true, ["nerub'enkan"] = true,
  ["maleki the pallid"] = true, ["ramstein the gorger"] = true, ["baron rivendare"] = true, ["black guard swordsmith"] = true }
local function zidOf(key, kills)
  if key == "strat" then
    local ud, live = 0, 0
    for name in pairs(kills or {}) do if STRAT_UD[tostring(name):lower()] then ud = ud + 1 else live = live + 1 end end
    key = ud > live and "stratud" or "stratlive"
  end
  local w = WING[key]
  if w then
    local x = ns.INSTANCE_WINGS and ns.INSTANCE_WINGS[w[1]] and ns.INSTANCE_WINGS[w[1]][w[2]]
    return x and x.zid or nil
  end
  return DUNGEON[key]
end
ns._OfaDungeon = function(key) return zidOf(key) end -- (tests)
-- Donjon d'après un nom court (brd, strat, dme, smcath…) ou un bout de son nom, pour « /wfo donjons <nom> »
local SHORT = { vc = "deadmines", mortemines = "deadmines", sm = "smgy", strat = "stratlive", stratlive = "stratlive",
  strath = "stratlive", gnomer = "gnomeregan", ony = "onyxia", sunken = "st", lbrs = "lbrs", ubrs = "ubrs", scholomance = "scholo" }
function ns.InstanceByText(text)
  local k = tostring(text or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if k == "" then return nil end
  local z = zidOf(SHORT[k] or k)
  if z then return z end
  local q, best = ns.Fold(k), nil
  for zid in pairs(ns.INSTANCE_INFO or {}) do -- (plusieurs réponses : toujours la même, le plus petit numéro)
    if ns.Fold(ns.InstanceName and ns.InstanceName(zid) or ""):find(q, 1, true) and (not best or zid < best) then best = zid end
  end
  return best
end

-- Boss d'une instance par nom (anglais des fichiers du jeu, français, ou appris en jeu) ; objet → boss qui le donne
local bossByName, bossOfItem = {}, {}
local function index(zid)
  if bossByName[zid] then return end
  local names, items = {}, {}
  local z = ns.InstanceIndex and ns:InstanceIndex()[zid]
  local npcs = {}
  for npc, ids in pairs(z and z.bosses or {}) do
    if npc > 0 then npcs[#npcs + 1] = npc; for _, i in ipairs(ids) do items[i] = npc end end
  end
  for parent, list in pairs(ns.INSTANCE_WINGS or {}) do
    for _, w in ipairs(list) do if w.zid == zid then for _, npc in ipairs(w.npcs or {}) do npcs[#npcs + 1] = npc end end end
  end
  local learned = ns.db.npcNames or {}
  for _, npc in ipairs(npcs) do
    for _, nm in ipairs({ ns.ITEMS_NPC and ns.ITEMS_NPC[npc] or false, ns.ITEMS_NPC_FR and ns.ITEMS_NPC_FR[npc] or false, learned[npc] or false }) do
      if str(nm) and not names[nm:lower()] then names[nm:lower()] = npc end
    end
  end
  bossByName[zid], bossOfItem[zid] = names, items
end
-- (aussi pour la reprise de l'historique de l'ancien journal des donjons, ImportJournal.lua)
ns._RunZidOf = zidOf
ns._RunBossNames = function(zid) index(zid); return bossByName[zid] end
local function notable(r)
  local out, seen = {}, {}
  local function add(id)
    id = int(id)
    local d = id and not seen[id] and ns.DBItem and ns.DBItem(id)
    if d and (d.q or 0) >= 3 then seen[id] = true; out[#out + 1] = id end
  end
  for _, id in ipairs(tbl(r.loot) or {}) do add(id) end
  for id in pairs(tbl(r.items) or {}) do add(id) end
  table.sort(out)
  while #out > 8 do table.remove(out) end
  return #out > 0 and out or nil
end
local function runOf(r)
  local kills = tbl(r.kills) or {}
  local zid = type(r.key) == "string" and zidOf(r.key, kills)
  local t0 = tonumber(r.t0)
  if not (zid and t0) or (r.open and not r.t1) then return nil end -- (course encore en cours chez lui)
  local s = tonumber(r.ts) or t0
  local stop = tonumber(r.t1) or tonumber(r.last) or s
  index(zid)
  local out, nk = {}, 0
  for name, secs in pairs(kills) do
    nk = nk + 1
    local npc = bossByName[zid][tostring(name):lower()]
    if npc and tonumber(secs) then out[npc] = math.max(0, tonumber(secs)) end
  end
  local xp = tonumber(r.xp) or 0
  if nk == 0 and xp == 0 then return nil end
  local group = 1
  if str(r.mates) then for _ in r.mates:gmatch("[^,]+") do group = group + 1 end end
  local drops
  for _, e in ipairs(tbl(r.rolls) or {}) do
    local id = type(e) == "table" and int(e.id)
    local npc = id and str(e.winner) and bossOfItem[zid][id]
    if npc then
      drops = drops or {}
      drops[npc] = drops[npc] or {}
      if #drops[npc] < 6 then table.insert(drops[npc], e.winner .. "|" .. id) end
    end
  end
  -- Jets de butin vus pendant la course (historique d'une course) : { id, link, winner, p = { { n, c, k, r } } }
  -- → { k, l, w, c, s, r, all = { { n, c, s, r } } } ; choix : Besoin 0, Cupidité 3, Passe 5 (désenchanter : sans choix)
  local CHOICE = { need = 0, greed = 3, pass = 5 }
  local rolls
  for i, e in ipairs(tbl(r.rolls) or {}) do
    local id, link = type(e) == "table" and int(e.id), type(e) == "table" and str(e.link)
    if (id or link) and (not rolls or #rolls < 30) then
      local all, win = {}, str(e.winner)
      for _, p in ipairs(tbl(e.p) or {}) do
        if #all < 10 and type(p) == "table" and str(p.n) then all[#all + 1] = { n = p.n, c = str(p.c), s = CHOICE[p.k], r = int(p.r) } end
      end
      local w
      for _, p in ipairs(all) do if win and p.n == win then w = p end end
      rolls = rolls or {}
      rolls[#rolls + 1] = { k = "ofa:" .. i, l = link or ("item:" .. id), w = win, c = w and w.c, s = w and w.s, r = w and w.r, all = all }
    end
  end
  local full = (r.done and r.t1) and true or false
  return { rolls = rolls, zid = zid, at = t0, d = math.max(0, stop - s), full = full, boss = nk, xp = xp, gold = math.max(0, tonumber(r.gold) or 0),
    deaths = math.max(0, int(r.deaths) or 0), kills = next(out) and out or nil, items = notable(r), group = math.max(group, 1), drops = drops }
end
local MAX_RUNS = 50
local function importRuns()
  local src = tbl(C().runs)
  if not (src and #src > 0) then return end
  local c = ns.ConfortChar()
  c.runs, c.runBest = c.runs or {}, c.runBest or {}
  local runs, add = c.runs, {}
  for _, r in ipairs(src) do
    local x = tbl(r) and runOf(r)
    if x then
      local twin = false -- (la même course déjà notée ici : FORGEVER tournait à côté)
      for _, y in ipairs(runs) do if y.zid == x.zid and math.abs((y.at or 0) - x.at) < 300 then twin = true break end end
      if not twin then add[#add + 1] = x end
    end
  end
  table.sort(add, function(a, b) return a.at > b.at end)
  local n = 0
  for _, x in ipairs(add) do
    if #runs >= MAX_RUNS then break end
    runs[#runs + 1] = x
    n = n + 1
    -- Record : le plus court des deux (rien n'est perdu)
    if x.full and x.d > 0 and (c.runBest[x.zid] == nil or x.d < c.runBest[x.zid]) then
      c.runBest[x.zid] = x.d
      -- (l'heure de chaque boss de ce record : l'écart au record se voit dès la prochaine course)
      if x.kills then c.runBestKills = c.runBestKills or {}; c.runBestKills[x.zid] = x.kills end
    end
  end
  table.sort(runs, function(a, b) return (a.at or 0) > (b.at or 0) end)
  note(n, "course de donjon", "courses de donjon")
end

---------------------------------------------------------------------------
-- Vols : maîtres de vol appris (par carte), durées de vol entre deux maîtres
---------------------------------------------------------------------------
local function importFlightsKnown()
  local taxi = tbl(C().taxi)
  local known = taxi and tbl(taxi.known)
  local side = mySide()
  if not (known and side and ns.LIEUX and ns.LIEUX.vols) then return end
  -- OneForAll garde « carte:nom du maître de vol » ; FORGEVER, le numéro du maître. Sans le lien entre les deux, une
  -- carte ne compte que si tous ses maîtres de vol (de ton camp) y sont appris.
  local perMap = {}
  for k, on in pairs(known) do
    local map = on and int(tostring(k):match("^(%d+):"))
    if map then perMap[map] = (perMap[map] or 0) + 1 end
  end
  local druid, byMap = myClass() == "DRUID", {}
  for _, v in ipairs(ns.LIEUX.vols) do
    if type(v) == "table" and tostring(v[5] or ""):find(side, 1, true) and (not v[9] or druid) then
      byMap[v[2]] = byMap[v[2]] or {}
      table.insert(byMap[v[2]], v[1])
    end
  end
  local c = ns.ConfortChar()
  if type(c.vols) ~= "table" then c.vols = { known = {}, seen = {} } end
  c.vols.known = c.vols.known or {}
  local n = 0
  for map, count in pairs(perMap) do
    local nodes = byMap[map]
    if nodes and count >= #nodes then
      for _, node in ipairs(nodes) do if not c.vols.known[node] then c.vols.known[node] = true; n = n + 1 end end
    end
  end
  note(n, "maître de vol", "maîtres de vol")
end
local function importFlightTimes()
  local src = tbl(A().flightTimes)
  if not (src and ns.LIEUX and ns.LIEUX.vols) then return end
  -- Maître de vol par le nom de sa ville (« Gadgetzan, Tanaris » → Gadgetzan), en français ou en anglais
  local side, byCity = mySide(), {}
  for _, v in ipairs(ns.LIEUX.vols) do
    if type(v) == "table" and (not side or tostring(v[5] or ""):find(side, 1, true)) then
      for _, nm in ipairs({ v[7], v[8] }) do
        if str(nm) then
          local k = ns.Fold(nm:match("^(.-),") or nm)
          if byCity[k] and byCity[k] ~= v[1] then byCity[k] = false elseif byCity[k] == nil then byCity[k] = v[1] end
        end
      end
    end
  end
  local function node(name) return byCity[ns.Fold(name:match("^(.-),") or name)] or nil end
  local db = ns.db
  if type(db.confortVols) ~= "table" then db.confortVols = { t = {} } end
  if db.confortVols.v ~= 2 then db.confortVols.k, db.confortVols.v = 1, 2 end
  db.confortVols.t = db.confortVols.t or {}
  local t, n = db.confortVols.t, 0
  for k, secs in pairs(src) do
    local a, b = tostring(k):match("^(.-)>(.+)$")
    local na, nb = a and node(a), b and node(b)
    secs = tonumber(secs)
    if na and nb and na ~= nb and secs and secs > 5 and t[na .. ">" .. nb] == nil then
      t[na .. ">" .. nb] = math.floor(secs * 10 + 0.5) / 10
      n = n + 1
    end
  end
  note(n, "durée de vol", "durées de vol")
end

---------------------------------------------------------------------------
-- Livres de bibliothèque marqués « rapportés », familiers du chasseur, quêtes enlevées de la préparation des donjons
---------------------------------------------------------------------------
local function importBooks()
  local cdb, adb = C(), A()
  local lists = { cdb.manualDone, cdb.confirmedDone }
  if not (tbl(cdb.manualDone) or tbl(cdb.confirmedDone)) then lists = { adb.manualDone, adb.confirmedDone } end -- (anciennes versions)
  local questOf = {}
  for _, b in ipairs(ns.LIEUX and ns.LIEUX.livres or {}) do if type(b) == "table" and b[2] then questOf[b[2]] = b[1] end end
  local c = ns.ConfortChar()
  c.booksMarked = c.booksMarked or {}
  local n = 0
  for _, l in ipairs(lists) do
    for item, on in pairs(tbl(l) or {}) do
      local q = on and questOf[int(item) or 0]
      if q and not c.booksMarked[q] then c.booksMarked[q] = true; n = n + 1 end
    end
  end
  note(n, "livre rapporté", "livres rapportés")
end

local PET_FAMILIES = { Bat = true, Bear = true, ["Bird of Prey"] = true, Boar = true, ["Carrion Bird"] = true, Cat = true, ["Core Hound"] = true,
  Crab = true, Crocolisk = true, Fox = true, Gorilla = true, Hyena = true, Raptor = true, Scorpid = true, Spider = true, Tallstrider = true,
  Turtle = true, ["Wind Serpent"] = true, Wolf = true }
local function importPets()
  local cdb, c = C(), ns.ConfortChar()
  local abil, n = tbl(cdb.petAbilities), 0
  if abil then
    c.petLearned = c.petLearned or {}
    for _, d in ipairs(ns.PET_TEACH or {}) do
      local ranks = type(d) == "table" and tbl(abil[d[1]])
      if ranks then
        local spells = {}
        for id in tostring(d[4] or ""):gmatch("%d+") do spells[#spells + 1] = tonumber(id) end
        for rank, on in pairs(ranks) do
          local id = on and spells[int(rank) or 0]
          if id and not c.petLearned[id] then c.petLearned[id] = true; n = n + 1 end
        end
      end
    end
    -- Techniques du maître des familiers (résistances, Grondement, Endurance…) : leurs rangs dans la liste complète
    for _, d in ipairs(ns.PET_ABILITIES or {}) do
      local ranks = type(d) == "table" and d[3] == "t" and tbl(abil[d[1]])
      if ranks and type(d.r) == "table" then
        for rank, on in pairs(ranks) do
          local row = on and d.r[int(rank) or 0]
          local id = type(row) == "table" and int(row[4])
          if id and not c.petLearned[id] then c.petLearned[id] = true; n = n + 1 end
        end
      end
    end
  end
  note(n, "technique de familier", "techniques de familier")
  -- Grimoires du démoniste : sorts que ton démon connaissait là-bas (CharDB.demonKnown[sort]). Succube et incube lisent
  -- le même grimoire et l'ancien addon ne les séparait pas : ceux-là seront relus la prochaine fois que tu l'invoques
  local dk, nt = tbl(cdb.demonKnown), 0
  if dk and ns.TomeList then
    c.tomesLearned = c.tomesLearned or {}
    for _, t in ipairs(ns.TomeList()) do
      if t.spell and dk[t.spell] and t.family ~= "Succubus" and t.family ~= "Incubus" and not c.tomesLearned[t.key] then c.tomesLearned[t.key] = true; nt = nt + 1 end
    end
  end
  note(nt, "grimoire de ton démon", "grimoires de tes démons")
  -- Écurie : familles (pour l'alerte) et la liste des familiers avec leur niveau (page Familiers), si FORGEVER ne l'a
  -- pas encore lue lui-même
  local m, stable = 0, {}
  for _, p in ipairs(tbl(cdb.stablePets) or {}) do
    local fam = type(p) == "table" and str(p.family)
    if fam and PET_FAMILIES[fam] then
      c.petFamilies = c.petFamilies or {}
      if c.petFamilies[fam] == nil then c.petFamilies[fam] = str(p.name) or fam; m = m + 1 end
      stable[#stable + 1] = { name = str(p.name) or fam, level = int(p.level), family = fam }
    end
  end
  if #stable > 0 and c.petStable == nil then c.petStable = stable end
  note(m, "familier de l'écurie", "familiers de l'écurie")
end
local function importPetIgnore()
  local src = tbl(A().petAlertIgnore)
  if not (src and ns.PetAlertIgnored) then return end
  ns.PetAlertIgnored("Cower") -- (crée la liste de départ de FORGEVER)
  local n = 0
  for k, on in pairs(src) do
    -- (« toi » : tu l'as choisi, comme le bouton « Ignorer cette technique » ; Dérobade est déjà ignorée au départ)
    if str(k) and on and not ns.db.petAlertIgnore[k] then ns.db.petAlertIgnore[k] = (k == "Cower") or "toi"; n = n + 1 end
  end
  noteIf(n > 0, "tes techniques sans alerte")
end

local function importPrepHide()
  local src = tbl(C().questPrepSkip)
  if not src then return end
  ns.db.prepHide = ns.db.prepHide or {}
  ns.db.prepHide[ns.charKey] = ns.db.prepHide[ns.charKey] or {}
  local hide, n = ns.db.prepHide[ns.charKey], 0
  for _, l in pairs(src) do
    for q, on in pairs(tbl(l) or {}) do
      q = int(q)
      if q and on and not hide[q] then hide[q] = true; n = n + 1 end
    end
  end
  note(n, "quête enlevée", "quêtes enlevées")
end

---------------------------------------------------------------------------
-- Réaux de Terremine : boss qui en donnent, prix chez Pix, ce que ce personnage a reçu aujourd'hui
---------------------------------------------------------------------------
local function realsStore()
  ns.db.reals = ns.db.reals or {}
  local s = ns.db.reals
  s.gives, s.none, s.costs, s.days = s.gives or {}, s.none or {}, s.costs or {}, s.days or {}
  return s
end
local function importRealsAccount()
  local src = tbl(A().reals)
  if not src then return end
  local s, n = realsStore(), 0
  for npc, v in pairs(tbl(src.bosses) or {}) do
    npc, v = int(npc), tonumber(v)
    if npc and v then
      if v > 0 and s.gives[npc] == nil then s.gives[npc], s.none[npc] = v, nil; n = n + 1
      elseif v == 0 and s.gives[npc] == nil and s.none[npc] == nil then s.none[npc] = 1; n = n + 1 end
    end
  end
  for id, v in pairs(tbl(src.costs) or {}) do
    id, v = int(id), tonumber(v)
    if id and v and v > 0 and s.costs[id] == nil then s.costs[id] = v; n = n + 1 end
  end
  noteIf(n > 0, "tes Réaux")
end
local function importRealsDay()
  local src = tbl(C().reals)
  local reset = src and tonumber(src.reset)
  local t = ns.ServerNow and ns.ServerNow() or now()
  if not (reset and reset > t and tbl(src.got)) then return end -- (journée finie : rien à garder)
  local s = realsStore()
  local d = s.days[ns.charKey]
  if not d or t >= (d.reset or 0) then d = { reset = reset, got = {} }; s.days[ns.charKey] = d end
  d.got = d.got or {}
  local n = 0
  for npc, v in pairs(src.got) do
    npc, v = int(npc), tonumber(v)
    if npc and v and d.got[npc] == nil then d.got[npc] = v; n = n + 1 end
  end
  noteIf(n > 0, "tes Réaux du jour")
end

---------------------------------------------------------------------------
-- Métiers : prix des marchands, recettes favorites, liste de courses
---------------------------------------------------------------------------
local function importVendorPrices()
  local src = tbl(A().merchantPrices)
  if not src then return end
  ns.db.syncVendor = ns.db.syncVendor or {}
  local n = 0
  for id, p in pairs(src) do
    id, p = int(id), int(p)
    if id and p and p > 0 and ns.db.syncVendor[id] == nil then ns.db.syncVendor[id] = p .. "~~"; n = n + 1 end
  end
  noteIf(n > 0, "tes prix des marchands")
end
local function importFavorites()
  local src = tbl(A().recipeFavorites)
  if not src then return end
  ns.db.favRecipes = ns.db.favRecipes or {}
  local n = 0
  for _, l in pairs(src) do
    for spell, on in pairs(tbl(l) or {}) do
      spell = int(spell)
      if spell and on and not ns.db.favRecipes[spell] then ns.db.favRecipes[spell] = true; n = n + 1 end
    end
  end
  note(n, "recette favorite", "recettes favorites")
end
local function importCraftList()
  local src = tbl(A().craftList)
  if not (src and ns.CraftListSet and ns.CraftListGet) then return end
  local n = 0
  for _, x in ipairs(src) do
    local spell, items = type(x) == "table" and int(x.s), type(x) == "table" and tonumber(x.n)
    -- (là-bas un nombre d'objets, ici un nombre de fabrications)
    if spell and items and items > 0 and ns:CraftListGet(spell) == 0 then
      local e = ns.RecipeBySpell and ns:RecipeBySpell(spell)
      ns:CraftListSet(spell, math.ceil(items / math.max(1, e and e.made or 1)))
      if ns:CraftListGet(spell) > 0 then n = n + 1 end
    end
  end
  note(n, "fabrication de ta liste de courses", "fabrications de ta liste de courses")
end

---------------------------------------------------------------------------
-- Ton budget de l'hôtel des ventes (bonnes affaires), ta banque si FORGEVER ne l'a pas encore vue
---------------------------------------------------------------------------
local function importBudget()
  local cdb = C()
  local max = tonumber(cdb.cheapMax)
  if ns.db.ahBudget ~= nil or not max or max <= 0 then return end
  -- (montant exact, en or : la page accepte un budget libre, même quelques pièces d'argent)
  local gold = cdb.cheapGold and max or max / 100
  ns.db.ahBudget = math.floor(gold * 100 + 0.5) / 100
  noteIf(true, "ton budget à l'hôtel des ventes")
end
local function copyCounts(t)
  local out, n = {}, 0
  for id, k in pairs(tbl(t) or {}) do
    id, k = int(id), int(k)
    if id and k and k > 0 then out[id] = k; n = n + 1 end
  end
  return out, n
end
local function importBank()
  local guid = myGUID()
  local me = guid and tbl(tbl(A().chars) and A().chars[guid])
  if not (me and tbl(me.bank) and ns.MyInventory) then return end
  local r = ns:MyInventory()
  if next(r.bank or {}) or r.bankT then return end -- (FORGEVER a déjà vu ta banque)
  local items, n = copyCounts(me.bank)
  if n == 0 then return end
  r.bank, r.bankT = items, tonumber(me.bankAt) or nil
  noteIf(true, "le contenu de ta banque")
end

---------------------------------------------------------------------------
-- Tes autres personnages : fiche (classe, niveau, lieu, or, sacs, banque, équipement, réputations), souhaits,
-- personnages cachés, recharges de métier, recettes connues
---------------------------------------------------------------------------
-- Clé FORGEVER d'un personnage du compte : son nom complet s'il est connu, sinon son prénom (Core.lua déplace les
-- données vers le nom complet à sa prochaine connexion). Une clé déjà utilisée ici est reprise telle quelle.
local PER_CHAR = { "chars", "inv", "charMore", "cds", "gearSets", "wish", "history" }
local function knownKey(k)
  for _, t in ipairs(PER_CHAR) do if type(ns.db[t]) == "table" and ns.db[t][k] ~= nil then return true end end
  return false
end
local function keyOf(d)
  local name = d and str(d.name)
  if not name then return nil end
  local r = type(d.realm) == "string" and d.realm or realm()
  local full = str(d.full)
  if full and ns.FirstName(full) ~= name then full = nil end
  local kFull, kFirst = full and (full .. "-" .. r) or nil, name .. "-" .. r
  if kFull and knownKey(kFull) then return kFull, true end
  if knownKey(kFirst) then return kFirst, true end
  return kFull or kFirst, false
end
ns._OfaKeyOf = keyOf -- (tests)

-- Métiers d'un personnage là-bas ({ { nom, rang, max } }) → comme les fiches ici ({ { n, r, m } })
local function profsOf(list)
  local out = {}
  for _, p in ipairs(tbl(list) or {}) do
    local nm, r, m = type(p) == "table" and str(p[1] or p.name), type(p) == "table" and tonumber(p[2] or p.rank), type(p) == "table" and tonumber(p[3] or p.max)
    if nm and r then out[#out + 1] = { n = nm, r = r, m = m or 0 } end
  end
  return #out > 0 and out or nil
end
local function altRecord(guid, d, key)
  local db = ns.db
  local money = tbl(tbl(A().infoGold) and A().infoGold[guid])
  db.chars = db.chars or {}
  db.chars[key] = { class = str(d.class), level = int(d.lv), t = int(d.seen) }
  db.inv = db.inv or {}
  local bags = copyCounts(d.bags)
  local bank, nb = copyCounts(d.bank)
  db.inv[key] = { bags = bags, bank = bank, bankT = nb > 0 and int(d.bankAt) or nil, class = str(d.class), level = int(d.lv),
    faction = str(d.faction), money = money and int(money[1]) or nil, t = int(d.seen) }
  local gear, reps = {}, {}
  for slot, it in pairs(tbl(d.gear) or {}) do
    slot = int(slot)
    if slot and type(it) == "string" and it:find("item:%d+") then gear[slot] = it end
  end
  for _, f in ipairs(tbl(d.rep) or {}) do
    local id, st = type(f) == "table" and int(f.id), type(f) == "table" and int(f.st)
    if id and st and st ~= 4 then reps[id] = st end
  end
  db.charMore = db.charMore or {}
  db.charMore[key] = { level = int(d.lv), xp = tonumber(d.xp), xpMax = tonumber(d.xpMax), rested = tonumber(d.rested),
    resting = d.resting and true or false, zone = str(d.zone), gear = gear, reps = reps, t = int(d.seen), profs = profsOf(d.profs) }
end
-- Personnage déjà connu ici : seulement ce qui manque (détail jamais lu, car l'option était coupée ; banque jamais ouverte)
local function altFill(guid, d, key)
  local db, n = ns.db, 0
  db.charMore = db.charMore or {}
  if db.charMore[key] == nil and (int(d.lv) or str(d.zone)) then
    local keep = { chars = db.chars and db.chars[key], inv = db.inv and db.inv[key] }
    altRecord(guid, d, key)
    db.chars[key], db.inv[key] = keep.chars or db.chars[key], keep.inv or db.inv[key]
    n = n + 1
  elseif type(db.charMore[key]) == "table" and db.charMore[key].profs == nil then
    db.charMore[key].profs = profsOf(d.profs)
  end
  db.inv = db.inv or {}
  local bank, nb = copyCounts(d.bank)
  if db.inv[key] == nil and nb > 0 then
    db.inv[key] = { bags = copyCounts(d.bags), class = str(d.class), level = int(d.lv), faction = str(d.faction), t = int(d.seen) }
  end
  local inv = db.inv[key]
  if type(inv) == "table" and nb > 0 and not (type(inv.bank) == "table" and next(inv.bank)) then inv.bank, inv.bankT = bank, int(d.bankAt); n = n + 1 end
  return n
end

-- Recharges : arcanite seulement pour qui la connaît, étoffe lunaire, tamis à sel ; les autres recettes d'alchimie
-- partagent le temps des transmutations (Cooldowns.lua) et ne sont pas reprises
local alchemy
local function isAlchemy(spell)
  if not alchemy then
    alchemy = {}
    for _, row in ipairs(ns.RECIPES and ns.RECIPES[171] or {}) do
      local id = type(row) == "string" and tonumber(row:match("^(%d+)"))
      if id then alchemy[id] = true end
    end
    for _, x in ipairs(ns.CD_SPELLS or {}) do if x.key == "tr" then for _, id in ipairs(x.spells) do alchemy[id] = true end end end
  end
  return alchemy[spell]
end
local function importCooldowns(guid, e, key, knowsArcanite)
  local cds = tbl(e.cds)
  if not cds then return 0 end
  local t = tbl(ns.db.cds) and tbl(ns.db.cds[key]) or {}
  local n, at = 0, now()
  local names = tbl(e.names) or {}
  for g, ready in pairs(cds) do
    ready = tonumber(ready)
    local k, rec
    if g == "transmute" then
      if int(names.transmute) == 17187 or knowsArcanite then k, rec = "tr", { id = 17187 } end
    elseif int(g) == 18560 then k, rec = "moon", { id = 18560 }
    elseif int(g) == 19566 then k, rec = "salt", { item = 15846 }
    elseif int(g) and not isAlchemy(int(g)) then k, rec = "s" .. int(g), { id = int(g) }
    end
    if k and ready and t[k] == nil then
      rec.e = ready > at and ready or 0
      t[k] = rec
      n = n + 1
    end
  end
  if n > 0 then ns.db.cds = ns.db.cds or {}; ns.db.cds[key] = t end
  return n
end

-- Recettes connues d'un autre personnage : son nom sur la recette (« qui sait la faire »)
local LINE_OF = { Alchemy = 171, Blacksmithing = 164, Enchanting = 333, Engineering = 202, Leatherworking = 165, Tailoring = 197,
  Cooking = 185, ["First Aid"] = 129, Mining = 186, Herbalism = 182, Skinning = 393, Fishing = 356 }
local function importRecipes(list, key)
  ns.db.crafts = ns.db.crafts or {}
  local crafts, n = ns.db.crafts, 0
  for prof, spells in pairs(list) do
    local line = type(prof) == "string" and LINE_OF[prof]
    for spell, on in pairs(line and tbl(spells) or {}) do
      local e = on and int(spell) and ns.RecipeBySpell and ns:RecipeBySpell(int(spell))
      if e then
        local k = e.item or ("s" .. e.spell)
        local r = crafts[k]
        if type(r) ~= "table" then
          local reag = {}
          for i = 1, #(e.reag or {}), 2 do reag[e.reag[i]] = e.reag[i + 1] end
          r = { p = ns.RecipeLineName and ns.RecipeLineName(line) or nil, m = e.made or 1, r = reag, t = now(), by = {} }
          crafts[k] = r
        end
        r.by = r.by or {}
        if not r.by[key] then r.by[key] = true; n = n + 1 end
      end
    end
  end
  return n
end

local function importAlts()
  local adb, me = A(), myGUID()
  local chars, cdInfo, recipes = tbl(adb.chars) or {}, tbl(adb.profCD) or {}, tbl(adb.altRecipes) or {}
  local nAlts, nCd, nRec, nWish, nFill, nEnch = 0, 0, 0, 0, 0, 0
  local keyOfGuid = {} -- [GUID] = { clé, déjà connu ici }
  local function resolve(guid, d)
    local x = keyOfGuid[guid]
    if not x then
      local info = tbl(chars[guid]) or {}
      local base = { name = str(info.name) or (d and str(d.name)), realm = info.realm or (d and d.realm), full = info.full or (d and d.full) }
      local key, known = keyOf(base)
      if key == ns.charKey then key = nil end
      x = { key or false, known }
      keyOfGuid[guid] = x
    end
    return x[1] or nil, x[2]
  end
  for guid, d in pairs(chars) do
    d = tbl(d)
    if d and guid ~= me then
      local key, known = resolve(guid, d)
      if key then
        if not known then altRecord(guid, d, key); nAlts = nAlts + 1 else nFill = nFill + altFill(guid, d, key) end
        -- Nom de famille (Forever) : retrouvé même quand le jeu ne le donne pas tout de suite
        local last = str(d.full) and d.full:match("^%S+%s+(.+)$")
        if last and ns.FirstName(d.full) == d.name then
          ns.db.surnames = ns.db.surnames or {}
          if ns.db.surnames[guid] == nil then ns.db.surnames[guid] = last end
        end
        if tbl(d.wish) then
          ns.db.wish = ns.db.wish or {}
          ns.db.wish[key] = ns.db.wish[key] or {}
          for id, on in pairs(d.wish) do
            id = int(id)
            if id and on and not ns.db.wish[key][id] then ns.db.wish[key][id] = true; nWish = nWish + 1 end
          end
          nEnch = nEnch + importEnchantWishes(d.wish, key)
        end
      end
    end
  end
  for guid, mode in pairs(tbl(adb.whoHidden) or {}) do
    local key = guid ~= me and tbl(chars[guid]) and resolve(guid)
    if key and (mode == "login" or mode == "perm") then
      ns.db.charsHidden = ns.db.charsHidden or {}
      if ns.db.charsHidden[key] == nil then ns.db.charsHidden[key] = mode end
    end
  end
  for guid, e in pairs(cdInfo) do
    e = tbl(e)
    local key = e and guid ~= me and resolve(guid, e)
    if key then
      local alch = tbl(recipes[guid]) and tbl(recipes[guid].Alchemy)
      nCd = nCd + importCooldowns(guid, e, key, alch and alch[17187] and true or false)
    end
  end
  for guid, list in pairs(recipes) do
    list = tbl(list)
    local key = list and guid ~= me and resolve(guid, list)
    if key then nRec = nRec + importRecipes(list, key) end
  end
  note(nAlts, "autre personnage", "autres personnages")
  noteIf(nFill > 0, "le détail de tes autres personnages")
  note(nWish, "souhait de tes autres personnages", "souhaits de tes autres personnages")
  note(nEnch, "enchantement visé", "enchantements visés")
  note(nCd, "recharge de métier", "recharges de métier")
  note(nRec, "recette de tes autres personnages", "recettes de tes autres personnages")
end

---------------------------------------------------------------------------
-- Boutons de la minicarte : ceux laissés sur la minicarte, leur ordre dans la barre
---------------------------------------------------------------------------
local function importMinimap()
  local q, done = qol(), false
  if tbl(q.mmKeep) then
    ns.db.confortBar = ns.db.confortBar or {}
    ns.db.confortBar.keep = ns.db.confortBar.keep or {}
    for name, on in pairs(q.mmKeep) do
      if str(name) and on and not ns.db.confortBar.keep[name] then ns.db.confortBar.keep[name] = true; done = true end
    end
  end
  if tbl(q.mmOrder) and ns.db.mmOrder == nil then
    local order = {}
    for _, name in ipairs(q.mmOrder) do if str(name) then order[#order + 1] = name end end
    if #order > 0 then ns.db.mmOrder = order; done = true end
  end
  noteIf(done, "tes boutons de la minicarte")
end

---------------------------------------------------------------------------
-- Plans de talents : ses deux plans par classe (et le plan en cours) dans les deux plans de FORGEVER qui sont vides.
-- OneForAll les garde par nœud de l'arbre du jeu : le jeu dit quel sort est derrière chaque nœud, et FORGEVER
-- retrouve son talent par ce sort. Un point refusé par les règles (rangée, prérequis) est laissé de côté.
---------------------------------------------------------------------------
local function call(fn, ...)
  if not fn then return nil end
  local ok, a = pcall(fn, ...)
  if ok then return a end
end
local function traitConfig()
  local S = C_SpecializationInfo
  if S and S.GetActiveSpecGroup and S.GetCombatConfigIDForSpecGroup then
    local g = call(S.GetActiveSpecGroup)
    local c = type(g) == "number" and call(S.GetCombatConfigIDForSpecGroup, g)
    if type(c) == "number" then return c end
  end
  local c = C_ClassTalents and call(C_ClassTalents.GetActiveConfigID)
  if type(c) == "number" then return c end
end
local function spellOfNode(config, node, entry)
  local T = C_Traits
  if not (T and config) then return nil end
  if not int(entry) then
    local ni = call(T.GetNodeInfo, config, node)
    if type(ni) == "table" then entry = (type(ni.activeEntry) == "table" and ni.activeEntry.entryID) or (type(ni.entryIDs) == "table" and ni.entryIDs[1]) end
  end
  local e = int(entry) and call(T.GetEntryInfo, config, int(entry))
  local d = type(e) == "table" and e.definitionID and call(T.GetDefinitionInfo, e.definitionID)
  return type(d) == "table" and int(d.spellID or d.overriddenSpellID) or nil
end
local function codesOf(token, st, config, trees)
  local bySpell, byName = {}, {}
  for _, e in ipairs(trees.all) do
    if e.spell then bySpell[e.spell] = e.code; local nm = spellName(e.spell); if nm then byName[nm] = byName[nm] or e.code end end
  end
  local ranks, entries, memo = tbl(st.ranks) or {}, tbl(st.entries) or {}, {}
  local function code(node)
    if memo[node] == nil then
      local sp = spellOfNode(config, node, entries[node])
      memo[node] = sp and (bySpell[sp] or byName[spellName(sp) or ""]) or false
    end
    return memo[node] or nil
  end
  local seq, used = {}, {}
  for _, node in ipairs(tbl(st.order) or {}) do
    local c, k = code(node), (used[node] or 0) + 1
    if c and k <= (int(ranks[node]) or 0) then used[node] = k; seq[#seq + 1] = c end
  end
  -- Points sans ordre (anciennes versions) : rangée par rangée
  local rest = {}
  for node, r in pairs(ranks) do
    local c, left = code(node), (int(r) or 0) - (used[node] or 0)
    if c and left > 0 then rest[#rest + 1] = { e = trees.all[c], n = left } end
  end
  table.sort(rest, function(a, b)
    if a.e.tier ~= b.e.tier then return a.e.tier < b.e.tier end
    if a.e.tab ~= b.e.tab then return a.e.tab < b.e.tab end
    return a.e.column < b.e.column
  end)
  for _, x in ipairs(rest) do for _ = 1, x.n do seq[#seq + 1] = x.e.code end end
  return seq
end
-- Les talents d'une autre classe ne se lisent que dans l'aperçu d'arbre du jeu (celui d'un lien de talents) : lecture
-- seule, rien n'est appris ni changé
local function viewConfig(token, d)
  local view = Constants and Constants.TraitConsts and Constants.TraitConsts.VIEW_TRAIT_CONFIG_ID
  local CT = C_ClassTalents
  if not (view and d and d.id and CT and CT.InitializeViewLoadout and CT.ViewLoadout and GetSpecializationInfoForClassID) then return nil end
  local spec = call(GetSpecializationInfoForClassID, d.id, 1)
  if type(spec) == "number" and pcall(CT.InitializeViewLoadout, spec, 60) then
    local ok, res = pcall(CT.ViewLoadout, {})
    if ok and res ~= false then return view end
  end
end
local function importTalents()
  local plans, presets = tbl(A().talentPlans) or {}, tbl(A().talentPresets) or {}
  if not (next(plans) or next(presets)) or not (ns.TALENT_CLASSES and ns.TalentPlanOf and ns.TalentPlanAdd) then return end
  -- Arbres du jeu pas encore prêts, ou en combat : repris à la prochaine connexion
  local mine, n = traitConfig(), 0
  if not mine or (InCombatLockdown and InCombatLockdown()) then return "later" end
  local _, myToken = UnitClass("player")
  for token, d in pairs(ns.TALENT_CLASSES) do
    local id = d.id
    local cands = {}
    for _, p in ipairs(tbl(presets[id]) or {}) do cands[#cands + 1] = p end
    cands[#cands + 1] = plans[id]
    local trees = (#cands > 0) and ns.TalentClassTrees(token)
    local config = trees and (token == myToken and mine or viewConfig(token, d))
    if trees and config then
      local seen = {}
      for slot = 1, 2 do
        local s = ns.db.talentPlanner and ns.db.talentPlanner[token]
        if not (s and s[slot] and #(s[slot].order or {}) > 0) then
          -- Premier plan de là-bas pas encore repris, qui donne au moins un point
          local seq
          while #cands > 0 and not seq do
            local st = tbl(table.remove(cands, 1))
            local x = st and codesOf(token, st, config, trees)
            local sig = x and table.concat(x, ",")
            if x and #x > 0 and not seen[sig] then seen[sig] = true; seq = x end
          end
          if not seq then break end
          local was = ns.TalentPlanSlot(token)
          ns.TalentPlanSlot(token, slot)
          local added = 0
          for _, c in ipairs(seq) do if ns.TalentPlanAdd(token, c) then added = added + 1 end end
          ns.TalentPlanSlot(token, was)
          if added > 0 then n = n + 1 end
        end
      end
    end
  end
  note(n, "plan de talents", "plans de talents")
end

---------------------------------------------------------------------------
-- Plan de montée des métiers (OneForAllDB.skillUp, merchantLimited, trainerFees, craftMode ; OneForAllCharDB.skillUpPrep)
---------------------------------------------------------------------------
local PROF_LINE = { Alchemy = 171, Blacksmithing = 164, Enchanting = 333, Engineering = 202, Leatherworking = 165, Tailoring = 197,
  Cooking = 185, ["First Aid"] = 129, Mining = 186, Herbalism = 182, Skinning = 393, Fishing = 356 }
-- Ce qui vaut pour tout le compte : stock limité vu chez les marchands, prix des maîtres, intermédiaires à fabriquer
-- soi-même dans la liste de courses, « sans tes autres personnages »
local function importPlanAccount()
  local a, n = A(), 0
  ns.db.vendorLimited = tbl(ns.db.vendorLimited) or {}
  for id, v in pairs(tbl(a.merchantLimited) or {}) do
    id = int(id)
    if id and (v == true or v == "u") and ns.db.vendorLimited[id] == nil then ns.db.vendorLimited[id] = v; n = n + 1 end
  end
  ns.db.trainerCost = tbl(ns.db.trainerCost) or {}
  for _, fees in pairs(tbl(a.trainerFees) or {}) do
    for sp, cu in pairs(tbl(fees) or {}) do
      sp, cu = int(sp), int(cu)
      if sp and cu and cu >= 0 and ns.db.trainerCost[sp] == nil then ns.db.trainerCost[sp] = cu; n = n + 1 end
    end
  end
  ns.db.craftListMake = tbl(ns.db.craftListMake) or {}
  for id, mode in pairs(tbl(a.craftMode) or {}) do
    id = int(id)
    if id and mode == "craft" and ns.db.craftListMake[id] == nil then ns.db.craftListMake[id] = true; n = n + 1 end
  end
  local su = tbl(a.skillUp) or {}
  if su.noAlts == true and ns:Confort("planAlts") ~= false and ns.SetConfort then ns:SetConfort("planAlts", false); n = n + 1 end
  -- Recettes achetées à l'hôtel des ventes, aux marchands (allumées tant qu'elles ne valent pas false là-bas)
  local raw = ns.db.confort or {}
  if su.ah == false and raw.planBookAH == nil and ns.SetConfort then ns:SetConfort("planBookAH", false); n = n + 1 end
  if su.vendor == false and raw.planBookVendor == nil and ns.SetConfort then ns:SetConfort("planBookVendor", false); n = n + 1 end
  -- Liste de courses : sans les autres personnages, sans la banque non plus
  if raw.listCount == nil and ns.SetConfort then
    if a.craftNoAlts == true and a.craftNoBank == true then ns:SetConfort("listCount", "bags"); n = n + 1
    elseif a.craftNoAlts == true then ns:SetConfort("listCount", "char"); n = n + 1
    elseif a.craftNoBank == true then ns:SetConfort("listCount", "bagsAlts"); n = n + 1 end
  end
  -- Recettes de la guilde : les membres hors ligne aussi
  if a.recipeShowOffline == true and ns.db.craftOffline == nil then ns.db.craftOffline = true end
  -- Filtre des recettes (connues de toi, de ta guilde, ou des deux) : le même ici, des deux côtés de la page
  local kf = ({ mine = "mine", guild = "guild", both = "mineguild" })[a.recipeKnowFilter or ""]
  if kf then
    ns.db.craftBook = ns.db.craftBook or {}
    for _, sd in ipairs({ "perso", "guild" }) do
      local t = ns.db.craftBook[sd] or {}
      if t.v ~= 2 then t.v, t.sort, t.filter = 2, nil, nil end
      if t.filter == nil then t.filter = kf; n = n + 1 end
      ns.db.craftBook[sd] = t
    end
  end
  -- « Ne pas compter mes propres composants » : le coût du plan garde ce que tu as déjà
  if su.noOwn == true and ns:Confort("planOwnFree") ~= false and ns.SetConfort then ns:SetConfort("planOwnFree", false); n = n + 1 end
  -- Bénéfice minimum (en pièces d'argent là-bas) : le choix le plus proche ici, si tu n'en as jamais choisi
  local minS = tonumber((tbl(su.profitFilter) or {}).minS)
  if minS and minS > 0 and ns.SetConfort and (ns.db.confort or {}).profitMin == nil then
    local want, best = minS * 100
    for _, v in ipairs({ 100, 1000, 5000, 10000, 50000 }) do if not best or math.abs(v - want) < math.abs(best - want) then best = v end end
    ns:SetConfort("profitMin", best); n = n + 1
  end
  noteIf(n > 0, "relevés pour les métiers")
end
-- Ce qui vaut pour ce personnage : objectif de chaque métier, recettes écartées, acheter ou fabriquer un intermédiaire
-- Recettes de la guilde vues par ton ancien addon (sa liste « guildRecipes » : guilde > membre > métier anglais > sorts) :
-- gardées à part, en noms français et codes « s<sort> », comptées seulement pour les membres encore dans la guilde
-- (RecipeBook.lua, ns:GuildRecipeIndex). Ta propre fiche n'est pas reprise : FORGEVER lit tes métiers lui-même.
local OFA_GUILD_PROF = { Alchemy = "Alchimie", Blacksmithing = "Forge", Cooking = "Cuisine", Enchanting = "Enchantement",
  Engineering = "Ingénierie", FirstAid = "Secourisme", ["First Aid"] = "Secourisme", Leatherworking = "Travail du cuir", Tailoring = "Couture" }
local function importGuildRecipes()
  local n = 0
  for g, members in pairs(tbl(A().guildRecipes) or {}) do
    if type(g) == "string" and type(members) == "table" then
      local out = {}
      for name, rec in pairs(members) do
        if type(name) == "string" and type(rec) == "table" and rec.own ~= true then
          local r = {}
          for prof, spells in pairs(rec) do
            local fr = OFA_GUILD_PROF[prof]
            if fr and type(spells) == "table" then
              local codes = {}
              for id, on in pairs(spells) do id = int(id); if id and on then codes[#codes + 1] = "s" .. id end end
              table.sort(codes)
              if #codes > 0 then r[fr] = table.concat(codes, ","); n = n + 1 end
            end
          end
          if next(r) then out[name] = { t = int(rec.t) or 0, r = r } end
        end
      end
      if next(out) then
        ns.db.ofaGuildRecipes = tbl(ns.db.ofaGuildRecipes) or {}
        ns.db.ofaGuildRecipes[g] = out
      end
    end
  end
  noteIf(n > 0, "recettes de ta guilde")
end
local function importPlanChar()
  local su, n = tbl(A().skillUp) or {}, 0
  local to = ns.PlanTargets and ns.PlanTargets() or {}
  for prof, v in pairs(tbl(su.target) or {}) do
    local line, v2 = PROF_LINE[prof], int(v)
    if line and v2 and v2 >= 1 and v2 <= 300 and to[line] == nil then to[line] = v2; n = n + 1 end
  end
  local ign = ns.PlanIgnored and ns.PlanIgnored() or {}
  for _, list in pairs(tbl(su.skip) or {}) do
    for sp, on in pairs(tbl(list) or {}) do
      sp = int(sp)
      if sp and on and ign[sp] == nil then ign[sp] = true; n = n + 1 end
    end
  end
  local prep = ns.PlanPrep and ns.PlanPrep() or {}
  for _, list in pairs(tbl(C().skillUpPrep) or {}) do
    for id, how in pairs(tbl(list) or {}) do
      id = int(id)
      if id and (how == "buy" or how == "craft") and prep[id] == nil then prep[id] = how; n = n + 1 end
    end
  end
  noteIf(n > 0, "choix de ton plan de métier")
end

---------------------------------------------------------------------------
-- Liste des donjons (OneForAllDB.dungeonBrowse), ensembles de livres repliés, boss appris en jeu, place de la fenêtre
-- de préparation
---------------------------------------------------------------------------
local BAND = { ["10"] = { "b0", "b10" }, ["20"] = { "b20" }, ["30"] = { "b30" }, ["40"] = { "b40" }, ["50"] = { "b50" },
  r10 = { "r10" }, r20 = { "r20" }, r40 = { "r40" } }
local BOOK_SET = { starter = 1, l35 = 2, l45 = 3, l60 = 4 }
local function importDungeonList()
  local a, n = A(), 0
  local b = tbl(a.dungeonBrowse)
  if b then
    for src, dst in pairs({ collapsed = "instFold", hiddenBrackets = "instHidden" }) do
      for k, on in pairs(tbl(b[src]) or {}) do
        for _, band in ipairs(on == true and BAND[tostring(k)] or {}) do
          ns.db[dst] = tbl(ns.db[dst]) or {}
          if ns.db[dst][band] == nil then ns.db[dst][band] = true; n = n + 1 end
        end
      end
    end
    -- (là-bas la liste compacte est la vue de départ : tu la retrouves ici, sauf si tu avais pris les cartes)
    if b.tiles ~= true and ns.db.instLayout == nil then ns.db.instLayout = "list"; n = n + 1 end
  end
  for k, on in pairs(tbl(a.collapsedSets) or {}) do
    local i = BOOK_SET[k]
    if i and on then
      ns.db.bookSetsFold = tbl(ns.db.bookSetsFold) or {}
      if ns.db.bookSetsFold[i] == nil then ns.db.bookSetsFold[i] = true; n = n + 1 end
    end
  end
  for npc, d in pairs(tbl(a.bossInfo) or {}) do
    npc, d = int(npc), tbl(d)
    local raw = npc and ns.BOSS_INFO and ns.BOSS_INFO[npc]
    local lvl, typ = (raw or "||"):match("^([^|]*)|([^|]*)|")
    local l, t = d and int(d.level), d and str(d.ctype)
    if l and l <= 0 and l ~= -1 then l = nil end
    if npc and (l or t) and (lvl == "" or typ == "") then
      ns.db.bossInfo = tbl(ns.db.bossInfo) or {}
      local old = ns.db.bossInfo[npc] or {}
      ns.db.bossInfo[npc] = { lvl = old.lvl or (lvl == "" and l or nil), typ = old.typ or (typ == "" and t or nil) }
    end
  end
  local pos = tbl(a.questPrepPos)
  if pos and str(pos[1]) and str(pos[2]) and tonumber(pos[3]) and tonumber(pos[4]) and ns.db.prepWinPos == nil then
    ns.db.prepWinPos = { pos[1], pos[2], tonumber(pos[3]), tonumber(pos[4]) }
  end
  noteIf(n > 0, "la présentation de la liste des donjons")
end

---------------------------------------------------------------------------
-- Profils de réglages (OneForAllDB.profiles), celui du personnage (OneForAllCharDB.profile) ; « Default » est le profil
-- « Par défaut » d'ici, déjà fait de tes réglages repris
---------------------------------------------------------------------------
local function optsOf(q)
  local o = {}
  for from, to in pairs(OPTS) do
    local v = q[from]
    if v == nil then v = OPT_DEF[from] end
    -- (une option de là-bas peut en régler plusieurs ici, comme dans importOpts)
    if type(v) == "boolean" then for _, k in ipairs(type(to) == "table" and to or { to }) do o[k] = v end end
  end
  return o
end
local function importProfiles()
  local src, n = tbl(A().profiles), 0
  if not (src and ns._ProfileImport and ns._OfaProfileConfort) then return end
  for name, p in pairs(src) do
    p = tbl(p)
    if p and str(name) and name ~= "Default" then
      local q = tbl(p.qol) or {}
      if ns._ProfileImport(name, ns._OfaProfileConfort(q), optsOf(q)) then n = n + 1 end
    end
  end
  note(n, "profil de réglages", "profils de réglages")
end
local function importProfileChoice()
  local name = str(C().profile)
  if name and name ~= "Default" and ns._ProfileChoose then ns._ProfileChoose(name) end
end

---------------------------------------------------------------------------
-- Réglages gardés hors de ses options : version plus récente, nouveautés, réglages reçus d'un joueur, éléments de la
-- barre d'infos et leur ordre
---------------------------------------------------------------------------
local BAR = { clock = "time", fps = "fps", gold = "gold", bags = "bags", durability = "durability", xp = "xp", location = "zone",
  trainer = "spells", books = "books", xph = "xph", profcd = "cooldowns", hearth = "hearth", reagent = "reagent", guild = "guild",
  friends = "friends", mail = "mail", reals = "reals", gearsets = "gearset", spec = "spec", games = "games",
  -- (boutons des fenêtres du jeu)
  ["blz:character"] = "w_char", ["blz:spellbook"] = "w_spells", ["blz:talents"] = "w_talents", ["blz:quests"] = "w_quests",
  ["blz:map"] = "w_quests", ["blz:lfg"] = "w_lfd", ["blz:calendar"] = "w_calendar", ["blz:legacy"] = "w_legacy", ["blz:shop"] = "w_store" }
-- Couleur la plus proche parmi celles de la barre (qol.infoBarColor = { r, g, b })
local function nearestBarColor(c)
  local r, g, b = tonumber(c and (c.r or c[1])), tonumber(c and (c.g or c[2])), tonumber(c and (c.b or c[3]))
  if not (r and g and b and ns.BAR_RGB) then return nil end
  local best, bd
  for name, v in pairs(ns.BAR_RGB) do
    local d = (v[1] - r) ^ 2 + (v[2] - g) ^ 2 + (v[3] - b) ^ 2
    if not bd or d < bd then best, bd = name, d end
  end
  return best
end
local function importScalars()
  local a, n = A(), 0
  -- (là-bas, « version plus récente » et les nouveautés sont allumées tant qu'on ne les a pas coupées)
  if a.versionNotice ~= false and ns:Confort("versionNotice") ~= true and ns.SetConfort then ns:SetConfort("versionNotice", true); n = n + 1 end
  if a.newsPopup ~= false and ns.opts and ns.opts.updateNotes ~= true then ns.opts.updateNotes = true; n = n + 1 end
  if a.profileReceive == true and ns:Confort("profileReceive") ~= true and ns.SetConfort then ns:SetConfort("profileReceive", true); n = n + 1 end
  local list = tbl(qol().infoBarItems)
  ns.db.toolBar = tbl(ns.db.toolBar) or {}
  local bar = ns.db.toolBar
  if list and not (tbl(bar.items) and next(bar.items)) and bar.order == nil then
    local order, shown = {}, {}
    for _, k in ipairs(list) do
      local to = BAR[k]
      if to and not shown[to] then shown[to] = true; order[#order + 1] = to end
    end
    if #order > 0 then
      bar.items = {}
      for _, to in pairs(BAR) do bar.items[to] = shown[to] and true or false end
      bar.order = order
      n = n + 1
    end
  end
  -- Barre placée en bas de l'écran ou décalée là-bas (qol.infoBarEdge, infoBarX) : la même place ici
  local q = qol()
  if bar.pos == nil and (q.infoBarEdge == "BOTTOM" or tonumber(q.infoBarX)) and UIParent and UIParent.GetHeight then
    local h = tonumber(UIParent:GetHeight()) or 0
    if h < 200 then h = 768 end -- (taille de l'écran pas encore connue : celle par défaut du jeu)
    bar.pos = { math.floor(tonumber(q.infoBarX) or 0), q.infoBarEdge == "BOTTOM" and -math.floor(h - 24) or -2 }
    n = n + 1
  end
  local col = type(q.infoBarColor) == "table" and nearestBarColor(q.infoBarColor)
  if col and (ns.db.confort or {}).infoBarColor == nil and ns.SetConfort then ns:SetConfort("infoBarColor", col); n = n + 1 end
  noteIf(n > 0, "tes réglages de la barre et des mises à jour")
end

---------------------------------------------------------------------------
-- Faveur des marchands : ton objectif et tes cases (OneForAllCharDB.favorCalc*)
---------------------------------------------------------------------------
local function importFavor()
  -- (le calculateur de faveur range ses choix pour tout le compte : chaque personnage reçoit les mêmes)
  local cdb, c = A(), ns.ConfortChar()
  local want = int(cdb.favorCalcWant)
  if want and want > 0 and c.favorGoal == nil then c.favorGoal = math.min(ns.FAVOR_MAX or 6000, want) end
  if cdb.favorCalcNoOwn == true and c.favorNoOwn == nil then c.favorNoOwn = true end
  if cdb.favorCalcBonus == true and c.favorBonus == nil then c.favorBonus = true end
end

---------------------------------------------------------------------------
-- Prix vus au dernier scan de l'hôtel des ventes de ton royaume et de ton camp (OneForAllDB.ahScan), si FORGEVER n'a pas
-- encore fait le sien : ils servent tout de suite, avec leur âge, et le prochain scan les remplace
---------------------------------------------------------------------------
local function importAHScan()
  local all = tbl(A().ahScan)
  if not (all and ns.AHData) then return end
  local realm = (GetNormalizedRealmName and GetNormalizedRealmName()) or (GetRealmName and GetRealmName()) or ""
  local src = tbl(all[(realm ~= "" and realm or "?") .. "-" .. ((UnitFactionGroup and UnitFactionGroup("player")) or "?")])
  local t = src and int(src.t)
  if not (t and tbl(src.fixed)) then return end
  local d = ns:AHData(true)
  if (d.t or 0) > 0 or next(ns._AHCol(d.prices)) then return end
  local n = 0
  for id, cu in pairs(src.fixed) do
    id, cu = int(id), int(cu)
    if id and cu and cu > 0 then d.prices[id] = { p = cu, n = 1 }; n = n + 1 end
  end
  if n > 0 then d.t = t end
  noteIf(n > 0, "les prix de ton dernier scan de l'hôtel des ventes")
end

---------------------------------------------------------------------------
-- Recharges de métier que tu ne voulais pas voir annoncées (OneForAllDB.profCdOff) → ns.db.cdOff (Cooldowns.lua)
---------------------------------------------------------------------------
local CD_OFF = { transmute = "tr", [18560] = "moon", ["18560"] = "moon", [19566] = "salt", ["19566"] = "salt" }
local function importCdOff()
  local src = tbl(A().profCdOff)
  if not src then return end
  ns.db.cdOff = ns.db.cdOff or {}
  local n = 0
  for k, on in pairs(src) do
    local key = CD_OFF[k] or (int(k) and ("s" .. int(k)))
    if on and key and ns.db.cdOff[key] == nil then ns.db.cdOff[key] = true; n = n + 1 end
  end
  note(n, "recharge tue", "recharges tues")
end

---------------------------------------------------------------------------
-- Repris depuis le 20/12/2026 (relecture de OneForAll 6.19.1) : place de la fenêtre des bateaux ; pour le personnage,
-- quêtes répétables rendues, dernière page, ensemble de comparaison, enchantements étoilés
---------------------------------------------------------------------------
local function importDockPos()
  -- (OneForAllDB.dockTimerPos = { point, point de l'écran, x, y } : la même place ici)
  local dp = tbl(A().dockTimerPos)
  ns.db.confortPos = tbl(ns.db.confortPos) or {}
  if dp and str(dp[1]) and ns.db.confortPos.quai == nil then
    ns.db.confortPos.quai = { dp[1], str(dp[2]) or dp[1], tonumber(dp[3]) or 0, tonumber(dp[4]) or 0 }
    noteIf(true, "la place de la fenêtre des bateaux")
  end
end
-- Prix JcJ relevés chez les vendeurs (OneForAllDB.pvpCosts[objet] = { { quantité, icône }, … }) : même texte qu'ici,
-- la monnaie en icône (son nom n'était pas gardé) ; un prix déjà lu ici reste
local function importPvpCosts()
  local src, n = tbl(A().pvpCosts), 0
  if not src then return end
  ns.db.pvpCosts = tbl(ns.db.pvpCosts) or {}
  for id, list in pairs(src) do
    id = int(id)
    local parts = {}
    for _, p in ipairs(tbl(list) or {}) do
      local amount, icon = int(tbl(p) and p[1]), int(tbl(p) and p[2])
      if amount and amount > 0 and icon then parts[#parts + 1] = amount .. " |T" .. icon .. ":0|t" end
    end
    if id and #parts > 0 and ns.db.pvpCosts[id] == nil then ns.db.pvpCosts[id] = table.concat(parts, " + "); n = n + 1 end
  end
  note(n, "prix PvP", "prix PvP")
end
local LAST_TAB = { armory = "gear", dungeons = "instances", books = "books", pets = "pets", professions = "profs" }
local function importCharExtras()
  local cdb, n = C(), 0
  -- Quêtes de donjon répétables déjà rendues (OneForAllCharDB.repeatDone[quête] = true) : le jeu ne les marque jamais
  local c = ns.ConfortChar and ns.ConfortChar()
  for qid, on in pairs(tbl(cdb.repeatDone) or {}) do
    qid = int(qid)
    if c and qid and on and ns.REPEAT_DUNGEON_QUESTS and ns.REPEAT_DUNGEON_QUESTS[qid] then
      c.repQuests = tbl(c.repQuests) or {}
      if not c.repQuests[qid] then c.repQuests[qid] = now(); n = n + 1 end
    end
  end
  note(n, "quête répétable rendue", "quêtes répétables rendues")
  -- Dernière page ouverte là-bas (OneForAllCharDB.lastTab) : celle qui va avec ici, rouverte si tu le demandes
  local page = LAST_TAB[str(cdb.lastTab) or ""]
  if page and ns.db.hubLastPage == nil then ns.db.hubLastPage = page end
  -- Ensemble auquel ses infobulles comparaient (OneForAllCharDB.gearBase = son nom) : le même ici, si tu n'en as pas choisi
  local base, mine = str(cdb.gearBase), ns.db.gearSets and tbl(ns.db.gearSets[ns.charKey])
  if base and mine and ns.SetCompareSet and not (type(ns.db.compareSet) == "table" and ns.db.compareSet[ns.charKey]) then
    for k, set in pairs(mine) do
      if k == "n:" .. base or (type(set) == "table" and set.name == base) then ns:SetCompareSet(k); noteIf(true, "ensemble de comparaison"); break end
    end
  end
  -- Enchantements étoilés de ce personnage (sa fiche du compte, sinon l'ancienne liste)
  local me = tbl(A().chars) and myGUID() and tbl(A().chars[myGUID()])
  local list = (me and tbl(me.wish)) or tbl(cdb.wishlist)
  note(importEnchantWishes(list, ns.charKey), "enchantement visé", "enchantements visés")
end

---------------------------------------------------------------------------
-- Démarrage : au lancement des aides (ConfortStart), une fois les réglages et les listes de Confort.lua repris
---------------------------------------------------------------------------
local ACCOUNT = {
  { "opts", importOpts }, { "accountLists", importAccountLists }, { "origins", importOrigins }, { "places", importPlaces }, { "petIgnore", importPetIgnore }, { "minimap", importMinimap }, { "talents", importTalents },
  { "alts", importAlts }, { "flightTimes", importFlightTimes }, { "vendor", importVendorPrices }, { "reals", importRealsAccount },
  { "favorites", importFavorites }, { "craftList", importCraftList }, { "cdOff", importCdOff }, { "plan", importPlanAccount },
  { "dungeonList", importDungeonList }, { "guildRecipes", importGuildRecipes },
  { "profiles", importProfiles }, { "scalars", importScalars }, { "ah", importAHScan }, { "dockPos", importDockPos },
  { "pvpCosts", importPvpCosts },
}
local CHARACTER = {
  { "lists", importItemLists }, { "wish", importOldWishlist }, { "buffs", importBuffs }, { "gearSets", importGearSets },
  { "weights", importWeights }, { "gearSpec", importGearSpec }, { "runs", importRuns }, { "flights", importFlightsKnown }, { "books", importBooks },
  { "pets", importPets }, { "realsDay", importRealsDay }, { "prep", importPrepHide }, { "budget", importBudget }, { "bank", importBank }, { "plan", importPlanChar },
  { "profile", importProfileChoice }, { "favor", importFavor }, { "keys", importKeys },
  { "extras619", importCharExtras },
}
local function run(flags, parts)
  for _, p in ipairs(parts) do
    if not flags[p[1]] then
      flags[p[1]] = true
      local ok, err = pcall(p[2])
      if not ok then report(err)
      elseif err == "later" then flags[p[1]] = nil end -- (pas encore possible : retenté à la prochaine connexion)
    end
  end
end
function ns.ImportOneForAll()
  if not (ns.db and ns.charKey and ofaLoaded()) then return end
  -- (ce que Confort.lua vient de reprendre : dit dans le même message)
  got = ns._ofaGot or {}
  ns._ofaGot = nil
  ns.db.ofaImport = tbl(ns.db.ofaImport) or {}
  local c = ns.ConfortChar()
  c.ofaImport = tbl(c.ofaImport) or {}
  run(ns.db.ofaImport, ACCOUNT)
  run(c.ofaImport, CHARACTER)
  if #got > 0 and ns.Notice then ns.NoticeAuto("importSay", ns.Tr("Repris de ton ancien addon : ") .. table.concat(got, ", ")) end
  got = nil
end
if ns.ConfortAtStart then ns.ConfortAtStart(function() ns.ImportOneForAll() end) end
