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
check("appel direct sans pile", pcall(ns.LogError, ns, "erreur directe") and count() == 3)
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)"); os.exit(1) end
