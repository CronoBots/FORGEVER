-- FORGEVER — page « Montures et mascottes » (Progression) : celles qui te manquent et d'où elles viennent, puis celles
-- que tu as déjà. Données et calculs : Collection.lua. La recherche de l'en-tête filtre la liste par nom.
local _, ns = ...
ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end
local FrEn = ns.FrEn
local GREEN, GREY, GOLD = { 0.35, 1, 0.45 }, { 0.6, 0.6, 0.62 }, { 1, 0.82, 0.3 }
local I = "Interface\\Icons\\"
local S = { kind = "m", show = "all", open = nil, unknown = false } -- montures ou mascottes ; filtre ; fiche ouverte ; « sans provenance » déplié
ns._CollectionView = S -- (tests)
local function again() ns:ShowHub("collection") end
local KIND_ICON = { m = I .. "Ability_Mount_RidingHorse", p = I .. "INV_Box_PetCarrier_01" }
local SRC_ICON = { v = I .. "INV_Misc_Coin_01", s = I .. "INV_Misc_Coin_01", d = I .. "INV_Misc_Bag_10", q = I .. "INV_Misc_Book_07", b = I .. "INV_Box_01",
  c = I .. "Trade_Engineering", g = I .. "INV_Misc_Note_01", n = I .. "INV_Misc_Note_01" }
local function iconOf(row)
  if row.icon then return row.icon end
  local it = row.e and row.e.item
  return it and itemIcon and itemIcon(it) or KIND_ICON[row.kind]
end
-- Prix d'achat : celui vu chez le marchand, sinon celui des tables du jeu
local function priceOf(row, sources)
  for _, s in ipairs(sources) do if s.kind == "s" and s.price and s.price > 0 then return s.price end end
  local e = row.e
  return e and e.price > 0 and e.price or nil
end
local function detail(list, row, sources)
  local me = row.kind .. row.id
  ns._FollowRow(list, "coll", me, not row.owned, FrEn("Ce qu'elle demande et où aller, sous tes quêtes", "What it takes and where to go, under your quests"), again)
  for i, s in ipairs(sources) do
    local can = s.map and s.x and s.y and (s.x > 0 or s.y > 0)
    local sub = {}
    if s.chance then sub[#sub + 1] = string.format(FrEn("%s de chances", "%s chance"), ns._CollectionPct(s.chance)) end
    if s.kind == "s" then sub[#sub + 1] = FrEn("Retenu quand tu as ouvert ce marchand", "Noted when you opened this merchant") end
    if s.other then sub[#sub + 1] = FrEn("Ne vend qu'à l'autre camp : cherche-la à l'hôtel des ventes", "Only sells to the other faction: look for it at the auction house") end
    if s.kind == "v" or s.kind == "d" or s.kind == "b" then sub[#sub + 1] = FrEn("D'après Classic", "As in Classic") end
    local text = s.text
    list[#list + 1] = { title = (s.kind == "n" or s.kind == "g") and text or (s.label .. FrEn(" : ", ": ") .. text), key = "colls:" .. me .. ":" .. i, quality = 1, noWish = true, indent = 26,
      icon = SRC_ICON[s.kind], sub = (s.kind == "n" or s.kind == "g") and s.label or table.concat(sub, " · "),
      right = can and FrEn("Repère", "Pin") or nil, rightColor = GOLD,
      onClick = can and function()
        pcall(ns.GoTo, s.map, s.x, s.y, s.name)
        if ns.Notice then ns.Notice(string.format(FrEn("Repère posé : %s, %s", "Pin set: %s, %s"), s.name or row.name, ns.UiMapName(s.map))) end
      end or nil }
  end
  local e = row.e
  -- (le prix : seulement si un marchand la vend, ou si on ne sait rien d'elle — un butin de donjon ne s'achète pas)
  local sold = #sources == 0
  for _, s in ipairs(sources) do if s.kind == "v" or s.kind == "s" then sold = true end end
  local price, rep = sold and priceOf(row, sources) or nil, ns.CollectionRep(row)
  local needs = {}
  if e and e.level > 1 then needs[#needs + 1] = string.format(FrEn("niveau %d", "level %d"), e.level) end
  if rep then needs[#needs + 1] = string.format(FrEn("%s auprès de %s", "%s with %s"), rep.needText, rep.name) end
  if price or #needs > 0 then
    local lvlOk = not (e and e.level > 1) or ((UnitLevel and UnitLevel("player") or 0) >= e.level)
    list[#list + 1] = { title = price and (FrEn("Prix : ", "Price: ") .. ns.MoneyShort(price)) or FrEn("Ce qu'il te faut", "What you need"), key = "collp:" .. me, quality = 1, noWish = true, indent = 26,
      icon = I .. "INV_Misc_Coin_02", sub = #needs > 0 and (FrEn("Il te faut : ", "You need: ") .. table.concat(needs, ", ")) or nil,
      right = #needs > 0 and ((lvlOk and (not rep or rep.ok)) and FrEn("Tu peux", "You can") or FrEn("Pas encore", "Not yet")) or nil,
      rightColor = (lvlOk and (not rep or rep.ok)) and GREEN or GREY,
      tip = price and "Le prix des tables du jeu, avant les remises de réputation." or nil }
  end
  if #sources == 0 then
    list[#list + 1] = { title = FrEn("Provenance pas encore connue", "Source not known yet"), key = "colln:" .. me, quality = 1, noWish = true, indent = 26, icon = I .. "INV_Misc_QuestionMark", titleColor = GREY,
      sub = FrEn("Ouvre le marchand qui la vend : l'addon retiendra où il est.", "Open the merchant who sells it: the addon will remember where."),
      noHover = true }
  end
end
local function entryRow(list, row)
  local me = row.kind .. row.id
  local sources = ns.CollectionSources(row)
  local first = sources[1]
  local sub
  if first then
    sub = (first.kind == "n" or first.kind == "g") and first.text or (first.label .. FrEn(" : ", ": ") .. first.text .. (first.chance and " · " .. ns._CollectionPct(first.chance) or ""))
  else
    sub = FrEn("Provenance pas encore connue", "Source not known yet")
  end
  -- (le prix à droite seulement si un marchand la vend : sinon ce serait promettre qu'elle s'achète)
  local sold = false
  for _, s in ipairs(sources) do if s.kind == "v" or s.kind == "s" then sold = true end end
  local price = not row.owned and sold and priceOf(row, sources)
  list[#list + 1] = { title = row.name, key = "coll:" .. me, quality = row.e and row.e.quality or 1, noWish = true, icon = iconOf(row), face = row.face,
    sub = sub, right = row.owned and FrEn("Tu l'as", "Owned") or price and ns.MoneyShort(price) or nil, rightColor = row.owned and GREEN or GOLD,
    onClick = function() S.open = S.open ~= me and me or nil; again() end }
  if S.open == me then detail(list, row, sources) end
end

PAGE_FUNCS.collection = function()
  clearToolbar()
  hub.pageTitle:SetText(FrEn("Montures et mascottes", "Mounts and pets"))
  ns._ToolChoice(1, "Voir", { { "m", FrEn("Montures", "Mounts") }, { "p", FrEn("Mascottes", "Pets") } }, S.kind, function(v) S.kind, S.open = v, nil; resetScroll(); again() end)
  local knows = ns.CollectionKnowsOwned(S.kind)
  if knows then
    ns._ToolChoice(2, "Afficher", { { "all", FrEn("Toutes", "All") }, { "todo", FrEn("À obtenir", "To get") }, { "have", FrEn("Les tiennes", "Yours") } }, S.show,
      function(v) S.show = v; resetScroll(); again() end)
  end
  local all = ns.CollectionList(S.kind)
  local q = ns.isStr(hub.query) and ns.Fold(hub.query) or ""
  local have, todo, unknown, owned = {}, {}, {}, 0
  for _, row in ipairs(all) do
    if row.owned then owned = owned + 1 end
    if q == "" or ns.Fold(row.name):find(q, 1, true) then
      if row.owned then have[#have + 1] = row
      elseif #ns.CollectionSources(row) > 0 then todo[#todo + 1] = row
      else unknown[#unknown + 1] = row end
    end
  end
  local mounts = S.kind == "m"
  if not knows then
    hub.pageSub:SetText(mounts and FrEn("Le jeu ne dit pas lesquelles tu possèdes : voici toutes les montures, et d'où elles viennent.", "The game does not tell which ones you own: here are all the mounts, and where they come from.")
      or FrEn("Le jeu ne dit pas lesquelles tu possèdes : voici toutes les mascottes, et d'où elles viennent.", "The game does not tell which ones you own: here are all the pets, and where they come from."))
  elseif mounts then
    hub.pageSub:SetText(string.format(FrEn("Tu as %d des %d montures de ton camp. Clique sur une monture pour voir d'où elle vient.", "You own %d of your side's %d mounts. Click a mount to see where it comes from."), owned, #all))
  else
    hub.pageSub:SetText(string.format(FrEn("Tu as %d des %d mascottes. Clique sur une mascotte pour voir d'où elle vient.", "You own %d of the %d pets. Click a pet to see where it comes from."), owned, #all))
  end
  local list = {}
  local show = knows and S.show or "all"
  if show ~= "have" then
    if #todo > 0 then
      list[#list + 1] = { header = knows and FrEn("À obtenir", "To get") or FrEn("Provenance connue", "Source known"), count = #todo }
      for _, row in ipairs(todo) do entryRow(list, row) end
    end
    if #unknown > 0 then
      -- (repliées : une longue liste sans réponse ne doit pas noyer celles qu'on sait trouver ; une recherche les déplie)
      local openU = S.unknown or q ~= ""
      list[#list + 1] = { header = FrEn("Provenance pas encore connue", "Source not known yet"), count = #unknown }
      list[#list + 1] = { title = openU and FrEn("Replier la liste", "Fold the list") or FrEn("Voir la liste", "Show the list"), key = "collu", quality = 1, noWish = true, icon = I .. "INV_Misc_QuestionMark",
        sub = FrEn("Nouveautés de Forever : l'addon retient où elles se vendent quand tu ouvres leur marchand.", "New in Forever: the addon remembers where they are sold when you open their merchant."),
        right = openU and FrEn("Replier", "Fold") or FrEn("Voir", "Show"), rightColor = GOLD,
        onClick = function() S.unknown = not openU; again() end }
      if openU then for _, row in ipairs(unknown) do entryRow(list, row) end end
    end
  end
  if show ~= "todo" and #have > 0 then
    list[#list + 1] = { header = mounts and FrEn("Tes montures", "Your mounts") or FrEn("Tes mascottes", "Your pets"), count = #have }
    for _, row in ipairs(have) do entryRow(list, row) end
  end
  if #list == 0 then
    showRows({}, q ~= "" and FrEn("Rien à ce nom. Essaie un mot plus court.", "Nothing by that name. Try a shorter word.")
      or show == "have" and FrEn("Tu n'en as encore aucune.", "You do not own any yet.")
      or FrEn("Tu les as toutes !", "You own them all!"))
    return
  end
  showRows(list)
end
end)
