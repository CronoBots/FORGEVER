-- Améliorations : BiS par emplacement. Les 5 meilleurs objets de chaque emplacement (« BiS 1 » à « BiS 5 »), ta pièce
-- portée juste dessous si elle n'en fait pas partie ; plus de vue « Pour moi » ni de « Voir plus ». Menus déroulants
-- refermés par un clic ailleurs, par Échap et à la fermeture de la fenêtre.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, info) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and info) and (" · " .. tostring(info)) or "")); if not ok then fails = fails + 1 end end
local clean = function(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
ns:ShowHub("upgrades")
local hub = WFOHubFrame
-- Sections affichées : { titre, lignes = { { right, sub, name } } }
local function sections()
  local out, cur = {}, nil
  for _, r in ipairs(hub.rows or {}) do
    if r._shown then
      if r.isHead then cur = { title = clean(r.data.header or r.head._text), rows = {} }; out[#out + 1] = cur
      elseif cur then cur.rows[#cur.rows + 1] = { right = clean(r.data and r.data.right), sub = clean(r.sub._text), name = clean(r.name._text) } end
    end
  end
  return out
end
local function toolbar()
  local t = {}
  for _, b in ipairs(hub.toolButtons) do if b:IsShown() then t[#t + 1] = clean(b.text._text) end end
  return table.concat(t, " | ")
end

check("titre « Améliorations · BiS par emplacement »", clean(hub.pageTitle._text) == "Améliorations · BiS par emplacement")
check("barre : la liste, et l'emplacement, plus de « Pour moi » ni « Tout replier »", toolbar():find("Liste : Avant raid | Emplacement : ", 1, true) == 1 and toolbar():find("Emplacement : tous", 1, true)
  and not toolbar():find("Pour moi", 1, true) and not toolbar():find("Tout replier", 1, true), toolbar())
local secs = sections()
local okRanks, okMax, okNoMore, worn, wornBelow = true, true, true, 0, 0
for _, s in ipairs(secs) do
  local top = 0
  for i, r in ipairs(s.rows) do
    if r.name:find("^Voir ") then okNoMore = false end
    -- (29/12/2026 : seuls les choix des guides ont un rang ; une pièce portée qu'ils ne citent pas est « hors guides »)
    local out = r.sub:find("[Tt]a pièce portée") and r.right == "hors guides"
    if not (r.right:find("^BiS %d+") or out) then okRanks = false; print("   rang : " .. r.right) end
    if r.sub:find("[Tt]a pièce portée") then
      wornBelow = wornBelow + 1
      if i <= top then okMax = false end
      local n = tonumber(r.right:match("^BiS (%d+)"))
      if not out and (not n or n <= 5) then okMax = false; print("   pièce portée ajoutée alors qu'elle est BiS " .. tostring(n)) end
    else
      top = top + 1
      if r.sub:find("porté", 1, true) then worn = worn + 1 end
    end
  end
  if top > 5 then okMax = false; print("   " .. s.title .. " : " .. top .. " objets") end
end
print("sections : " .. #secs .. " · pièces portées dans les 5 BiS : " .. worn .. " · dessous : " .. wornBelow)
check("rangs écrits « BiS n »", okRanks)
check("5 objets au plus par emplacement, ta pièce dessous seulement si elle n'y est pas", okMax and #secs >= 12)
check("chaque pièce portée apparaît (dans les 5 BiS ou dessous)", worn + wornBelow >= 10)
check("plus de bouton « Voir plus »", okNoMore)

-- Liste d'avant raid : jamais de butin de raid ; liste de raid : il peut passer devant (demandé le 18/12/2026)
local function hasRaid()
  for _, g in ipairs(ns:SlotTop(5)) do
    for _, x in ipairs(g.items) do if x.raid then return true end end
  end
  return false
end
check("avant raid : aucun objet de raid dans les 5 premiers", not hasRaid())
local raidLoot
for id, raw in pairs(ns.ITEMS_DB) do
  local d = ns.DBItem(id)
  if d and ns.isStr(d.src) and d.src:match("^d:2159:") then raidLoot = id break end -- (Onyxia)
end
check("avant raid : pas de rang pour le butin de raid", raidLoot and ns:SlotRank("wfo:" .. raidLoot) == nil)
local listB = hub.toolButtons[1]
listB._scripts.OnClick(listB)
local menu0 = _G.WFOChoiceMenu
local picked = false
for _, b in ipairs(menu0.items or menu0.rows or {}) do
  local t = clean(b.t and b.t:GetText())
  if b:IsShown() and t == "Raid" then b._scripts.OnClick(b); picked = true break end
end
if not picked then ns:SetBisMode("raid"); ns:ShowHub("upgrades") end
check("choix « Raid » dans la liste déroulante : gardé pour ce jeu de talents, la barre le montre", picked and ns:BisMode() == "raid" and toolbar():find("Liste : Raid", 1, true) == 1, toolbar())
check("raid : le butin de raid entre dans les 5 premiers", hasRaid())
check("raid : le butin de raid a un rang", ns:SlotRank("wfo:" .. raidLoot) ~= nil)
local k = ns:GetProfileKey()
local sub = clean(hub.pageSub._text)
if ns.BIS_RAID[k] then check("raid : liste des sources, butin de raid compris", sub:find("butin de raid compris", 1, true), sub)
else check("raid sans liste des guides : dit en clair", sub:find("Pas encore de liste de raid", 1, true), sub) end
-- JcJ : les récompenses JcJ et la liste JcJ de ForeverDB (choix du 18/12/2026), avec le grade requis
ns:SetBisMode("pvp"); ns:ShowHub("upgrades")
local pvpList = ns.BIS_PVP[ns:GetProfileKey()]
local listed = {}
for _, l in pairs(pvpList or {}) do for _, v in ipairs(l) do listed[v[1]] = true end end
local onlyPvp, nPvp, nFdb = true, 0, 0
for _, g in ipairs(ns:SlotTop(5)) do
  for _, x in ipairs(g.items) do
    local d = ns.DBItem(x.id); nPvp = nPvp + 1
    if listed[x.id] then nFdb = nFdb + 1
    elseif not (d and ns:InGearMode(d)) or d.src:match("^d:2159:") then onlyPvp = false end
  end
end
check("JcJ : liste de ForeverDB pour la spé", pvpList ~= nil)
-- (22/12/2026 : tout ce qui est hors raid, rangé par les poids JcJ ; du raid, seulement ce que cite ForeverDB)
check("JcJ : pas de butin de raid hors de la liste ForeverDB", onlyPvp and nPvp > 0 and nFdb > 0, nPvp .. "/" .. nFdb)
local headId
for _, g in ipairs(ns:SlotTop(5)) do if g.items[1] and listed[g.items[1].id] and ns:IsRankBis(g.items[1].id) then headId = g.items[1].id break end end
check("JcJ : la tête de liste de ForeverDB est en tête, raison nommée", headId and ns:BisReason(headId) == "liste JcJ de ForeverDB", headId and ns:BisReason(headId))
check("JcJ : le sous-titre nomme ForeverDB", clean(hub.pageSub._text):find("ForeverDB", 1, true) ~= nil, clean(hub.pageSub._text))
check("JcJ : les variantes reprennent la liste de leur spé", ns.BIS_PVP.WARRIOR_FURY_2H == ns.BIS_PVP.WARRIOR_FURY and ns.BIS_PVP.DRUID_BEAR == ns.BIS_PVP.DRUID_FERAL)
local subs = {}
for _, sct in ipairs(sections()) do for _, r in ipairs(sct.rows) do subs[#subs + 1] = r.sub end end
check("JcJ : le grade requis est écrit", table.concat(subs, "\n"):find("JcJ : ", 1, true) ~= nil)
check("JcJ : le butin de raid hors liste ForeverDB n'a pas de rang", listed[raidLoot] or ns:SlotRank("wfo:" .. raidLoot) == nil)
check("JcJ : la barre le montre", toolbar():find("Liste : JcJ", 1, true) == 1, toolbar())
ns:SetBisMode("pre"); ns:ShowHub("upgrades")
check("retour à l'avant raid", ns:BisMode() == "pre" and not hasRaid() and toolbar():find("Liste : Avant raid", 1, true) == 1)

-- « Voir les BiS » d'une pièce (page Équipement) : seulement cet emplacement
hub.filterSlot = 1
ns:ShowHub("upgrades")
secs = sections()
check("filtre d'emplacement : Tête seulement", #secs == 1 and secs[1].title == "Tête" and toolbar():find("Emplacement : Tête", 1, true))
ns:ShowHub("home"); ns:ShowHub("upgrades")
check("filtre oublié en quittant la page", #sections() >= 12)

-- Liste déroulante (les sources, page Équipement) : refermé par un clic ailleurs, et par la fermeture de la fenêtre
hub.planTab = "bis"; ns:ShowHub("gear")
local specB = ns._PlanFrame.src
specB._scripts.OnClick(specB)
local menu = _G.WFOChoiceMenu
check("menu ouvert, fermable par Échap", menu and menu:IsShown() and menu.catcher and menu.catcher:IsShown())
local found = false
for _, n in ipairs(UISpecialFrames) do if n == "WFOChoiceMenu" then found = true end end
check("… inscrit pour Échap", found)
menu.catcher._scripts.OnClick(menu.catcher)
check("clic ailleurs : menu refermé", not menu:IsShown() and not menu.catcher:IsShown())
specB._scripts.OnClick(specB)
hub:Hide()
for _, h in ipairs(hub._hooks.OnHide or {}) do h(hub) end
check("fenêtre fermée : menu refermé", not menu:IsShown())
check("liste BiS de la page Équipement : les mêmes icônes, puis cachées ailleurs", #ns._PlanFrame.who.classes == 9 and ns._PlanFrame.who:IsShown())
hub.planTab = "up"; ns:ShowHub("gear"); check("autre onglet : sans icônes", not ns._PlanFrame.who:IsShown())
if fails > 0 then os.exit(1) end
print("BIS OK")
