local _, ns = ...

-- Cohabitation avec les autres addons (30/12/2026, grand chantier, point 7 ; « Cohabitation pour toutes les options ») :
-- quand un autre addon chargé fait la même chose qu'une de nos aides, un sujet « Cohabitation » des Réglages propose,
-- partie par partie : les deux (rien ne change), FORGEVER, ou l'autre addon. Ce choix revient sur celui du 10/12/2026
-- (« aucune cohabitation »), à la demande du joueur.
-- Règle : on ne touche jamais aux fichiers ni aux réglages de l'autre addon. « L'autre addon » coupe seulement notre
-- partie, sans changer nos réglages : ils reprennent tels quels dès que le choix change ou que l'autre addon s'en va.
-- Rien n'est décidé à la place du joueur : sans choix, les deux travaillent, comme avant.
--
-- Quelles aides pour quel addon : pour le premier de la liste, chaque réglage qui porte « ofa » (son équivalent exact,
-- relevé à l'import de ses réglages), plus ceux repris à l'import sous un autre nom. Pour les autres, d'après ce que chacun annonce faire sur sa page publique ; aucun
-- code, texte ni donnée n'en est repris, et leurs noms ne sont écrits ici que pour les reconnaître : à l'écran, c'est
-- le titre que le jeu donne à l'addon installé qui est montré.
local QUEST = { "questAreas", "questDropTip", "questLeftTip", "questMarks", "questXP", "autoAccept", "autoTurnIn" }
local AH = { "ahTab", "ahFullScan" }
local BAGS = { "bagView", "bagIlvl", "bagGreyJunk", "bagBoE", "bagSetMark", "bagUnusable" }
local RARES = { "rareAlert", "rareFaces", "rareDots", "rareChests", "rareMini" }
local NEIGHBOURS = {
  -- (keys : ses réglages repris à l'import sans porter « ofa », ImportOneForAll.lua)
  { dir = "OneForAll", ofa = true, keys = { "autoRepair", "sellJunk", "ahTab", "tooltipBis", "lootToast", "cdAlert", "tooltip", "bagArrows", "questReward",
    "dungeonWindow", "mapPins", "mapShare" } },
  { dir = "EasyWoW", keys = { "talentPlanNext", "ahOutbid", "questGroupTip", "homeNow", "arrow", "guildEventRemind", "raidReport" } },
  { dir = "Polestar", keys = { "arrow", "questDropTip", "questLeftTip", "questMarks", "questFaces", "autoSummon", "autoRes", "autoRelease", "breathAlert", "questItem" } },
  { dir = "Questie", keys = QUEST },
  { dir = "Leatrix_Plus", keys = { "autoAccept", "autoTurnIn", "autoRepair", "sellJunk", "autoRes", "autoRelease", "autoSummon", "inviteOn", "keywordOn", "duelOn",
    "hideErrors", "cameraZoom", "quickLoot", "copyChat", "tipMouse", "classColors", "durability", "mmSquare", "flightTimes", "moveWindows" } },
  { dir = "Leatrix_Maps", keys = { "mapFog", "mapFade", "mapZoneLevel", "mapLandmarks" } },
  { dir = "Auctionator", keys = AH }, { dir = "TradeSkillMaster", keys = AH }, { dir = "Auc-Advanced", keys = AH }, { dir = "aux-addon", keys = AH },
  { dir = "Baganator", keys = BAGS }, { dir = "Bagnon", keys = BAGS }, { dir = "AdiBags", keys = BAGS }, { dir = "ArkInventory", keys = BAGS }, { dir = "BetterBags", keys = BAGS },
  { dir = "RareScanner", keys = RARES }, { dir = "SilverDragon", keys = RARES },
  { dir = "WhatsTraining", keys = { "spellbookTrainer", "trainerAlert" } },
  { dir = "TomTom", keys = { "arrow" } },
  { dir = "GatherMate2", keys = { "gatherMap", "fishPools" } }, { dir = "Gatherer", keys = { "gatherMap" } },
  { dir = "DBM-Core", keys = { "bossAlert" } }, { dir = "BigWigs", keys = { "bossAlert" } },
  { dir = "ThreatClassic2", keys = { "threatBar" } }, { dir = "Omen", keys = { "threatBar" } },
  { dir = "BlizzMove", keys = { "moveWindows", "resizeWindows" } }, { dir = "MoveAnything", keys = { "moveWindows" } },
  { dir = "MinimapButtonButton", keys = { "mmCollect" } }, { dir = "MBB", keys = { "mmCollect" } }, { dir = "MinimapButtonBag", keys = { "mmCollect" } },
  { dir = "SexyMap", keys = { "mmSquare" } },
  { dir = "Prat-3.0", keys = { "copyChat", "chatHistory" } }, { dir = "Chatter", keys = { "copyChat", "chatHistory" } },
  { dir = "TipTac", keys = { "tipMouse" } },
  { dir = "HuntersFieldGuide", keys = { "petTrack", "petDots", "petTip", "petTeach" } },
  { dir = "ItemRack", keys = { "setBar", "setQuick", "setSpec" } }, { dir = "Outfitter", keys = { "setBar", "setQuick", "setSpec" } },
  { dir = "Pawn", keys = { "tooltip", "bagArrows" } },
  { dir = "LFGBulletinBoard", keys = { "groupFinder" } },
  { dir = "Scrap", keys = { "sellJunk" } }, { dir = "Peddler", keys = { "sellJunk" } },
  { dir = "FishingBuddy", keys = { "peche" } },
  { dir = "TrinketMenu", keys = { "trinketBar" } },
  { dir = "OmniCC", keys = { "cdNumbers" } }, { dir = "tullaCTC", keys = { "cdNumbers" } },
  { dir = "Titan", keys = { "infoBar" } }, { dir = "TitanClassic", keys = { "infoBar" } }, { dir = "ChocolateBar", keys = { "infoBar" } }, { dir = "Bazooka", keys = { "infoBar" } },
  { dir = "Capping", keys = { "bgHelper" } },
  { dir = "CharacterStatsClassic", keys = { "charSheet" } }, { dir = "ExtendedCharacterStats", keys = { "charSheet" } },
  { dir = "Syndicator", keys = { "itemCounts" } }, { dir = "BagSync", keys = { "itemCounts" } }, { dir = "Altoholic", keys = { "itemCounts" } },
  { dir = "SpeedyAutoLoot", keys = { "quickLoot" } },
}
ns.COHAB_NEIGHBOURS = NEIGHBOURS -- (tests)

table.insert(ns.CONFORT_CATS, 5, { key = "cohab", side = "all", label = "Cohabitation", icon = "Interface\\Icons\\INV_Misc_GroupLooking",
  desc = "Quand un autre addon installé fait la même chose : à toi de dire qui s'en occupe." })
table.insert(ns.CONFORT_TABS[1].cats, 3, "cohab")

local CHOICES = { { "both", "Les deux" }, { "ours", "FORGEVER" }, { "other", "L'autre addon" } }
local ALL = { { "both", "Les deux" }, { "ours", "FORGEVER" }, { "other", "L'autre addon" }, { "mix", "Au cas par cas" } }

local function loaded(dir)
  local f = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
  if type(f) ~= "function" then return false end
  local ok, v = pcall(f, dir)
  return ok and v and true or false
end
-- Le titre que le jeu donne à l'addon (couleurs et images retirées) ; à défaut, le nom de son dossier
local function titleOf(dir)
  local f = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  local ok, t = pcall(f or function() end, dir, "Title")
  if ok and ns.isStr(t) then
    t = t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("^%s+", ""):gsub("%s+$", "")
    if t ~= "" then return t end
  end
  return dir
end
local function saved()
  local db = ns.db
  if not db then return {} end
  db.cohab = db.cohab or {}
  return db.cohab
end
local function choice(dir, part)
  local v = (saved()[dir] or {})[part]
  return (v == "ours" or v == "other") and v or "both"
end

-- Parties d'un voisin : nos réglages concernés, groupe par groupe (même découpage que la page Réglages)
-- { id = "sujet/groupe", cat, title, keys = { … } }. Seuls les interrupteurs comptent (un réglage du jeu, un choix ou un
-- curseur ne « travaille » pas tout seul) ; un réglage dépendant suit sa ligne mère.
local function partsOf(n)
  local want
  if n.keys then want = {}; for _, k in ipairs(n.keys) do want[k] = true end end
  local parts = {}
  for _, g in ipairs(ns.CONFORT_ROWS or {}) do
    if g.cat ~= "cohab" then
      local keys = {}
      for _, r in ipairs(g.rows) do
        if r.key and r.kind == nil and not r.cvar and not r.parent and ((want and want[r.key]) or (n.ofa and r.ofa)) then keys[#keys + 1] = r.key end
      end
      if #keys > 0 then parts[#parts + 1] = { id = g.cat .. "/" .. g.title, cat = g.cat, title = g.title, keys = keys } end
    end
  end
  return parts
end

-- Nos réglages mis en retrait : clé → true (refait à chaque changement de choix)
-- (yieldOpt : les mêmes, sous le nom de leur option de ns.opts, pour ns:Opt)
local yield, yieldOpt, live = nil, nil, {}
local function rebuild()
  yield, yieldOpt = {}, {}
  for _, n in ipairs(live) do
    for _, p in ipairs(n.parts) do
      if choice(n.dir, p.id) == "other" then
        for _, k in ipairs(p.keys) do
          yield[k] = true
          local r = ns.ConfortRow(k)
          if r and r.opt then yieldOpt[r.opt] = true end
        end
      end
    end
  end
end
function ns.YieldedOpt(name) return yieldOpt ~= nil and yieldOpt[name] == true end
-- Cette aide laisse-t-elle la place à un autre addon ? (lu par ns:ConfortOn, et par les rares réglages lus ailleurs)
function ns.Yielded(key)
  if not yield then return false end
  return yield[key] == true
end
local function changed()
  rebuild()
  if ns.ConfortRecheck then ns.ConfortRecheck() end
  if ns.OptionsChanged then pcall(ns.OptionsChanged) end
end
function ns.CohabChoice(dir, part) return choice(dir, part) end
function ns.SetCohabChoice(dir, part, v)
  local s = saved()
  s[dir] = s[dir] or {}
  s[dir][part] = (v == "ours" or v == "other") and v or nil
  if next(s[dir]) == nil then s[dir] = nil end
  changed()
end
-- Voisins chargés qui font la même chose qu'au moins une de nos aides : { dir, title, parts }
function ns.CohabNeighbours() return live end

local function catLabel(cat)
  for _, c in ipairs(ns.CONFORT_CATS) do if c.key == cat then return ns.Tr(c.label) end end
  return cat
end
local function labelsOf(keys)
  local out = {}
  for _, k in ipairs(keys) do local r = ns.ConfortRow(k); out[#out + 1] = r and r.label and ns.Tr(r.label) or k end
  return table.concat(out, ", ")
end
local function stateNote(v)
  if v == "other" then return ns.FrEn("En retrait : nos réglages gardent leur valeur", "Standing back: our settings keep their value") end
  if v == "ours" then return ns.FrEn("À couper dans l'autre addon, dans ses propres réglages : FORGEVER n'y touche pas", "Turn it off in the other addon, in its own settings: FORGEVER does not touch them") end
  return nil
end

-- Au démarrage des réglages (tous les modules sont là) : un groupe par voisin chargé, une ligne par partie
local startedOnce = false
function ns.CohabStart()
  if startedOnce then return end
  startedOnce = true
  for _, n in ipairs(NEIGHBOURS) do
    if loaded(n.dir) then
      local parts = partsOf(n)
      if #parts > 0 then
        local e = { dir = n.dir, title = titleOf(n.dir), parts = parts }
        live[#live + 1] = e
        local rows = {}
        if #parts > 1 then
          rows[#rows + 1] = { key = "cohab:" .. n.dir, kind = "choice", options = ALL, def = "both", noReset = true, label = "Tout d'un coup",
            desc = "Le même choix pour tout ce que cet addon fait aussi.",
            get = function()
              local v
              for _, p in ipairs(parts) do
                local c = choice(n.dir, p.id)
                if v and v ~= c then return "mix" end
                v = c
              end
              return v or "both"
            end,
            set = function(v)
              if v == "mix" then return end
              local s = saved()
              s[n.dir] = nil
              if v == "ours" or v == "other" then s[n.dir] = {}; for _, p in ipairs(parts) do s[n.dir][p.id] = v end end
              changed()
            end }
        end
        for _, p in ipairs(parts) do
          rows[#rows + 1] = { key = "cohab:" .. n.dir .. ":" .. p.id, kind = "choice", options = CHOICES, def = "both", noReset = true,
            label = catLabel(p.cat) .. " · " .. ns.Tr(p.title), desc = labelsOf(p.keys),
            note = function() return stateNote(choice(n.dir, p.id)) end,
            get = function() return choice(n.dir, p.id) end,
            set = function(v) ns.SetCohabChoice(n.dir, p.id, v) end }
        end
        ns.ConfortDefine("cohab", e.title, rows)
      end
    end
  end
  rebuild()
  -- La page se propose seule, une fois par addon (30/12/2026) : à la première ouverture de la fenêtre par le joueur après
  -- qu'un addon qui fait pareil qu'une aide allumée est apparu. Jamais au démarrage, jamais deux fois pour le même addon.
  for _, name in ipairs({ "ToggleHub", "ToggleHubPerso" }) do
    local was = ns[name]
    if type(was) == "function" then
      ns[name] = function(self, ...)
        was(self, ...)
        local ok, err = pcall(ns.CohabFirstVisit)
        if not ok and ns.LogError then pcall(ns.LogError, ns, err) end
      end
    end
  end
end
-- Addons en doublon pas encore montrés au joueur, dont une aide concernée est allumée chez nous : leurs titres
function ns.CohabNew()
  local seen = type(ns.db.cohabSeen) == "table" and ns.db.cohabSeen or {}
  local out = {}
  for _, n in ipairs(live) do
    if not seen[n.dir] then
      local busy = false
      for _, p in ipairs(n.parts) do for _, k in ipairs(p.keys) do if ns:Confort(k) == true then busy = true end end end
      if busy then out[#out + 1] = n.title end
    end
  end
  return out
end
function ns.CohabFirstVisit()
  if not (ns.db and ns.IsHubShown and ns:IsHubShown()) then return false end
  if ns.db.startNew and not ns.db.tourDone then return false end -- (la petite visite d'abord)
  local new = ns:ConfortOn("cohabFirst") and ns.CohabNew() or {}
  -- (vus, qu'ils soient montrés ou non : un addon déjà là quand le réglage est coupé ne surgit pas plus tard)
  ns.db.cohabSeen = type(ns.db.cohabSeen) == "table" and ns.db.cohabSeen or {}
  for _, n in ipairs(live) do ns.db.cohabSeen[n.dir] = true end
  if #new == 0 then return false end
  ns:ShowSettings("cohab")
  ns.Notice(string.format(ns.FrEn("%s fait aussi certaines choses que FORGEVER : à toi de dire qui s'en occupe.", "%s also does some of what FORGEVER does: you decide who handles it."), table.concat(new, ", ")))
  return true
end
ns._CohabParts = partsOf -- (tests)
