-- FORGEVER — Mon personnage : page « Familiers » (Persos › Familiers). Pour le chasseur, et pour préparer un chasseur :
-- les familles (rôle, régime, techniques, bêtes à apprivoiser), les techniques et leurs rangs (ce que tu connais, les
-- bêtes qui enseignent chaque rang, l'alerte technique par technique), les bêtes rares et les maîtres des familiers.
-- Données : FamiliersData.lua. Noms des techniques : ceux du jeu.
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Familiers : la table partagée de FORGEVER, Data.lua)
-- Partie « Mon personnage » : exécutée au démarrage seulement si le choix d'utilisation la comprend (Modules.lua)
ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end

local ROLE = { o = "Attaque", d = "Défense", g = "Général" }

local function en() return ns.LANG == "en" end
local function word(w) return (not en() and ns.PET_WORDS_FR and ns.PET_WORDS_FR[w]) or w end
local function words(list)
  local out = {}
  for w in (list or ""):gmatch("[^,]+") do out[#out + 1] = word(w) end
  return table.concat(out, ", ")
end
local function txt(s)
  local fr, e = (s or ""):match("^(.-)|(.*)$")
  if not fr then return s or "" end
  return en() and e or fr
end
function ns.PetNpcName(id, name)
  if en() then return name end
  local l = ns.db and ns.db.npcNames and ns.db.npcNames[id]
  -- (nom absent des données : demandé au jeu, qui le donne dans sa langue)
  return l or (ns.PET_NPC_FR and ns.PET_NPC_FR[id]) or (ns.NpcName and ns.NpcName(id)) or name
end
local function mapName(map) return ns.MapNameOrNil(map) end -- (Commun.lua)
-- Lieu d'une bête : { pnj, niveau, carte, x, y, zone, nom }
local function place(b)
  local z = mapName(b[3]) or (b[6] > 0 and ns.ZoneName and ns.ZoneName(b[6])) or nil
  if not z then return ns.Tr("lieu pas encore connu") end
  if b[3] > 0 and b[4] > 0 then return string.format("%s (%.1f, %.1f)", z, b[4], b[5]) end
  return z
end
-- Clic : un repère sur la bête et la carte ouverte sur sa zone
local function goTo(b)
  if not (b[3] > 0 and b[4] > 0) then return nil end
  return function()
    local n = ns.PetNpcName(b[1], b[7])
    if ns.GoTo(b[3], b[4], b[5], n, true) then
      -- (et le contour de la zone où elle vit, quand on le connaît : FamilierZone.lua)
      local zone = ns.ShowPetArea and ns.ShowPetArea(b[1], b[3], b[4], b[5])
      ns.Notice(string.format(zone and ns.FrEn("Repère placé : %s, sa zone entourée sur la carte.", "Pin placed: %s, its area outlined on the map.") or ns.FrEn("Repère placé : %s.", "Pin placed: %s."), n))
    end
  end
end
-- Recherche : une bête par son nom (français ou anglais) ou par sa zone
local function beastHit(b, q)
  if q == "" then return true end
  if ns.Fold(ns.PetNpcName(b[1], b[7]) or ""):find(q, 1, true) or ns.Fold(b[7] or ""):find(q, 1, true) then return true end
  local z = mapName(b[3]) or (b[6] > 0 and ns.ZoneName and ns.ZoneName(b[6])) or nil
  return z ~= nil and ns.Fold(z):find(q, 1, true) ~= nil
end

-- Techniques par nom anglais, et leur nom dans le jeu (sort du premier rang)
local byKey
local function abilities()
  if byKey then return byKey end
  byKey = {}
  for _, a in ipairs(ns.PET_ABILITIES or {}) do byKey[a[1]] = a end
  return byKey
end
local function abilityName(a)
  local sid = a.r[1] and a.r[1][4]
  if sid and sid > 0 and C_Spell and C_Spell.GetSpellName then
    local ok, n = pcall(C_Spell.GetSpellName, sid)
    if ok and ns.isStr(n) and n ~= "" then return n end
  end
  return word(a[1])
end
-- Meilleur rang connu d'une technique (0 : aucun)
function ns:PetBestRank(a)
  for i = #a.r, 1, -1 do
    local sid = a.r[i][4]
    if sid and sid > 0 and ns.PetSpellKnown and ns.PetSpellKnown(sid) then return i end
  end
  return 0
end
local function familyOf(name)
  for _, f in ipairs(ns.PET_FAMILIES or {}) do if f[1] == name then return f end end
end
-- Familles qui sont seules à avoir une technique
local function only(f)
  local out = {}
  for _, a in ipairs(ns.PET_ABILITIES or {}) do if a[4] == f[1] then out[#out + 1] = abilityName(a) end end
  return out
end

local S = {}
ns._PetsView = S -- (HubBetes.lua, tests)
ns._PetTools = { word = word, words = words, txt = txt, familyOf = familyOf }
local function redraw() ns:ShowHub("pets") end
local function rankText(a)
  local best = ns:PetBestRank(a)
  if best == 0 then return "|cff9a9a9a" .. ns.Tr("pas apprise") .. "|r" end
  return (best == #a.r and "|cff4dff66" or "|cffffd100") .. string.format(ns.FrEn("rang %d / %d", "rank %d / %d"), best, #a.r) .. "|r"
end

-- Tes familiers : l'actif et ceux de l'écurie (lue à ta dernière visite), avec leur niveau
local function myPetRows(list, q)
  local ok, pets = pcall(ns.PetStableList or function() return {} end)
  if not ok or type(pets) ~= "table" or #pets == 0 then return end
  local rows = {}
  for _, p in ipairs(pets) do
    local f = familyOf(p.family)
    if q == "" or ns.Fold(p.name or ""):find(q, 1, true) or ns.Fold(word(p.family)):find(q, 1, true) then
      rows[#rows + 1] = { key = "pm:" .. (p.name or "") .. ":" .. p.family, title = p.name, quality = p.out and 2 or 1,
        icon = "Interface\\Icons\\" .. (f and f[2] or "Ability_Hunter_BeastTaming"),
        sub = word(p.family) .. (p.level and (" · " .. string.format(ns.FrEn("niveau %d", "level %d"), p.level)) or ""),
        right = p.out and ns.Tr("avec toi") or (p.active and ns.Tr("dans tes emplacements") or ns.Tr("à l'écurie")),
        onClick = function() S.open = "f:" .. p.family; redraw() end }
    end
  end
  if #rows == 0 then return end
  list[#list + 1] = { header = "Tes familiers", count = #rows }
  for _, r in ipairs(rows) do list[#list + 1] = r end
  list[#list + 1] = { header = "Familles" }
end

-- Ce qu'une famille a de plus ou de moins que la moyenne : « +7 % dégâts · −9 % vie » ; rien : dans la moyenne
local function traits(f)
  local out = {}
  local v = { f[7]:match("([^,]+),([^,]+),([^,]+)") }
  for i, w in ipairs({ ns.FrEn("vie", "health"), ns.FrEn("armure", "armor"), ns.FrEn("dégâts", "damage") }) do
    local p = math.floor(((tonumber(v[i]) or 1) - 1) * 100 + 0.5)
    if p ~= 0 then out[#out + 1] = (p > 0 and "|cff59ff73+" or "|cffff8a66−") .. math.abs(p) .. " %|r " .. w end
  end
  return #out > 0 and table.concat(out, " · ") or ns.FrEn("dans la moyenne", "average")
end
local function familyRows(list, q, owned)
  myPetRows(list, q)
  -- Les tiennes d'abord, puis par nom ; celles qu'on n'a pas encore vues dans Forever à la fin
  local fams, rank, label = {}, {}, {}
  for _, f in ipairs(ns.PET_FAMILIES or {}) do
    fams[#fams + 1] = f; label[f] = ns.Fold(word(f[1])); rank[f] = f[8] and 2 or owned[f[1]] and 0 or 1
  end
  table.sort(fams, function(a, b) if rank[a] ~= rank[b] then return rank[a] < rank[b] end return label[a] < label[b] end)
  for _, f in ipairs(fams) do
    local name = word(f[1])
    local byName = q == "" or ns.Fold(name):find(q, 1, true) or ns.Fold(f[1]):find(q, 1, true)
    -- Sinon, ses bêtes qui répondent à la recherche (nom ou zone) : la famille s'ouvre sur elles seules
    local hits
    if not byName then
      hits = {}
      for _, b in ipairs(f.t) do if beastHit(b, q) then hits[#hits + 1] = b end end
      if #hits == 0 then hits = nil end
    end
    if byName or hits then
      local open = S.open == "f:" .. f[1] or hits ~= nil
      local bits = { ns.Tr(ROLE[f[3]] or "Général"), traits(f), ns.Tr("mange") .. " : " .. words(f[4]) }
      if f[8] then table.insert(bits, 1, "|cffff9933" .. ns.Tr("bêtes pas encore confirmées dans Forever") .. "|r") end
      local uniq = only(f)
      list[#list + 1] = { key = "pf:" .. f[1], title = (open and "▼ " or "► ") .. name .. (owned[f[1]] and (" · " .. owned[f[1]]) or ""),
        icon = "Interface\\Icons\\" .. f[2], quality = owned[f[1]] and 2 or 1, sub = table.concat(bits, " · "),
        right = ns.N(#f.t, ns.FrEn("bête", "beast"), ns.FrEn("bêtes", "beasts")),
        right2 = #uniq > 0 and (ns.Tr("Seule à avoir") .. " " .. table.concat(uniq, ", ")) or nil,
        onClick = function() S.open = (not open) and ("f:" .. f[1]) or nil; redraw() end }
      if open then
        for _, k in ipairs(hits and {} or { f[5], f[6] }) do
          for key in k:gmatch("[^,]+") do
            local a = abilities()[key]
            if a then
              list[#list + 1] = { indent = 24, title = abilityName(a), icon = "Interface\\Icons\\" .. a[2], quality = 1,
                sub = a[3] == "t" and ns.Tr("chez le maître des familiers") or ns.Tr("apprise d'une bête sauvage"), right = rankText(a),
                onClick = function() S.view, S.open = "abi", "a:" .. a[1]; resetScroll(); redraw() end }
            end
          end
        end
        local tames = {}
        for _, b in ipairs(hits or f.t) do tames[#tames + 1] = b end
        table.sort(tames, function(x, y) return (tonumber(x[2]:match("%d+")) or 0) < (tonumber(y[2]:match("%d+")) or 0) end)
        for _, b in ipairs(tames) do
          local go = goTo(b)
          list[#list + 1] = { indent = 24, title = ns.PetNpcName(b[1], b[7]), icon = "Interface\\Icons\\Ability_Hunter_BeastTaming", quality = 1,
            sub = string.format(ns.FrEn("Niveau %s · %s", "Level %s · %s"), b[2], place(b)), right = go and ns.Tr("Repère") or nil, onClick = go }
        end
      end
    end
  end
end

local function abilityRows(list, q, fam)
  -- Ce qui te reste à apprendre d'abord : commencées, puis pas apprises, puis finies
  local all, at = {}, {}
  for i, a in ipairs(ns.PET_ABILITIES or {}) do
    local best = ns:PetBestRank(a)
    all[i] = a; at[a] = (best == #a.r and 2000 or best == 0 and 1000 or 0) + i
  end
  table.sort(all, function(x, y) return at[x] < at[y] end)
  for _, a in ipairs(all) do
    local name = abilityName(a)
    local fits = not fam or a[4] == "*" or ("," .. a[4] .. ","):find("," .. fam .. ",", 1, true)
    local byName = q == "" or ns.Fold(name):find(q, 1, true) or ns.Fold(a[1]):find(q, 1, true)
    -- Sinon, les bêtes qui l'enseignent et répondent à la recherche (nom ou zone) : ouverte sur leurs rangs
    local hit
    if fits and not byName then
      for _, r in ipairs(a.r) do for _, b in ipairs(r.f or {}) do if beastHit(b, q) then hit = true end end end
    end
    if fits and (byName or hit) then
      local open = S.open == "a:" .. a[1] or hit
      local ignored = a[3] == "w" and ns.PetAlertIgnored and ns.PetAlertIgnored(a[1])
      -- (plus de trois familles : leur nombre, la liste au survol ; elle était coupée)
      local nf = select(2, a[4]:gsub("[^,]+", ""))
      local who = a[4] == "*" and ns.Tr("toutes les familles") or nf > 3 and string.format(ns.FrEn("%d familles", "%d families"), nf) or words(a[4])
      list[#list + 1] = { key = "pa:" .. a[1], title = (open and "▼ " or "► ") .. name, icon = "Interface\\Icons\\" .. a[2], quality = 1,
        sub = txt(a[5]) .. " · " .. who, tip = a[4] ~= "*" and nf > 3 and words(a[4]) or nil,
        right = rankText(a),
        right2 = a[3] == "t" and ns.Tr("Maître des familiers") or (ignored and ("|cff9a9a9a" .. ns.Tr("sans alerte") .. "|r") or ns.Tr("Bêtes sauvages")),
        onClick = function() S.open = (not open) and ("a:" .. a[1]) or nil; redraw() end }
      if open then
        if a[3] == "w" then
          list[#list + 1] = { indent = 24, title = ns.Tr("Alerte en croisant une bête qui l'enseigne"), quality = 1,
            icon = "Interface\\Icons\\INV_Misc_Bell_01", right = ignored and ns.Tr("non") or ns.Tr("oui"),
            rightColor = ignored and { 0.62, 0.62, 0.62 } or { 0.3, 1, 0.4 },
            onClick = function() ns.SetPetAlertIgnored(a[1], not ignored); redraw() end }
        end
        for i, r in ipairs(a.r) do
          local beasts = {}
          for _, b in ipairs(r.f or {}) do if not hit or beastHit(b, q) then beasts[#beasts + 1] = b end end
          if not hit or #beasts > 0 then
            local known = r[4] > 0 and ns.PetSpellKnown and ns.PetSpellKnown(r[4])
            list[#list + 1] = { indent = 24, title = string.format(ns.FrEn("Rang %d", "Rank %d"), i), icon = "Interface\\Icons\\" .. a[2], quality = 1,
              sub = txt(r[3]) .. " · " .. string.format(ns.FrEn("niveau %d · %d points d'apprentissage", "level %d · %d training points"), r[1], r[2]),
              right = known and ("|cff4dff66" .. ns.Tr("connu") .. "|r") or a[3] == "w" and ns._PetRankSay and (ns._PetRankSay(a[1], i)) or ns.Tr("à apprendre"),
              spellID = r[4] > 0 and r[4] or nil,
              onRightClick = (a[3] == "w" and r[4] > 0) and function() ns.PetMarkSpell(r[4], not known); redraw() end or nil }
            for _, b in ipairs(beasts) do
              local go = goTo(b)
              list[#list + 1] = { indent = 48, title = ns.PetNpcName(b[1], b[7]), icon = "Interface\\Icons\\Ability_Hunter_BeastTaming", quality = 1,
                sub = string.format(ns.FrEn("%s · niveau %s · %s", "%s · level %s · %s"), word(b[8] or ""), b[2], place(b)),
                right = go and ns.Tr("Repère") or nil, onClick = go }
            end
          end
        end
      end
    end
  end
end

local function trainerRows(list, q)
  local fac = UnitFactionGroup and UnitFactionGroup("player")
  fac = fac == "Alliance" and "A" or (fac == "Horde" and "H" or nil)
  -- Le plus près de toi d'abord (distance inconnue, autre continent : à la fin)
  local near, far = {}, {}
  for i, t in ipairs(ns.PET_TRAINERS or {}) do near[i] = t; far[t] = ns.DistanceTo and ns.DistanceTo(t[3], t[4], t[5]) or 1e9 + i end
  table.sort(near, function(a, b) return far[a] < far[b] end)
  for _, t in ipairs(near) do
    local name = ns.PetNpcName(t[1], t[6])
    if (not fac or t[2]:find(fac, 1, true)) and (q == "" or ns.Fold(name):find(q, 1, true)) then
      local b = { t[1], "", t[3], t[4], t[5], 0, t[6] }
      local go = goTo(b)
      list[#list + 1] = { title = name, icon = "Interface\\Icons\\Ability_Hunter_BeastCall", quality = 1, sub = place(b),
        -- (capture du 29/12/2026 : sans distance, « Repère » passait en grand à la place ; même forme pour toutes les lignes)
        right = far[t] < 1e9 and ns.DistanceText(far[t]) or go and "—" or nil, right2 = go and ns.Tr("Repère") or nil, onClick = go }
    end
  end
end

PAGE_FUNCS.pets = function()
  clearToolbar()
  S.view = S.view or "home"
  hub.pageTitle:SetText("Familiers")
  hub.pageSub:SetText(ns.FrEn("Ce que vaut chaque famille face à la moyenne. Clique dessus : ses techniques et ses bêtes.", "How each family compares to average. Click one: its abilities and beasts."))
  -- (vues : lignes de la liste de gauche, ns._PetLines, HubBetes.lua)
  local name = ns._PetViewName and ns._PetViewName()
  if name then hub.pageTitle:SetText(name) end
  if S.view == "abi" then
    local fams = { { false, ns.FrEn("Toutes", "All") } }
    for _, f in ipairs(ns.PET_FAMILIES or {}) do fams[#fams + 1] = { f[1], word(f[1]) } end
    ns._ToolChoice(1, "Famille", fams, S.fam or false, function(v) S.fam = v; resetScroll(); redraw() end)
  end
  local owned = {}
  if ns.PetFamiliesOwned then
    local ok, t = pcall(ns.PetFamiliesOwned)
    if ok and type(t) == "table" then owned = t end
  end
  local q = hub.query and ns.Fold(hub.query) or ""
  local list = {}
  local own = ns._PetViews and ns._PetViews[S.view == "zone" and "goals" or S.view]
  if own then return own(list, q) end
  if S.view == "abi" then hub.pageSub:SetText(ns.FrEn("Chaque technique, ses rangs et la bête qui l'enseigne. Clic droit sur un rang : le marquer connu.", "Each ability, its ranks and the beast that teaches it. Right-click a rank to mark it known."))
  elseif S.view == "trainer" then hub.pageSub:SetText(ns.FrEn("Ils apprennent à ton familier l'endurance, l'armure et les résistances. Clic : un repère sur la carte.", "They teach your pet stamina, armor and resistances. Click: a marker on the map.")) end
  if S.view == "abi" then abilityRows(list, q, S.fam or nil)
  elseif S.view == "trainer" then trainerRows(list, q)
  else familyRows(list, q, owned) end
  showRows(list, "Rien à montrer.")
end
end)
