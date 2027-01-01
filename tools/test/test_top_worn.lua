-- Les BiS par emplacement : un seul endroit (31/12/2026, « 3 endroits pour afficher les bis ? », choix « retirer les
-- deux autres »), l'onglet « Liste BiS » de la page Équipement. La vue « Par emplacement » de la page Améliorations est
-- retirée ; ses anciens liens mènent à l'onglet. Menus déroulants refermés par un clic ailleurs, par Échap et à la
-- fermeture de la fenêtre.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, info) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and info) and (" · " .. tostring(info)) or "")); if not ok then fails = fails + 1 end end
local clean = function(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
ns:ShowHub("upgrades")
local hub = WFOHubFrame
local function bisTab() ns:ShowHub("bislist") end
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

check("Améliorations : la page est « Mes 3 meilleures », plus de vue « BiS par emplacement »", hub.page == "upgrades" and clean(hub.pageTitle._text) == "Améliorations · Mes 3 meilleures"
  and not toolbar():find("Emplacement", 1, true) and not toolbar():find("Par emplacement", 1, true), clean(hub.pageTitle._text) .. " · " .. toolbar())
ns:ShowHub("best3")
check("ancien nom « best3 » : la page Améliorations", hub.page == "upgrades")
for _, old in ipairs({ "top", "bis", "bislist" }) do
  ns:ShowHub("home"); ns:ShowHub(old)
  check("ancien lien « " .. old .. " » : la page Équipement, onglet « Liste BiS »", hub.page == "gear" and hub.planTab == "bis", tostring(hub.page) .. " " .. tostring(hub.planTab))
end
check("barre : l'objectif", toolbar():find("Objectif : Avant raid", 1, true) ~= nil, toolbar())
local secs = sections()
local okRanks, okMax = true, true
for _, s in ipairs(secs) do
  if #s.rows > 5 then okMax = false; print("   " .. s.title .. " : " .. #s.rows .. " objets") end
  for _, r in ipairs(s.rows) do if not (r.right:gsub("^✓ ", "")):find("^BiS %d+") then okRanks = false; print("   rang : " .. r.right) end end
end
check("liste BiS : rangs écrits « BiS n »", okRanks)
check("liste BiS : 5 objets au plus par emplacement, tous les emplacements", okMax and #secs >= 12, #secs)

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
ns:SetBisMode("raid"); bisTab()
check("objectif « Raid » : gardé pour ce jeu de talents, la barre le montre", ns:BisMode() == "raid" and toolbar():find("Objectif : Raid", 1, true) ~= nil, toolbar())
check("raid : le butin de raid entre dans les 5 premiers", hasRaid())
check("raid : le butin de raid a un rang", ns:SlotRank("wfo:" .. raidLoot) ~= nil)
-- JcJ : les récompenses JcJ et la liste JcJ de ForeverDB (choix du 18/12/2026), avec le grade requis
ns:SetBisMode("pvp"); bisTab()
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
check("PvP : liste de ForeverDB pour la spé", pvpList ~= nil)
-- (22/12/2026 : tout ce qui est hors raid, rangé par les poids JcJ ; du raid, seulement ce que cite ForeverDB)
check("PvP : pas de butin de raid hors de la liste ForeverDB", onlyPvp and nPvp > 0 and nFdb > 0, nPvp .. "/" .. nFdb)
local headId
for _, g in ipairs(ns:SlotTop(5)) do if g.items[1] and listed[g.items[1].id] and ns:IsRankBis(g.items[1].id) then headId = g.items[1].id break end end
check("PvP : la tête de liste de ForeverDB est en tête, raison nommée", headId and ns:BisReason(headId) == "liste PvP de ForeverDB", headId and ns:BisReason(headId))
check("PvP : les variantes reprennent la liste de leur spé", ns.BIS_PVP.WARRIOR_FURY_2H == ns.BIS_PVP.WARRIOR_FURY and ns.BIS_PVP.DRUID_BEAR == ns.BIS_PVP.DRUID_FERAL)
local subs = {}
for _, sct in ipairs(sections()) do for _, r in ipairs(sct.rows) do subs[#subs + 1] = r.sub end end
check("PvP : le rang requis est écrit", table.concat(subs, "\n"):find("rang %d+") ~= nil)
check("PvP : le butin de raid hors liste ForeverDB n'a pas de rang", listed[raidLoot] or ns:SlotRank("wfo:" .. raidLoot) == nil)
check("PvP : la barre le montre", toolbar():find("Objectif : PvP", 1, true) ~= nil, toolbar())
ns:SetBisMode("pre"); bisTab()
check("retour à l'avant raid", ns:BisMode() == "pre" and not hasRaid() and toolbar():find("Objectif : Avant raid", 1, true) ~= nil)

-- « Voir les BiS » d'une pièce (page Équipement) : l'onglet « Liste BiS », sans quitter la page
ns:ShowHubSlot(1)
check("clic sur une pièce : son détail", hub.page == "gear" and hub.planTab == "detail")
bisTab()
local shown, heads = 0, 0
for _, r in ipairs(hub.rows or {}) do if r._shown then shown = shown + 1; if r.isHead then heads = heads + 1 end end end
check("« Voir les BiS » : l'onglet « Liste BiS » de la même page, pour cet emplacement seulement", hub.page == "gear" and hub.planTab == "bis" and shown >= 1 and shown <= 5 and heads == 0, shown)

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
