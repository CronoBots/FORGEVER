-- FORGEVER — Mon personnage : page « Réputations » (Persos › Réputations). Toutes les factions de WoW Forever
-- (ReputationsData.lua), ton rang dans chacune, leurs intendants (un clic pose un repère) et ce qu'ils vendent à chaque
-- rang : équipement, recettes, le reste. Noms des factions, des PNJ et des objets : ceux du jeu.
local _, ns = ...
-- Partie « Mon personnage » : exécutée au démarrage seulement si le choix d'utilisation la comprend (Modules.lua)
ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end

local RANK = { "Détesté", "Hostile", "Inamical", "Neutre", "Amical", "Honoré", "Révéré", "Exalté" }
ns.REP_RANKS = RANK -- (aussi pour le plan du jour, à l'accueil)
local KINDS = { { false, "Toutes" }, { "g", "Équipement" }, { "r", "Recettes" }, { "o", "Autres" } }
local KIND_LABEL = { g = "équipement", r = "recette", o = "autre" }

local function mapName(map) return ns.MapNameOrNil(map) end -- (Commun.lua)
ns._RepMapName = mapName

-- Ton rang dans une faction (1 haï … 8 exalté), son nom dans le jeu, et la progression dans le rang
function ns:RepStatus(f)
  local st, name, cur, max
  if ns._FactionProgress then st, name, cur, max = ns._FactionProgress(f.id) end
  if not ns.isStr(name) then name = ns.FactionName and ns.FactionName(f.id) end
  return st, ns.isStr(name) and name or f.en, cur, max
end

-- Factions à montrer : ton camp, ce qui est dans Forever (ou aussi ce qui arrive), avec au moins une récompense du genre choisi
function ns:RepCatalog(kind, soon)
  local fac = UnitFactionGroup and UnitFactionGroup("player")
  fac = fac == "Alliance" and "A" or (fac == "Horde" and "H" or nil)
  local out = {}
  for _, f in ipairs(ns.REP_CATALOG or {}) do
    local ok = (soon or f.st ~= 0) and (not f.side or not fac or f.side == fac)
    if ok and kind then
      ok = false
      for _, it in ipairs(f.i) do if it[3] == kind then ok = true; break end end
    end
    if ok then out[#out + 1] = f end
  end
  return out
end

-- Une icône par faction (images du jeu) : la reconnaître sans lire
local FACTION_ICON = { [529] = "INV_Jewelry_Talisman_07", [2586] = "INV_Misc_Coin_02", [21] = "INV_Drink_04", [609] = "Spell_Nature_ResistNature", [2798] = "Ability_Mount_Raptor",
  [510] = "INV_BannerPVP_01", [509] = "INV_BannerPVP_02", [2587] = "INV_Crate_01", [2787] = "Spell_Nature_EarthShock", [577] = "Spell_Frost_FrostBolt02",
  [729] = "INV_Jewelry_FrostwolfTrinket_05", [730] = "INV_Jewelry_StormPikeTrinket_05", [369] = "INV_Misc_Gear_01", [2765] = "Ability_Racial_BearForm", [2740] = "Spell_Holy_MagicalSentry",
  [2758] = "Ability_Druid_CatForm", [2827] = "INV_Misc_Bomb_05", [470] = "INV_Misc_Coin_17", [890] = "INV_Weapon_Bow_11", [2799] = "INV_Shield_05", [59] = "Trade_BlackSmithing",
  [576] = "INV_Misc_MonsterClaw_04", [889] = "Ability_Warrior_WarCry", [2819] = "INV_Misc_Eye_01", [910] = "INV_Misc_Head_Dragon_Bronze", [749] = "Spell_Frost_SummonWaterElemental", [270] = "INV_Misc_Idol_03" }
local function factionIcon(id) return "Interface\\Icons\\" .. (FACTION_ICON[id] or "INV_Misc_Note_02") end
ns._FactionIcon = factionIcon -- (tests)

-- Choix de la page (gardés le temps de la session) : genre de récompense, à venir, faction ouverte
local S = {}
ns._RepsView = S -- (tests)
PAGE_FUNCS.reps = function()
  clearToolbar()
  hub.pageTitle:SetText("Réputations")
  hub.pageSub:SetText("Clique sur une faction : ses intendants et ce qu'ils vendent à chaque rang.")
  local kinds = {}
  for _, k in ipairs(KINDS) do kinds[#kinds + 1] = { k[1], k[2] } end
  ns._ToolChoice(1, "Récompenses", kinds, S.kind or false, function(v) S.kind = v; resetScroll(); ns:ShowHub("reps") end)
  ns._ToolCheck(2, "Avec celles à venir", S.soon, function() S.soon = not S.soon; resetScroll(); ns:ShowHub("reps") end)
    .tip = "Factions qui ne sont pas encore dans Forever"
  local q = hub.query and ns.Fold(hub.query) or ""
  local groups = { { "met", "Tes factions" }, { "new", "Pas encore rencontrées" }, { "soon", "Pas encore dans Forever" } }
  local rowsBy = { met = {}, new = {}, soon = {} }
  local entries = {}
  for _, f in ipairs(ns:RepCatalog(S.kind or nil, S.soon)) do
    local st, name, cur, max = ns:RepStatus(f)
    entries[#entries + 1] = { f = f, st = st, name = name, cur = cur, max = max }
  end
  -- Le plus haut rang d'abord, puis la plus avancée dans ce rang ; le nom départage
  table.sort(entries, function(a, b)
    local x, y = a.st or 0, b.st or 0
    if x ~= y then return x > y end
    x, y = (a.max or 0) > 0 and (a.cur or 0) / a.max or 0, (b.max or 0) > 0 and (b.cur or 0) / b.max or 0
    if x ~= y then return x > y end
    return ns.Fold(a.name) < ns.Fold(b.name)
  end)
  for _, e in ipairs(entries) do
    local f = e.f
    local vendorHit = false
    if q ~= "" then
      for _, v in ipairs(f.v) do
        local vn = ns.NpcName and ns.NpcName(v[1]) or v[5]
        if ns.Fold(vn or v[5]):find(q, 1, true) then vendorHit = true; break end
      end
    end
    if q == "" or vendorHit or ns.Fold(e.name):find(q, 1, true) then
      -- Rencontrée : un rang autre que neutre, ou des points dans le rang neutre (le jeu répond « neutre, 0 » pour les autres)
      local met = e.st and (e.st ~= 4 or (e.cur or 0) > 0)
      local g = f.st == 0 and "soon" or (met and "met" or "new")
      local rows = rowsBy[g]
      local open = S.open == f.id
      local n = 0
      for _, it in ipairs(f.i) do if not S.kind or it[3] == S.kind then n = n + 1 end end
      local rankText = e.st and ns.Tr(RANK[e.st] or "?") or ns.Tr("pas encore rencontrée")
      if e.cur and e.max then rankText = rankText .. " · " .. ns.BigNum(e.cur) .. " / " .. ns.BigNum(e.max) end
      local vnames = {}
      for _, v in ipairs(f.v) do vnames[#vnames + 1] = (ns.NpcName and ns.NpcName(v[1])) or v[5] end
      rows[#rows + 1] = { key = "rep:" .. f.id, title = (open and "▼ " or "► ") .. e.name, quality = 1,
        icon = factionIcon(f.id),
        sub = #vnames > 0 and (ns.Tr("Intendant") .. " : " .. table.concat(vnames, ", ")) or ns.Tr("Pas d'intendant connu"),
        right = rankText, rightColor = (e.st and e.st >= 8) and { 0.3, 1, 0.4 } or (e.st and e.st >= 5 and { 1, 0.82, 0.2 } or { 0.62, 0.62, 0.62 }),
        right2 = ns.N(n, ns.FrEn("récompense", "reward"), ns.FrEn("récompenses", "rewards")),
        pct = met and e.cur and (e.max or 0) > 0 and e.cur / e.max * 100 or nil, barColor = (e.st or 0) >= 5 and { 1, 0.82, 0.2 } or { 0.62, 0.62, 0.62 },
        onClick = function() S.open = (S.open ~= f.id) and f.id or nil; ns:ShowHub("reps") end }
      if open then
        for _, v in ipairs(f.v) do
          local vn = (ns.NpcName and ns.NpcName(v[1])) or v[5]
          local place = mapName(v[2])
          rows[#rows + 1] = { indent = 24, title = vn, quality = 1, icon = "Interface\\Icons\\INV_Misc_Coin_01",
            sub = place and (v[3] > 0 and string.format("%s (%.1f, %.1f)", place, v[3], v[4]) or place) or ns.Tr("Lieu pas encore connu"),
            right = v[3] > 0 and ns.Tr("Repère") or nil,
            onClick = v[3] > 0 and function()
              if ns.GoTo(v[2], v[3], v[4], vn) then ns.Notice(string.format(ns.FrEn("Repère placé : %s.", "Pin placed: %s."), vn)) end
            end or nil }
        end
        for _, it in ipairs(f.i) do
          if not S.kind or it[3] == S.kind then
            local reached = e.st and e.st >= it[2]
            local r = { id = it[1], indent = 24, sub = ns.Tr(KIND_LABEL[it[3]] or "autre"),
              right = ns.Tr(RANK[it[2]] or "?"), rightColor = reached and { 0.3, 1, 0.4 } or { 0.62, 0.62, 0.62 } }
            if it[3] == "g" and ns.UpgradeGain then
              local ok, diff, pct = pcall(ns.UpgradeGain, ns, "wfo:" .. it[1])
              if ok and diff and diff > 0.05 then r.right2 = string.format("|cff00ff00+%.0f %%|r", pct or 0) end
            end
            rows[#rows + 1] = r
          end
        end
      end
    end
  end
  local list = {}
  for _, g in ipairs(groups) do
    local rows = rowsBy[g[1]]
    if #rows > 0 then
      local nf = 0
      for _, r in ipairs(rows) do if r.key then nf = nf + 1 end end
      list[#list + 1] = { header = ns.Tr(g[2]), count = nf }
      for _, r in ipairs(rows) do list[#list + 1] = r end
    end
  end
  -- La fiche : où tu en es, et les factions les plus près du rang suivant
  local met, by, near = 0, { [6] = 0, [7] = 0, [8] = 0 }, {}
  for _, e in ipairs(entries) do
    if e.f.st ~= 0 and e.st and (e.st ~= 4 or (e.cur or 0) > 0) then
      met = met + 1
      if by[e.st] then by[e.st] = by[e.st] + 1 end
      if e.st < 8 and e.cur and (e.max or 0) > 0 then near[#near + 1] = e end
    end
  end
  table.sort(near, function(a, b) local x, y = a.cur / a.max, b.cur / b.max; if x ~= y then return x > y end return a.f.id < b.f.id end)
  local rows = {}
  for i = 1, math.min(3, #near) do
    local e = near[i]
    rows[i] = { icon = factionIcon(e.f.id), title = e.name, right = string.format("%d %%", math.floor(e.cur / e.max * 100)),
      sub = string.format(ns.FrEn("encore %s avant %s", "%s to go to %s"), ns.BigNum(e.max - e.cur), ns.Tr(RANK[e.st + 1] or "?")),
      tip = "Clic : ses intendants et ses récompenses", go = function() S.open = e.f.id; resetScroll(); ns:ShowHub("reps") end }
  end
  ns._Hero({ icon = "Interface\\Icons\\INV_Misc_Note_02", over = ns.FrEn("Ta renommée", "Your standing"),
    title = by[8] > 0 and ns.N(by[8], ns.FrEn("faction exaltée", "exalted faction"), ns.FrEn("factions exaltées", "exalted factions")) or ns.N(met, ns.FrEn("faction rencontrée", "faction met"), ns.FrEn("factions rencontrées", "factions met")),
    line = string.format(ns.FrEn("%d rencontrées sur %d", "%d met out of %d"), met, #entries), pct = #entries > 0 and met / #entries * 100 or nil,
    stats = { { by[8], ns.Tr("Exalté"), by[8] > 0 and { 0.35, 1, 0.45 } or nil }, { by[7], ns.Tr("Révéré") }, { by[6], ns.Tr("Honoré") } },
    head = ns.FrEn("Au plus près du rang suivant", "Closest to the next rank"), rows = rows,
    none = ns.FrEn("Aucune réputation commencée pour l'instant : elles s'afficheront ici.", "No reputation started yet: they will show up here.") })
  showRows(list, "Aucune faction.")
end
end)
