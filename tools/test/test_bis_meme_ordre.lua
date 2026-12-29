-- 29/12/2026, captures : « pourquoi selon l'onglet les bis ne sont pas les mêmes ? », « il ne faut garder que celle des
-- guides et non au poids des stats », un carré vide devant « Dans ta liste de souhaits », et une fenêtre coupée sur un
-- autre écran. La page « BiS par emplacement » suit l'onglet BiS ; les infobulles n'écrivent plus de caractère que la
-- police du jeu n'a pas ; la fenêtre se refait à l'écran quand il change.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, info) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and info) and (" · " .. tostring(info)) or "")); if not ok then fails = fails + 1 end end
local key = ns:GetProfileKey()
local board = ns.BisBoard(key, "pre")
check("la spé du test a un tableau des guides", board and board.from == "guides", board and board.from)
local rows = {}
for _, r in ipairs(board.rows) do if not r.extra then rows[r.slot] = rows[r.slot] or r end end
local top, guides = ns:SlotChoices(5, key)
check("la spé a des guides", guides == true)
local same, only, nG, bad = true, true, 0, ""
for _, g in ipairs(top) do
  local want = {}
  for _, it in ipairs((rows[g.key] or {}).items or {}) do if not it.fill then want[#want + 1] = it.id end end
  for i, x in ipairs(g.items) do
    nG = nG + 1
    if not x.guide then only = false end
    if want[i] ~= x.id then same = false; bad = bad .. " " .. g.key .. ":" .. i end
  end
end
check("chaque emplacement : les mêmes objets que l'onglet BiS, dans le même ordre", same and nG > 20, bad)
check("rien d'après les stats", only)
local head = top[1].items
check("anneaux : les deux premiers forment la paire", (function()
  for _, g in ipairs(top) do if g.key == "finger" then return g.items[1].rank == 1 and g.items[2] and g.items[2].rank == 1 and g.items[2].pair end end
end)())
local r1, _, cited = ns:ChoiceRank("wfo:" .. head[1].id, key)
check("place d'un objet : la même que sur la page", r1 == 1 and cited == true, tostring(r1))
if head[2] then check("… le 2e choix des guides est 2e", ns:ChoiceRank("wfo:" .. head[2].id, key) == 2) end
-- Sans le module BiS : les mêmes choix, lus dans les listes des guides
local keepB = ns.BisBoard
ns.BisBoard = nil
local top2 = ns:SlotChoices(5, key)
ns.BisBoard = keepB
check("sans l'onglet BiS : le même premier choix à chaque emplacement", (function()
  local at = {}
  for _, g in ipairs(top2) do at[g.key] = g.items[1].id end
  for _, g in ipairs(top) do if g.key ~= "2h" and g.key ~= "mh" and g.key ~= "oh" and at[g.key] ~= g.items[1].id then return false end end
  return true
end)())
-- La page
ns:ShowHub("upgrades")
local hub = WFOHubFrame
local clean = function(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
check("sous-titre : les choix des guides, plus « même rang que l'infobulle »", clean(hub.pageSub._text):find("choix des guides", 1, true) and not clean(hub.pageSub._text):find("infobulle", 1, true), clean(hub.pageSub._text))
local first
for _, r in ipairs(hub.rows or {}) do if r._shown and not r.isHead and not first then first = r end end
check("page : la première ligne est le premier choix des guides", first and first.data.id == head[1].id and clean(first.data.right) == "BiS 1")
-- Infobulles : pas de caractère absent de la police du jeu
local G = ns.TipGlyphs
check("étoile : un dessin du jeu", G("|cffffd100★ Dans ta liste de souhaits|r") == "|cffffd100|TInterface\\Common\\FavoritesIcon:14:14:0:0:64:64:2:38:2:38|t Dans ta liste de souhaits|r", G("★"))
check("coche et croix : les marques du jeu", G("✓ ok ✗ non") == "|A:UI-LFG-ReadyMark:14:14|a ok |A:UI-LFG-DeclineMark:14:14|a non")
check("flèches et rond : des signes simples", G("a → b ← c ► ●") == "a > b < c > •")
check("accents, points de suspension, tirets et puces intacts", G("Équipé… à – • · « é »") == "Équipé… à – • · « é »")
check("rien qui ne soit du texte : rendu tel quel", G(nil) == nil and G(12) == 12)
local got
ns.TrAdd({ AddLine = function(_, t) got = t end }, "★ x")
check("ligne d'infobulle de l'addon : passée par là", got and not got:find("★", 1, true) and got:find("FavoritesIcon", 1, true))
ns.TrAdd2({ AddDoubleLine = function(_, a, b) got = a .. b end }, "✓", "→")
check("… ligne double aussi", got == "|A:UI-LFG-ReadyMark:14:14|a>")
-- Aucune ligne d'infobulle écrite hors de l'aide commune avec un de ces caractères
local lfsBad = {}
for _, dir in ipairs({ "FORGEVER", "FORGEVER_Bis", "FORGEVER_Guilde", "FORGEVER_Quetes", "FORGEVER_Sacs", "FORGEVER_JcJ", "FORGEVER_HV", "FORGEVER_Rares", "FORGEVER_Familiers", "FORGEVER_HautsFaits", "FORGEVER_Heritage" }) do
  local p = io.popen('ls "' .. dir .. '" 2>/dev/null')
  for name in (p and p:lines() or function() end) do
    if name:match("%.lua$") and name ~= "Locale.lua" and name ~= "Core.lua" then
      local f = io.open(dir .. "/" .. name, "rb")
      local n = 0
      for line in (f and f:lines() or function() end) do
        n = n + 1
        if (line:find(":AddLine(", 1, true) or line:find(":AddDoubleLine(", 1, true)) and not line:match("^%s*%-%-")
          and (line:find("★", 1, true) or line:find("✓", 1, true) or line:find("✗", 1, true) or line:find("→", 1, true) or line:find("►", 1, true)) then
          lfsBad[#lfsBad + 1] = dir .. "/" .. name .. ":" .. n
        end
      end
      if f then f:close() end
    end
  end
  if p then p:close() end
end
check("aucune ligne d'infobulle directe avec ces caractères", #lfsBad == 0, table.concat(lfsBad, " "))
-- Fenêtre : refaite à l'écran quand il change
check("la fenêtre sait se refaire à l'écran", type(ns._HubRefit) == "function")
local keepH, keepW = UIParent.GetHeight, UIParent.GetWidth
ns.db.hubScale = 1
hub:SetScale(1)
UIParent.GetHeight = function() return 600 end
UIParent.GetWidth = function() return 900 end
local scaleSet
local keepSet = hub.SetScale
hub.SetScale = function(self, s) scaleSet = s; return keepSet(self, s) end
FireEvent("DISPLAY_SIZE_CHANGED")
check("écran plus petit : la fenêtre rétrécit pour tenir", scaleSet and scaleSet < 0.76 and scaleSet >= 0.6, tostring(scaleSet))
check("… sans changer le réglage enregistré", ns.db.hubScale == 1)
UIParent.GetHeight = function() return 1440 end
UIParent.GetWidth = function() return 2560 end
hub:Hide(); scaleSet = nil; ns:ShowHub("upgrades")
check("écran redevenu grand : à l'ouverture, la taille réglée revient", scaleSet == 1, tostring(scaleSet))
UIParent.GetHeight, UIParent.GetWidth, hub.SetScale = keepH, keepW, keepSet
print(fails == 0 and "TOUT OK" or (fails .. " ÉCHEC(S)"))
if fails > 0 then os.exit(1) end
