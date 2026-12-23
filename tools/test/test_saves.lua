-- Raids de la semaine : lus dans la liste du jeu pour chaque personnage, remise à zéro donnée par le jeu, entrées dans un
-- même donjon comptées sur une heure (revenir dans la même copie ne compte pas), et la guilde voit qui est encore libre
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
CLOCK = 1000
function GetTime() return CLOCK end
local T = 1797100000 -- 11/12/2026
time = function(t) return t and os.time(t) or T end
GetServerTime = function() return T end
local SAVED, askedN = {}, 0
function GetNumSavedInstances() return #SAVED end
function GetSavedInstanceInfo(i) local s = SAVED[i]; return s[1], 77, s[2], 9, s[3], false, 0, s[4], s[5], "", s[6], s[7], false, s[8] end
function RequestRaidInfo() askedN = askedN + 1 end
C_DateAndTime = C_DateAndTime or {}
C_DateAndTime.GetSecondsUntilWeeklyReset = function() return 5 * 86400 + 3 * 3600 end
INSTANCE_RESET_SUCCESS = "%s a été réinitialisé."
local INST
IsInInstance = function() if INST then return true, INST.kind or "party" end return false, "none" end
GetInstanceInfo = function() if INST then return INST.n, INST.kind or "party", 1, "", 5, 0, false, INST.m end end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
local function raid(map) for _, r in ipairs(ns.RAIDS) do if r.map == map then return r end end end
local me = ns.charKey

-- Raids ouverts à cette date : les trois de Forever, pas ceux de Classic
local open = {}; for _, r in ipairs(ns:OpenRaids()) do open[#open + 1] = r.map end
check("raids ouverts : Saisons, Hyjal, Onyxia", table.concat(open, ",") == "3052,2981,249", table.concat(open, ","))

-- Lecture
check("jamais lu : on ne sait pas", select(2, ns:SaveOf(me, raid(249))) == true)
SAVED = {}; FireEvent("UPDATE_INSTANCE_INFO"); check("rien d'enregistré : libre", ns:SaveOf(me, raid(249)) == nil and select(2, ns:SaveOf(me, raid(249))) == false)
SAVED = { { "Repaire d'Onyxia", 400000, true, true, 40, 1, 1, 249 }, { "Sommet d'Hyjal", 400000, true, true, 20, 13, 4, 2981 }, { "Cœur du Magma", 0, false, true, 40, 10, 10, 409 } }
FireEvent("UPDATE_INSTANCE_INFO"); RunTimers()
local s = ns:SaveOf(me, raid(249))
check("Onyxia faite, boss comptés", s and s.d == 1 and s.k == 1 and math.abs(s.at - (T + 400000)) <= 60)
check("Hyjal commencé", ns:SaveOf(me, raid(2981)).d == 4)
check("sauvegarde expirée du jeu : ignorée", ns:SaveOf(me, raid(409)) == nil)
check("remise à zéro : celle d'une sauvegarde", math.abs(ns:RaidReset() - (T + 400000)) <= 60)
check("relue sans changement : rien à envoyer", ns:ReadSaves() == false)
T = T + 60; SAVED[1][2] = 399970; check("une minute plus tard : toujours la même", ns:ReadSaves() == false)
SAVED[2][7] = 5; check("un boss de plus : changement", ns:ReadSaves() == true)

-- Un autre personnage, vu avant la remise à zéro
ns.db.chars["Autre-"] = { class = "MAGE", level = 60, spec = "Givre", ilvl = 55, pct = 40, t = T }
ns.db.chars["Petit-"] = { class = "MAGE", level = 30, ilvl = 20, t = T }
ns.db.saves["Autre-"] = { t = T, l = { { m = 249, n = "Repaire d'Onyxia", at = T + 1000, raid = true, d = 1, k = 1 } } }
ns:ShowHub("saves"); RunTimers()
local function rows() local t = {}; for _, r in ipairs(WFOHubFrame.rows) do if r:IsShown() and r.data then t[#t + 1] = r.data end end return t end
local function find(key) for _, d in ipairs(rows()) do if d.key == key then return d end end end
check("page ouverte, sans erreur", WFOHubFrame.page == "saves" and WFOHubFrame.pageTitle._text == "Raids de la semaine")
check("mon personnage : fait", (find("save:249:" .. me) or {}).right == "Fait", (find("save:249:" .. me) or {}).right)
check("commencé : boss vaincus", (find("save:2981:" .. me) or {}).right == "Commencé" and find("save:2981:" .. me).sub == "5 boss vaincus sur 13", (find("save:2981:" .. me) or {}).sub)
check("pas fait : libre", (find("save:3052:" .. me) or {}).right == "Libre")
check("autre personnage de niveau 60 : présent", (find("save:249:Autre-") or {}).right == "Fait")
check("niveau 30 : absent", find("save:249:Petit-") == nil)
check("tuile : 2 raids sur 3", ns._HeroFrame.stats[1].value._text == "2 / 3", ns._HeroFrame.stats[1].value._text)
do -- Raid enregistré, sans que le jeu dise combien de boss ; fiche du raid seulement si son butin est connu
  local l = ns.db.saves["Autre-"].l[1]; l.d, l.k = 0, 0; ns:ShowHub("saves")
  local x = find("save:249:Autre-"); check("nombre de boss inconnu : fait, sans « 0 boss »", x and x.right == "Fait" and not x.sub:find("boss", 1, true), x and x.sub)
  local z, known = ns:InstanceIndex()[2159], false; known = z and next(z.bosses) ~= nil
  check("clic : seulement si des boss sont connus", (x.onClick ~= nil) == known, tostring(known)); l.d, l.k = 1, 1
end
T = T + 2000; ns:ShowHub("saves"); check("remise à zéro passée : de nouveau libre", (find("save:249:Autre-") or {}).right == "Libre")
T = T - 2000

-- Entrées de la dernière heure
local function entries() return ns:HourEntries()[1] end
local function go(m, n) INST = m and { m = m, n = n }; FireEvent("PLAYER_ENTERING_WORLD"); RunTimers() end
go(389, "Gouffre de Ragefeu"); check("première entrée", entries() and entries().count == 1)
ns.InstanceCopySeen("11"); go(nil); go(389, "Gouffre de Ragefeu"); ns.InstanceCopySeen("11")
check("sorti puis revenu dans la même : compte une fois", entries().count == 1, entries().count)
go(nil); go(389, "Gouffre de Ragefeu"); ns.InstanceCopySeen("12"); check("autre copie : compte", entries().count == 2, entries().count)
FireEvent("CHAT_MSG_SYSTEM", "Gouffre de Ragefeu a été réinitialisé."); go(nil); go(389, "Gouffre de Ragefeu")
check("réinitialisé : compte tout de suite", entries().count == 3, entries().count)
ns.InstanceCopySeen("13"); ns.InstanceCopySeen("13"); check("sans compter deux fois", entries().count == 3)
local n = #SCREEN
for i = 14, 15 do T = T + 60; go(nil); FireEvent("CHAT_MSG_SYSTEM", "Gouffre de Ragefeu a été réinitialisé."); go(389, "Gouffre de Ragefeu"); ns.InstanceCopySeen(tostring(i)) end
local said = false; for i = n + 1, #SCREEN do if SCREEN[i]:find("5 entrées en une heure", 1, true) then said = true end end
check("cinquième entrée : prévenu", entries().count == 5 and said, entries().count)
go(nil); go(34, "Prison"); check("un autre donjon a son propre compte", #ns:HourEntries() == 2)
go(nil); INST = { m = 30, n = "Vallée d'Alterac", kind = "pvp" }; FireEvent("PLAYER_ENTERING_WORLD"); RunTimers(); check("champ de bataille : ignoré", #ns:HourEntries() == 2); INST = nil
T = T + 3700; check("une heure plus tard : oublié", #ns:HourEntries() == 0); T = T - 3700
-- Plus d'une heure dans la même copie, puis un aller-retour au cimetière : toujours la même
local T0 = T
T = T + 8000; go(389, "Gouffre de Ragefeu"); ns.InstanceCopySeen("21"); T = T + 4000; go(nil); T = T + 60; go(389, "Gouffre de Ragefeu"); ns.InstanceCopySeen("21")
check("revenu après plus d'une heure : pas une nouvelle entrée", #ns:HourEntries() == 0, #ns:HourEntries())
T = T + 4000; go(nil); T = T + 60; go(389, "Gouffre de Ragefeu"); ns.InstanceCopySeen("22"); check("une autre copie : comptée", #ns:HourEntries() == 1)
T = T + 4000; go(nil); T = T + 2400; go(389, "Gouffre de Ragefeu"); check("sorti plus d'une demi-heure : comptée", #ns:HourEntries() == 1)
go(nil); ns.db.entries = {}; T = T0

-- Guilde : la fiche dit quels raids sont faits, et se lit dans l'autre sens
local code = ns.EncodeSaves(ns:MySaves())
local back = ns.DecodeSaves(code)
check("fiche de guilde : aller et retour", back[249] and back[249].d == 1 and back[2981].d == 5 and back[2981].k == 13, code)
check("aucune sauvegarde : « - », et non pas inconnu", ns.EncodeSaves({}) == "-" and next(ns.DecodeSaves("-")) == nil and ns.EncodeSaves(nil) == "" and ns.DecodeSaves("") == nil and ns.DecodeSaves(nil) == nil)
check("message forgé : refusé", next(ns.DecodeSaves("249.99999999.1.1")) == nil and next(ns.DecodeSaves("249." .. math.floor((T + 5000) / 60) .. ".99.1")) == nil and next(ns.DecodeSaves("abc")) == nil)
check("membre libre, fait ou inconnu", select(2, ns.MemberSave({ saves = back }, 3052)) == false and ns.MemberSave({ saves = back }, 249) and select(2, ns.MemberSave({}, 249)) == true)

-- Page « Prochains raids » de la guilde : la fiche reçue d'un membre à jour, celle d'une ancienne version
CLOCK = CLOCK + 30
table.insert(GUILD_ROSTER, { "Libre-Hurlesang", "Membre", 3, 60, "", "", "", "", true, 0, "MAGE" })
table.insert(GUILD_ROSTER, { "Ancien-Hurlesang", "Membre", 3, 60, "", "", "", "", true, 0, "MAGE" })
local function P(name, saves)
  local f = { name, "MAGE", "Orc", 60, "Feu", "D", "60.0", "80", "", "000000000", string.rep("0", 21), "", T, "3.9.8" }
  for i = #f + 1, saves and 28 or 26 do f[i] = "" end
  if saves then f[29] = saves end
  return "1~P~" .. table.concat(f, "^")
end
ns:OnGuildMessage("WFOG", P("Libre-Hurlesang", "-"), "GUILD", "Libre-Hurlesang")
ns:OnGuildMessage("WFOG", P("Ancien-Hurlesang"), "GUILD", "Ancien-Hurlesang")
local M = ns:GuildMembers()
check("fiche reçue : libre", M["Libre-Hurlesang"] and type(M["Libre-Hurlesang"].saves) == "table")
check("ancienne version : inconnu", M["Ancien-Hurlesang"] and M["Ancien-Hurlesang"].saves == nil)
local rec = ns:UpdateMyRecord()
check("ma fiche porte mes raids", rec.saves and rec.saves[249] and rec.saves[249].d == 1)
ns:ShowHub("g:events"); RunTimers()
local r = find("libre:249")
check("page Raids : libres, déjà fait, à confirmer", r and r.sub:find("1 libre", 1, true) and r.sub:find("1 déjà fait", 1, true) and r.sub:find("à confirmer", 1, true), r and r.sub)
if r then
  r.onClick(); RunTimers()
  local names = {}
  for _, x in ipairs(rows()) do local w = tostring(x.key):match("^libre:249:(.+)$"); if w then names[#names + 1] = w:match("^[^-]+") end end
  check("déplié : le membre libre, puis celui qui l'a fait", table.concat(names, ",") == "Libre,Drakotan", table.concat(names, ","))
end
check("aucune sortie : dit une seule fois, par la fiche du haut", find("libre:249") ~= nil and rows()[1].title ~= "Aucune sortie prévue", rows()[1].title)
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)"); os.exit(1) end
