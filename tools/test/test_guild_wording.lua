-- Libellés de la guilde : Artisans (« 3 membres au maximum », « le plus de recettes »), Membres (« +1 reroll »
-- juste avant l'avis de mise à jour, iLvl et grade mis en avant), majuscule en début de ligne, version anglaise
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
CLOCK = 1000
function GetTime() return CLOCK end
table.insert(GUILD_ROSTER, { "Glaras-Hurlesang", "Raiders", 3, 60, "", "", "", "", true, 0, "PALADIN" })
table.insert(GUILD_ROSTER, { "Mox-Hurlesang", "Reroll", 4, 20, "", "", "", "", false, 0, "WARRIOR" })
table.insert(GUILD_ROSTER, { "Ana-Hurlesang", "Raiders", 3, 60, "", "", "", "", false, 0, "MAGE" })
table.insert(GUILD_ROSTER, { "Bob-Hurlesang", "Raiders", 3, 60, "", "", "", "", false, 0, "ROGUE" })
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local now = time()
local function P(name, class, lvl, main, ver)
  return "1~P~" .. table.concat({ name, class, "Orc", lvl, "Spé", "D", "60.0", "80", main or "", "000000000",
    string.rep("0", 21), "", now, ver, "" }, "^")
end
ns:OnGuildMessage("WFOG", P("Glaras-Hurlesang", "PALADIN", 60, nil, "3.9.1"), "GUILD", "Glaras-Hurlesang")
ns:OnGuildMessage("WFOG", P("Mox-Hurlesang", "WARRIOR", 20, "Glaras-Hurlesang", "3.9.1"), "GUILD", "Mox-Hurlesang")
ns:OnGuildMessage("WFOG", P("Ana-Hurlesang", "MAGE", 60, nil, "3.9.9"), "GUILD", "Ana-Hurlesang")
ns:OnGuildMessage("WFOG", P("Bob-Hurlesang", "ROGUE", 60, nil, "3.9.9"), "GUILD", "Bob-Hurlesang")
CLOCK = CLOCK + 30
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

-- Majuscule en début de ligne
check("majuscule : texte simple", ns.CapFirst("niveau connu : 2 / 4") == "Niveau connu : 2 / 4")
check("majuscule : après une couleur", ns.CapFirst("|cff9a9a9aniveau connu|r") == "|cff9a9a9aNiveau connu|r")
check("majuscule : après une icône", ns.CapFirst("|TInterface\\Icons\\X:14|t clic : voir") == "|TInterface\\Icons\\X:14|t Clic : voir")
check("majuscule : lettre accentuée", ns.CapFirst("équipé") == "Équipé")
check("majuscule : « iLvl » et chiffres intacts", ns.CapFirst("iLvl 61.4") == "iLvl 61.4" and ns.CapFirst("3 membres") == "3 membres")
check("majuscule : reste de la ligne intact", ns.CapFirst("sans l'addon · clic : voir") == "Sans l'addon · clic : voir")

ns:ShowHub("guild")
-- Membres : « +1 reroll » juste avant l'avis de mise à jour, plus de « +1 personnage »
local gl
for _, r in ipairs(ns._GuildTabList("members")) do if r.title == "Glaras" and not r.indent then gl = r end end
local sub = gl and gl.sub or ""
check("membres : « +1 reroll » en fin de ligne, version de l'addon plus écrite (icône à côté du nom)",
  sub:find("+1 reroll|r", 1, true) ~= nil and not sub:find("3.9.1", 1, true) and not sub:find("mettre à jour", 1, true)
  and gl.mark2 == ns.UPDATE_MARK)
check("membres : plus de « personnage » dans la ligne", not sub:find("personnage", 1, true))
check("membres : iLvl mis en avant (couleur du thème) et grade mis en avant",
  gl and gl.rightColor == "accent" and gl.right2Strong == true and gl.right2 == "Raiders")

-- Artisans
function ns:GuildProfessions()
  return {
    { name = "Ana-Hurlesang", n = "Alchimie", r = 300, recipes = "i1,i2,i3", addon = true },
    { name = "Bob-Hurlesang", n = "Alchimie", r = 300, recipes = "i1", addon = true },
    { name = "Cid-Hurlesang", n = "Alchimie", r = 300 },
    { name = "Dan-Hurlesang", n = "Alchimie", r = 150 },
    { name = "Eve-Hurlesang", n = "Couture", r = 300, recipes = "i1,i2", addon = true },
    { name = "Fay-Hurlesang", n = "Couture", r = 250, recipes = "i3,i4", addon = true },
    { name = "Gus-Hurlesang", n = "Minage", r = 117 },
    { name = "Hal-Hurlesang", n = "Minage", r = 50 },
  }
end
local subOf = {}
for _, r in ipairs(ns._GuildTabList("crafts")) do if r.title then subOf[r.title] = r.sub or "" end end
local alc, cou, min = subOf["Alchimie"] or "", subOf["Couture"] or "", subOf["Minage"] or ""
check("artisans : « 3 membres au maximum »", alc:find("3 membres au maximum", 1, true) ~= nil)
check("artisans : « 1 membre au maximum » (singulier)", cou:find("1 membre au maximum", 1, true) ~= nil)
check("artisans : qui a le plus de recettes", alc:find("le plus de recettes : Ana (3)", 1, true) ~= nil)
check("artisans : ex aequo, les deux noms", cou:find("le plus de recettes : Eve, Fay (2)", 1, true) ~= nil)
check("artisans : récolte sans maximum → niveau le plus haut", min:find("niveau le plus haut : Gus (117)", 1, true) ~= nil)
check("artisans : plus de « meilleur »", not (alc .. cou .. min):find("meilleur", 1, true))
check("artisans : ligne affichée avec une majuscule", ns.CapFirst(min):find("^Niveau le plus haut") ~= nil)

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") end
