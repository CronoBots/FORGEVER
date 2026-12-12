-- Temps de recharge annoncés au choix (lot D2, comme OneForAll : OneForAllDB.profCdOff) : un temps décoché n'est plus
-- annoncé à l'écran ni compté sur la barre d'infos, pour tous les personnages ; recoché, il revient. Rien dans la discussion.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("FORGEVER")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function said(from, what) for i = from + 1, #SCREEN do if SCREEN[i]:find(what, 1, true) then return true end end return false end
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
ns.opts.cdAlert = true
C_Spell = C_Spell or {}
C_Spell.GetSpellName = function(id) return id == 18560 and "Étoffe lunaire" or id == 99001 and "Recette rare" or nil end

-- Le réglage a son bouton « Choisir… »
local row = ns.ConfortRow("cdAlert")
check("« Choisir… » à côté de l'annonce", row.more and row.more[1] and row.more[1].button == "Choisir…")

-- La liste : les trois connus et ceux de tes personnages
ns.db.cds = { [ns.charKey] = { moon = { e = 0 }, s99001 = { e = 0, n = "Recette rare" } } }
local keys = {}
for _, x in ipairs(ns.CooldownChoices()) do keys[x.key] = x.label end
check("arcanite, étoffe lunaire, tamis à sel et la recette lue", keys.tr == "Arcanite" and keys.moon == "Étoffe lunaire" and keys.salt and keys.s99001 == "Recette rare")

-- Annonce : l'étoffe lunaire décochée, la recette rare gardée
ns:ShowCooldownChoice()
local win = FORGEVERCooldownChoice
check("fenêtre ouverte", win and win:IsShown())
local function rowOf(key) for _, r in ipairs(win.rows) do if r.x and r.x.key == key then return r end end end
local moonRow = rowOf("moon")
check("ligne de l'étoffe lunaire, cochée", moonRow and moonRow.check:IsShown())
moonRow:GetScript("OnClick")(moonRow)
check("décochée : notée pour tous tes personnages", ns.db.cdOff and ns.db.cdOff.moon == true and not ns.CooldownAnnounced("moon"))
local past = time() - 60
ns.db.cds[ns.charKey] = { moon = { e = past }, s99001 = { e = past, n = "Recette rare" } }
local n = #SCREEN
ns:CheckCooldownsReady()
check("étoffe lunaire prête : pas annoncée", not said(n, "Étoffe lunaire"))
check("recette rare prête : annoncée à l'écran", said(n, "Recette rare"))
check("rien dans la discussion", #CHAT == 0, #CHAT)

-- Barre d'infos : seulement ceux qui sont annoncés
local item
for _, d in ipairs(ns._InfoBarItems) do if d.key == "cooldowns" then item = d end end
ns.db.cds[ns.charKey] = { moon = { e = 0 }, s99001 = { e = 0, n = "Recette rare" } }
check("barre d'infos : 1 prête (l'étoffe lunaire n'est pas comptée)", (item.text() or ""):find("1 prête", 1, true) ~= nil, item.text())

-- Recochée : de nouveau annoncée, et la liste vide disparaît de la sauvegarde
moonRow = rowOf("moon")
check("toujours dans la liste, décochée", moonRow and moonRow.name:GetText() == "Étoffe lunaire")
moonRow:GetScript("OnClick")(moonRow)
check("recochée : plus rien de noté", ns.db.cdOff == nil and ns.CooldownAnnounced("moon"))
check("barre d'infos : 2 prêtes", (item.text() or ""):find("2 prêtes", 1, true) ~= nil, item.text())
ns.db.cds[ns.charKey] = { moon = { e = time() - 30 } }
n = #SCREEN; ns:CheckCooldownsReady()
check("étoffe lunaire de nouveau annoncée", said(n, "Étoffe lunaire"))
ns:ShowCooldownChoice(); check("second clic : fenêtre fermée", not win:IsShown())

print(fails == 0 and "TOUT VA BIEN" or (fails .. " échec(s)"))
os.exit(fails == 0 and 0 or 1)
