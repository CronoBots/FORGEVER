-- La mémoire de tous les addons (RapportBug.lua, 01/01/2027 : « surveiller la mémoire que chaque addon utilise en jeu ») :
-- mesurée à l'ouverture et sur le bouton seulement, jamais en combat ; les modules d'un même addon font une seule ligne.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) if not ok then fails = fails + 1; print("ÉCHEC  " .. label .. (why ~= nil and (" · " .. tostring(why)) or "")) end end
local function clean(x) return (tostring(x or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
-- { nom, titre, groupe, Ko, chargé }
local L = { { "Petit", "|cff00ff00Petit|r |TInterface\\x:0|t", nil, 42.4, true }, { "FORGEVER", "|cffffd100FORGEVER|r", "FORGEVER", 18000, true },
  { "FORGEVER_JcJ", "FORGEVER : PvP", "FORGEVER", 480, true }, { "Gros", "Gros", nil, 51200, true }, { "Eteint", "Eteint", nil, 900, false },
  { "Morceau_A", "Morceau A", "Absent", 300, true }, { "Morceau_B", "", "Absent", 200, true }, { "Vide", "Vide", nil, 0, true } }
local function of(x) for i, v in ipairs(L) do if i == x or v[1] == x then return v end end end
C_AddOns.GetNumAddOns = function() return #L end
C_AddOns.GetAddOnInfo = function(i) local v = of(i); if v then return v[1], v[2] end end
C_AddOns.IsAddOnLoaded = function(n) local v = of(n); return v and v[5] or false end
C_AddOns.GetAddOnMetadata = function(n, k) local v = of(n); return k == "Group" and v and v[3] or nil end
local counted, COMBAT = 0, false
UpdateAddOnMemoryUsage = function() counted = counted + 1 end
local COUNT, cleaned = 90000, 0 -- (mémoire du jeu, en Ko : 500 Ko de restes, puis 20 Mo)
collectgarbage = function(what) if what == "collect" then cleaned = cleaned + 1; COUNT = 89500 return 0 end return COUNT end
GetAddOnMemoryUsage = function(n) local v = of(n); return v and v[4] or 0 end
InCombatLockdown = function() return COMBAT end

RunTimers(); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
check("jamais mesurée toute seule", counted == 0, counted)
local row = ns.ConfortRow("help:memory")
check("le bouton est dans l'aide des réglages", row ~= nil and row.kind == "action")
row.run()
local w = ns._MemoryWindow()
check("ouverte, mesurée une fois", w and w:IsShown() and counted == 1, counted)
local function names() local o = {}; for _, b in ipairs(w.rows) do if b:IsShown() then o[#o + 1] = clean(b.name:GetText()) .. "=" .. clean(b.size:GetText()) end end return table.concat(o, " | ") end
check("du plus lourd au plus léger, modules réunis, couleurs et images retirées", names() == "Gros=50.0 Mo | FORGEVER  2 modules=18.0 Mo | Absent  2 modules=500 Ko | Petit=42 Ko", names())
check("le total, sans les addons éteints ou vides", clean(w.total:GetText()) == "68.6 Mo en tout, pour 4 addons", w.total:GetText())
check("les restes sont effacés avant de mesurer", cleaned == 1, cleaned)
check("première mesure : aucune hausse affichée", (w.rows[1].grew:GetText() or "") == "")
-- Déplier un addon : ses modules sous lui, du plus lourd au plus léger, sans répéter son nom ; puis replier
local tall = 0; w.SetHeight = function(_, n) tall = n end; ns:ShowMemory()
local h = tall
local click = function(i) w.rows[i]:GetScript("OnClick")(w.rows[i]) end
check("un signe devant l'addon à modules, pas devant les autres", w.rows[2].fold:IsShown() and not w.rows[1].fold:IsShown())
click(2)
check("déplié", names() == "Gros=50.0 Mo | FORGEVER  2 modules=18.0 Mo | L'addon lui-même=17.6 Mo | PvP=480 Ko | Absent  2 modules=500 Ko | Petit=42 Ko", names())
check("rien de mesuré de plus en dépliant", counted == 2, counted)
click(3); click(1); check("un module ou un addon d'un seul morceau : le clic ne fait rien", names():find("PvP=480 Ko", 1, true) ~= nil and w.rows[3].fold:IsShown() == false)
click(5); check("deux addons dépliés, le nom brut quand le titre manque", names():find("Morceau A=300 Ko | Morceau_B=200 Ko", 1, true) ~= nil, names())
check("la fenêtre s'allonge", tall > h, tall)
L[3][4] = 480 + 300; ns:ShowMemory()
check("encore déplié après une nouvelle mesure, avec ce que le module a pris", clean(w.rows[4].name:GetText()) == "PvP" and clean(w.rows[4].grew:GetText()) == "+300 Ko", w.rows[4].grew:GetText())
L[3][4] = 480; ns:ShowMemory(); click(5); click(2)
check("replié", names() == "Gros=50.0 Mo | FORGEVER  2 modules=18.0 Mo | Absent  2 modules=500 Ko | Petit=42 Ko", names())
check("et la fenêtre reprend sa taille", tall == h)
counted, cleaned = 1, 1
-- Un addon qui grossit
L[4][4] = 51200 + 3072; L[1][4] = 90; w.off = 0
ns:ShowMemory()
check("ce qu'il a pris depuis la première mesure", clean(w.rows[1].grew:GetText()) == "+3.0 Mo", w.rows[1].grew:GetText())
check("48 Ko de plus : rien à dire", (w.rows[4].grew:GetText() or "") == "", w.rows[4].grew:GetText())
L[4][4] = 40000; ns:ShowMemory()
check("qui maigrit : pas de chiffre négatif", (w.rows[1].grew:GetText() or "") == "", w.rows[1].grew:GetText())
COUNT = 89500 + 20480; ns:ShowMemory()
check("beaucoup de restes : dit à côté du total", clean(w.total:GetText()):find(" · 20.0 Mo de restes effacés", 1, true) ~= nil, w.total:GetText())
-- En combat
local cleanedBefore = cleaned
COMBAT = true; local n = counted; ns:ShowMemory()
check("en combat : rien n'est mesuré, et c'est dit", counted == n and cleaned == cleanedBefore and clean(w.total:GetText()):find("En combat", 1, true) ~= nil)
check("la dernière liste reste", names():find("Gros", 1, true) ~= nil); COMBAT = false
-- Beaucoup d'addons, et la molette
for i = 1, 60 do L[#L + 1] = { "A" .. i, "Addon " .. i, nil, 100 + i, true } end
ns:ShowMemory()
check("dix-sept lignes, le reste à la molette", #w.rows == 17 and clean(w.more:GetText()) == "1–17 / 64", w.more:GetText())
for _ = 1, 40 do w:GetScript("OnMouseWheel")(w, -1) end
check("jusqu'au dernier, pas au-delà", clean(w.more:GetText()) == "48–64 / 64" and clean(w.rows[17].name:GetText()) == "Petit", w.more:GetText())
for _ = 1, 40 do w:GetScript("OnMouseWheel")(w, 1) end
check("et retour en haut", w.off == 0)
-- Un client qui ne répond pas
local u = UpdateAddOnMemoryUsage; UpdateAddOnMemoryUsage = function() error("x") end
check("le jeu refuse : pas d'erreur", pcall(ns.ShowMemory, ns) and clean(w.total:GetText()):find("ne donne pas", 1, true) ~= nil); UpdateAddOnMemoryUsage = u
SlashCmdList.WFOPTIMIZER("memoire"); check("/wfo memoire", w:IsShown() and clean(w.total:GetText()):find("64 addons", 1, true) ~= nil, w.total:GetText())
print(fails == 0 and "MÉMOIRE DES ADDONS : OK" or ("MÉMOIRE DES ADDONS : " .. fails .. " défaut(s)"))
if fails > 0 then os.exit(1) end
