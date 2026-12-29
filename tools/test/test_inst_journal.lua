dofile("tools/test/test_drakotan.lua")
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")) end
ns:ShowHub("home")
WFOHubFrame.instFilter = "level"; ns:ShowHub("instances")
local v = WFOHubFrame.instView
local n = 0
for _, c in ipairs(v.cards) do if c._shown then n = n + 1; if n <= 3 then print("carte", clean(c.name._text), "|", clean(c.lvl._text), "|", clean(c.ups._text), "|", clean(c.tag._text)) end end end
assert(n > 0 and v._shown and not WFOHubFrame.scroll._shown, "cartes affichées à la place de la liste")
-- Cartes façon journal : grandes, nom en haut, « x/y quêtes » avec le blason du camp, coche si tout est rendu
local realSetSize, realSetTex = MockFrame.SetSize, MockFrame.SetTexture
MockFrame.SetSize = function(self, w, h) self._w, self._h = w, h end
MockFrame.SetTexture = function(self, t) self._tex = t end
ns:ShowHub("instances")
local first = v.cards[1]
local chh = first._h
print("hauteur d'une carte :", chh)
assert(chh >= 104 and chh <= 168, "carte assez haute pour l'illustration")
for _, c in ipairs(v.cards) do
  if c._shown then
    local t = clean(c.tag._text)
    assert(t == "" or t:match("^%d+ quêtes?$") or t:match("^%d+/%d+ quêtes?$"), "nombre de quêtes : " .. t)
  end
end
-- Toutes les instances ont une illustration (écran de chargement du jeu)
local noArt = {}
for zid in pairs(ns.INSTANCE_INFO) do if not ns._InstArt(zid) then noArt[#noArt + 1] = zid end end
assert(#noArt == 0, "instances sans illustration : " .. table.concat(noArt, ", "))
-- Blason : le premier fichier du jeu trouvé ; coche quand toutes les quêtes sont rendues
local realFileID = GetFileIDFromPath
GetFileIDFromPath = function(p) return p == "Interface\\Timer\\Horde-Logo" and 1 or nil end
local realCount = ns.InstanceQuestCount
local firstZid = ns:InstanceList()[1].zid
ns.InstanceQuestCount = function(self, zid) if zid == firstZid then return 4, 4 end return 3, 0 end
WFOHubFrame.instFilter = "all"; WFOHubFrame.instOff = 0; ns:ShowHub("instances")
local all, ticks, crests = 0, 0, 0
for _, c in ipairs(v.cards) do
  if c._shown then
    all = all + 1
    if c.tick._shown then ticks = ticks + 1; assert(clean(c.tag._text) == "4/4 quêtes", "coche : toutes rendues") end
    if c.crest._shown then crests = crests + 1; assert(c.crest._tex == "Interface\\Timer\\Horde-Logo", "blason de la Horde") end
  end
end
print("Tous :", all, "cartes sur cette page,", ticks, "coche,", crests, "blasons")
assert(all >= 5 and all <= 9 and crests == all and ticks == 1, "page de cartes (entre les en-têtes des bandes de niveau) avec blason, une coche")
-- « Tous » : toutes les instances, page après page
local seen, count = {}, 0
for off = 0, 40 do
  WFOHubFrame.instOff = off; ns:ShowHub("instances")
  for _, c in ipairs(v.cards) do if c._shown and not seen[c.zid] then seen[c.zid] = true; count = count + 1 end end
end
print("Tous :", count, "instances sur", #ns:InstanceList())
assert(count == #ns:InstanceList(), "« Tous » : toutes les instances")
-- Donjon propre à Forever : son écran de chargement. Nouveau raid, dont l'écran n'est pas encore connu : l'illustration du
-- journal des donjons du jeu, trouvée par son nom, sinon un écran du même genre
assert(ns._InstArt(16919) == 7963781, "La salle des Thanes : son écran de chargement")
assert(ns._InstArt(16871) == 7963784, "Les profondeurs des Saisons : écran du même genre en attendant")
local LORE = "Interface\\EncounterJournal\\UI-EJ-LOREBG-HallofThanes"
EJ_GetInstanceByIndex = function(i, raid) if raid and i == 1 then return 1001, "Les profondeurs des Saisons" end end
EJ_GetInstanceInfo = function(id) if id == 1001 then return "Les profondeurs des Saisons", "", nil, nil, LORE end end
WFOHubFrame.instOff = 0; ns:ShowHub("instances")
local deeps
for off = 0, 40 do
  WFOHubFrame.instOff = off; ns:ShowHub("instances")
  for _, c in ipairs(v.cards) do if c._shown and c.zid == 16871 then deeps = deeps or c.art._tex end end
end
print("Les profondeurs des Saisons :", deeps)
assert(deeps == LORE and ns._InstArt(16871) == LORE, "illustration du journal du jeu")
assert(ns._InstArt(1581) == 131833, "écran de chargement gardé en premier")
EJ_GetInstanceByIndex, EJ_GetInstanceInfo = nil, nil
GetFileIDFromPath, ns.InstanceQuestCount = realFileID, realCount
MockFrame.SetSize, MockFrame.SetTexture = realSetSize, realSetTex
WFOHubFrame.instFilter = "level"; WFOHubFrame.instOff = 0
print("OK cartes façon journal")
-- Scholomance : boss à gauche, butin à droite
WFOHubFrame.instSel = 2057; WFOHubFrame.instTab = "boss"; WFOHubFrame.instBoss = false
ns:ShowHub("instances")
local b = 0
for _, r in ipairs(v.bossRows) do if r._shown then b = b + 1; if b <= 3 then print("boss", clean(r.name._text), "|", clean(r.sub._text), r.sel and "(choisi)" or "") end end end
local l = 0
for _, c in ipairs(v.loot) do if c._shown then l = l + 1; if l <= 4 then print("  butin", clean(c.name._text), "|", clean(c.sub._text), "|", c.gain._shown and clean(c.gain._text) or "") end end end
print("bandeau :", clean(v.banner.name._text), "|", clean(v.banner.sub._text))
assert(b > 0 and l > 0, "boss et butin affichés")
-- (29/12/2026) chaque pièce que tu peux porter a son chiffre : vert si elle t'améliore, gris avec l'écart sinon, « porté »
do
  local up, down = 0, 0
  for _, c in ipairs(v.loot) do
    if c._shown and c.x and c.x.wear and c.x.known then
      local t = clean(c.gain._text)
      assert(c.gain._shown and t ~= "", "pièce portable sans chiffre : " .. clean(c.name._text))
      if c.x.gain > 0.05 then up = up + 1; assert(t:find("^%+%d+ %%$"), t)
      else down = down + 1; assert(t == "0 %" or t:find("^%-%d+ %%$"), t); assert(tonumber(t:match("%-?%d+")) >= -100, t) end
    elseif c._shown and c.x and not c.x.wear then assert(not c.gain._shown, "autre classe : pas de chiffre") end
  end
  assert(up > 0 and down > 0, "des pièces meilleures et des pièces moins bien : " .. up .. " / " .. down)
  local c = v.loot[1]
  local x0 = c.x
  ns._InstParts.fill(c, { d = x0.d, wear = true, gain = 0, pct = 0, known = false, worn = true }, c.npc)
  assert(c.gain._shown and clean(c.gain._text) == "porté", "déjà sur toi : porté")
  ns._InstParts.fill(c, { d = x0.d, wear = true, gain = 0, pct = 0 }, c.npc)
  assert(not c.gain._shown, "objet écarté ou non comparé : rien")
  ns._InstParts.fill(c, { d = x0.d, wear = true, gain = -3, pct = -250, known = true }, c.npc)
  assert(clean(c.gain._text) == "-100 %", "jamais sous -100 %")
  ns._InstParts.fill(c, x0, c.npc)
  -- la pièce que tu portes est reconnue par la liste elle-même
  local realCmp = ns.CompareToEquipped
  ns.CompareToEquipped = function(self, link, key) if link == "wfo:" .. x0.d.id then return 10, 10, "porté" end return realCmp(self, link, key) end
  local e = ns:GearEntries({ x0.d.id })[1]
  ns.CompareToEquipped = realCmp
  assert(e.worn and not e.known and e.gain == 0, "pièce portée : worn")
  print("OK chiffre sur chaque pièce portable")
end
-- clic sur le 2e boss
local r2 = v.bossRows[2]
if r2 and r2._shown then r2._scripts.OnClick(r2); print("après clic :", clean(v.banner.name._text)); assert(WFOHubFrame.instBoss == r2.npc) end



print("OK journal des donjons")
-- Quêtes façon journal : Scholomance
WFOHubFrame.instSel = 2057; WFOHubFrame.instTab = "quests"; WFOHubFrame.instQuest = false; ns:ShowHub("instances")
local qn = 0
for _, r in ipairs(v.questRows) do if r._shown then qn = qn + 1; if qn <= 3 then print("quête", clean(r.name._text), "|", clean(r.sub._text)) end end end
print("détail :", clean(v.banner.name._text), "|", clean(v.banner.sub._text))
print(clean(v.qinfo._text))
assert(qn > 0 and v.qinfo._shown, "quêtes en journal")
local n, d = ns:InstanceQuestCount(2057); print("Scholomance :", d .. "/" .. n .. " quêtes")
print("OK quêtes des instances")
-- Suite de quêtes : Le gambit de l'aube (Scholomance)
for _, q in ipairs(ns:InstanceQuests(2057)) do
  if q.qid == 4771 then print("suite :", q.step, "/", q.chain and #q.chain); assert(q.chain and q.step and q.step > 1, "étape dans la suite") end
end
WFOHubFrame.instQuest = 4771; ns:ShowHub("instances")
print(clean(v.qinfo._text))
print("OK suites de quêtes")
