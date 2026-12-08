-- Interface en anglais (module WowForeverOptimizer_English) : traduction à l'affichage, toutes les pages
-- s'affichent sans erreur, liens et codes préservés, et il ne reste (presque) plus de français à l'écran
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local ALL = {}
local mk = MockFrame.CreateFontString
MockFrame.CreateFontString = function(self, ...) local f = mk(self, ...); ALL[#ALL + 1] = f; return f end
dofile("WowForeverOptimizer_English/Locale.lua")
dofile("WowForeverOptimizer_English/QuestNames.lua")
ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
check("langue : anglais", ns.LANG == "en")
check("expression simple", ns.Tr("Hôtel des ventes") == "Auction House")
check("plus longue expression d'abord", ns.Tr("Chasseur – Maîtrise des bêtes") == "Hunter – Beast Mastery")
check("couleurs gardées", ns.Tr("|cff40ff40Tu as tout (sacs et banque)|r") == "|cff40ff40You have everything (bags and bank)|r")
check("mot dans un mot : intact", ns.Tr("Forgefer") == "Ironforge" and ns.Tr("Forgeron") ~= "Blacksmithingron")
local link = "|cff0070dd|Hitem:18686::::::::60:::::|h[Épaulières de golem d'os]|h|r"
local tl = ns.Tr(link)
check("lien : vrai lien, nom anglais", tl:find("|Hitem:18686::::::::60:::::|h[", 1, true) ~= nil and tl:find("Bone Golem Shoulders", 1, true) ~= nil)
ns.Print("Sacs triés")
check("chat traduit", CHAT[#CHAT]:find("Bags sorted", 1, true) ~= nil)
-- Début de ligne mis en majuscule (ns.CapFirst) : la phrase est quand même traduite, avec sa majuscule
check("majuscule de début de ligne : traduite", ns.Tr(ns.CapFirst("niveau le plus haut : Gus (117)")) == "Highest skill: Gus (117)")
check("majuscule accentuée : traduite", ns.Tr(ns.CapFirst("éditer les poids")) == "Edit the weights")
check("raid : Profondeurs des Saisons", ns.Tr("Profondeurs des Saisons") == "Barrow Deeps")
check("/wfo recettes : traduit", ns.Tr("Ouvre une fois chacune de tes fenêtres de métier : tes recettes sont lues et partagées à ce moment-là.") == "Open each of your profession windows once: your recipes are read and shared at that moment.")
check("artisans : membres au maximum", ns.Tr("3 membres au maximum · le plus de recettes : Ana (3)") == "3 members at max skill · most recipes: Ana (3)")
check("membres : « +2 rerolls »", ns.Tr("+2 rerolls") == "+2 alts")
local lines = {}
local tt = { AddLine = function(_, t) lines[#lines + 1] = t end, AddDoubleLine = function(_, a, b) lines[#lines + 1] = a .. "|" .. b end }
ns.TrAdd(tt, "Clic : détail"); ns.TrAdd2(tt, "Rang", "Hôtel des ventes")
check("infobulles traduites", lines[1] == "Click: details" and lines[2] == "Rank|Auction House")
check("quêtes : nom anglais du jeu", ns.QuestTitle(5243, "Les vestiges de Gladestone") ~= "Les vestiges de Gladestone" and ns.QuestTitle(2, "x") == "Sharptalon's Claw")
check("commandes en anglais dans les textes", ns.Tr("inconnue. Tape /wfo aide pour la liste.") == "unknown. Type /wfo help for the list." and ns.Tr("/wfo souhaits") == "/wfo wishlist")
SlashCmdList.WFOPTIMIZER("help")
check("aide en anglais", CHAT[#CHAT]:find("/wfo choose", 1, true) ~= nil)
local raid, when = ns:ParseEventText("MC saturday 9pm On Discord")
check("sortie en anglais : samedi 21 h", raid == "MC" and date("*t", when).wday == 7 and date("*t", when).hour == 21)
check("emplacement anglais", ns.SLOT_ALIASES.head == 1 and ns.SLOT_ALIASES.mainhand == 16)
check("PNJ en anglais", ns.NpcName(247207) == "Blackmaw Behemoth" or ns.NpcName(247207) == nil)
-- Toutes les pages
local pages = { "home", "gear", "upgrades", "progress", "talents", "spells", "pet", "search", "wishlist", "bags", "ah",
  "instances", "rares", "attune", "future", "prof", "pvp", "chars", "settings" }
local okAll = true
for _, p in ipairs(pages) do
  local ok, err = pcall(ns.ShowHub, ns, p)
  if not ok then okAll = false; print("   page " .. p .. " : " .. tostring(err)) end
end
for _, t in ipairs({ "overview", "members", "classes", "events", "att", "gear", "tasks", "crafts", "cd", "bank", "me" }) do
  local ok, err = pcall(function() WFOHubFrame.gtab = t; ns:ShowHub("guild") end)
  if not ok then okAll = false; print("   guilde " .. t .. " : " .. tostring(err)) end
end
check("toutes les pages s'affichent en anglais", okAll)
-- Français restant à l'écran
local FR = { "é", "è", "à", "ù", "ç", "ê", "û", "ô", " le ", " la ", " les ", " des ", " du ", " pour ", " avec ", " sans ", " ton ", " ta ", " tes " }
local left, seen = {}, {}
for _, f in ipairs(ALL) do
  local t = f._text
  if type(t) == "string" and t ~= "" and not seen[t] then
    seen[t] = true
    local plain = t:gsub("|H.-|h.-|h", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    for _, w in ipairs(FR) do if plain:find(w, 1, true) then left[#left + 1] = plain; break end end
  end
end
local total = 0 for _ in pairs(seen) do total = total + 1 end
print(string.format("   textes affichés : %d, encore en français : %d", total, #left))
if os.getenv("SHOW_FR") then for _, l in ipairs(left) do print("   FR> " .. l) end end
if os.getenv("SHOW_ALL") then for t in pairs(seen) do print("   ALL> " .. t:gsub("\n", " / ")) end end
check("moins de 3 % des textes encore en français", #left <= total * 0.03)
if fails > 0 then os.exit(1) end
