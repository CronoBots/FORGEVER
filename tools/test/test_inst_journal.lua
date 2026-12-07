dofile("tools/test/test_drakotan.lua")
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")) end
ns:ShowHub("home")
WFOHubFrame.instFilter = "level"; ns:ShowHub("instances")
local v = WFOHubFrame.instView
local n = 0
for _, c in ipairs(v.cards) do if c._shown then n = n + 1; if n <= 3 then print("carte", clean(c.name._text), "|", clean(c.lvl._text), "|", clean(c.ups._text), "|", clean(c.tag._text)) end end end
assert(n > 0 and v._shown and not WFOHubFrame.scroll._shown, "cartes affichées à la place de la liste")
-- Scholomance : boss à gauche, butin à droite
WFOHubFrame.instSel = 2057; WFOHubFrame.instTab = "boss"; WFOHubFrame.instBoss = false
ns:ShowHub("instances")
local b = 0
for _, r in ipairs(v.bossRows) do if r._shown then b = b + 1; if b <= 3 then print("boss", clean(r.name._text), "|", clean(r.sub._text), r.sel and "(choisi)" or "") end end end
local l = 0
for _, c in ipairs(v.loot) do if c._shown then l = l + 1; if l <= 4 then print("  butin", clean(c.name._text), "|", clean(c.sub._text), "|", c.gain._shown and clean(c.gain._text) or "") end end end
print("bandeau :", clean(v.banner.name._text), "|", clean(v.banner.sub._text))
assert(b > 0 and l > 0, "boss et butin affichés")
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
