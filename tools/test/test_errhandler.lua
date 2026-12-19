-- Gestionnaire d'erreurs : seules nos erreurs sont retenues, avec le bon fichier ; celles des autres passent au jeu
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local passed, handler = {}, nil
function geterrorhandler() return function(m) passed[#passed + 1] = m end end
function seterrorhandler(f) handler = f end
-- Pile comme en jeu : niveau 1 = la fonction qui appelle debugstack (pcall compris)
function debugstack(start, top)
  local out = {}
  for l = start, start + (top or 8) do
    local i = debug.getinfo(l + 1, "Sl")
    if not i then break end
    out[#out + 1] = i.what == "C" and "[C]: ?" or ("[" .. i.short_src:gsub("%[string \"(.-)\"%]", "%1") .. "]:" .. i.currentline .. ": in function")
  end
  return table.concat(out, "\n")
end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
check("gestionnaire installé", type(handler) == "function")
ns.db.errLog = {}
local function raise(file, body) return xpcall(assert(load(body, "@Interface/AddOns/" .. file)), handler) end
local function count() local n = 0; for _ in pairs(ns.db.errLog) do n = n + 1 end return n end
raise("OtherAddon/Other.lua", "local t = nil; t.x = 1")
check("autre addon : laissée au jeu, pas notée", #passed == 1 and count() == 0)
raise("FORGEVER/Truc.lua", "local x = 1\nlocal t = nil; t.x = 1")
local k, e = next(ns.db.errLog)
check("FORGEVER : notée, pas affichée", #passed == 1 and count() == 1)
check("bon fichier et bonne ligne (" .. tostring(e and ns.OurFileLine(e.stack)) .. ")", e and ns.OurFileLine(e.stack):find("Truc.lua%]?:2") ~= nil)
ns.db.errLog = {}
raise("FORGEVER/Truc.lua", "error('message sans fichier', 0)")
check("sans fichier dans le message : reconnue par la pile", count() == 1 and #passed == 1)
raise("OtherAddon/Other.lua", "error('message sans fichier 2', 0)")
check("même chose chez un autre : laissée au jeu", count() == 1 and #passed == 2)
raise("Blizzard_X/X.lua", "error(\"action impossible while tainted by 'FORGEVER'\", 0)")
check("code du jeu bloqué à cause de nous : notée", count() == 2 and #passed == 2)
raise("Blizzard_X/X.lua", "error(\"action impossible while tainted by 'OpenMap'\", 0)")
check("code du jeu bloqué par un autre : laissée au jeu", count() == 2 and #passed == 3)
-- Modules (19/12/2026 : 1 043 erreurs de FORGEVER_JcJ passées au jeu, qui affichait « Vos add-ons subissent un grand
-- nombre d'erreurs ») : les erreurs des dossiers FORGEVER_* sont les nôtres
raise("FORGEVER_JcJ/ChampAide.lua", "local t = nil; t.x = 1")
check("module FORGEVER_JcJ : notée, pas affichée", count() == 3 and #passed == 3)
raise("Blizzard_X/X.lua", "error(\"action impossible while tainted by 'FORGEVER_HV'\", 0)")
check("code du jeu bloqué à cause d'un module : notée", count() == 4 and #passed == 3)
-- Cas réels reçus de la guilde (décembre 2026) : la pile du jeu contient le gestionnaire lui-même
local H = "[FORGEVER/Core.lua]:254: in function <FORGEVER/Core.lua:252>"
local O = ns._ErrorIsOurs
local function st(...) return table.concat({ ... }, "\n") end
check("CraftersJournal (« secret » chez lui) : pas à nous",
  not O("CraftersJournal/ProfessionUI.lua:3868: attempt to index local 'guid' (a secret string value, while execution tainted by 'CraftersJournal')", st("[C]: ?", H)))
check("RXPGuides : pas à nous", not O("RXPGuides/RXPGuides.lua:284: attempt to perform string conversion on a secret string value (execution tainted by 'RXPGuides')", st(H)))
check("Auctionator (chemin coupé) : pas à nous", not O("...terface/AddOns/Auctionator/Data_Forever/Suffixes.lua:116: attempt to concatenate a nil value", st(H)))
check("code du jeu contaminé par OpenMap : pas à nous", not O("GetAuraDataByIndex(): Auras cannot be accessed when secret while tainted by 'OpenMap'", st("[C]: ?", H, "[C]: in function 'GetAuraDataByIndex'")))
check("notre fichier dans le message : à nous", O("Guide.lua:438: bad argument #1 to '?'", st("[FORGEVER/Guide.lua]:438: in function <FORGEVER/Guide.lua:434>")) == true)
check("sans fichier, née chez un autre (pile) : pas à nous", not O("HookScript is not allowed on LibQTip tooltips", st("[C]: in function 'HookScript'", "[SomeAddon/Tip.lua]:20: in function <SomeAddon/Tip.lua:18>", "[FORGEVER/Hub.lua]:10: in function <FORGEVER/Hub.lua:5>")))
check("sans fichier, née chez nous (pile) : à nous", O("HookScript is not allowed on LibQTip tooltips", st("[C]: in function 'HookScript'", "[FORGEVER/Guide.lua]:485: in function <FORGEVER/Guide.lua:480>")) == true)
check("appel direct sans pile", pcall(ns.LogError, ns, "erreur directe") and count() == 5)
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)"); os.exit(1) end
