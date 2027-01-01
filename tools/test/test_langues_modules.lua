-- Langues en modules séparés (01/01/2027 : « des modules séparés pour chaque langue si ça allège l'addon ») : le jeu ne lit
-- que la langue utilisée. Français et anglais sont dans FORGEVER ; un module absent ou décoché : tout en anglais, sans erreur.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. (ok and "" or "  → " .. tostring(v))); if not ok then fails = fails + 1 end end
local ERR = {}
geterrorhandler = function() return function(e) ERR[#ERR + 1] = tostring(e) end end
local function session(loc, lang, off)
  GetLocale = function() return loc end
  MODULES_OFF, WFO_LOCALES, WFO_LOCALE, EVENT_FRAMES, WFOHubFrame, ERR = off, nil, nil, {}, nil, {}
  for i = #LOADED_ON_DEMAND, 1, -1 do LOADED_ON_DEMAND[i] = nil end
  WFO_DB = { optsV = 10, lang = lang }
  ns = LoadAddon("FORGEVER")
  FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
  ns:ShowHub("home"); RunTimers()
  return table.concat(LOADED_ON_DEMAND, ",")
end
check("jeu en français : aucune langue lue", session("frFR") == "" and ns.LANG == "fr" and ns.LANG2 == nil)
check("jeu en anglais : aucune langue lue", session("enUS") == "" and ns.LANG == "en" and ns.LANG2 == nil)
for loc, c in pairs({ deDE = "de", esES = "es", esMX = "es", ptBR = "pt", ruRU = "ru" }) do
  local got = session(loc)
  check("jeu en " .. loc .. " : seulement son module", got == "FORGEVER_Lang_" .. c and ns.LANG2 == c and ns.Tr("Réglages") ~= "Settings" and WFO_LOCALES == nil and #ERR == 0, got .. " " .. tostring(ERR[1]))
end
check("français qui choisit l'allemand : le module allemand", session("frFR", "de") == "FORGEVER_Lang_de" and ns.LANG2 == "de")
check("module décoché : tout en anglais, sans erreur", session("deDE", nil, { FORGEVER_Lang_de = true }) == "" and ns.LANG == "en" and ns.LANG2 == nil and ns.Tr("Réglages") == "Settings" and #ERR == 0, ERR[1])
ns:SetLanguageChoice("pt")
check("choisir une langue recoche son module", ADDON_STATE.FORGEVER_Lang_pt and ADDON_STATE.FORGEVER_Lang_pt.on == true)
local load = C_AddOns.LoadAddOn
C_AddOns.LoadAddOn = function() error("le jeu refuse") end
check("chargement refusé par le jeu : anglais, sans erreur", session("ruRU") == "" and ns.LANG == "en" and ns.LANG2 == nil and #ERR == 0, ERR[1])
C_AddOns.LoadAddOn = load
-- Ce qui part dans le paquet : les quatre dossiers, chargés à la demande, à la version de FORGEVER
local function read(p) local h = io.open(p, "rb"); local s = h and h:read("a") or ""; if h then h:close() end return s end
local v, pkg = read("FORGEVER/FORGEVER.toc"):match("## Version: ([%d.]+)"), read(".pkgmeta")
for _, c in ipairs({ "de", "es", "pt", "ru" }) do
  local n = "FORGEVER_Lang_" .. c
  local toc = read(n .. "/" .. n .. ".toc")
  check(n .. " : à la demande, même version, dans le paquet", toc:find("## LoadOnDemand: 1", 1, true) and toc:match("## Version: ([%d.]+)") == v and pkg:find("FORGEVER/" .. n .. ": " .. n, 1, true)
    and not read("FORGEVER/FORGEVER.toc"):find("Locale_" .. c, 1, true))
end
print(fails == 0 and "MODULES DE LANGUE OK" or ("ÉCHEC : " .. fails))
if fails > 0 then os.exit(1) end
