-- Interface en anglais (Réglages › Langue, ou client du jeu anglais) : traduction à l'affichage, toutes les pages
-- s'affichent sans erreur, liens et codes préservés, et il ne reste (presque) plus de français à l'écran
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local ALL, FRAMES, TIPS = {}, {}, {}
local mk = MockFrame.CreateFontString
MockFrame.CreateFontString = function(self, ...) local f = mk(self, ...); ALL[#ALL + 1] = f; return f end
local mkf = MockFrame.new
MockFrame.new = function(name) local f = mkf(name); FRAMES[#FRAMES + 1] = f; return f end
GameTooltip.AddLine = function(_, t) TIPS[#TIPS + 1] = t end
GameTooltip.AddDoubleLine = function(_, a, b) TIPS[#TIPS + 1] = a; TIPS[#TIPS + 1] = b end
GameTooltip.SetText = function(_, t) TIPS[#TIPS + 1] = t end
WFO_DB = { lang = "en" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
-- Ce que la traduction a rendu, et d'où : un texte traduit à moitié se reconnaît à ses mots outils français
local PAIRS = {}
do
  local tr = ns.Tr
  ns.Tr = function(x, ...) local y = tr(x, ...); if type(x) == "string" and type(y) == "string" and x ~= y then PAIRS[y] = x end; return y end
end
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
check("langue : anglais", ns.LANG == "en")
check("expression simple", ns.Tr("Hôtel des ventes") == "Auction House")
-- Taux de butin (fenêtre du donjon, sources des objets)
check("chance de butin traduite", ns.Tr("Chance de butin : 23 % (Wowhead Forever, 10 271 victoires relevées)") == "Drop chance: 23% (Wowhead Forever, 10 271 kills recorded)"
  and ns.Tr("Raid : Onyxia · 23 % de chance"):find("23%% chance$") ~= nil and ns.Tr("Pic Rochenoire supérieur") == "Upper Blackrock Spire")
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
-- Expression suivie de « … », « ’ » ou d'une espace insécable : traduite (ces signes séparent les mots)
check("expression suivie de « … » : traduite", ns.Tr("Pour les classes qui utilisent peu de mana (chasseur, chaman amélioration…).") == "For classes that use little mana (hunter, enhancement shaman…).")
check("« … » en fin de mot : traduit", ns.Tr("Ctrl + clic : guide (donjons, quêtes, réputations…)") == "Ctrl + click: guide (dungeons, quests, reputations…)")
check("mot accentué intact (pas coupé)", ns.Tr("Forgefer") == "Ironforge" and ns.Tr("Hôtel des ventes") == "Auction House")
check("dates : « le 09/12 à 23:27 » → « on 09/12 at 23:27 »", ns.Tr("Prêt le 09/12 à 23:27") == "Ready on 09/12 at 23:27" and ns.Tr("le 09/12 à 23:27") == "on 09/12 at 23:27")
check("pièces sans enchantement : traduit", ns.Tr("5 pièces sans enchantement, renfort ou lunette") == "5 items without enchant, armor kit or scope")
check("/wfo recettes : traduit", ns.Tr("Ouvre une fois chacune de tes fenêtres de métier : tes recettes sont lues et partagées à ce moment-là.") == "Open each of your profession windows once: your recipes are read and shared at that moment.")
check("artisans : membres au maximum", ns.Tr("3 membres au maximum · le plus de recettes : Ana (3)") == "3 members at max skill · most recipes: Ana (3)")
check("membres : « +2 rerolls »", ns.Tr("+2 rerolls") == "+2 alts")
local lines = {}
local tt = { AddLine = function(_, t) lines[#lines + 1] = t end, AddDoubleLine = function(_, a, b) lines[#lines + 1] = a .. "|" .. b end }
ns.TrAdd(tt, "Clic : détail"); ns.TrAdd2(tt, "Rang", "Hôtel des ventes")
check("infobulles traduites", lines[1] == "Click: details" and lines[2] == "Rank|Auction House")
check("quêtes : nom anglais du jeu", ns.QuestTitle(5243, "Les vestiges de Gladestone") ~= "Les vestiges de Gladestone" and ns.QuestTitle(2, "x") == "Sharptalon's Claw")
check("commandes en anglais dans les textes", ns.Tr("inconnue. Tape /wfo aide pour la liste.") == "unknown. Type /wfo help for the list." and ns.Tr("/wfo souhaits") == "/wfo wishlist")
local before = #CHAT
SlashCmdList.WFOPTIMIZER("help")
local helpEN, helpFR = false, false
for i = before + 1, #CHAT do
  if CHAT[i]:find("/wfo choose", 1, true) then helpEN = true end
  if CHAT[i]:find("/wfo choisir", 1, true) or CHAT[i]:find("/wfo erreurs", 1, true) then helpFR = true end
end
check("aide en anglais", helpEN and not helpFR, CHAT[#CHAT])
local raid, when = ns:ParseEventText("MC saturday 9pm On Discord")
check("sortie en anglais : samedi 21 h", raid == "MC" and date("*t", when).wday == 7 and date("*t", when).hour == 21)
check("emplacement anglais", ns.SLOT_ALIASES.head == 1 and ns.SLOT_ALIASES.mainhand == 16)
check("raids sans nom dans le jeu : en anglais", ns.InstanceName(16871) == "The Barrow Deeps" and ns.InstanceName(16597) == "Hyjal Summit", tostring(ns.InstanceName(16871)))
check("PNJ en anglais", ns.NpcName(247207) == "Blackmaw Behemoth" or ns.NpcName(247207) == nil)
-- Toutes les pages du menu (leur liste réelle), les onglets de la guilde, les réglages des deux côtés ; infobulles
-- de chaque élément survolé
-- Les textes affichés sont reposés après l'ouverture (polices arrivées en retard) : ils ne doivent pas être traduits
-- une 2e fois (« Sort: biggest gain » devenait « Spell: biggest profit »)
for _, p in ipairs({ "home", "ah", "settings", "guild", "gear", "bis" }) do
  ns:ShowHub(p)
  local before = {}
  for i, fs in ipairs(ALL) do before[i] = rawget(fs, "_text") end
  RunTimers()
  local bad
  for i, t in pairs(before) do local now = rawget(ALL[i], "_text"); if now ~= t and ns.Tr(t) == now then bad = t .. " → " .. tostring(now) end end
  check("textes anglais stables : " .. p .. (bad and (" (" .. bad .. ")") or ""), bad == nil)
end
local function hoverAll()
  for i = 1, #FRAMES do
    local f = FRAMES[i]
    local h = rawget(f, "_scripts") and f._scripts.OnEnter
    if h then pcall(h, f) end
  end
end
local pages, shown = {}, 0
for _, p in ipairs(ns.NavPageKeys()) do pages[#pages + 1] = p end
pages[#pages + 1] = "top"
for _, t in ipairs({ "overview", "members", "avail", "events", "crafts", "specs", "classes", "cds", "gear", "att", "me", "bank", "showcase" }) do
  pages[#pages + 1] = "g:" .. t
end
pages[#pages + 1] = "settings:guild"; pages[#pages + 1] = "settings:perso"
local okAll = true
for _, p in ipairs(pages) do
  local ok, err = pcall(ns.ShowHub, ns, p)
  local free = WFOHubFrame and WFOHubFrame.free and tostring(WFOHubFrame.free._text or "")
  if not ok or (free and free:find("could not be shown", 1, true)) then okAll = false; print("   page " .. p .. " : " .. tostring(err or free)) end
  if ok then shown = shown + 1 end
  hoverAll()
end
check("les " .. #pages .. " pages et onglets s'affichent en anglais", okAll and shown == #pages and #pages >= 33)
check("la page Transmogrification existe (liste du menu réelle)", WFOHubFrame and ns.NavPageKeys and (function()
  for _, p in ipairs(ns.NavPageKeys()) do if p == "transmog" then return true end end end)())
-- Français restant à l'écran
local FR = { "é", "è", "à", "ù", "ç", "ê", "û", "ô", " le ", " la ", " les ", " des ", " du ", " pour ", " avec ", " sans ", " ton ", " ta ", " tes " }
local left, seen = {}, {}
local all = {}
for _, f in ipairs(ALL) do all[#all + 1] = f._text end
for _, f in ipairs(FRAMES) do all[#all + 1] = rawget(f, "_text") end
for _, t in ipairs(TIPS) do all[#all + 1] = t end
for _, t in ipairs(all) do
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
-- Traduits à moitié (analyse du 24/12/2026 : « Click: all ce qui existe for cet slot », « +10% de health: survival in
-- all les cas ») : un texte que la traduction a changé ne garde aucun mot outil français.
local WORDS = {}
for w in ("le la les des du de un une pour avec sans ta tes que qui et ou où sur dans ne pas ce cet cette ces ses sa au aux tu il elle je"):gmatch("%S+") do WORDS[w] = true end
local half = {}
for t in pairs(seen) do
  if PAIRS[t] then
    local plain = t:gsub("|H.-|h.-|h", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")
    for w in plain:lower():gmatch("[%a\128-\255]+") do if WORDS[w] then half[#half + 1] = PAIRS[t] .. "  =>  " .. plain break end end
  end
end
table.sort(half)
for i = 1, math.min(#half, 15) do print("   à moitié> " .. half[i]:gsub("\n", " / ")) end
check("aucun texte traduit à moitié à l'écran (" .. #half .. ")", #half == 0)
-- Explications des talents : la phrase écrite en anglais, une par talent
local nFr, nEn, same = 0, 0, true
for cls, trees in pairs(ns.TALENT_WHY) do
  local en = ns.TALENT_WHY_EN and ns.TALENT_WHY_EN[cls]
  for ti, list in ipairs(trees) do
    for k, fr in ipairs(list) do
      nFr = nFr + 1
      local e = en and en[ti] and en[ti][k]
      if type(e) == "string" and e ~= "" and not e:find("[\195][\128-\191]") then nEn = nEn + 1 end
    end
    if not (en and en[ti] and #en[ti] == #list) then same = false end
  end
end
check("talents : " .. nFr .. " explications, autant en anglais, arbre par arbre", same and nFr == nEn and nFr > 400)
check("talents : en anglais la phrase anglaise, jamais la française", ns.TalentWhyText("+10 % de vie : survie.", "+10% health: survival.") == "+10% health: survival."
  and ns.TalentWhyText("+10 % de vie : survie.", nil) == nil and ns.TalentWhyText(false, "x") == nil)
local old = ns.LANG; ns.LANG = "fr"
check("talents : en français la phrase française", ns.TalentWhyText("+10 % de vie : survie.", "x") == "+10 % de vie : survie.")
ns.LANG = old
if fails > 0 then os.exit(1) end
