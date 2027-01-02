-- Accès aux raids en arbre (02/01/2027) : chaque accès et le set de donjon de chaque classe, pour les deux camps, dans cinq
-- états (rien, chaque étape en cours, à rendre, tout fait), sans case l'une sur l'autre, sans case hors de la page, chaque
-- étape montrée une fois ; seules les étapes faisables sont dorées ; un clic ne mène jamais ailleurs qu'au bon endroit.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Alliance", name = "Drakotan" }
local DONE, INLOG, BAGS, READY = {}, {}, {}, false
C_QuestLog.IsQuestFlaggedCompleted = function(id) return DONE[id] or false end
C_QuestLog.IsOnQuest = function(id) return INLOG[id] or false end
C_QuestLog.ReadyForTurnIn = function(id) return INLOG[id] and READY or false end
C_QuestLog.IsComplete = C_QuestLog.ReadyForTurnIn
function GetItemCount(id) return BAGS[id] or 0 end
C_Item = C_Item or {}; C_Item.GetItemCount = GetItemCount
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
function ns:AttuneState() return "open" end
local went
ns.GoTo = function(m, x, y) went = { m, x, y }; return true end

local function shown() local t = {}; for _, f in ipairs(ns._AccessView.nodes) do if f._shown then t[#t + 1] = f.n end end return t end
local bad = { overlap = {}, out = {}, missing = {}, gold = {}, click = {}, tip = {}, final = {} }
local drawn, scaleMin = 0, 1
local function look(a, label)
  ns._OpenAccess(a.key); drawn = drawn + 1
  local V = ns._AccessView
  local list, p = shown(), ns:AttuneProgress(a)
  scaleMin = math.min(scaleMin, V.scale)
  local w = V.wide
  local seen, finals, firstNow = {}, 0, false
  for i, n in ipairs(list) do
    local hw = n.w / 2
    if n.cx - hw < 0 or n.cx + hw > w + 0.5 or n.y + n.h > V.total then bad.out[#bad.out + 1] = label end
    for j = i + 1, #list do
      local o = list[j]
      if math.abs(n.cx - o.cx) < hw + o.w / 2 and math.abs(n.y - o.y) < math.max(n.h, o.h) then bad.overlap[#bad.overlap + 1] = label .. " " .. n.name .. " / " .. o.name end
    end
    if n.i then
      seen[n.i] = true
      -- Une étape dorée est faisable : aucune étape obligatoire avant elle n'attend, sauf l'ordre libre
      if n.state == "now" and n.x.state ~= "log" and p.next and n.i > p.next and not (n.x.step.par and p.steps[p.next].step.par) and not (p.steps[p.next].step.quest and n.x.step.q) then bad.gold[#bad.gold + 1] = label .. " " .. n.name end
      for _, q in ipairs(n.x.step.q or {}) do for _, pre in ipairs(ns.ATTUNE_PRE[q] or {}) do if n.state == "now" and n.x.state == "todo" and not DONE[pre] then bad.gold[#bad.gold + 1] = label .. " avant " .. pre end end end
      -- Clics : au départ, à l'objectif ou au rendu connus de nos données, et nulle part ailleurs
      for _, b in ipairs({ "LeftButton", "RightButton" }) do
        went = nil; n.f._scripts.OnClick(n.f, b)
        if went then
          local ok = false
          for _, s in ipairs({ n.from or false, n.to or false }) do ok = ok or s and s.map == went[1] and s.x == went[2] and s.y == went[3] end
          if not ok and not n.goal and n.x.state ~= "log" then bad.click[#bad.click + 1] = label .. " " .. n.name end
          if n.goal and n.state == "todo" and b == "LeftButton" then bad.click[#bad.click + 1] = label .. " objectif sans la quête" end
        end
      end
      local ok, t = pcall(ns._AccessTip, n); if not ok or #t == 0 then bad.tip[#bad.tip + 1] = label .. " " .. tostring(ok and n.name or t) end
    end
    if n.kind == "final" then finals = finals + 1; if (n.state == "done") ~= (V.entry.done and true or false) then bad.final[#bad.final + 1] = label end end
    n.f._scripts.OnEnter(n.f); n.f._scripts.OnLeave(n.f)
  end
  if finals ~= 1 then bad.final[#bad.final + 1] = label end
  for i in ipairs(p.steps) do if not seen[i] then bad.missing[#bad.missing + 1] = label .. " étape " .. i end end
end
local function run(a, label)
  wipe(DONE); wipe(INLOG); wipe(BAGS); READY = false
  ns.ConfortChar().keysHad = nil
  look(a, label .. " vide")
  for _, st in ipairs(ns:AttuneSteps(a)) do
    local q = st.q and st.q[1]
    if q then INLOG[q] = true; look(a, label .. " " .. q); READY = true; look(a, label .. " " .. q .. " à rendre"); READY = false; INLOG[q] = nil; DONE[q] = true end
    if st.item then BAGS[st.item] = 1; look(a, label .. " objet " .. st.item) end
  end
  look(a, label .. " fini")
end
local t0 = os.clock()
for _, fac in ipairs({ "Alliance", "Horde" }) do
  PLAYER.faction = fac
  for _, a in ipairs(ns.ATTUNEMENTS) do run(a, fac .. " " .. a.key) end
  for _, c in ipairs({ "DRUID", "HUNTER", "MAGE", "PALADIN", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR" }) do PLAYER.class = c; run(ns.DungeonSet(), fac .. " set " .. c) end
  PLAYER.class = "WARRIOR"
end
local ms = (os.clock() - t0) * 1000 / drawn
for _, x in ipairs({ { "overlap", "aucune case sur une autre" }, { "out", "aucune case hors de la page" }, { "missing", "chaque étape est montrée" }, { "gold", "doré : seulement ce qui se fait maintenant" },
  { "click", "un clic mène au bon endroit, ou nulle part" }, { "tip", "chaque case a son infobulle" }, { "final", "une case d'arrivée, juste" } }) do
  local t = bad[x[1]]; check(x[2] .. " (" .. drawn .. " arbres)", #t == 0, #t .. " · " .. table.concat(t, " | ", 1, math.min(4, #t)))
end
check("l'arbre reste lisible (échelle " .. string.format("%.2f", scaleMin) .. ")", scaleMin >= 0.8)
print(string.format("un arbre, clics et survols compris : %.2f ms", ms))

-- Chaque camp ses quêtes : l'Alliance n'est jamais envoyée à l'apothicaire de la Horde
PLAYER.faction = "Alliance"
local function ids(key) local t = {}; for _, a in ipairs(ns.ATTUNEMENTS) do if a.key == key then for _, s in ipairs(ns:AttuneSteps(a)) do for _, q in ipairs(s.q or {}) do t[#t + 1] = q end end end end return table.concat(t, ",") end
check("Scholomance, Alliance", ids("scholo") == "5092,5097,5533,5537,5538,5801,5803,5505", ids("scholo"))
PLAYER.faction = "Horde"; check("Scholomance, Horde", ids("scholo") == "5096,5098,838,964,5514,5802,5804,5511", ids("scholo"))
-- Axtroz : seulement après les trois autres crânes
wipe(DONE); wipe(INLOG); wipe(BAGS)
for _, q in ipairs({ 4903, 4941, 4974, 6566, 6567, 6568, 6569, 6570, 6583 }) do DONE[q] = true end
ns._OpenAccess("ony")
local st = {}; for _, n in ipairs(shown()) do if n.i then st[n.i] = st[n.i] or n.state end end
check("Onyxia : deux crânes à la fois, Axtroz après", st[9] == "now" and st[11] == "now" and st[10] == "done" and st[12] == "todo", tostring(st[12]))
-- Seconde version de la mascarade (99435) : compte comme la première
PLAYER.faction = "Alliance"; wipe(DONE); DONE[99435] = true
local p; for _, a in ipairs(ns.ATTUNEMENTS) do if a.key == "ony" then p = ns:AttuneProgress(a) end end
check("Onyxia : la mascarade relancée par l'écuyer Rowe compte", p.steps[14].state == "done", p.steps[14].state)
-- Mains des lieutenants : la quête d'abord, aucune main dorée tant qu'elle n'est pas prise
wipe(DONE); for _, q in ipairs({ 6804, 6805, 6821, 6822, 6823 }) do DONE[q] = true end
local fs = ns.FactionStanding; ns.FactionStanding = function() return 7 end
ns._OpenAccess("aqual")
local take, hands = nil, 0
for _, n in ipairs(shown()) do if n.kind == "take" and n.i == 11 then take = n.state end; if n.kind == "item" and n.state == "now" then hands = hands + 1 end end
check("Quintessence : prendre la quête avant les mains", take == "now" and hands == 0, tostring(take) .. " " .. hands)
INLOG[6824] = true; ns:ShowHub("attune"); hands = 0
for _, n in ipairs(shown()) do if n.kind == "item" and n.state == "now" then hands = hands + 1 end end
check("… puis les quatre mains à la fois", hands == 4, hands)
ns.FactionStanding = fs
-- Marteau de Zul'Farrak : deux étapes, repère sur Qiaga
wipe(INLOG); ns._OpenAccess("maillet"); went = nil
for _, n in ipairs(shown()) do if n.i == 1 then n.f._scripts.OnClick(n.f, "LeftButton") end end
check("Zul'Farrak : le clic mène à Qiaga", went and went[1] == 1425 and went[2] == 48.6)
-- Groupes : repli, et l'accès choisi reste choisi
local h; for _, x in ipairs(ns._AccessView.heads) do if x._shown and x.g == "key" then h = x end end
local n0 = 0; for _, r in ipairs(ns._AccessView.rows) do if r._shown then n0 = n0 + 1 end end
h._scripts.OnClick(h); local n1 = 0; for _, r in ipairs(ns._AccessView.rows) do if r._shown then n1 = n1 + 1 end end
check("un groupe se replie", n1 < n0 and WFOHubFrame.attKey == "maillet", n0 .. " " .. n1)
ns._OpenAccess("strat"); check("ouvrir un accès déplie son groupe", not WFOHubFrame.attFold.key)
ns:ShowHub("instances"); check("quitter la page la cache", not ns._AccessView._shown)
if fails > 0 then error(fails .. " échec(s)") end
print("ACCES ARBRE OK")
