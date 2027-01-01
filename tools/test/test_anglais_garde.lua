-- Jeu en anglais : une phrase déjà en anglais reste telle quelle (« place » devenait « space », « chat » « cat » ; 01/01/2027).
dofile("tools/test/wowmock.lua")
GetLocale = function() return "enUS" end
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
ns = LoadAddon("FORGEVER"); FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. ((not ok and v ~= nil) and (" · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
for _, s in ipairs({ "A place is found by going there: the world map shows the parts still veiled.", "Ctrl+C to copy, then paste it in chat.", "Camp Taurajo", "To gain a level", "Copy chat" }) do check("anglais gardé : " .. s, ns.Tr(s) == s, ns.Tr(s)) end
check("… et le français toujours traduit", ns.Tr("Place au marché") ~= "Place au marché" and ns.Tr("Chat de guilde") ~= "Chat de guilde" and ns.Tr("En file :") == "In queue:", ns.Tr("En file :"))
-- Toutes les paires écrites dans l'addon (seules : les guillemets et l'espace devant « % » ou « : », et des mots jamais affichés par Tr)
local OK = { ["Sort: "] = true, ["places"] = true, ["Click: details in the progression guide"] = true } -- (posés tels quels, ou aussi justes)
local n, bad = 0, {}
local p = io.popen('git ls-files "FORGEVER*.lua"')
for f in p:lines() do
  if not f:find("Lang_", 1, true) and not f:find("Locale", 1, true) and not f:find("/Apercus", 1, true) then
    local h = io.open(f, "rb"); local t = h:read("a"); h:close()
    for _, fn in ipairs({ "FrEn", "L" }) do
      for _, en in t:gmatch("%f[%w]" .. fn .. '%(%s*"([^"\\]*)"%s*,%s*"([^"\\]*)"%s*%)') do
        n = n + 1
        local r = ns.Tr(en)
        local function flat(x) return (x:gsub("[«»\"]", ""):gsub("%s+([%%:;!?])", "%1"):gsub("%s+", " "):gsub("%( ", "("):gsub(" %)", ")"):gsub("^ ", ""):gsub(" $", "")) end
        if not OK[en] and flat(r) ~= flat(en) then bad[#bad + 1] = en .. " => " .. r end
      end
    end
  end
end
p:close()
check("les " .. n .. " textes anglais de l'addon restent les mêmes", n > 2000 and #bad == 0, table.concat(bad, " / ", 1, math.min(#bad, 8)))
if fails > 0 then error(fails .. " échec(s)") end
