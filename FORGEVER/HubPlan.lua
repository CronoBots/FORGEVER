-- FORGEVER — Mon personnage : la page Équipement en deux moitiés (21/12/2026, « regarde le contenu et je veux pouvoir
-- faire pareil avec mon addon ») : ton personnage à gauche ; à droite une liste d'objets à onglets (Suggéré, Souhaits, En
-- vente, Liste BiS, Détail), filtrée par emplacement, niveau, source et mot. Un clic sur un objet l'essaie : il habille
-- le personnage, prend la place de ta pièce, et tes caractéristiques disent ce qui change. Rien n'est équipé.
local _, ns = ...
ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end

local X, TAB_H = 514, 34 -- début de la moitié droite, hauteur des onglets
local TABS = { { "up", "Suggéré" }, { "wish", "Souhaits", "wish" }, { "ah", "En vente", "ah" }, { "bis", "Liste BiS" }, { "detail", "Détail" } }
local SRC = { { "", "Toutes les sources" }, { "dungeon", "Donjon" }, { "raid", "Raid" }, { "quest", "Quête" }, { "craft", "Métier" },
  { "rep", "Réputation" }, { "vendor", "Marchand" }, { "pvp", "PvP" }, { "world", "Monde" } }
local SRC_ART = { dungeon = "Interface\\Icons\\INV_Misc_Key_10", raid = "Interface\\Icons\\INV_Misc_Head_Dragon_01", quest = "Interface\\Icons\\INV_Misc_Note_02",
  craft = "Interface\\Icons\\Trade_BlackSmithing", rep = "Interface\\Icons\\INV_Misc_Ribbon_01", vendor = "Interface\\Icons\\INV_Misc_Coin_01",
  pvp = "Interface\\Icons\\" .. ns.PVP_ICON, world = "Interface\\Icons\\INV_Misc_Map_01", other = "Interface\\Icons\\INV_Misc_QuestionMark" }
local SRC_NAME = { other = "Autre source" }
for i = 2, #SRC do SRC_NAME[SRC[i][1]] = SRC[i][2] end
local STATS = { { "STR", "Force", 1 }, { "AGI", "Agilité", 2 }, { "STA", "Endurance", 3 }, { "INT", "Intelligence", 4 }, { "SPI", "Esprit", 5 } }
-- (« Liste BiS » ne dépend d'aucun interrupteur de page : c'est le seul endroit où voir les BiS)
local MAX = 60 -- niveau maximum de Forever
-- Choix de la page, gardés le temps de la session (lo, hi : false = 1 et ton niveau)
local P = { lo = false, hi = false, src = "", q = "", raw = "" }
ns._PlanView = P -- (tests)
local view

-- Pièces essayées : { [emplacement] = objet }, gardées par personnage
local function plan()
  local db = ns.db
  db.gearPlan = type(db.gearPlan) == "table" and db.gearPlan or {}
  local k = ns.charKey or "?"
  local t = db.gearPlan[k]
  if type(t) ~= "table" then t = {}; db.gearPlan[k] = t end
  return t
end
function ns._PlanOf(slot)
  local all = ns.db and ns.db.gearPlan
  local t = type(all) == "table" and all[ns.charKey or "?"]
  return type(t) == "table" and t[slot] or nil
end
local function curSlot() return type(hub.selKey) == "string" and tonumber(hub.selKey:match("^slot:(%d+)$")) or nil end
local function myLevel() local l = UnitLevel("player"); return ns.isNum(l) and l > 0 and l or MAX end
local function tabNow()
  local want = hub.planTab or "up"
  for _, t in ipairs(TABS) do if t[1] == want and (not t[3] or ns.PageOn(t[3])) then return want end end
  return "up"
end

---------------------------------------------------------------------------
-- Essayage
---------------------------------------------------------------------------
-- Habille le personnage de la page avec les pièces essayées (le modèle vient d'être posé sur ta tenue)
function ns._PlanDress(only)
  local m = hub and hub.armory and hub.armory.model
  if not m then return end
  for slot, id in pairs(plan()) do
    if (not only or only == id) and slot ~= 18 then m.sameKey = false; pcall(m.TryOn, m, "item:" .. id) end
  end
end
local function twoHand(id) local d = id and ns.DBItem(id); return d and ns.TWOH_LOCS[d.loc or ""] and true or false end
-- Ce que l'essai change à tes caractéristiques
function ns._PlanDelta()
  local out, links = {}, ns:Equipped().links or {}
  local function add(link, k)
    local ok, t = pcall(ns.GetItemStatTable, ns, link)
    for _, s in ipairs(STATS) do
      local v = ok and type(t) == "table" and t[s[1]]
      if ns.isNum(v) then out[s[1]] = (out[s[1]] or 0) + v * k end
    end
  end
  local t = plan()
  for slot, id in pairs(t) do
    add("wfo:" .. id, 1)
    if links[slot] then add(links[slot], -1) end
  end
  if twoHand(t[16]) and links[17] and not t[17] then add(links[17], -1) end
  -- (main gauche essayée avec une arme à deux mains portée : le jeu retirerait l'arme)
  if t[17] and not t[16] and links[16] and twoHand(ns.GetItemID(links[16])) then add(links[16], -1) end
  return out
end
-- Bagues, bijoux, armes à une main : l'emplacement choisi, sinon le premier libre d'essai
local function placeOf(id)
  local d = ns.DBItem(id)
  local slots, cur, t = d and slotsOf(d.loc), curSlot(), plan()
  if not slots then return nil end
  for _, s in ipairs(slots) do if t[s] == id then return s end end
  for _, s in ipairs(slots) do if s == cur then return s end end
  for _, s in ipairs(slots) do if not t[s] and (s ~= 17 or #slots == 1 or ns:CanDW()) then return s end end
  return slots[1]
end
local function redraw(reset, only)
  updateArmory(not reset)
  if not reset then ns._PlanDress(only) end
  ns._PlanBar()
  if hub.detailShown then ns._PlanDraw() else ns._PlanList() end
end
function ns._PlanTry(id)
  local s = placeOf(id)
  if not s then return end
  local t = plan()
  local off = t[s] == id
  t[s] = not off and id or nil
  if not off then
    if s == 16 and twoHand(id) then t[17] = nil elseif s == 17 and twoHand(t[16]) then t[16] = nil end
  end
  redraw(off, id)
end
function ns._PlanDrop(slot)
  if not ns._PlanOf(slot) then return false end
  plan()[slot] = nil
  redraw(true)
  return true
end
function ns._PlanReset() wipe(plan()); redraw(true) end

---------------------------------------------------------------------------
-- Listes
---------------------------------------------------------------------------
-- (butin de monstres sans lieu précis : le monde)
local function catOf(d) local c = categoryOf(d); return c == "other" and "world" or c end
local function fits(d, slot)
  if not d then return false end
  local lvl, lo, hi = ns.LevelToGet(d), P.lo or 1, P.hi or myLevel()
  if lvl > hi or (lo > 1 and lvl < lo) then return false end
  if P.src ~= "" and catOf(d) ~= P.src then return false end
  if slot then
    local ok = false
    for _, s in ipairs(slotsOf(d.loc) or {}) do if s == slot then ok = true end end
    if not ok then return false end
  end
  if P.q ~= "" then
    local en = ns.ITEMS_NAME and ns.ITEMS_NAME[d.id] or ""
    if en:lower():find(P.q, 1, true) then return true end
    if ns.Fold(ns:SourceText(d) or ""):find(P.q, 1, true) then return true end
    return ns.Fold(itemName(d.id) or ""):find(P.q, 1, true) ~= nil
  end
  return true
end
-- Objets qui t'améliorent. Jusqu'à ton niveau : le même calcul que « Mes 3 meilleures » ; au-delà : tout ce que ta classe
-- portera (gardé tant que rien ne change)
local future = {}
local function upgrades()
  if (P.hi or 0) <= myLevel() then
    local out = {}
    local ok, res = pcall(ns.BestInGame, ns, 200)
    for _, r in ipairs(ok and res or {}) do
      for _, x in ipairs(r.list or {}) do out[#out + 1] = { d = x.d, pct = x.pct or 0, key = r.group.slots[1] } end
    end
    return out
  end
  local gen = tostring(ns.valGen) .. ":" .. tostring(ns:GetProfileKey()) .. ":" .. myLevel()
  if future.gen ~= gen then
    future = { gen = gen, list = {} }
    for _, list in pairs(ns:RankIndex().byLoc) do
      for _, d in ipairs(list) do
        local diff, pct
        if ns:InGearMode(d) then diff, pct = ns:UpgradeGain("wfo:" .. d.id) end
        if ns.isNum(diff) and diff > 0.05 then future.list[#future.list + 1] = { d = d, pct = pct or 0 } end
      end
    end
  end
  return future.list
end
local function pctText(p) return string.format(math.abs(p) < 10 and "%+.1f %%" or "%+.0f %%", p) end
-- La pièce est-elle à toi ? « worn » (sur toi), « bags » (sacs ou banque), nil. (31/12/2026, « je l'ai et ça ne me le
-- met pas à droite » : la Liste BiS ne disait pas quelles pièces tu as déjà.) Les pièces portées sont relues au plus
-- une fois par seconde, la liste en demande une par ligne.
local wornAt, wornIds = -1e9, {}
local function ownState(id)
  local now = GetTime and GetTime() or 0
  if now - wornAt > 1 or now < wornAt then
    wornAt, wornIds = now, {}
    local okE, eq = pcall(ns.Equipped, ns)
    for _, l in pairs(okE and type(eq) == "table" and eq.links or {}) do local w = ns.GetItemID(l); if w then wornIds[w] = true end end
  end
  if wornIds[id] then return "worn" end
  local okC, n = pcall(ns.OwnedCount, ns, id)
  return okC and ns.isNum(n) and n > 0 and "bags" or nil
end
ns._PlanOwnState = ownState -- (tests)
ns._PlanOwnForget = function() wornAt = -1e9 end
local function row(d, pct, extra)
  local on = false
  for _, id in pairs(plan()) do if id == d.id then on = true end end
  local need = ns.LevelToGet(d)
  -- (« vers niv. 55 » quand le niveau n'est qu'estimé d'après le niveau d'objet, comme partout ailleurs)
  local lvl = need > 1 and ((ns._LevelText and ns._LevelText(d) or ns.FrEn("niv. ", "lvl ") .. need) .. " · ") or ""
  local quest = ns.QuestChain ~= nil and d.src and ns.ParseSource(d.src) == "q"
  -- (récompense JcJ : l'honneur et les marques à réunir, plus utiles que « honneur » tout court ; le rang reste s'il manque)
  local pvp = ns.PvPCostShort and ns.PvPCostShort(d, ns:PlanForKey() ~= nil and ns:PlanForKey() ~= false)
  if pvp and ns:PvPRankRequired(d) > ns:PvPRank() then pvp = pvp .. " · " .. ns.FrEn("rang ", "rank ") .. ns:PvPRankRequired(d) end
  return { id = d.id, plan = true, cat = catOf(d), quest = quest and true or false, mark2 = quest and "Interface\\GossipFrame\\AvailableQuestIcon" or nil, sub = pvp and ((extra or "") .. pvp) or lvl .. (extra or "") .. ns.SourceLine(d),
    right = pct and pctText(pct) or "", rightColor = pct and (pct > 0 and { 0.3, 1, 0.4 } or { 1, 0.4, 0.4 }) or nil, _p = pct or -1e9,
    mark = on and "Interface\\RaidFrame\\ReadyCheck-Ready" or nil, extraTip = on and "Clic : ne plus l'essayer" or "Clic : l'essayer sur ton personnage",
    onClick = function() ns._PlanTry(d.id) end }
end
local function byGain(list)
  table.sort(list, function(a, b) if a._p ~= b._p then return a._p > b._p end return a.id < b.id end)
  for i = #list, 151, -1 do list[i] = nil end
  return list
end
-- Les 150 meilleures de { { d, pct, extra }, … } : seules celles-là deviennent des lignes (à haut niveau, 2 500 pièces
-- étaient préparées à chaque affichage pour n'en montrer que 150)
local function bestRows(list)
  for _, x in ipairs(list) do x.p = x.pct or -1e9 end
  table.sort(list, function(a, b) if a.p ~= b.p then return a.p > b.p end return a.d.id < b.d.id end)
  local out = {}
  for i = 1, math.min(#list, 150) do out[i] = row(list[i].d, list[i].pct, list[i].extra) end
  return out
end
local LISTS = {}
ns._PlanLists = LISTS -- (tests)
function LISTS.up(slot)
  local list, seen = {}, {}
  for _, x in ipairs(upgrades()) do
    -- (une arme à une main compte pour la main droite et la gauche : chacune son gain ; sans emplacement choisi, le premier)
    if not seen[x.d.id] and not (slot and x.key and (slot == 16 or slot == 17) and x.key ~= slot) and fits(x.d, slot) then
      seen[x.d.id] = true; list[#list + 1] = { d = x.d, pct = x.pct }
    end
  end
  return bestRows(list), "Rien de mieux avec ces filtres."
end
function LISTS.wish(slot)
  local list, pvp = {}, {}
  for id in pairs(ns:HubWishlist()) do
    local d = ns.DBItem(id)
    if fits(d, slot) then local _, pct = ns:UpgradeGain("wfo:" .. id); list[#list + 1] = row(d, pct); if ns.PvPCost(d) then pvp[#pvp + 1] = d end end
    -- (sceau, monture ou tabard des vendeurs JcJ : pas une pièce à essayer, mais son prix compte dans le total)
    local c = not d and P.q == "" and P.src == "" and ns.PvPItemCost(id, ns:PlanForKey() and true or false)
    local at = c and c.sealFor and slotsOf(c.sealFor)
    if c and (not slot or at and at[1] == slot) then
      pvp[#pvp + 1] = { id = id }
      local other = ns:PlanForKey() and true or false
      local need = ns.PvPNeedRank(id)
      local ask = need > (other and 0 or ns:PvPRank()) and " · " .. ns.FrEn("rang ", "rank ") .. need or ""
      list[#list + 1] = { id = id, plan = true, cat = "pvp", sub = ns._PvPCostText(c, other) .. ask, right = c.sealFor and ns.FrEn("Sceau", "Seal") or "", _p = -1e9 }
    end
  end
  byGain(list)
  local total = ns.PvPCostTotal(pvp, ns:PlanForKey() and true or false)
  if total then table.insert(list, 1, { header = total }) end
  return list, "Aucun souhait ici. L'étoile au bout d'une ligne ajoute l'objet à ta liste."
end
function LISTS.ah(slot)
  local ups, t, busy = ns:AHUpgrades({ soon = true })
  local list, seen = {}, {}
  for _, x in ipairs(ups or {}) do
    local d = x.d or ns.DBItem(x.id)
    if d and not seen[d.id] and fits(d, slot) then seen[d.id] = true; list[#list + 1] = { d = d, pct = x.pct, extra = x.price and (ns.MoneyText(x.price) .. " · ") or nil } end
  end
  return bestRows(list), busy and "Calcul en cours…" or not t and "Ouvre l'hôtel des ventes et lance une lecture : les améliorations en vente s'afficheront ici."
    or "Aucune amélioration en vente avec ces filtres."
end
-- Pour ta spé, une autre de ta classe, ou celle d'une autre classe (22/12/2026, « j'aime pouvoir voir les autres classes et
-- spés ») : le même choix que la page Améliorations
local function who()
  local _, mine = UnitClass("player")
  local class = type(hub.topClass) == "string" and hub.topClass or mine
  local keys = class == mine and ns:ClassProfileKeys() or ns._ClassBisKeys(class)
  for _, k in ipairs(keys) do if k == hub.topSpec then return class, k, class == mine end end
  return class, class == mine and ns:GetProfileKey() or keys[1], class == mine
end
function LISTS.bis(slot)
  local list = {}
  local class, key, own = who()
  local ok, top
  local lo, hi = P.lo or 1, P.hi or myLevel()
  if hi < MAX then
    -- (les listes BiS valent pour le niveau 60 : en dessous, les meilleures pièces de ces niveaux)
    for _, g in ipairs(ns:LevelTop(class, key, lo, hi)) do
      local n = 0
      for i, x in ipairs(g.list) do
        if n >= 5 then break end
        if fits(x.d, slot) then
          if n == 0 and not slot then list[#list + 1] = { header = g.label } end
          n = n + 1
          local r = row(x.d, nil)
          r.right, r.rightColor = "n° " .. i, i == 1 and { 1, 0.5, 0 } or ns.QTEXT[4]
          list[#list + 1] = r
        end
      end
    end
    if #list > 0 then table.insert(list, 1, { header = lo > 1 and ns.FrEn("Les meilleures pièces, niveaux " .. lo .. " à " .. hi, "The best pieces, levels " .. lo .. " to " .. hi) or ns.FrEn("Les meilleures pièces jusqu'au niveau " .. hi, "The best pieces up to level " .. hi) }) end
    return list, "Aucun objet classé avec ces filtres."
  end
  if own then ok, top = pcall(ns.SlotChoices, ns, 5, key) else ok, top = pcall(ns.OtherClassBis, ns, key) end
  for _, g in ipairs(ok and top or {}) do
    local part = {}
    for _, x in ipairs(g.items) do
      local d = ns.DBItem(x.id)
      if fits(d, slot) then
        local r = row(d, nil)
        r.right, r.rightColor = "BiS " .. x.rank, x.rank == 1 and { 1, 0.5, 0 } or ns.QTEXT[4]
        -- (pièce déjà à toi : une coche verte devant « BiS 1 », et le survol dit où elle est)
        r.own = own and ownState(x.id) or nil
        if r.own then
          r.right = "|cff40ff40✓|r " .. r.right
          r.extraTip = (r.own == "worn" and ns.FrEn("Tu la portes.", "You are wearing it.") or ns.FrEn("Tu l'as, dans tes sacs ou ta banque.", "You have it, in your bags or bank.")) .. "\n" .. ns.Tr(r.extraTip)
        end
        part[#part + 1] = r
      end
    end
    if #part > 0 then
      if not slot then list[#list + 1] = { header = g.label } end
      for _, r in ipairs(part) do list[#list + 1] = r end
    end
  end
  return list, "Aucun objet classé avec ces filtres."
end

---------------------------------------------------------------------------
-- Dessin
---------------------------------------------------------------------------
local function filtered() resetScroll(); ns._PlanBar(); ns._PlanList() end
local function levelBox(v, get, set)
  local e = CreateFrame("EditBox", nil, v)
  e:SetSize(34, 26); e:SetAutoFocus(false); e:SetMaxLetters(2); pcall(e.SetNumeric, e, true)
  setFont(e, "medium", 12); e:SetJustifyH("CENTER")
  e.box = box(e, "BACKGROUND", 5)
  e:SetScript("OnEnterPressed", function(self)
    local n = tonumber(self:GetText() or "")
    set(n and math.max(1, math.min(MAX, n)) or false)
    self:ClearFocus(); filtered()
  end)
  e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  -- (quitté sans Entrée : la valeur d'avant revient)
  e:SetScript("OnEditFocusLost", function(self) self:SetText(tostring(get())) end)
  function e.Look()
    e.box:SetColors(skin().panel, skin().border); e:SetTextColor(rgb(skin().text))
    if not (e.HasFocus and e:HasFocus() == true) then e:SetText(tostring(get())) end
  end
  return e
end
local function build()
  local v = CreateFrame("Frame", nil, hub.body)
  v:SetPoint("TOPLEFT", hub.body, "TOPLEFT", X, LIST_TOP); v:SetPoint("TOPRIGHT", hub.body, "TOPRIGHT", 0, LIST_TOP); v:SetHeight(TAB_H + 74)
  v.tabs = {}
  for i, t in ipairs(TABS) do
    local b = makeButton(v, t[2], 120, TAB_H, function() hub.planTab = t[1]; resetScroll(); ns:ShowHub("gear") end, "plate")
    b.line:ClearAllPoints(); b.line:SetPoint("BOTTOMLEFT", 5, 1); b.line:SetPoint("BOTTOMRIGHT", -5, 1)
    b.key = t[1]; v.tabs[i] = b
  end
  local f = CreateFrame("Frame", nil, v); v.bar = f
  f:SetPoint("TOPLEFT", 0, -TAB_H - 8); f:SetPoint("TOPRIGHT", 0, -TAB_H - 8); f:SetHeight(62)
  v.all = makeButton(f, "Tous", 58, 26, function() hub.selKey = false; resetScroll(); updateArmory(true); filtered() end); v.all:SetPoint("TOPLEFT", 0, 0)
  v.slot = text(f, "GameFontNormal", 14, "medium"); v.slot:SetPoint("LEFT", v.all, "RIGHT", 10, 0); v.slot:SetWidth(150); v.slot:SetJustifyH("LEFT"); v.slot:SetWordWrap(false)
  v.src = makeButton(f, "", 150, 26, function(self) openChoiceMenu(self, SRC, function(k) P.src = k or ""; filtered() end, P.src) end)
  v.src:SetPoint("TOPRIGHT", 0, 0)
  v.full = makeButton(f, "Tout", 52, 26, function() P.lo, P.hi = false, MAX; filtered() end); v.full:SetPoint("RIGHT", v.src, "LEFT", -6, 0)
  v.mine = makeButton(f, "Mon niveau", 86, 26, function() P.lo, P.hi = false, false; filtered() end); v.mine:SetPoint("RIGHT", v.full, "LEFT", -6, 0)
  v.hi = levelBox(f, function() return P.hi or myLevel() end, function(n) P.hi = n end)
  v.dash = text(f, "GameFontHighlight", 12); v.dash:SetText("–"); v.dash:SetPoint("RIGHT", v.hi, "LEFT", -5, 0)
  v.lo = levelBox(f, function() return P.lo or 1 end, function(n) P.lo = n end); v.lo:SetPoint("RIGHT", v.dash, "LEFT", -5, 0)
  v.lvl = text(f, "GameFontHighlight", 12); v.lvl:SetText("Niveau"); v.lvl:SetPoint("RIGHT", v.lo, "LEFT", -8, 0)
  v.find = ns._SearchField(f, BODY_W - X, "Nom, boss, donjon ou métier…", function() return f:IsShown() end, function(q) P.q = ns.Fold(q or ""); P.raw = q or ""; resetScroll(); ns._PlanList() end)
  v.find:SetPoint("TOPLEFT", 0, -34)
  -- (la page entière : « Réinitialiser » arrive dans la barre du haut dès qu'une autre classe ou spé est choisie)
  v.who = ns._WhoBar(f, function() resetScroll(); ns:ShowHub("gear") end); v.who:SetPoint("TOPLEFT", 0, -68); v.who.right = f
  v:Hide()
  ns._EXTRA_VIEWS = ns._EXTRA_VIEWS or {}
  ns._EXTRA_VIEWS.gearPlan = v -- (cachée avec les autres quand la page change)
  ns._PlanFrame = v -- (tests)
  return v
end
-- Caractéristiques : en champ de bataille et en plein combat, le jeu les cache aux addons (« — », capture du 22/12/2026) ;
-- les dernières lues restent affichées, en gris, même après un /reload en pleine partie (gardées par personnage)
local function kept()
  ns.db.lastStats = type(ns.db.lastStats) == "table" and ns.db.lastStats or {}
  local k = ns.charKey or "?"
  ns.db.lastStats[k] = type(ns.db.lastStats[k]) == "table" and ns.db.lastStats[k] or {}
  return ns.db.lastStats[k]
end
local function readStat(st)
  if not UnitStat then return nil end
  local lastStat = kept()
  local ok, base, eff, plus = pcall(UnitStat, "player", st[3])
  if ok and ns.isNum(eff) then lastStat[st[1]] = { eff, ns.isNum(plus) and plus > 0 and ns.isNum(base) }; return lastStat[st[1]], true end
  return lastStat[st[1]], false
end
local sf = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_REGEN_ENABLED" }) do sf:RegisterEvent(e) end
sf:SetScript("OnEvent", function() for _, st in ipairs(STATS) do readStat(st) end end)
function ns._PlanBar()
  local v = view
  if not v then return end
  local tab, slot, s = tabNow(), curSlot(), skin()
  local shown, sum = {}, 0
  for i, t in ipairs(TABS) do
    local b = v.tabs[i]
    local on = not t[3] or ns.PageOn(t[3])
    b:SetShown(on and true or false)
    if on then
      local w = b.text:GetStringWidth()
      b.tw = math.ceil(ns.isNum(w) and w > 0 and w or 60)
      sum = sum + b.tw; shown[#shown + 1] = b
    end
  end
  -- (répartis sur toute la largeur, comme ceux du haut de la fenêtre)
  local pad = math.floor((BODY_W - X - sum - (#shown - 1) * 5) / #shown)
  local x = 0
  for _, b in ipairs(shown) do
    b:SetSize(b.tw + pad, TAB_H); b:ClearAllPoints(); b:SetPoint("TOPLEFT", x, 0); x = x + b.tw + pad + 5
    b:SetActive(b.key == tab)
  end
  v.bar:SetShown(tab ~= "detail")
  -- (liste BiS : pour quelle classe et quelle spé, sous la recherche)
  if tab == "bis" then v.who.Fill(who()) else v.who:Hide() end
  v.all:SetActive(not slot)
  v.slot:SetText(slot and slotLabel(slot) or ""); v.slot:SetTextColor(rgb(accent()))
  local name = SRC[1][2]
  for _, c in ipairs(SRC) do if c[1] == P.src then name = c[2] end end
  v.src:SetLabel(ns.Tr(name) .. " ▾"); v.src:SetActive(P.src ~= "")
  -- (au niveau maximum, « Mon niveau » et « Tout » diraient la même chose)
  local low = myLevel() < MAX
  v.mine:SetShown(low); v.full:SetShown(low)
  v.mine:SetActive(not P.lo and (P.hi or myLevel()) == myLevel()); v.full:SetActive(not P.lo and P.hi == MAX)
  v.hi:ClearAllPoints(); v.hi:SetPoint("RIGHT", low and v.mine or v.src, "LEFT", -10, 0)
  v.lo.Look(); v.hi.Look(); v.find.Put(P.raw)
  v.lvl:SetTextColor(rgb(s.muted)); v.dash:SetTextColor(rgb(s.muted))
  -- Sous le personnage : ses caractéristiques, et ce que l'essai y change
  local a, d = hub.armory, ns._PlanDelta()
  for i, st in ipairs(STATS) do
    local c, now, fresh = a.stats[i], readStat(st)
    local val = now and now[1]
    local k = d[st[1]] or 0
    c.name:SetText(st[2]); c.name:SetTextColor(rgb(s.muted))
    c.val:SetText((val and string.format("%d", val + k) or "—") .. (k ~= 0 and string.format(k > 0 and " |cff4dff66+%d|r" or " |cffff7070%d|r", k) or ""))
    -- (vert : ton équipement et tes bonus l'augmentent, comme sur la fiche du jeu)
    if not fresh then c.val:SetTextColor(rgb(s.muted))
    elseif now[2] then c.val:SetTextColor(0.3, 1, 0.4) else c.val:SetTextColor(rgb(s.text)) end
  end
  a.statBox:SetColors(ns._Tones().well, s.border)
  a.undo:SetShown(next(plan()) ~= nil); a.undo:Restyle()
end
function ns._PlanList()
  if not (hub and hub.page == "gear" and view) or tabNow() == "detail" then return end
  local list, none = LISTS[tabNow()](curSlot())
  showRows(list, none)
end

-- Suite de quêtes qui mène à un objet (Preparation.lua, module Quêtes) : lue au survol et au clic ; nil sans ce module
local function chainOf(id)
  local d = ns.DBItem(id)
  local t, _, q = ns.ParseSource(d and d.src)
  if t ~= "q" or not ns.QuestChain or not tonumber(q) then return nil end
  local ok, c = pcall(ns.QuestChain, ns, tonumber(q))
  return ok and c and c.steps and #c.steps > 0 and c or nil
end
ns._PlanChain = chainOf -- (tests)
local STEP = { done = { "|cff4dff66✓|r ", 0.6, 0.6, 0.6 }, log = { "|cffffd100•|r ", 1, 0.82, 0 }, todo = { "|cff9d9d9d–|r ", 1, 1, 1 } }
local function chainTip(self)
  local c = chainOf(self.id)
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  ns.TrAdd(GameTooltip, "Suite de quêtes", 1, 0.82, 0)
  for _, x in ipairs(c and c.steps or {}) do local k = STEP[x.state] or STEP.todo; GameTooltip:AddLine(k[1] .. (x.name or "?"), k[2], k[3], k[4]) end
  if c and c.giver and c.giver.map then ns.TrAdd(GameTooltip, "Clic : un repère vers la prochaine quête", 0.6, 0.6, 0.6, true)
  elseif self.go then ns.TrAdd(GameTooltip, "Clic : voir où l'obtenir", 0.6, 0.6, 0.6, true) end
  GameTooltip:Show()
end
local function chainGo(self)
  local c = chainOf(self.id)
  local g = c and c.giver
  if g and g.map and g.x and ns.GoTo then ns.GoTo(g.map, g.x, g.y, g.name) elseif self.go then self.go() end
end
-- Icône de la source : le portail du donjon ou du raid (dessins de la carte du jeu), l'icône du métier
local PORTAL = { dungeon = "Dungeon", raid = "Raid" }
local function sourceArt(b, cat, src)
  if PORTAL[cat] then
    b.tex:SetTexCoord(0, 1, 0, 1)
    if ns.GameArt(b.tex, PORTAL[cat]) then b.edge:Hide() return end
  end
  local art = SRC_ART[cat] or SRC_ART.other
  if cat == "craft" then for _, l in ipairs(ns.RECIPE_LINES) do if (src or ""):find(l[2], 1, true) or (src or ""):find(ns.RecipeLineLabel(l[1]), 1, true) then art = l[3] end end end
  b.tex:SetTexture(art); b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92); b.edge:Show()
end

-- Bout d'une ligne de cette liste : le gain, sa source (clic : la page du boss, de la quête, du métier) et l'étoile des
-- souhaits
function ns._RowPlan(r, d)
  local b = rawget(r, "planF")
  if not d.plan then if b then b:Hide(); r.planBG.box:SetShown(false) end return end
  if not b then
    b = CreateFrame("Frame", nil, r); r.planF = b
    b:SetPoint("TOPRIGHT"); b:SetPoint("BOTTOMRIGHT"); b:SetWidth(98)
    local lv = r:GetFrameLevel()
    b:SetFrameLevel((ns.isNum(lv) and lv or 1) + 2)
    b.go = false
    -- Chaque objet dans son cadre
    local bg = CreateFrame("Frame", nil, r); r.planBG = bg
    bg:SetPoint("TOPLEFT", 0, -2); bg:SetPoint("BOTTOMRIGHT", 0, 2); bg:SetFrameLevel(math.max(0, (ns.isNum(lv) and lv or 1) - 1))
    bg.box = box(r, "BACKGROUND", 6, bg) -- (dessiné sur la ligne elle-même : ses textes restent devant)
    b.next = makeButton(b, "Suite", 52, 24, function(self) chainGo(self) end); b.next:SetPoint("RIGHT", -42, 0)
    b.next:HookScript("OnEnter", chainTip); b.next:HookScript("OnLeave", function() GameTooltip:Hide() end)
    b.next.id, b.next.go = false, false
    b.src = CreateFrame("Button", nil, b); b.src:SetSize(26, 26); b.src:SetPoint("RIGHT", -46, 0)
    b.src.edge = b.src:CreateTexture(nil, "BORDER"); b.src.edge:SetTexture(WHITE); b.src.edge:SetPoint("TOPLEFT", -1, 1); b.src.edge:SetPoint("BOTTOMRIGHT", 1, -1)
    b.src.tex = b.src:CreateTexture(nil, "ARTWORK"); b.src.tex:SetAllPoints(); b.src.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.src:SetScript("OnClick", function() if b.go then b.go() end end)
    b.src:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      ns.TrAdd(GameTooltip, SRC_NAME[r.data.cat] or "Autre source", 1, 0.82, 0)
      local it = ns.DBItem(r.data.id); ns.TrAdd(GameTooltip, it and ns:SourceText(it) or "Vendeurs PvP", 1, 1, 1, true)
      if b.go then ns.TrAdd(GameTooltip, "Clic : voir où l'obtenir", 0.6, 0.6, 0.6, true) end
      GameTooltip:Show()
    end)
    b.src:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b.wish = CreateFrame("Button", nil, b); b.wish:SetSize(26, 26); b.wish:SetPoint("RIGHT", -10, 0)
    b.wish.tex = b.wish:CreateTexture(nil, "ARTWORK"); b.wish.tex:SetSize(22, 22); b.wish.tex:SetPoint("CENTER")
    if not (b.wish.tex.SetAtlas and pcall(b.wish.tex.SetAtlas, b.wish.tex, "PetJournal-FavoritesIcon")) then b.wish.tex:SetTexture("Interface\\Common\\FavoritesIcon") end
    b.wish:SetScript("OnClick", function() ns:ToggleWish(r.data.id, ns:PlanForKey()) end)
    b.wish:SetScript("OnEnter", function(self)
      self.tex:SetAlpha(1)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      ns.TrAdd(GameTooltip, ns:HubWishlist()[r.data.id] and "Retirer de ta liste de souhaits" or "Ajouter à ta liste de souhaits", 1, 1, 1); GameTooltip:Show()
    end)
    b.wish:SetScript("OnLeave", function(self) self.tex:SetAlpha(ns:HubWishlist()[r.data.id] and 1 or 0.35); GameTooltip:Hide() end)
  end
  local wished = ns:HubWishlist()[d.id] and true or false
  pcall(b.wish.tex.SetDesaturated, b.wish.tex, not wished); b.wish.tex:SetAlpha(wished and 1 or 0.35)
  local it = ns.DBItem(d.id); sourceArt(b.src, d.cat, it and ns:SourceText(it) or ""); b.src.edge:SetVertexColor(rgb(skin().border))
  b.go = ns.SetPieceAction and ns.SetPieceAction(d.id) or false
  local sp = d.cat == "craft" and ns.RecipeSpellOfItem and ns.RecipeSpellOfItem(d.id)
  if sp and ns.RecipeBySpell and ns:RecipeBySpell(sp) and ns.PageOn("recipes") then b.go = function() ns:_ShowRecipe(sp) end end
  b.src:SetAlpha(b.go and 1 or 0.6)
  b.next.id, b.next.go = d.id, b.go
  b.next:SetShown(d.quest); b.src:SetShown(not d.quest)
  if d.quest then b.next:Restyle() end
  r.sep:SetShown(false)
  r.planBG.box:SetColors(ns._Tones().well, d.mark and accent() or skin().border)
  r.star:Hide() -- (l'étoile est au bout de la ligne)
  r.right:ClearAllPoints(); r.right:SetPoint("RIGHT", -104, 0) -- (avant « Suite », large de 52)
  r.name:SetPoint("RIGHT", r, "RIGHT", -174, 0); r.sub:SetPoint("RIGHT", r, "RIGHT", -174, 0)
  b:Show()
end

-- Clic sur une pièce autour du personnage
function ns._PlanPick(slot)
  hub.selKey = "slot:" .. slot
  if hub.page ~= "gear" or not view or tabNow() == "detail" then ns:ShowHub("gear") return end
  updateArmory(true); filtered()
end
-- Moitié droite de la page (PAGE_FUNCS.gear, HubPerso.lua)
function ns._PlanDraw()
  if not view then view = build() end
  view:Show()
  ns._PlanBar()
  local detail = tabNow() == "detail"
  hub.detailShown = detail
  hub.detail:SetShown(detail)
  if detail then
    ns._HideRows(); hub.scroll:Hide()
    local slot = curSlot()
    local id = slot and ns._PlanOf(slot)
    if id then showDetail({ id = id }) elseif slot then slotDetail(slot) else ns._GearSummary() end
    return
  end
  hub.scroll:ClearAllPoints()
  hub.scroll:SetPoint("TOPLEFT", hub.body, "TOPLEFT", X, LIST_TOP - TAB_H - 78 - (tabNow() == "bis" and ns.WHO_H + 8 or 0)); hub.scroll:SetPoint("BOTTOMRIGHT", hub.body, "BOTTOMRIGHT", 0, 0)
  hub.scroll:Show()
  ns._PlanList()
end
end)
