-- Accès aux raids, les autres vues (02/01/2027) : reste à faire (le plus avancé d'abord), masquer un accès, tous tes
-- personnages, joueurs du groupe (question et réponses simulées entre plusieurs joueurs, messages du jeu suspendus compris),
-- annonce à la guilde écrite sans être envoyée.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local DONE, CLOCK, SENT, RESULT = {}, 1000, {}, 0
function GetTime() return CLOCK end
C_QuestLog.IsQuestFlaggedCompleted = function(id) return DONE[id] or false end
C_QuestLog.IsOnQuest = function() return false end
C_ChatInfo = C_ChatInfo or {}
C_ChatInfo.RegisterAddonMessagePrefix = function() return true end
C_ChatInfo.SendAddonMessage = function(p, t, c) if p == "WFOA" then SENT[#SENT + 1] = { t, c } end return RESULT end
local RAID, PARTY = false, {}
function IsInGroup() return #PARTY > 0 end
function IsInRaid() return RAID end
function GetNumGroupMembers() return #PARTY + 1 end
function UnitIsUnit(a, b) return a == b end
local function member(u) local i = tonumber(tostring(u):match("^party(%d+)$") or (RAID and tostring(u):match("^raid(%d+)$"))); return i and PARTY[i] end
local un, uc, ul, ue = UnitName, UnitClass, UnitLevel, UnitExists
function UnitName(u) local m = member(u); if m then return m[1], m[2] end return un(u) end
function UnitClass(u) local m = member(u); if m then return m[3], m[3] end return uc(u) end
function UnitLevel(u) return member(u) and 60 or ul(u) end
function UnitExists(u) if member(u) then return true end return u == "player" end
function IsInGuild() return true end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
function ns:AttuneState() return "open" end
local hub
local function plain(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function button(t) for _, b in ipairs(hub.toolButtons) do if b._shown and plain(b.text._text):find(t, 1, true) then return b end end end
local function view(k) hub.attView = k; hub.attAsked = false; ns:ShowHub("attune") end

-- 1) Reste à faire
for _, st in ipairs(ns:AttuneSteps((function() for _, a in ipairs(ns.ATTUNEMENTS) do if a.key == "ony" then return a end end end)())) do if st.q and st.q[1] ~= 6602 then DONE[st.q[1]] = true end end
ns._OpenAccess("ony"); hub = WFOHubFrame
view("left")
local function rows() local t = {}; for _, d in ipairs(hub.list or {}) do if d.title and d.onClick then t[#t + 1] = d end end return t end
local l = rows()
check("reste à faire : une ligne par accès pas fini", #l > 8, #l)
local sorted = true; for i = 2, #l do if l[i].rank < l[i - 1].rank or l[i].rank == l[i - 1].rank and l[i].pct > l[i - 1].pct then sorted = false end end
local heads = {}; for _, d in ipairs(hub.list) do if d.header then heads[#heads + 1] = plain(d.header) end end
check("rangé : en cours, à commencer, plus tard", heads[1]:find("En cours", 1, true) and heads[2]:find("À commencer", 1, true), table.concat(heads, ", "))
check("le plus avancé d'abord", sorted and l[1].pct > 50, l[1] and l[1].title .. " " .. l[1].pct)
check("chacun dit son étape", (function() for _, d in ipairs(l) do if not plain(d.sub):find("tape.- : ") then return false end end return true end)())
l[1].onClick(); check("un clic ouvre ses étapes", hub.attView == "tree" and ns._AccessView._shown and not hub.scroll._shown)

-- 2) Masquer, puis remettre
local OPENED; ns._realMenu = ns._ToolMenu
local PICK; ns._ToolMenu = function(i, label, entries, on) PICK = { entries = entries, on = on }; return ns._realMenu(i, label, entries, on) end
ns._OpenAccess("barrow")
local function entry(k) for _, e in ipairs(PICK.entries) do if e[1] == k then return e[2] end end end
check("menu « Plus » : masquer, et corriger", entry("hide") == "Masquer cet accès" and entry("have") == "Je l'ai déjà" and not entry("say"))
local before = plain(ns._AccessView.sum._text)
PICK.on("hide")
check("masqué : un autre accès à l'écran, compté en moins", hub.attKey ~= "barrow" and plain(ns._AccessView.sum._text) ~= before, plain(ns._AccessView.sum._text))
view("left"); local there; for _, d in ipairs(rows()) do if d.icon and d.title:find(ns.Tr("Tertres"), 1, true) then there = true end end
for _, e in ipairs(ns._AccessEntries()) do if e.key == "barrow" then check("rangé dans « Masqués », hors du reste à faire", e.group == "hidden" and not there) end end
ns._OpenAccess("barrow"); check("on peut encore l'ouvrir et le remettre", entry("hide") == "Ne plus le masquer" and not button("Suivre"))
PICK.on("hide"); check("remis", not ns.db.attHide[ns.charKey].barrow and plain(ns._AccessView.sum._text) == before)

-- 3) Annoncer : écrit, pas envoyé
local CHAT; ns.OpenChat = function(t) CHAT = t return true end
DONE[6602] = true; ns._OpenAccess("ony")
check("accès terminé : l'annonce est proposée", entry("say") == "L'annoncer à la guilde")
PICK.on("say"); check("la phrase attend dans la ligne de discussion", CHAT and CHAT:find("^/g Accès terminé : ") ~= nil, CHAT)
check("rien n'est parti tout seul", #SENT == 0)

-- 4) Tous tes personnages
ns.db.gchars["Zug Zug-"] = { class = "ROGUE", level = 60, fac = "Horde", t = 1, attAuto = { brd = true }, attStep = { ony = 3, brd = 2 }, attManual = { mc = true } }
ns.db.gchars["Petit-"] = { class = "MAGE", level = 12, fac = "Alliance" }
view("chars")
local T = ns._AccessTable
local function lines() local t = {}; for _, r in ipairs(T.rows) do if r._shown then t[#t + 1] = r end end return t end
local function at(r, key) for i, a in ipairs(T.cols) do if a.key == key then return r.cells[i].ok._shown and "fait" or r.cells[i].t._text end end end
local r = lines()
check("une ligne par personnage, le tien en tête, puis par niveau", #r == 3 and r[1].p.me and r[2].name._text:find("^Zug") and r[3].name._text:find("^Petit"), #r)
check("fait, corrigé à la main, en cours, pas commencé", at(r[2], "brd") == "fait" and at(r[2], "mc") == "fait" and at(r[2], "ony") == "3/14" and at(r[3], "ony") == "·", tostring(at(r[2], "ony")))
check("toutes les colonnes tiennent", #T.cols * 30 < 1160 and #T.cols == #(function() local n = {}; for _, e in ipairs(ns._AccessEntries()) do if not e.a.set then n[#n + 1] = e end end return n end)(), #T.cols)
for _, x in ipairs(r) do x._scripts.OnEnter(x); x._scripts.OnLeave(x) end
T.heads[1]._scripts.OnEnter(T.heads[1]); T.heads[1]._scripts.OnClick(T.heads[1]); check("clic sur une colonne : ses étapes", hub.attView == "tree" and hub.attKey == T.cols[1].key)
check("le tableau s'efface", not T._shown)

-- 5) Le groupe
view("group"); check("seul : la page le dit, rien n'est envoyé", T.none._text:find("pas en groupe", 1, true) and #SENT == 0)
PARTY = { { "Aldo", "Brise", "MAGE" }, { "Bera", "Tonne", "DRUID" } }
RESULT = 11; view("group"); RunTimers()
check("question retenue pendant un boss (messages suspendus)", #SENT >= 1)
RESULT = 0; SENT = {}; RunTimers(); RunTimers()
check("puis une seule question, au groupe", #SENT == 1 and SENT[1][1]:find("^1~Q~%d+~1$") and SENT[1][2] == "PARTY", #SENT)
local function of(n) for _, x in ipairs(lines()) do if x.p.name:find("^" .. n) then return x end end end
check("réponses attendues : « en attente », pas « pas de réponse »", of("Bera").note._text:find("En attente", 1, true) ~= nil, of("Bera").note._text)
CLOCK = CLOCK + 5
-- Aldo répond : sa réponse est écrite par le même code, avec ses accès à lui
local steps = {}; for _, a in ipairs(ns.ATTUNEMENTS) do steps[a.key] = a.key == "ony" and 7 or 0 end
local told = "1~A~000042~" .. ns.AttEncode({ attAuto = { brd = true }, attStep = steps })
check("une réponse tient dans un message du jeu", #told < 255, #told)
FireEvent("CHAT_MSG_ADDON", "WFOA", told, "PARTY", "Aldo Brise-Forever"); RunTimers()
check("Aldo : fait et en cours", of("Aldo") and at(of("Aldo"), "brd") == "fait" and at(of("Aldo"), "ony") == "7/14", of("Aldo") and at(of("Aldo"), "ony"))
check("Bera sans l'addon : dit, pas inventé", of("Bera") and not of("Bera").p.att and of("Bera").note._text:find("Pas de réponse", 1, true) ~= nil)
check("toi aussi", of("Drakotan") and at(of("Drakotan"), "ony") == "fait")
-- Quelqu'un d'autre demande : une seule réponse, même à plusieurs questions d'affilée
SENT = {}; CLOCK = CLOCK + 60
for i = 1, 3 do FireEvent("CHAT_MSG_ADDON", "WFOA", "1~Q~00001" .. i, "PARTY", "Aldo Brise-Forever") end
RunTimers()
check("trois questions : une réponse", #SENT == 1 and SENT[1][1]:find("^1~A~%d+~[01]+~[%d,]+$") ~= nil, #SENT)
local att, st = SENT[1][1]:match("^1~A~%d+~([01]+)~([%d,]+)$")
check("elle dit la vérité", ns.AttDecode(att).ony == true and ns.AttStepDecode(st).ony == 14 and ns.AttDecode(att).mc == false)
-- Déjà répondu, rien de neuf : silence ; un accès de plus : redit ; un joueur qui arrive (première question) : redit
SENT = {}; CLOCK = CLOCK + 60; FireEvent("CHAT_MSG_ADDON", "WFOA", "1~Q~000011~0", "PARTY", "Aldo Brise-Forever"); RunTimers()
check("déjà dit, rien de changé : silence", #SENT == 0, #SENT)
DONE[7761] = true; CLOCK = CLOCK + 60; FireEvent("CHAT_MSG_ADDON", "WFOA", "1~Q~000011~0", "PARTY", "Aldo Brise-Forever"); RunTimers()
check("un accès de plus : redit", #SENT == 1, #SENT); DONE[7761] = nil
SENT = {}; CLOCK = CLOCK + 60; FireEvent("CHAT_MSG_ADDON", "WFOA", "1~Q~000012~1", "PARTY", "Bera Tonne-Forever"); RunTimers()
check("première question d'un joueur : redit", #SENT == 1 and SENT[1][1]:find("~A~", 1, true) ~= nil, #SENT)
-- Ma vue rouverte aussitôt : rien à redemander ; un joueur de plus : une question, pour lui seul
SENT = {}; view("group"); RunTimers(); check("vue rouverte : rien n'est redemandé", #SENT == 0, #SENT)
CLOCK = CLOCK + 12; PARTY[3] = { "Cleo", "Vent", "ROGUE" }; view("group"); RunTimers()
check("un joueur arrive : une question, seuls les nouveaux répondent", #SENT == 1 and SENT[1][1]:find("^1~Q~%d+~0$") ~= nil, #SENT); PARTY[3] = nil
-- La case sous la souris
view("group"); local ra = of("Aldo"); ra.GetLeft = function() return 0 end; ra.GetEffectiveScale = function() return 1 end
local cx; function GetCursorPosition() return cx, 0 end
local tip = {}; GameTooltip.AddLine = function(_, t) tip[#tip + 1] = plain(t) end; GameTooltip.AddDoubleLine = function(_, a, b) tip[#tip + 1] = plain(a) .. " : " .. plain(b) end
for i, a in ipairs(T.cols) do if a.key == "ony" then cx = 284 + (i - 0.5) * T.cw end end
ra._scripts.OnEnter(ra); check("une case : l'accès et l'avancée de ce joueur", tip[2] and tip[2]:find("Aldo.- : 7 / 14") ~= nil and T.col._shown, table.concat(tip, " | "))
tip = {}; cx = 20; ra._scripts.OnUpdate(ra); check("le nom : tout son résumé", tip[1] and tip[1]:find("^Aldo") and not T.col._shown, tip[1])
ra._scripts.OnLeave(ra)
for i, h in ipairs(T.heads) do if h.a.key == "ony" then tip = {}; h._scripts.OnEnter(h); check("une colonne : à qui il manque", tip[3] and tip[3]:find("Aldo.- : 7 / 14") ~= nil, table.concat(tip, " | ")); h._scripts.OnLeave(h) end end
cx = 284 + 0.5 * T.cw; ra._scripts.OnMouseUp(ra); check("clic sur une case : ses étapes", hub.attView == "tree" and hub.attKey == T.cols[1].key)
view("group")
-- Messages abîmés ou d'une autre version : ignorés
for _, t in ipairs({ "", "1~A~7~", "1~A~7~01x~3", "2~A~7~01~3", "1~A~7~01~" .. ("9"):rep(200), "bla" }) do FireEvent("CHAT_MSG_ADDON", "WFOA", t, "PARTY", "Bera Tonne-Forever") end
RunTimers(); check("messages abîmés : sans dégât", T._shown)
-- Coupé : plus de question, plus de réponse
SENT = {}; CLOCK = CLOCK + 60; ns:SetConfort("accessShare", false); view("group"); FireEvent("CHAT_MSG_ADDON", "WFOA", "1~Q~000011", "PARTY", "Aldo Brise-Forever"); RunTimers()
check("réglage coupé : silence, et la page le dit", #SENT == 0 and plain(hub.pageSub._text):find("Partage coupé", 1, true) ~= nil)
ns:SetConfort("accessShare", true)
-- Raid de 40, page fermée : la vue ne coûte rien ; ouverte : mesurée
RAID = true; PARTY = {}; for i = 1, 40 do PARTY[i] = { "Joueur" .. string.char(64 + i % 26) .. i, "Nom" .. i, "MAGE" } end
SENT = {}; CLOCK = CLOCK + 60; ns:ShowHub("instances"); for _ = 1, 50 do FireEvent("GROUP_ROSTER_UPDATE") end; RunTimers()
check("page fermée : rien n'est demandé", #SENT == 0)
local t0 = os.clock(); view("group"); local ms = (os.clock() - t0) * 1000; RunTimers()
check("raid de 40 : " .. string.format("%.0f ms", ms), #lines() == 40 and ms < 120 and SENT[1][2] == "RAID", #lines() .. " " .. ms)
PARTY = {}; RAID = false; FireEvent("GROUP_LEFT"); RunTimers()
check("groupe quitté : tout est oublié", next(ns._GroupAccessGot()) == nil and #lines() == 0)
if fails > 0 then error(fails .. " échec(s)") end
print("ACCES VUES OK")
