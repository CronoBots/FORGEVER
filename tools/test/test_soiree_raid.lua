-- Soirée de raid : qui vient, qui est connecté, l'accès qui manque, les groupes par rôle ; inviter et ranger d'un clic
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
-- Quel raid d'après le texte de la sortie
for txt, want in pairs({ MC = 409, ["Cœur du Magma"] = 409, ["Onyxia"] = 249, ["ony 40"] = 249, BWL = 469, ["Hyjal"] = 2981, ["Saisons"] = 3052, AQ40 = 531, ["Ruines d'AQ"] = 509, ["zg"] = 309 }) do
  local r = ns._RaidOf(txt); check("raid reconnu : " .. txt, r and r.map == want, r and r.map)
end
check("sortie sans raid connu", ns._RaidOf("Sortie libre") == nil and ns._RaidOf("McDo") == nil)

-- Groupes
local function P(name, seat, class) return { name = name, seat = seat, class = class } end
local l = {}
for i = 1, 3 do l[#l + 1] = P("Tank" .. i, "T", "WARRIOR") end
for i = 1, 4 do l[#l + 1] = P("Soin" .. i, "H", i == 4 and "SHAMAN" or "PRIEST") end
for i = 1, 6 do l[#l + 1] = P("Mel" .. i, "M", "ROGUE") end
for i = 1, 7 do l[#l + 1] = P("Lan" .. i, "C", "MAGE") end
local g = ns._RaidGroups(l)
local total, one = 0, true
for _, x in ipairs(g) do total = total + #x; local h = 0; for _, p in ipairs(x) do if p.seat == "H" then h = h + 1 end end; if h ~= 1 or #x > 5 then one = false end end
check("vingt joueurs : quatre groupes pleins", #g == 4 and total == 20, #g .. "/" .. total)
check("un soigneur dans chaque groupe", one)
check("le chaman soigne le premier groupe (tanks et mêlée)", g[1][1].class == "SHAMAN")
local t1 = 0; for _, p in ipairs(g[1]) do if p.seat == "T" then t1 = t1 + 1 end end
check("les tanks ensemble", t1 == 3, t1)
local c4 = true; for _, p in ipairs(g[4]) do if p.seat == "M" or p.seat == "T" then c4 = false end end
check("les lanceurs de sorts ensemble", c4)
local big = {}; for i = 1, 45 do big[i] = P("X" .. i, "C", "MAGE") end
local gb = ns._RaidGroups(big); local nb = 0; for _, x in ipairs(gb) do nb = nb + #x end
check("jamais plus de quarante places", #gb == 8 and nb == 40, nb)

-- La page
ns:GuildCreateEvent("MC samedi 21h Sur Discord"); RunTimers()
local id, e = next(ns:GuildDB().events)
local roster = {}
for i, r in ipairs(GUILD_ROSTER) do roster[i] = r end
local me = ns.GuildMe()
local others = {}
for n, r in pairs(ns:GuildRoster()) do if n ~= me then others[#others + 1] = n end end
table.sort(others)
e.signups = { [me] = { st = "Y", role = "D", char = me, t = 1 } }
for i, n in ipairs(others) do e.signups[n] = { st = i == #others and "M" or "Y", role = i == 1 and "T" or "H", char = n, t = 1 } end
WFOHubFrame = WFOHubFrame
ns:ShowHub("guild"); local hub = WFOHubFrame
hub.gtab, hub.gEvView = "events", "list"; ns:ShowHub("guild")
local btn; for _, b in ipairs(hub.toolButtons) do if b:IsShown() and b.text._text == "Préparer le raid" then btn = b end end
check("bouton « Préparer le raid » pour un officier", btn ~= nil)
btn:GetScript("OnClick")(btn); RunTimers()
check("page ouverte, titre de la sortie", hub.gEvView == "plan" and hub.pageTitle._text:find("^MC · ") ~= nil, hub.pageTitle._text)
local function rows() local t = {}; for _, r in ipairs(hub.rows) do if r:IsShown() and r.data then t[#t + 1] = r.data end end return t end
local function row(n) for _, d in ipairs(rows()) do if d.key == "plan:" .. n then return d end end end
check("chaque inscrit a sa ligne", row(me) ~= nil and row(others[1]) ~= nil)
local heads = 0; for _, d in ipairs(rows()) do if d.header then heads = heads + 1 end end
check("titres des groupes", heads >= 1)
check("tuiles : présents sur quarante", ns._HeroFrame.title._text == (#others) .. " / 40 présents", ns._HeroFrame.title._text)

-- Inviter : seulement ceux qui sont connectés, jamais toi, quatre au plus tant que tu es seul
local sent, raid, group, units = {}, false, false, {}
C_PartyInfo = C_PartyInfo or {}
C_PartyInfo.InviteUnit = function(n) sent[#sent + 1] = n end
local converted = 0
C_PartyInfo.ConvertToRaid = function() converted = converted + 1; raid = true end
IsInRaid = function() return raid end
IsInGroup = function() return group end
UnitIsGroupLeader = function() return true end
UnitIsGroupAssistant = function() return false end
for _, r in pairs(ns:GuildRoster()) do r.online = true end
local realExists, realName = UnitExists, UnitName
UnitExists = function(u) if units[u] then return true end if tostring(u):find("^raid%d") or tostring(u):find("^party%d") then return false end return realExists(u) end
UnitName = function(u) if units[u] then return units[u].n, units[u].s end return realName(u) end
local many = {}
for i = 1, 9 do many[i] = { name = "Joueur" .. i .. " Nom", online = i ~= 9 } end
ns._RaidPlan.inviteAll(many)
check("seul : quatre invitations", #sent == 4, #sent)
check("le nom du jeu, prénom et nom", sent[1] == "Joueur1 Nom", sent[1])
ns._RaidPlan.inviteAll(many)
check("déjà invités : les quatre suivants seulement", #sent == 8 and sent[5] == "Joueur5 Nom", #sent)
-- Deux dans le groupe : le clic suivant passe en raid, puis invite les autres
group = true; units.party1 = { n = "Joueur1", s = "Nom" }; sent = {}
local more = {}; for i = 11, 18 do more[#more + 1] = { name = "Joueur" .. i .. " Nom", online = true } end
ns._RaidPlan.inviteAll(more)
check("passage en raid demandé, rien d'envoyé avant", converted == 1 and #sent == 0, converted .. "/" .. #sent)
units.party1 = nil; units.raid1 = { n = "Joueur1", s = "Nom" }
FireEvent("GROUP_ROSTER_UPDATE")
check("devenu un raid : tous invités", #sent == 8, #sent)
FireEvent("GROUP_ROSTER_UPDATE"); RunTimers()
check("une seule fois", #sent == 8, #sent)
UnitIsGroupLeader = function() return false end; sent = {}
ns._RaidPlan.inviteAll({ { name = "Autre Nom", online = true } })
check("ni chef ni assistant : rien", #sent == 0)
UnitIsGroupLeader = function() return true end

-- Ranger : on échange quand le groupe visé est plein, on déplace sinon, et on s'arrête en combat
units = {}
local sub = {}
for i = 1, 10 do units["raid" .. i] = { n = "R" .. i, s = "Nom" }; sub[i] = i <= 5 and 1 or 2 end
units.raid11 = { n = "R11", s = "Nom" }; sub[11] = 3
GetRaidRosterInfo = function(i) if units["raid" .. i] then return units["raid" .. i].n, 0, sub[i], 60, "Mage", "MAGE" end end
local moves = 0
SetRaidSubgroup = function(i, gr) moves = moves + 1; sub[i] = gr end
SwapRaidSubgroup = function(a, b) moves = moves + 1; sub[a], sub[b] = sub[b], sub[a] end
local groups = { {}, {}, {} }
local want = { 2, 1, 1, 1, 1, 1, 2, 2, 2, 2, 2 } -- R1 doit changer avec R6 ; R11 va dans le groupe 2 (quatre + un)
for i, w in ipairs(want) do table.insert(groups[w], { name = "R" .. i .. " Nom" }) end
table.remove(groups[2]) -- (six inscrits pour cinq places : R11 reste où il est)
ns._RaidPlan.sort(groups)
for _ = 1, 20 do FireEvent("GROUP_ROSTER_UPDATE"); RunTimers() end
local okG = true; for i = 1, 10 do if sub[i] ~= want[i] then okG = false end end
check("chacun dans son groupe", okG, table.concat(sub, ","))
check("un échange suffit", moves == 1, moves)
check("celui qui n'a pas de place ne bouge pas", sub[11] == 3)
InCombatLockdown = function() return true end; sub[1], sub[6] = 1, 2; moves = 0
ns._RaidPlan.sort(groups); FireEvent("GROUP_ROSTER_UPDATE"); RunTimers()
check("en combat : aucun déplacement", moves == 0)
InCombatLockdown = function() return false end
print(fails == 0 and "OK     soirée de raid" or ("ÉCHEC  " .. fails))
