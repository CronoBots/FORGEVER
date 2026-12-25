-- Revue page par page comme un joueur (23/12/2026) : rien de proposé qu'on ne peut pas faire ou qu'on a déjà, et les
-- mêmes nombres d'une page à l'autre
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
C_DateAndTime = C_DateAndTime or {}
C_DateAndTime.GetSecondsUntilWeeklyReset = function() return 5 * 86400 end
function GetNumSavedInstances() return 0 end
function GetSavedInstanceInfo() end -- (toujours là en jeu : sans elle, les sauvegardes restaient « pas encore lues »)
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
FireEvent("UPDATE_INSTANCE_INFO"); RunTimers()
local function rows() local t = {}; for _, r in ipairs(WFOHubFrame.rows) do if r:IsShown() and r.data then t[#t + 1] = r.data end end return t end
local function find(key) for _, d in ipairs(rows()) do if d.key == key then return d end end end

-- Raids : l'accès d'abord
local lock = ns:RaidLock(249)
check("Onyxia : accès à finir", lock and lock.a.key == "ony" and lock.total > 0, lock and lock.total)
check("Hyjal : aucun accès demandé", ns:RaidLock(2981) == nil)
local todo, locked = ns:RaidsToDo()
local ony = false; for _, r in ipairs(todo) do if r.map == 249 then ony = true end end
check("à faire cette semaine : pas Onyxia", not ony and locked == 1 and #todo == 2, #todo .. " / " .. locked)
ns:ShowHub("saves"); RunTimers()
local d = find("save:249:" .. ns.charKey)
check("page des raids : « Accès à faire », avec l'avancée", d and d.right == "Accès à faire" and tostring(d.right2):find("/", 1, true), d and d.right)
if d and d.onClick then d.onClick(); check("clic : la chaîne d'accès s'ouvre", WFOHubFrame.page == "attune" and WFOHubFrame.attOpen.ony == true) else check("clic possible", false) end
local real = ns.AttOf
ns.AttOf = function(r, k) if k == "ony" then return true end return real(r, k) end
check("accès obtenu : Onyxia redevient à faire", ns:RaidLock(249) == nil)
ns.AttOf = real

-- Objet unique déjà porté : « porté », jamais une amélioration pour l'autre doigt
local e = ns:Equipped()
local r1, r2 = e.links[11], e.links[12]
local uniq, plain
for id in pairs(ns.ITEMS_DB) do
  local x = ns.DBItem(id)
  if x and x.loc == "INVTYPE_FINGER" and x.unique and not uniq then uniq = id elseif x and x.loc == "INVTYPE_FINGER" and not x.unique and not plain then plain = id end
  if uniq and plain then break end
end
e.links[11], e.links[12] = "|Hitem:" .. uniq .. "::::|h[Bague]|h", nil
check("bague unique portée : reconnue depuis la base", select(3, ns:CompareRaw("wfo:" .. uniq)) == "porté", select(3, ns:CompareRaw("wfo:" .. uniq)))
e.links[11] = "|Hitem:" .. plain .. "::::|h[Bague]|h"
check("bague pas unique : la deuxième reste proposée", select(3, ns:CompareRaw("wfo:" .. plain)) ~= "porté")
e.links[11], e.links[12] = r1, r2

-- Objets à venir : jamais sans source
local none = 0; for _, x in ipairs(ns:UpcomingItems()) do if x.d.src == "" then none = none + 1 end end
check("objets à venir : tous ont une source", none == 0 and #ns:UpcomingItems() > 0, none)
check("Rhok'delar : sa quête est connue", ns.DBItem(18713).src == "q:361:7635")

-- Quête de classe qui part d'un raid fermé
for _, m in ipairs(ns.CLASS_QUESTS.HUNTER) do
  if m[1]:find("^Rhok") then
    local st = ns:ClassMilestone(m, { 2 })
    check("Rhok'delar : à venir, pas à faire", st.soon == 2717 and st.next == nil)
    local was = ns.InstanceOpen; ns.InstanceOpen = function() return true end
    st = ns:ClassMilestone(m, { 2 }); ns.InstanceOpen = was
    check("Cœur du Magma ouvert : à faire", st.soon == nil and st.next ~= nil)
  end
end
ns:ShowHub("cquests"); RunTimers()
check("page des quêtes de classe : sans erreur", WFOHubFrame.page == "cquests")

-- Vendeurs en français, une icône par faction
check("intendante de l'Aube d'argent en français", ns.NpcName(10856) == "Intendante de l'Aube d'argent Hasana", ns.NpcName(10856))
local seen, twice, missing = {}, nil, nil
for _, f in ipairs(ns.REP_CATALOG) do
  local i = ns._FactionIcon(f.id)
  if i:find("Note_02", 1, true) then missing = f.en end
  if seen[i] then twice = f.en end; seen[i] = true
end
check("chaque faction a son icône", not twice and not missing, twice or missing)

-- Hauts faits : tes autres personnages ne comptent pas parmi les joueurs croisés
local me = 0
for _, x in ipairs(ns:AchievementRanking()) do if x.me then me = me + 1 end end
check("joueurs croisés : toi une seule fois au plus", me <= 1, me)

-- Héritage : réputation d'un champ de bataille à côté du défi
local t = ns._HerRepText({ name = "Exalté : vallée d'Alterac", desc = "Devenir exalté" })
check("défi de réputation : où tu en es", t == nil or t:find("%a") ~= nil)
check("autre défi : rien", ns._HerRepText({ name = "Rang 10", desc = "" }) == nil)
for _, k in ipairs({ "ah", "wish", "recipes", "reps", "home", "upcoming", "pets" }) do ns:ShowHub(k); RunTimers() end
check("pages revues : ouvertes sans erreur", true)
print(fails == 0 and "TOUT OK" or (fails .. " échec(s)")); if fails > 0 then os.exit(1) end
