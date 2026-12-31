-- Dates et pluriels dans chaque langue du jeu (31/12/2026, seconde vérification) : jour/mois partout, mois/jour seulement
-- en anglais ; « à » dans la langue ; pluriel russe à trois formes. LANGUE_LOC choisit le client.
dofile("tools/test/wowmock.lua")
local LOC = LANGUE_LOC or os.getenv("LANGUE_LOC") or "ruRU"
GetLocale = function() return LOC end
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
NEW_PLAYER = true
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. LOC .. " · " .. l .. (ok and "" or "  → " .. tostring(v))); if not ok then fails = fails + 1 end end
local T = os.time({ year = 2026, month = 12, day = 31, hour = 14, min = 5 })
local WANT = { frFR = { "31/12 à 14:05", "le 31/12 à 14:05", "31/12/2026", "Prix lus le 31/12 à 14:05" }, enUS = { "12/31 at 14:05", "on 12/31 at 14:05", "12/31/2026", "Prices read on 12/31 at 14:05" },
  deDE = { "31.12. um 14:05", "am 31.12. um 14:05", "31.12.2026", "Preise gelesen am 31.12. um 14:05" }, esES = { "31/12 a las 14:05", "el 31/12 a las 14:05", "31/12/2026", "Precios leídos el 31/12 a las 14:05" },
  ptBR = { "31/12 às 14:05", "em 31/12 às 14:05", "31/12/2026", "Preços lidos em 31/12 às 14:05" }, ruRU = { "31.12 в 14:05", "31.12 в 14:05", "31.12.2026", "Цены просканированы 31.12 в 14:05" } }
local w = WANT[LOC]
check("date et heure", ns.Date("%d/%m à %H:%M", T) == w[1], ns.Date("%d/%m à %H:%M", T))
check("… précédée de « le »", ns.Date("le %d/%m à %H:%M", T) == w[2], ns.Date("le %d/%m à %H:%M", T))
check("date entière", ns.Date("%d/%m/%Y", T) == w[3], ns.Date("%d/%m/%Y", T))
check("dans une phrase déjà composée", ns.Tr("Prix lus le " .. ns.Date("%d/%m à %H:%M", T)) == w[4], ns.Tr("Prix lus le " .. ns.Date("%d/%m à %H:%M", T)))
for i = 1, 3 do check("rien n'est retraduit deux fois (" .. i .. ")", ns.Tr(w[i]) == w[i], ns.Tr(w[i])) end
if ns.LANG2 then check("texte sans traduction : jamais la date américaine", ns.FrEn("zz inconnu %d/%m", "zz unknown %m/%d") == "zz unknown %d/%m") end
-- Une date dans la langue au milieu d'une phrase qui reste en anglais : ni mots français, ni « um », « a las »… restés là
if ns.LANG2 then
  local D = ns.Date("%d/%m à %H:%M", T)
  for _, x in ipairs({ "Mis à jour le " .. D .. " par Drakotan", "Sacs de Bob, vus le " .. D .. ". ", "Prix lus le " .. D .. " · Guilde : 5 prix, dernier lu par Bob le " .. D .. " · zzz" }) do
    local r = " " .. ns.Tr(x) .. " "
    local left
    for _, w in ipairs({ " le ", " par ", " à ", "Guilde ", "Guilde:", "Mis ", " vus " }) do if r:find(w, 1, true) then left = w end end
    check("plus de français dans « " .. x:sub(1, 24) .. "… »", left == nil, r)
  end
  check("… une date seule dans un texte inconnu garde sa langue", ns.Tr("Zorglub " .. D) == "Zorglub " .. D, ns.Tr("Zorglub " .. D))
end
-- La course d'un donjon : la même date partout
do
  local src = io.open("FORGEVER/ConfortCourse.lua", "rb"):read("a")
  check("fenêtre d'un passage : sa date passe par ns.Date", not src:find('[^.]date%("%%m/%%d'), "date américaine en dur")
end
if LOC == "ruRU" then
  check("« 1 boss », « 21 boss » au singulier", ns.N(1, "boss", "boss") == "1 босс" and ns.N(21, "boss", "boss") == "21 босс" and ns.N(3, "boss", "boss") == "3 босса" and ns.N(5, "boss", "boss") == "5 боссов", ns.N(1, "boss", "boss"))
  for _, x in ipairs({ ns.N(4, "amélioration", "améliorations") .. ", gain total |cff00ff00+12.5|r :", ns.N(5, "objet équipé", "objets équipés") .. ". " .. ns.N(2, "objet lié quand équipé : équipe-le toi-même pour confirmer", "objets liés quand équipés : équipe-les toi-même pour confirmer") .. ".",
    "12 recettes · " .. ns.N(5, "connue dans la guilde", "connues dans la guilde") }) do
    local bare = ns.Tr(x):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    check("phrase russe entière, sans anglais", x:find("12 recettes", 1, true) and bare:find("в гильдии", 1, true) or not bare:find("%a%a"), bare)
  end
  for _, x in ipairs({ { 1, "1 предмет" }, { 2, "2 предмета" }, { 4, "4 предмета" }, { 5, "5 предметов" }, { 11, "11 предметов" }, { 12, "12 предметов" }, { 21, "21 предмет" }, { 22, "22 предмета" }, { 0, "0 предметов" } }) do
    check("« objet(s) » : " .. x[2], ns.N(x[1], "objet", "objets") == x[2] and ns.N(x[1], ns.FrEn("objet", "item"), ns.FrEn("objets", "items")) == x[2], ns.N(x[1], "objet", "objets"))
  end
  check("le mot seul garde sa forme", ns.Tr("objets") == "предметы" and not ns.FrEn("objets", "items"):find("¦", 1, true), ns.Tr("objets"))
  check("le nombre et son mot affichés tels quels", ns.Tr(ns.N(3, "recette", "recettes")) == "3 рецепта", ns.Tr(ns.N(3, "recette", "recettes")))
end
-- Une sortie de guilde se lit dans l'ordre où elle s'affiche
do
  local function when(txt) local _, t, note = ns:ParseEventText(txt); return t and os.date("%d/%m %H:%M", t), note end
  local typed = ns.Date("%d/%m", os.time({ year = 2026, month = 1, day = 5 }))
  local got, note = when("MC " .. typed .. " 21:00 Zorg")
  check("sortie écrite « " .. typed .. " » : le 5 janvier", got == "05/01 21:00" and note == "Zorg", tostring(got) .. " / " .. tostring(note))
  check("… « " .. ns.Date("%d/%m", T) .. " » : le 31 décembre", when("MC " .. ns.Date("%d/%m", T) .. " 21:00") == "31/12 21:00", when("MC " .. ns.Date("%d/%m", T) .. " 21:00"))
  check("… jour et mois à l'envers, sans doute possible : compris", when("MC 31/12 21:00") == "31/12 21:00" and when("MC 12/31 21:00") == "31/12 21:00", when("MC 12/31 21:00"))
  local SAT = { frFR = "samedi", enUS = "saturday", deDE = "Samstag", esES = "sábado", ptBR = "sábado", ruRU = "Суббота" }
  local _, t, n2 = ns:ParseEventText("MC " .. SAT[LOC] .. " 21:00 Zorg")
  check("… « " .. SAT[LOC] .. " » : un samedi", os.date("*t", t).wday == 7 and n2 == "Zorg", os.date("%c", t) .. " / " .. tostring(n2))
end
-- Où est l'objet : chaque lieu dans la langue
if ns.LANG2 then
  for _, k in ipairs({ "sacs", "banque", "courrier", "HV", "porté", "Possédé" }) do check("« " .. k .. " » traduit", ns.FrEn(k, "?") ~= "?") end
  -- (la ligne telle qu'elle est écrite dans l'infobulle, pas seulement le dictionnaire)
  local out = {}
  local tt = { AddDoubleLine = function(_, a, b) out[#out + 1] = a .. " " .. b end, AddLine = function(_, a) out[#out + 1] = a end }
  local oC = ns.ItemCounts
  ns.ItemCounts = function() return { { who = "Zorg", bags = 3, bank = 4, worn = 1, ah = 5, mail = 6 } } end
  ns:SetConfort("itemCounts", true)
  local oSh = IsShiftKeyDown
  IsShiftKeyDown = function() return true end
  ns:AddCountLines(tt, 2589); ns.ItemCounts, IsShiftKeyDown = oC, oSh
  local line = table.concat(out, " ")
  for _, w in ipairs({ "bags", "bank", "worn", "mail", "Owned", "sacs", "courrier" }) do check("infobulle : « " .. w .. " » n'est pas resté", line ~= "" and not line:find("%f[%a]" .. w), line) end
  out = {}
  local now = time()
  ns.AHPriceInfo = function() return 5000, now, "me" end; ns.AHPrice = function() return 5000 end
  ns.AHCountInfo = function() return 12, now end
  tt.GetItem = function() return "x", "|cffffffff|Hitem:2589::::::::60:::::|h[Zorg]|h|r" end
  tt.GetName = function() return "ZorgTip" end; tt.GetTooltipData = function() return {} end
  ns._OnTooltipItem(tt); line = table.concat(out, " ")
  check("infobulle : le nombre en vente dans la langue", line:gsub("31.12", ""):find("12", 1, true) ~= nil and not line:find("for sale", 1, true) and not line:find("en vente", 1, true), line)
  check("« 12 en vente » dans la langue", string.format(ns.FrEn("%d en vente", "%d for sale"), 12):find("for sale", 1, true) == nil)
end
if fails > 0 then error(fails .. " échec(s)") end
print("DATES ET PLURIELS " .. LOC .. " OK")
