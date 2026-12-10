-- Aperçus 3D de la guilde (3.9.5) : la tenue montrée est l'apparence portée, transmogrifications actives comprises.
-- Lue sur un personnage de scène invisible habillé comme toi (GetItemTransmogInfoList, comme le bouton « lien » de la
-- cabine d'essayage), envoyée dans la fiche (28e champ), remise chez les autres avec SetItemTransmogInfo ; fiche
-- d'avant 3.9.5 : ses objets équipés (TryOn).
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Horde", name = "Drakotan" }
CLOCK = 1000
function GetTime() return CLOCK end
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end

-- Ton apparence : tête 5001, torse 6002 (transmogrifiés), arme 7003 avec l'illusion 4010 (arme seule : -1)
local WORN = {}
local function wear(t)
  WORN = {}
  for slot = 1, 19 do WORN[slot] = { appearanceID = 0, secondaryAppearanceID = slot == 16 and -1 or 0, illusionID = 0 } end
  for slot, v in pairs(t) do WORN[slot] = { appearanceID = v[1], secondaryAppearanceID = v[2] or (slot == 16 and -1 or 0), illusionID = v[3] or 0 } end
end
wear({ [1] = { 5001 }, [5] = { 6002 }, [16] = { 7003, -1, 4010 } })
local looker = { calls = 0 }
looker.SetModelByUnit = function(self, unit, ...) self.unit = unit; self.args = { ... }; return true end
looker.GetItemTransmogInfoList = function(self) self.calls = self.calls + 1; return WORN end
MockFrame.CreateActor = function() return looker end
-- Aperçu chez toi : ce que reçoit le personnage de la scène
local function sceneActor()
  local a = { applied = {}, tried = {} }
  a.SetModelByUnit = function(me, ...) me.model = { ... }; return true end
  a.GetItemTransmogInfo = function(me, slot) local x = me.applied[slot]; return x and x.info or { appearanceID = 0 } end
  a.Undress = function(me) me.applied, me.tried, me.emptied = {}, {}, {} end
  a.UndressSlot = function(me, slot) me.emptied[slot] = true end
  a.TryOn = function(me, link, hand) me.tried[#me.tried + 1] = link .. (hand and (" " .. hand) or ""); return 0 end
  a.SetItemTransmogInfo = function(me, info, slot, ignoreChild) me.applied[slot] = { info = info, ignoreChild = ignoreChild }; return 0 end
  a.SetOnModelLoadedCallback = function() end
  return a
end
MockFrame.GetPlayerActor = function() return sceneActor() end
MockFrame.GetActorByTag = function() return sceneActor() end
ItemUtil = { CreateItemTransmogInfo = function(a, s, i)
  return { appearanceID = a, secondaryAppearanceID = s, illusionID = i,
    ConfigureSecondaryForMainHand = function(self, artifact) self.secondaryAppearanceID = artifact and 0 or -1 end }
end }

ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()

-- 1. Lecture à la connexion
FireEvent("PLAYER_ENTERING_WORLD", true, false); RunTimers()
local sc = ns._LookScene
check("personnage de scène invisible habillé comme toi (forme normale)", sc and looker.unit == "player" and looker.args[4] == true)
if sc and sc._scripts.OnUpdate then sc._scripts.OnUpdate(sc, 0.05) end
RunTimers()
local rec = ns:GuildMembersAndMe()[ns.GuildMe()]
local want = "5001,,,,6002" .. string.rep(",", 11) .. "7003.4010" .. ",,,"
print("  apparence : " .. tostring(rec and rec.look))
check("apparence portée gardée dans ta fiche (tête, torse, arme et illusion)", rec and rec.look == want)
check("lecture finie : scène cachée", sc and not sc._shown and not sc._scripts.OnUpdate)
RunTimers()
local sentP
local parts = {}
for _, s in ipairs(SENT) do
  local b = s[2]:match("^1~P~(.*)$")
  if b then sentP = b end
  local id, k, n, chunk = s[2]:match("^1~M~(%d+)~(%d+)~(%d+)~(.*)$")
  if id then
    parts[id] = parts[id] or {}
    parts[id][tonumber(k)] = chunk
    if #parts[id] == tonumber(n) then sentP = table.concat(parts[id]):match("^P~(.*)$") or sentP end
  end
end
check("fiche envoyée : 28e champ = ton apparence", sentP and select(28, strsplit("^", sentP)) == want)

-- 2. Transmogrification : relue, renvoyée
wear({ [1] = { 5099 }, [5] = { 6002 }, [16] = { 7003, -1, 4010 } })
SENT = {}
FireEvent("TRANSMOGRIFY_SUCCESS"); RunTimers()
if sc._scripts.OnUpdate then sc._scripts.OnUpdate(sc, 0.05) end
RunTimers()
rec = ns:GuildMembersAndMe()[ns.GuildMe()]
check("après une transmogrification : nouvelle apparence gardée", rec.look and rec.look:find("^5099,") ~= nil)
local resent = false
for _, s in ipairs(SENT) do if s[2]:find("5099", 1, true) then resent = true end end
check("après une transmogrification : fiche renvoyée", resent)
-- Changement de zone (pas une connexion) : pas de relecture
local n0 = looker.calls
FireEvent("PLAYER_ENTERING_WORLD", false, false); RunTimers()
check("changement de zone : pas de relecture", not sc._shown and looker.calls == n0)

-- 3. Un membre loin de toi (même sexe : ta silhouette dans sa race) : sa tenue d'après son apparence
local now = time()
local function P(name, race, gear, look)
  return "1~P~" .. table.concat({ name, "PALADIN", race, 60, "Spé", "D", "60.0", "80", "", "000000000",
    string.rep("0", 21), "", now, "3.9.5", "", "", gear, "", "", "", "", "", "-", "2", "", "", "", look or "" }, "^")
end
local gear = "1001.0,,,,1005.0,,,,,,,,,,,1016.0"
local members = {
  { "Ayla-Hurlesang", "Orc", "9001,,,,9005,,,,,,,,,,,9016" },
  { "Bors-Hurlesang", "Orc" },
  { "Cid-Hurlesang", "Orc", "<script>,|cff,abc" },
}
for _, m in ipairs(members) do
  table.insert(GUILD_ROSTER, { m[1], "Membre", 3, 60, "", "Orgrimmar", "", "", true, 0, "PALADIN" })
  ns:OnGuildMessage("WFOG", P(m[1], m[2], gear, m[3]), "GUILD", m[1])
end
CLOCK = CLOCK + 30
local recs = ns:GuildMembersAndMe()
check("fiche reçue : apparence gardée", recs["Ayla-Hurlesang"].look == "9001,,,,9005,,,,,,,,,,,9016")
check("fiche reçue : apparence illisible ignorée", recs["Cid-Hurlesang"] and recs["Cid-Hurlesang"].look == nil)
local function cellOf(name)
  ns:ShowHub("g:showcase")
  local f = WFOHubFrame.showcase
  for i, pg in ipairs(ns._ShowcasePages()) do
    for _, n in ipairs(pg) do
      if n == name then
        WFOHubFrame.gShowPage = i; ns:ShowHub("guild")
        for _, c in ipairs(f.cells) do if c.who == name and c._shown then return c end end
      end
    end
  end
end
local ayla = cellOf("Ayla-Hurlesang")
local applied, tried = ayla.actor.applied, ayla.actor.tried
check("aperçu : tenue remise par apparence (tête, torse), pas ses objets", ayla and ayla.mode == "approx"
  and applied[1] and applied[1].info.appearanceID == 9001 and applied[5] and applied[5].info.appearanceID == 9005
  and #tried == 0)
check("sans tabard ni chemise : emplacements vidés (apparence portée)", ayla.actor.emptied[19] and ayla.actor.emptied[4]
  and not ayla.actor.emptied[1] and not ayla.actor.emptied[5])
check("son arme à elle, seule dans sa main principale ; seconde main et arme à distance vides", applied[16]
  and applied[16].info.appearanceID == 9016 and applied[16].info.secondaryAppearanceID == -1 and not ayla.actor.emptied[16]
  and ayla.actor.emptied[17] and ayla.actor.emptied[18] and applied[1].ignoreChild == true)
check("silhouette nue au départ : le jeu ne lui remet pas ton équipement (autoDress à faux)", ayla.actor.model[1] == "player"
  and ayla.actor.model[3] == false)
local self = cellOf(ns.GuildMe())
check("toi : tel que le jeu te dessine, armes comprises", self.actor.model[3] == true and next(self.actor.applied) == nil
  and not (self.actor.emptied and self.actor.emptied[16]))
-- Ton arme (7003) revenue dans ses mains : remplacée par la sienne
ayla = cellOf("Ayla-Hurlesang")
ayla.actor.applied[16] = { info = { appearanceID = 7003 } }
RunTimers()
check("ton arme dans ses mains : la sienne est remise", ayla.actor.applied[16].info.appearanceID == 9016, ayla.actor.applied[16].info.appearanceID)
local bors = cellOf("Bors-Hurlesang")
applied, tried = bors.actor.applied, bors.actor.tried
check("sans tabard ni chemise : les tiens ne restent pas sur ta silhouette (objets équipés)", bors.actor.emptied[19] and bors.actor.emptied[4]
  and not bors.actor.emptied[1] and bors.actor.emptied[17])
check("fiche d'avant 3.9.5 : ses objets équipés, son arme en main", bors and #tried == 3 and tried[1]:find("^item:10") ~= nil
  and tried[3] == "item:1016 MAINHANDSLOT" and next(applied) == nil, table.concat(tried, " "))
local lines = {}
local addLine = GameTooltip.AddLine
GameTooltip.AddLine = function(self, t, ...) lines[#lines + 1] = t; return addLine(self, t, ...) end
ayla:GetScript("OnEnter")(ayla)
GameTooltip.AddLine = addLine
check("infobulle : transmogrifications comprises", table.concat(lines, " / "):find("transmogrifications comprises", 1, true) ~= nil)
-- Apparence changée : aperçu rhabillé
ns:OnGuildMessage("WFOG", P("Ayla-Hurlesang", "Orc", gear, "9101,,,,9005"), "GUILD", "Ayla-Hurlesang")
ayla = cellOf("Ayla-Hurlesang")
applied = ayla.actor.applied
check("nouvelle apparence reçue : aperçu rhabillé", applied[1] and applied[1].info.appearanceID == 9101 and applied[16] == nil and ayla.actor.emptied[16])

-- 4. Lecture pure
local L = ns.ParseLook("12,,3.40,,5.0.77")
check("lecture : apparence, illusion, secondaire", L[1].a == 12 and L[3].i == 40 and L[5].s == 77 and L[2] == nil)
check("lecture : rien de lisible → rien", ns.ParseLook(",,,") == nil and ns.ParseLook("") == nil)

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("APPARENCE PORTÉE OK") end
