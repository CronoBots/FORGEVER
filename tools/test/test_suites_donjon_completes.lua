-- Suites des quêtes de donjon (02/01/2027) : toutes les quêtes à faire avant, dans l'ordre, pour les deux camps et
-- toutes les classes ; la première quête d'Alba Lunepâle ; les quêtes facultatives qui mènent au donjon.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local DONE, SIDE, CLASS = {}, "Alliance", 1
UnitFactionGroup = function() return SIDE, SIDE end
UnitLevel = function() return 60 end
local CL = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "SHAMAN", "MAGE", "WARLOCK", "MONK", "DRUID" }
UnitClass = function() return CL[CLASS], CL[CLASS], CLASS end
C_QuestLog = C_QuestLog or {}
C_QuestLog.IsQuestFlaggedCompleted = function(q) return DONE[q] == true end
C_QuestLog.GetAllCompletedQuestIDs = function() local t = {} for id in pairs(DONE) do t[#t + 1] = id end return t end
C_QuestLog.GetLogIndexForQuestID = function() return nil end
C_QuestLog.GetNumQuestLogEntries = function() return 0 end
C_QuestLog.GetTitleForQuestID = function() return nil end
local L = ns._QuestLib
local function quest(zid, id)
  L.log.dirty = true
  for _, q in ipairs(ns:InstanceQuests(zid, true)) do if q.qid == id then return ns.FullQuestChain(q) end end
end
local function list(q) local t = {} for _, c in ipairs(q.chain or {}) do t[#t + 1] = c.qid end return table.concat(t, " ") end

local w = ns.QuestGiverAt(92742)
check("« Testing the Wells » se prend chez Alba, en Marche de l'Ouest", w and w.map == 1436 and w.x == 52.5, w and w.map)
check("… la suite des Mortemines en entier", list(quest(1581, 92753)) == "92742 92744 92745 92747 92748 92749 92750 92751 92752 92753", list(quest(1581, 92753)))
SIDE = "Horde"
local h = list(quest(16842, 94975))
check("Krol'dok, Horde : les dix-sept étapes", h == "93786 93787 94483 94672 94680 94727 95417 95601 95602 95427 95418 95420 95424 95425 95428 94744 94745 94748 94768 94975", h)
check("Stratholme, Ramstein : les trois quêtes de départ", list(quest(2017, 6163)):find("^6022 6042 6133 6135 6136 6163") ~= nil, list(quest(2017, 6163)))

local n, longest, bad, t0 = 0, 0, {}, os.clock()
for _, side in ipairs({ "Alliance", "Horde" }) do
  for _, c in ipairs({ 1, 2, 3, 4, 5, 7, 8, 9, 11 }) do
    SIDE, CLASS = side, c
    L.log.dirty = true
    for zid in pairs(ns.INST_QUESTS) do
      for _, q in ipairs(ns:InstanceQuests(zid)) do
        ns.FullQuestChain(q); n = n + 1
        local at, cur = {}, 0
        for i, s in ipairs(q.chain or {}) do
          if at[s.qid] then bad[#bad + 1] = q.qid .. " : " .. s.qid .. " deux fois" end
          at[s.qid] = i
          if s.cur then cur = cur + 1; if i ~= q.step then bad[#bad + 1] = q.qid .. " : mauvaise étape" end end
        end
        if q.chain then
          longest = math.max(longest, #q.chain)
          if cur ~= 1 then bad[#bad + 1] = q.qid .. " : étape en cours " .. cur end
          for i = 1, q.step do
            local info = L.questInfo(q.chain[i].qid)
            for _, p in ipairs(info and info.all or {}) do if not at[p] or at[p] > i then bad[#bad + 1] = q.qid .. " : " .. p .. " manque avant " .. info.id end end
            if info and info.side ~= "" and info.side ~= side:sub(1, 1) then bad[#bad + 1] = q.qid .. " " .. side .. " : " .. info.id .. " de l'autre camp" end
            if info and info.one then
              local ok = false
              for _, p in ipairs(info.one) do if at[p] and at[p] < i then ok = true end end
              local open = false
              for _, p in ipairs(info.one) do local pq = L.questInfo(p); if not pq or L.whyNot(pq) ~= "never" then open = true end end
              if open and not ok then bad[#bad + 1] = q.qid .. " : rien avant " .. info.id end
            end
          end
        end
      end
    end
  end
end
print(n .. " suites, la plus longue " .. longest .. ", " .. math.floor((os.clock() - t0) * 1000) .. " ms")
check("toutes les suites en ordre, sans doublon ni quête de l'autre camp", #bad == 0, #bad .. " : " .. table.concat(bad, " ; ", 1, math.min(12, #bad)))

SIDE, CLASS = "Alliance", 1; L.log.dirty = true; L.refresh()
check("facultative : « Allez voir Shoni » mène à 2040", ns.QuestLeads(2040)[1] == 2041, ns.QuestLeads(2040)[1])
DONE[2041] = true; L.log.dirty = true; L.refresh()
check("… plus dite une fois faite", #ns.QuestLeads(2040) == 0)
SIDE = "Horde"; L.log.dirty = true; L.refresh()
check("… ni à l'autre camp", #ns.QuestLeads(2770) == 0, #ns.QuestLeads(2770))
-- Suites de classe ajoutées le même jour (présentes dans la base Forever) : complètes, et finies à la bonne quête
local function stage(class, label) for _, m in ipairs(ns.CLASS_QUESTS[class]) do if m[1]:find(label, 1, true) then return m end end end
for _, c in ipairs({ { "PALADIN", "Épée du deuil", 2, 99187, 5 }, { "ROGUE", "Corne de Xelthos", 4, 78699, 1 }, { "MAGE", "cochon", 2, 9364, 1 }, { "WARLOCK", "Soran'ruk", 1, 1740, 1 } }) do
  local m = stage(c[1], c[2])
  local st = m and ns:ClassMilestone(m, { c[5] }, function() return false end)
  check(c[2] .. " : " .. c[3] .. " quête(s), une à prendre", st and #st.quests == c[3] and st.next ~= nil and not st.finished, st and #st.quests)
  st = m and ns:ClassMilestone(m, { c[5] }, function(id) return id == c[4] end)
  check("… finie avec la dernière", st and st.finished == true)
end
local fel = stage("WARLOCK", "chasseur corrompu")
local st = ns:ClassMilestone(fel, { 2 }, function(id) return id == 1801 end)
check("« À la recherche de Strahad » n'est plus proposée après le Tome de la Cabale", st.next and st.next.id ~= 2996 and st.next.id ~= 3001, st.next and st.next.id)
-- Ravenholdt (voleur) : finie avec sa seule quête unique ; celles qui se refont sont montrées, jamais attendues
local rav = stage("ROGUE", "Ravenholdt")
st = ns:ClassMilestone(rav, { 1 }, function(id) return id == 6681 end)
check("Ravenholdt : une quête, deux qui se refont, finie après la première", st.finished and #st.quests == 1 and #st.again == 2 and st.next == nil, #st.quests .. " " .. #st.again)
-- Gemme de Kor (paladin de la Horde) : juste après la quête qui la demande
local kor; for _, c in ipairs(ns.SPECIAL_QUESTS.chains) do if c.n == 267369 then kor = c end end
check("gemme de Kor à sa place", kor.q:find("95036/95042/95111", 1, true) and kor.within[95042] == 95036 and ns.SPECIAL_QUESTS.quests[95042]:find("|1440|11.8|34.4", 1, true), kor.q)
print(fails .. " échec(s)")
