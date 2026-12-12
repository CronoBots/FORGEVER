-- Vitrine 3D des membres connectés (onglet « Vitrine 3D » de la guilde), dans la scène de la cabine d'essayage :
-- toi ; un membre près de toi (groupe, cible, nom affiché) : son vrai personnage ; un membre de ton sexe : ta
-- silhouette dans sa race avec son équipement ; de l'autre sexe : un joueur proche de sa race et de son sexe avec
-- son équipement ; sinon son portrait. Clic : sa fiche. Un joueur qui arrive près de toi : vitrine mise à jour.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
CLOCK = 1000
function GetTime() return CLOCK end
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end

-- Joueurs proches : unité -> { race, sexe, nom }
local NAMES = { "Humain", "Orc", "Nain", "Elfe de la nuit", "Mort-vivant", "Tauren", "Gnome", "Troll" }
local FILES = { "Human", "Orc", "Dwarf", "NightElf", "Scourge", "Tauren", "Gnome", "Troll" }
local UNITS = {}
function UnitSex(u) if u and UNITS[u] then return UNITS[u].sex end return 2 end
function UnitRace(u) if u and UNITS[u] then local x = UNITS[u]; return NAMES[x.race], FILES[x.race], x.race end return "Orc", "Orc", 2 end
function UnitExists(u) return u == "player" or UNITS[u] ~= nil end
function UnitIsPlayer(u) return u == "player" or UNITS[u] ~= nil end
function UnitIsVisible() return true end
function UnitIsUnit(a, b) return a == b end
local un = UnitName
function UnitName(u) if u and UNITS[u] then return UNITS[u].name end return un(u) end
function GetRaceAtlas(race, gender) return "raceicon-" .. race .. "-" .. gender end
CAMERA_TRANSITION_TYPE_IMMEDIATE, CAMERA_MODIFICATION_TYPE_DISCARD = 1, 1
-- Personnage de chaque scène (un par case) : ce qu'il reçoit
MockFrame.TransitionToModelSceneID = function(self, id) self.sceneID = id end
MockFrame.GetPlayerActor = function(self, _, _, file, sex)
  local a = { file = file, sex = sex, log = {} }
  a.SetModelByUnit = function(me, ...) me.model = { ... }; return true end
  a.Undress = function(me) me.log[#me.log + 1] = "undress" end
  a.TryOn = function(me, x) me.log[#me.log + 1] = x; return 0 end
  a.SetOnModelLoadedCallback = function(me, fn) me.loaded = fn end
  self.actorMade = a
  return a
end

-- Membres connectés avec l'addon : mort-vivant femme, tauren homme, trolle (dans ton groupe)
local now = time()
local function P(name, class, race, sex, gear, spec)
  return "1~P~" .. table.concat({ name, class, race, 60, spec or "Spé", "D", "60.0", "80", "", "000000000",
    string.rep("0", 21), "", now, "3.9.4", "", "", gear, "", "", "", "", "", "-", sex }, "^")
end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
for _, m in ipairs({ { "Glaras-Hurlesang", "PRIEST", "Scourge", "3" }, { "Tauri-Hurlesang", "WARRIOR", "Tauren", "2", "Armes (Fureur)" },
  { "Mira-Hurlesang", "MAGE", "Troll", "3" } }) do
  table.insert(GUILD_ROSTER, { m[1], "Membre", 3, 60, "", "", "", "", true, 0, m[2] })
  ns:OnGuildMessage("WFOG", P(m[1], m[2], m[3], m[4], "1001.0,1002.0,,,1005.0", m[5]), "GUILD", m[1])
end
UNITS.party1 = { race = 8, sex = 3, name = "Mira" }
CLOCK = CLOCK + 30

ns:ShowHub("g:showcase")
local sc = WFOHubFrame.showcase
check("vitrine affichée", sc and sc._shown)
local cells = {}
for _, c in ipairs(sc and sc.cells or {}) do if c.who then cells[c.who] = c end end
local me, tauri, mira, glaras = cells[ns.GuildMe()], cells["Tauri-Hurlesang"], cells["Mira-Hurlesang"], cells["Glaras-Hurlesang"]
check("4 cases : toi et les 3 membres connectés", me and tauri and mira and glaras)
local function model(c) return c and c.actor and c.actor.model or {} end
check("toi : ton personnage, scène 596 de la cabine d'essayage", me.mode == "me" and model(me)[1] == "player" and model(me)[7] == nil
  and me.ms.sceneID == 596 and me.flag:GetText() == "Toi")
-- « Où suis-je ? » (11/12/2026) : toi en premier, puis ceux que le jeu montre en 3D, puis les portraits
local function order() local t = {}; for _, c in ipairs(sc.cells) do if c.who then t[#t + 1] = c.who:match("^[^-]+") end end return table.concat(t, " ") end
local before = order()
check("toi en premier, les portraits à la fin", sc.cells[1] == me and sc.cells[4] == glaras, before)
check("membre de ton groupe : son vrai personnage (party1), trolle", mira.mode == "unit" and model(mira)[1] == "party1"
  and mira.actor.file == "Troll" and mira.actor.sex == 3 and #mira.actor.log == 0)
check("même sexe que toi, hors groupe : ta silhouette tauren (race 6) avec son équipement", tauri.mode == "approx"
  and model(tauri)[1] == "player" and model(tauri)[7] == 6 and tauri.actor.file == "Tauren"
  and table.concat(tauri.actor.log, ",") == "undress,item:1001,item:1002,item:1005")
check("aperçu signalé « Approximatif »", tauri.flag:GetText() == "Approximatif")
check("autre sexe, personne de sa race près de toi : portrait", glaras.mode == "portrait" and glaras.icon._shown and not glaras.ms._shown)
check("portrait : texte court sous le visage (le détail est dans l'infobulle)", glaras.note:GetText() == "En 3D à proximité")

-- Retouches d'après la capture du 09/12 (cases étroites)
local W = WFOHubFrame
check("pas de liste ni de barre de défilement sous la vitrine", not W.scroll._shown)
-- (Thrallia, connectée sans l'addon : comptée à part)
check("sous-titre court, avec le nombre de connectés", W.pageSub:GetText():find("^4 connectés avec l'addon%. ") ~= nil
  and #W.pageSub:GetText() < 125, W.pageSub:GetText())
check("spé sans sa variante, niveau d'objet sur sa ligne", tauri.sub:GetText() == "Armes" and tauri.lvl:GetText() == "iLvl 60.0")
local okFrame = true
for _, c in ipairs({ me, tauri, mira }) do
  -- (scène 2,4 fois plus haute que large ; personnage de 1,44 fois sa largeur, sa largeur au plus la moitié de sa
  -- taille : il tient dans sa colonne ; pieds au ras du bloc du nom)
  if not (c.msH == math.floor(c.msW * 2.4) and c.msW * 0.72 <= c.textW + 0.5
    and math.abs(c.msBottom + math.floor(c.msH * 0.2) - c.feet) <= 1) then okFrame = false end
end
check("chaque personnage tient dans sa colonne (pas sur ses voisins), pieds sur son nom", okFrame)
check("pas de ligne sur ceux qui n'ont pas l'addon sous la vitrine", rawget(W.showcase, "foot") == nil)
local lines = {}
local addLine = GameTooltip.AddLine
GameTooltip.AddLine = function(self, t, ...) lines[#lines + 1] = t; return addLine(self, t, ...) end
tauri:GetScript("OnEnter")(tauri)
check("infobulle d'un aperçu : ce qui est vrai, ce qui ne l'est pas", table.concat(lines, "\n"):find("Aperçu : sa race et son équipement, sur ta silhouette", 1, true) ~= nil)
GameTooltip.AddLine = addLine

-- Une morte-vivante (pas de la guilde) arrive près de toi : Glaras montrée sur elle, avec son équipement
UNITS.nameplate2 = { race = 5, sex = 3, name = "Passante" }
FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate2"); RunTimers()
check("joueur proche de sa race et de son sexe : aperçu sur lui (nameplate2), son équipement", glaras.mode == "borrow"
  and model(glaras)[1] == "nameplate2" and glaras.actor.file == "Scourge" and glaras.actor.sex == 3
  and table.concat(glaras.actor.log, ",") == "undress,item:1001,item:1002,item:1005" and glaras.ms._shown and not glaras.icon._shown)
check("quelqu'un arrive près de toi : la rangée ne change pas d'ordre", order() == before, order())
-- Mira quitte ton groupe, mais son nom est affiché près de toi : toujours son vrai personnage
local actor = mira.actor
UNITS.party1 = nil; UNITS.nameplate4 = { race = 8, sex = 3, name = "Mira" }
ns:ShowHub("guild")
check("membre proche (nom affiché) : son vrai personnage, sans rechargement", mira.mode == "unit" and mira.actor == actor)
-- Modèle chargé après coup : l'équipement de l'aperçu est reposé
tauri.actor.log = {}
tauri.actor.loaded(tauri.actor)
check("modèle chargé : équipement reposé", table.concat(tauri.actor.log, ",") == "undress,item:1001,item:1002,item:1005")

check("ligne du bas présente", sc.foot ~= nil)
tauri:GetScript("OnClick")(tauri)
check("clic : sa fiche", WFOHubFrame.gMember == "Tauri-Hurlesang" and WFOHubFrame.gtab == "members")
check("vitrine cachée sur la fiche", not sc._shown)
WFOHubFrame.gShowPage = 2
ns:ShowHub("g:showcase")
check("rouverte : sur la première page, la tienne, dans un ordre refait", WFOHubFrame.gShowPage == 1 and sc.cells[1].who == ns.GuildMe())
-- Personne de sa race et de son sexe près de toi : un modèle du jeu habillé comme lui (capture du 11/12/2026 : deux
-- joueuses n'avaient qu'un portrait). Portrait tant que le jeu n'a pas montré que le modèle porte bien la tenue.
local accepts, realActor = true, MockFrame.GetPlayerActor
MockFrame.GetPlayerActor = function(...)
  local a = realActor(...)
  a.SetModelByCreatureDisplayID = function(me, id) me.display = id; return true end
  a.IsLoaded = function() return true end
  a.GetItemTransmogInfo = function(_, slot) return { appearanceID = accepts and 500 + slot or 0 } end
  return a
end
local function reopen() WFOHubFrame:Hide(); sc.cells[1].dressKey = false; ns:ShowHub("g:showcase"); for _, c in ipairs(sc.cells) do if c.who == "Glaras-Hurlesang" then return c end end end
UNITS.nameplate2, UNITS.nameplate4, ns.db.figure3D = nil, nil, nil
ns._FigureOK(nil)
glaras = reopen()
check("modèle du jeu : préparé derrière le portrait, au cadrage de sa race et de son sexe", glaras.mode == "figure" and glaras.icon._shown
  and glaras.actor.display == ns.STUDIO_BARE[5][2] and glaras.actor.file == "Scourge" and glaras.actor.sex == 3)
check("jamais ton personnage dessous", glaras.actor.model == nil)
RunTimers()
check("tenue vérifiée sur le modèle : montrée en 3D, dite approximative", ns.db.figure3D and ns.db.figure3D.ok and glaras.mode == "figure" and not glaras.icon._shown and glaras.ms._shown
  and glaras.flag:GetText() == "Approximatif" and table.concat(glaras.actor.log, ","):find("item:1001,item:1002,item:1005", 1, true) ~= nil)
ns._FigureOK(nil); ns.db.figure3D = nil; accepts = false
for _, c in ipairs(sc.cells) do c.dressKey = false end
glaras = reopen(); RunTimers()
-- Le jeu n'habille pas ce modèle (ton essai du 11/12/2026) : sa race et sa tenue sur ta silhouette, comme l'essai d'une
-- autre race de la page Transmo (demandé le 11/12/2026) ; le sexe ne se change pas
local function otherOK(c)
  return c and c.mode == "other" and not c.icon._shown and c.ms._shown and model(c)[1] == "player" and model(c)[7] == 5
    and c.actor.file == "Scourge" and c.actor.sex == 2 and c.flag:GetText() == "Approximatif"
    and table.concat(c.actor.log, ","):find("item:1001,item:1002,item:1005", 1, true) ~= nil
end
check("le jeu n'habille pas ce modèle : sa race et sa tenue sur ta silhouette", ns.db.figure3D and ns.db.figure3D.ok == false and otherOK(glaras))
local lines, addLine = {}, GameTooltip.AddLine
GameTooltip.AddLine = function(self, t, ...) lines[#lines + 1] = t; return addLine(self, t, ...) end
glaras:GetScript("OnEnter")(glaras)
GameTooltip.AddLine = addLine
check("infobulle : le jeu ne change pas le sexe d'un aperçu", table.concat(lines, " "):find("ne sait pas changer le sexe", 1, true) ~= nil, table.concat(lines, " | "))
-- Essai déjà fait avec cette version du jeu : plus de modèle du jeu, directement ta silhouette
ns._FigureOK(nil)
for _, c in ipairs(sc.cells) do c.dressKey = false end
local made = 0
local real2 = MockFrame.GetPlayerActor
MockFrame.GetPlayerActor = function(...) made = made + 1; return real2(...) end
glaras = reopen()
MockFrame.GetPlayerActor = real2
check("essai déjà fait avec cette version : ta silhouette tout de suite, sans portrait", otherOK(glaras) and glaras.actor.display == nil)
-- Classement JcJ : même chose sur le podium
check("podium JcJ : même façon de montrer", ns._GuildFigure.mode("Glaras-Hurlesang", { race = "Scourge", sex = 3, gear = "1001.0" }) == "other")

-- Connectés sans l'addon (« Zeolide ? », 11/12/2026) : une carte simple, après ceux qui ont l'addon ; hors ligne : rien
table.insert(GUILD_ROSTER, { "Zeolide-Hurlesang", "Membre", 3, 46, "", "Orgrimmar", "", "", true, 0, "SHAMAN" })
table.insert(GUILD_ROSTER, { "Absent-Hurlesang", "Membre", 3, 60, "", "", "", "", false, 0, "ROGUE" })
CLOCK = CLOCK + 10 -- (liste de la guilde relue au plus toutes les 5 s)
WFOHubFrame:Hide(); ns:ShowHub("g:showcase")
-- Au départ (12/12/2026 : « Ne pas afficher les membres sans l'addon dans l'aperçu ») : seulement ceux qui ont l'addon
local seen = false
for _, c in ipairs(sc.cells) do if c.who == "Zeolide-Hurlesang" and c._shown then seen = true end end
check("au départ : pas de carte pour un connecté sans l'addon", not seen and not WFOHubFrame.pageSub:GetText():find("sans l'addon", 1, true), WFOHubFrame.pageSub:GetText())
check("réglage pour les montrer, coupé au départ", ns.ConfortRow("showcaseBare") ~= nil and not ns:ConfortOn("showcaseBare"))
ns:SetConfort("showcaseBare", true)
CLOCK = CLOCK + 10
WFOHubFrame:Hide(); ns:ShowHub("g:showcase")
local zeo, absent, last
for i, c in ipairs(sc.cells) do
  if c.who == "Zeolide-Hurlesang" and c._shown then zeo = c end
  if c.who == "Absent-Hurlesang" and c._shown then absent = c end
  if c.who and c._shown then last = c end
end
check("connecté sans l'addon : une carte, après les autres", zeo ~= nil and last == zeo)
check("hors ligne : pas de carte", absent == nil)
check("… l'emblème de sa classe, « Sans l'addon », sa classe et son niveau, pas de 3D", zeo and zeo.mode == "bare" and zeo.icon._shown
  and not (zeo.ms and zeo.ms._shown) and zeo.flag:GetText() == "Sans l'addon" and zeo.lvl:GetText() == "Niveau 46"
  and zeo.sub:GetText() ~= "" and not zeo.badge._shown, zeo and (zeo.mode .. " / " .. tostring(zeo.lvl:GetText())))
check("sous-titre : combien sans l'addon", WFOHubFrame.pageSub:GetText():find("connectés avec l'addon, 2 sans l'addon%.") ~= nil, WFOHubFrame.pageSub:GetText())
lines = {}
GameTooltip.AddLine = function(self, t, ...) lines[#lines + 1] = t; return addLine(self, t, ...) end
zeo:GetScript("OnEnter")(zeo)
GameTooltip.AddLine = addLine
local tipText = table.concat(lines, " | ")
check("infobulle : pas de FORGEVER, rien à cliquer", tipText:find("n'a pas FORGEVER", 1, true) ~= nil and not tipText:find("Clic", 1, true), tipText)
rawset(WFOHubFrame, "gMember", nil)
zeo:GetScript("OnClick")(zeo)
check("clic : pas de fiche (il n'en a pas)", rawget(WFOHubFrame, "gMember") == nil and WFOHubFrame.gtab == "showcase")
-- Il installe l'addon : sa fiche arrive, il passe en 3D
ns:OnGuildMessage("WFOG", P("Zeolide-Hurlesang", "SHAMAN", "Orc", "2", "1001.0"), "GUILD", "Zeolide-Hurlesang")
CLOCK = CLOCK + 10
WFOHubFrame:Hide(); ns:ShowHub("g:showcase")
zeo = nil
for _, c in ipairs(sc.cells) do if c.who == "Zeolide-Hurlesang" and c._shown then zeo = c end end
check("… addon installé : il passe avec les autres, en 3D", zeo and zeo.mode ~= "bare" and zeo.flag:GetText() ~= "Sans l'addon", zeo and zeo.mode)
-- Célestins (Skyborne, race de Forever, 12/12/2026 : « pas possible d'avoir le 3D de la nouvelle race ? ») : en 3D sur
-- ta silhouette dans leur race, celle de ton camp (96 Horde, 95 Alliance)
table.insert(GUILD_ROSTER, { "Ionella-Hurlesang", "Membre", 3, 60, "", "", "", "", true, 0, "HUNTER" })
ns:OnGuildMessage("WFOG", P("Ionella-Hurlesang", "HUNTER", "Skyborne", tostring(UnitSex("player") or 2), "1001.0"), "GUILD", "Ionella-Hurlesang")
CLOCK = CLOCK + 10
WFOHubFrame:Hide(); ns:ShowHub("g:showcase")
local sky
for _, c in ipairs(sc.cells) do if c.who == "Ionella-Hurlesang" and c._shown then sky = c end end
check("Célestin : en 3D, plus en portrait", sky and sky.mode == "approx", sky and sky.mode)
check("Célestins : la race de ton camp", ns.RaceIDOf("Skyborne") == (PLAYER.faction == "Alliance" and 95 or 96))
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("VITRINE 3D OK") end
