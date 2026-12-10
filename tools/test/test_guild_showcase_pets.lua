-- Vitrine 3D (3.9.5) : tous dans un même cadre, côte à côte sur une rangée ; pas de zoom (molette sans effet) ;
-- chasseurs et démonistes avec leur familier à côté : le tien tel qu'il est, celui d'un autre d'après l'apparence
-- envoyée dans sa fiche (27e champ « apparence.scène.nom »). Apparence lue à l'écurie (chasseur,
-- C_StableInfo.GetStablePetInfo) ou sur un modèle invisible (démoniste, PlayerModel:GetDisplayInfo).
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
CLOCK = 1000
function GetTime() return CLOCK end
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

-- Ton familier : Croc, apparence 1234 à l'écurie
local PET = { name = "Croc" }
local ue, un = UnitExists, UnitName
function UnitExists(u) if u == "pet" then return PET ~= nil end return ue(u) end
function UnitName(u) if u == "pet" then return PET and PET.name end return un(u) end
C_StableInfo = { GetStablePetInfo = function(i) if i == 1 and PET then return { displayID = 1234, uiModelSceneID = 718, name = PET.name } end end }
CAMERA_TRANSITION_TYPE_IMMEDIATE, CAMERA_MODIFICATION_TYPE_DISCARD = 1, 1
-- Scènes : personnage (« player ») et familier (« pet »), ce qu'ils reçoivent
MockFrame.TransitionToModelSceneID = function(self, id) rawset(self, "sceneID", id) end
local function actor(tag)
  local a = { tag = tag, log = {} }
  a.SetModelByUnit = function(me, ...) me.model = { ... }; return true end
  a.SetModelByCreatureDisplayID = function(me, d) me.display = d; return true end
  a.Undress = function() end
  a.TryOn = function() return 0 end
  a.SetOnModelLoadedCallback = function() end
  return a
end
MockFrame.GetPlayerActor = function(self) local a = actor("player"); rawset(self, "actorMade", a); return a end
MockFrame.GetActorByTag = function(self, tag) local a = actor(tag); rawset(self, "actorMade", a); return a end
MockFrame.EnableMouseWheel = function(self, on) rawset(self, "_wheel", on) end
MockFrame.SetPoint = function(self, ...) rawset(self, "_lastPoint", { ... }) end
-- Tailles gardées pour les cases et les scènes (largeurs comparées)
MockFrame.SetSize = function(self, w, h) rawset(self, "_w", w); rawset(self, "_h", h) end
MockFrame.SetFrameLevel = function(self, l) rawset(self, "_lvl", l) end
MockFrame.GetFrameLevel = function(self) return rawget(self, "_lvl") or 1 end

ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()

-- 1. Apparence de ton familier : lue à l'écurie, gardée, envoyée dans ta fiche
FireEvent("UNIT_PET", "player"); RunTimers()
local look = ns:MyPetLook()
check("chasseur : apparence du familier lue à l'écurie (1234, scène 718, Croc)", look and look.d == 1234 and look.s == 718 and look.n == "Croc")
local myRec = ns:GuildMembersAndMe()[ns.GuildMe()]
check("ta fiche : ton familier", myRec and myRec.pet and myRec.pet.d == 1234)
-- Fiches envoyées (réassemblées si elles sont en plusieurs morceaux)
local sentP
local parts = {}
for _, s in ipairs(SENT) do
  local b = s[2]:match("^1~P~(.*)$")
  if b then sentP = b end
  local id, k, n, chunk = s[2]:match("^1~M~(%d+)~(%d+)~(%d+)~(.*)$")
  if id then
    parts[id] = parts[id] or {}
    parts[id][tonumber(k)] = chunk
    if #parts[id] == tonumber(n) then local body = table.concat(parts[id]); sentP = body:match("^P~(.*)$") or sentP end
  end
end
check("fiche envoyée : 27e champ « 1234.718.Croc »", sentP and select(27, strsplit("^", sentP)) == "1234.718.Croc" ~= nil)

-- 2. Membres : une démoniste avec son diablotin (apparence 4449), un guerrier, et d'autres pour remplir les pages
local now = time()
local function P(name, class, race, sex, pet)
  return "1~P~" .. table.concat({ name, class, race, 60, "Spé", "D", "60.0", "80", "", "000000000",
    string.rep("0", 21), "", now, "3.9.5", "", "", "1001.0,1002.0", "", "", "", "", "", "-", sex, "", "", pet or "" }, "^")
end
local members = { { "Zyra-Hurlesang", "WARLOCK", "Orc", "3", "4449.718.Diablotin" }, { "Tauri-Hurlesang", "WARRIOR", "Tauren", "2" },
  { "Bram-Hurlesang", "MAGE", "Troll", "2", "777.718.Faux" } }
for i = 1, 6 do members[#members + 1] = { "Autre" .. i .. "-Hurlesang", "ROGUE", "Orc", "2" } end
for _, m in ipairs(members) do
  table.insert(GUILD_ROSTER, { m[1], "Membre", 3, 60, "", "Orgrimmar", "", "", true, 0, m[2] })
  ns:OnGuildMessage("WFOG", P(m[1], m[2], m[3], m[4], m[5]), "GUILD", m[1])
end
CLOCK = CLOCK + 30 -- (liste de la guilde relue)
local recs = ns:GuildMembersAndMe()
check("fiche reçue : familier de la démoniste (4449, Diablotin)", recs["Zyra-Hurlesang"].pet and recs["Zyra-Hurlesang"].pet.d == 4449
  and recs["Zyra-Hurlesang"].pet.n == "Diablotin")
check("mage : pas de familier gardé (classe sans familier)", recs["Bram-Hurlesang"].pet == nil)

-- 3. Vitrine : un seul cadre, une rangée, pas de zoom
CLOCK = CLOCK + 30
ns:ShowHub("g:showcase")
local sc = WFOHubFrame.showcase
check("vitrine affichée, un seul cadre avec un seul décor", sc and sc._shown and sc.stage and sc.stage.deco)
local cells, shown = {}, {}
for _, c in ipairs(sc.cells) do if c.who and c._shown then cells[c.who] = c; shown[#shown + 1] = c end end
local sameRow, prevX = true, -1
local rowY = shown[1] and (shown[1]._lastPoint or {})[5]
for _, c in ipairs(shown) do
  local p = c._lastPoint or {}
  if not (p[1] == "BOTTOMLEFT" and p[2] == sc.stage and p[5] == rowY and (p[5] or 0) >= 4 and p[4] > prevX) then sameRow = false end
  prevX = p[4] or prevX
end
print("  page 1 :", #shown, "personnages")
check("côte à côte : même cadre, même hauteur, de gauche à droite", #shown >= 4 and sameRow)
-- Case d'un membre : sur sa page
local function cellOf(name)
  for i, pg in ipairs(ns._ShowcasePages()) do
    for _, n in ipairs(pg) do
      if n == name then
        WFOHubFrame.gShowPage = i; ns:ShowHub("guild")
        for _, c in ipairs(sc.cells) do if c.who == name and c._shown then return c end end
      end
    end
  end
end
local tauri = cellOf("Tauri-Hurlesang")
local tauriR = tauri and rawget(tauri, "_w") / rawget(tauri.ms, "_w") or 0
check("guerrier : pas de familier", tauri and not tauri.pet._shown)
local zyra = cellOf("Zyra-Hurlesang")
check("démoniste : son diablotin d'après son apparence (4449)", zyra and zyra.pet._shown and zyra.petActor and zyra.petActor.display == 4449)
check("un familier élargit la place de son maître", zyra and rawget(zyra, "_w") >= (zyra.textW + 8) * 1.4)
-- Demandé le 10/12/2026 : « agrandis aussi les familiers, derrière leur maître »
check("familier derrière tous les personnages", (function()
  for _, a in ipairs(sc.cells) do for _, b in ipairs(sc.cells) do if a.pet:GetFrameLevel() >= b.ms:GetFrameLevel() then return false end end end
  return true
end)())
check("familier plus grand : sa scène plus large que la place de son maître", zyra and rawget(zyra.pet, "_w") >= zyra.msW * 1.4)
check("familier à demi caché par son maître, la tête dehors", zyra and (zyra.pet._lastPoint[4] - (zyra.textW + 8) / 2) > zyra.msW * 0.4
  and (zyra.pet._lastPoint[4] - (zyra.textW + 8) / 2) < zyra.msW * 0.75)
local lines = {}
local addLine = GameTooltip.AddLine
GameTooltip.AddLine = function(self, t, ...) lines[#lines + 1] = t; return addLine(self, t, ...) end
zyra:GetScript("OnEnter")(zyra)
GameTooltip.AddLine = addLine
local tip = table.concat(lines, " / ")
check("infobulle : son familier, et plus de « molette : zoom »", tip:find("Familier : Diablotin", 1, true) ~= nil and not tip:find("molette", 1, true))
local me = cellOf(ns.GuildMe())
check("pas de zoom : molette coupée sur le personnage et le familier", me.ms._wheel == false and me.pet._wheel == false
  and type(me.ms.OnMouseWheel) == "function")
check("toi : ton familier dessiné comme à l'écurie (scène 718, apparence 1234, pas l'unité « pet »)", me.pet._shown
  and me.pet.sceneID == 718 and me.petActor and me.petActor.tag == "pet" and me.petActor.display == 1234 and not me.petActor.model)
check("familier à droite du personnage", (me.pet._lastPoint or {})[4] and me.pet._lastPoint[4] > 0)

-- 4. Pages : 10 connectés, une rangée par page
local pages = ns._ShowcasePages()
local total = 0
for _, pg in ipairs(pages) do total = total + #pg end
check("10 connectés : plusieurs pages d'une rangée, personne d'oublié", #pages >= 2 and total == 10 and #pages[1] <= 7)

-- Personne sur son voisin : chacun a une place au moins aussi large que son personnage, et la rangée tient dans le cadre
do
  local bad = 0
  for i, pg in ipairs(pages) do
    WFOHubFrame.gShowPage = i; ns:ShowHub("guild")
    local right = 0
    for _, c in ipairs(sc.cells) do
      if c.who and c._shown then
        if c._lastPoint[4] < right then bad = bad + 1 end
        if c.mode ~= "portrait" and c.textW + 8 < c.msW then bad = bad + 1 end
        right = c._lastPoint[4] + rawget(c, "_w")
      end
    end
    if right > 1196 or #pg > 7 then bad = bad + 1 end
  end
  check("chacun sa place : aucun personnage sur son voisin", bad == 0)
end
-- Scène élargie : la caméra voit plus large, le personnage garde sa taille (angle et cadre grandis ensemble)
do
  local ms = { fov0 = false, fov = 0.6 }
  ms.GetCameraFieldOfView = function(m) return m.fov end
  ms.SetCameraFieldOfView = function(m, v) m.fov = v end
  local k = ns.WidenScene(ms, 1.7)
  ns.WidenScene(ms, 1.7)
  check("caméra élargie d'après son angle d'origine, jamais deux fois", k == 1.7 and math.abs(math.tan(ms.fov / 2) - 1.7 * math.tan(0.3)) < 1e-6)
  check("jeu qui ne sait pas le faire : cadre d'origine", ns.WidenScene({ fov0 = false }, 1.7) == 1
    and ns.WidenScene({ fov0 = false, GetCameraFieldOfView = function() return 0.6 end, SetCameraFieldOfView = function() end }, 1.7) == 1)
end

-- 5. Familier renvoyé : le dernier connu reste montré ; démoniste : apparence lue sur un modèle invisible
PET = nil
ns:ShowHub("guild")
check("familier renvoyé : son apparence gardée reste montrée", me.pet._shown and me.petActor.display == 1234)
PLAYER.class = "WARLOCK"
PET = { name = "Grezz" }
MockFrame.GetDisplayInfo = function() return 1132 end
ns:ReadPetLook()
-- (le modèle invisible donne l'apparence à l'image suivante)
local lk = ns._PetLooker
if lk and lk._scripts.OnUpdate then lk._scripts.OnUpdate(lk, 0.1) end
local l2 = ns:MyPetLook()
check("démoniste : apparence lue sur le modèle invisible (1132, Grezz)", l2 and l2.d == 1132 and l2.n == "Grezz" and not lk._shown)

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("VITRINE : CADRE ET FAMILIERS OK") end
