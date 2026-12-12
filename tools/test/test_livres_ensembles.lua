-- Livres de bibliothèque (lot A2) : ensembles repliables (gardés d'une session à l'autre), camp de la zone du livre,
-- livre amené dans la liste et surligné après un clic sur son repère de la carte
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
local B = ns.LIEUX.livres
local DONE = {}
for i = 1, 3 do DONE[B[i][1]] = true end
C_QuestLog.IsQuestFlaggedCompleted = function(q) return DONE[q] == true end
C_Item.GetItemCount = function() return 0 end
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()

-- Données : 4 ensembles (16, 7, 7, 8 livres), camp de la zone
local per = {}
for _, b in ipairs(B) do local s = ns.BookSet(b[1]); per[s] = (per[s] or 0) + 1 end
check("ensembles : 16, 7, 7 et 8 livres", per[1] == 16 and per[2] == 7 and per[3] == 7 and per[4] == 8, table.concat({ per[1] or 0, per[2] or 0, per[3] or 0, per[4] or 0 }, "/"))
check("camp : Elwynn Alliance, Tirisfal Horde, Tanaris contestée", ns.BookSide(1429) == "Alliance" and ns.BookSide(1420) == "Horde" and ns.BookSide(1446) == nil)

ns.db.bookSetsFold = nil
ns:ShowHub("books"); local hub = WFOHubFrame
local function scan()
  -- (seulement la partie « À trouver »)
  local sets, books, keys, part = {}, {}, {}, nil
  for i = 1, #hub.list do
    local d = hub.list[i]
    if d.header then part = d.header end
    if part == "À trouver" then
      if d.key then keys[d.key] = d end
      if tostring(d.key):match("^livreset:") then sets[#sets + 1] = d end
      if tostring(d.key):match("^livre:") then books[#books + 1] = d end
    end
  end
  return sets, books, keys
end
local sets, books, keys = scan()
check("à trouver : 4 ensembles", #sets == 4, #sets)
check("premier ensemble : « Ensemble 1 · niveau 20 », 13 livres à trouver", sets[1] and sets[1].title == "Ensemble 1 · niveau 20" and sets[1].sub == "13 livres à trouver", sets[1] and (sets[1].title .. " / " .. sets[1].sub))
check("35 livres à trouver sous leurs ensembles", #books == 35, #books)
-- Camp à droite
local elwynn, tirisfal, tanaris
for _, b in ipairs(B) do
  local d = keys["livre:" .. b[1]]
  if d and b[3] == 1432 then elwynn = d end
  if d and b[3] == 1420 then tirisfal = d end
  if d and b[3] == 1446 then tanaris = d end
end
check("livre du Loch Modan : Alliance", elwynn and elwynn.right == "Alliance", elwynn and elwynn.right)
check("livre de Tirisfal : Horde", tirisfal and tirisfal.right == "Horde", tirisfal and tirisfal.right)
check("livre de Tanaris : rien (contesté)", tanaris and tanaris.right == "", tanaris and tanaris.right)
-- Replier un ensemble : gardé dans la sauvegarde
sets[1].onClick()
local sets2, books2 = scan()
check("ensemble 1 replié : ses livres cachés, son titre reste", #books2 == 35 - 13 and #sets2 == 4 and ns.db.bookSetsFold[1] == true, #books2)
check("en-tête « À trouver » : toujours 35", (function() for i = 1, #hub.list do if hub.list[i].header == "À trouver" then return hub.list[i].count == 35 end end end)())

-- Clic sur le repère d'un livre de l'ensemble replié : la page, l'ensemble déplié, la ligne amenée et surlignée
local q = B[10][1]
local scrolled
local realSet = hub.scroll.SetVerticalScroll
hub.scroll.SetVerticalScroll = function(self, v) scrolled = v; if realSet then return realSet(self, v) end end
ns:ShowHub("home")
ns._LieuxPinClick({ entry = { kind = "livre", d = B[10] } })
check("clic sur le repère : la page des livres", hub:IsShown() and hub.page == "books", hub.page)
check("… son ensemble déplié", not ns.db.bookSetsFold[1])
check("… sa ligne surlignée", hub.selKey == "livre:" .. q, hub.selKey)
local y
for i = 1, #hub.list do if hub.list[i].key == "livre:" .. q then y = hub.list.y[i] end end
check("… la liste amenée sur elle", y and scrolled and scrolled == math.max(0, y - 40), tostring(scrolled) .. " / " .. tostring(y))
-- Le surlignage s'efface après quelques secondes
for _ = 1, 3 do RunTimers() end
check("… surlignage effacé ensuite", hub.selKey == false, hub.selKey)
hub.scroll.SetVerticalScroll = realSet

print(fails == 0 and "OK     ensembles de livres" or ("ÉCHEC  " .. fails))
