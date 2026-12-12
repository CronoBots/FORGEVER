-- Lot D (revue OneForAll) : fenêtre du donjon verrouillée, sa taille et son opacité ; temps, expérience et or de la
-- course à part ; nouvelle course au clic droit
dofile("tools/test/wowmock.lua")
PLAYER = { class = "PALADIN", level = 50, faction = "Horde", name = "Test" }
local NOW, XP, MAX, GOLD = 1000000, 1000, 50000, 5000
time = function(t) return t and os.time(t) or NOW end
UnitXP = function() return XP end; UnitXPMax = function() return MAX end; GetMoney = function() return GOLD end
UnitIsGhost = function() return false end
INSIDE, ZONE, INAME = false, "Maleterres de l'est", ""
IsInInstance = function() return INSIDE, INSIDE and "party" or "none" end
GetRealZoneText = function() return ZONE end
GetInstanceInfo = function() return INAME, "party", 1 end
GetSubZoneText = function() return "" end
InCombatLockdown = function() return false end
MockFrame.SetScale = function(self, s) self._scale = s end
MockFrame.SetAlpha = function(self, a) self._alpha = a end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local clean = function(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local SCREEN = {}
ns.Notice = function(t) SCREEN[#SCREEN + 1] = clean(t) end

check("au départ : pas verrouillée, 100 %, tout montré", ns:Confort("dwLock") == false and ns:Confort("dwScale") == 100 and ns:Confort("dwAlpha") == 100
  and ns:ConfortOn("runTime") and ns:ConfortOn("runXP") and ns:ConfortOn("runGold"))
INSIDE, ZONE, INAME = true, "Stratholme", "Stratholme - Entrée de service"; ns:UpdateDungeonWindow()
local f = WFODungeonFrame
check("fenêtre ouverte à sa taille", f and f:IsShown() and f._scale == 1 and f._alpha == 1)
ns:SetConfort("dwScale", 125); ns:SetConfort("dwAlpha", 70)
check("taille 125 %, opacité 70 %", f._scale == 1.25 and math.abs(f._alpha - 0.7) < 0.001, tostring(f._scale) .. " " .. tostring(f._alpha))

-- Verrouillée : elle ne bouge plus
local moved = false
f.StartMoving = function() moved = true end
ns:SetConfort("dwLock", true); f._scripts.OnDragStart(f); f.run._scripts.OnDragStart(f.run)
check("verrouillée : glisser ne la déplace pas", not moved)
ns:SetConfort("dwLock", false); f._scripts.OnDragStart(f)
check("déverrouillée : elle bouge", moved)

-- Temps, expérience, or : chacun à part
NOW = NOW + 300; XP = XP + 1200; FireEvent("PLAYER_XP_UPDATE", "player"); GOLD = GOLD + 250; FireEvent("PLAYER_MONEY")
ns.PaintRunFoot()
check("les trois", clean(f.foot._text) == "5:00" and clean(f.gain._text):find("XP", 1, true) and clean(f.gain._text):find("·", 1, true), clean(f.foot._text) .. " | " .. clean(f.gain._text))
ns:SetConfort("runXP", false); ns.PaintRunFoot()
check("sans l'expérience", not clean(f.gain._text):find("XP", 1, true) and clean(f.gain._text) ~= "", f.gain._text)
ns:SetConfort("runGold", false); ns.PaintRunFoot()
check("sans l'or non plus : le temps seul", clean(f.gain._text) == "" and clean(f.foot._text) == "5:00")
ns:SetConfort("runTime", false); ns.PaintRunFoot()
check("rien des trois : plus de ligne", not f.foot._shown and not f.run._shown)
for _, k in ipairs({ "runTime", "runXP", "runGold" }) do ns:SetConfort(k, true) end
ns.PaintRunFoot()

-- Nouvelle course : clic droit sur sa ligne
local LINES = {}
GameTooltip.AddLine = function(self, t) LINES[#LINES + 1] = clean(t) end
f.run._scripts.OnEnter(f.run)
check("infobulle de la ligne : clic droit pour une nouvelle course", table.concat(LINES, "\n"):find("Clic droit : nouvelle course", 1, true), table.concat(LINES, " / "))
local before = ns._Run()
NOW = NOW + 60
f.run._scripts.OnClick(f.run, "RightButton")
local after = ns._Run()
local hist = ns.ConfortChar().runs or {}
check("nouvelle course : le temps repart", after and after ~= before and after.start == NOW and after.xp == 0, after and after.start)
check("l'ancienne rejoint l'historique", hist[1] and hist[1].xp == 1200, hist[1] and hist[1].xp)
check("dit à l'écran", SCREEN[#SCREEN] and SCREEN[#SCREEN]:find("Nouvelle course", 1, true))
ns.PaintRunFoot()
check("la ligne repart de zéro", clean(f.foot._text) == "0:00", f.foot._text)

if fails > 0 then print(fails .. " ÉCHEC(S)") else print("FENÊTRE DU DONJON OK") end
