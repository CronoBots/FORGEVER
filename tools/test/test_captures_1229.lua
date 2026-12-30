-- 29/12/2026, « screen fait, optimise tout » : les défauts vus sur les 144 captures des pages (/wfo captures).
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, info) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and info) and (" · " .. tostring(info)) or "")); if not ok then fails = fails + 1 end end
local function src(p) local f = assert(io.open(p, "rb")); local s = f:read("a"); f:close(); return s end

-- Héritage : « Reste : … et 1 autres »
local short = ns._HeritageShort
check("héritage : « et 1 autre » au singulier", short and short({ "a", "b", "c" }, 2) == "a, b et 1 autre", short and short({ "a", "b", "c" }, 2))
check("héritage : « et 2 autres » au pluriel", short and short({ "a", "b", "c", "d" }, 2) == "a, b et 2 autres")
check("héritage : liste courte, entière", short and short({ "a", "b" }, 2) == "a, b")

-- Champs de bataille : « 1 marques/partie »
check("jcj : « marque/partie » au singulier", src("FORGEVER_JcJ/HubPvp.lua"):find('x.marksGame <= 1 and ns.FrEn("marque/partie", "mark/game")', 1, true) ~= nil)

-- Guilde, artisans : le titre ne dit plus « il manque » quand rien ne manque
check("guilde : titre des artisans selon ce qui manque", src("FORGEVER_Guilde/HubGuilde.lua"):find('head = #gaps > 0 and ns.FrEn("Il manque un artisan au maximum"', 1, true) ~= nil)

-- Donjons, liste : « Nouveau » suit la fin du nom écrit
check("donjons : « Nouveau » posé après le nom, pas au bout de sa place", src("FORGEVER/HubPerso.lua"):find('c.new:SetPoint("LEFT", c.name, "LEFT", math.min(nw,', 1, true) ~= nil)

-- Détail d'un objet : pas de « par rapport à ce que tu portes » pour une pièce d'une autre classe
check("détail : une pièce que ta classe ne porte pas n'est pas comparée", src("FORGEVER/Hub.lua"):find("if (ns.isNum(pct) or ns.isNum(diff)) and (wear or not db) then", 1, true) ~= nil)

-- Tableau BiS : nom sur une ligne, pas de ligne vide ; « set simulé » raccourci avant de couper le lieu
local bis = src("FORGEVER_Bis/HubBis.lua")
-- (30/12/2026 : la page est un mannequin ; la provenance n'est plus écrite dans les cases, elle est entière au survol)
check("bis : la provenance d'un objet est dite en entier au survol, « set simulé » compris", bis:find('if self.from then GameTooltip:AddLine(self.from', 1, true) ~= nil and bis:find('FrEn("set simulé", "simulated set")', 1, true) ~= nil)

-- Familiers : libellés des tuiles en minuscules, lignes des maîtres de la même forme
check("familiers : « points qui restent »", src("FORGEVER_Familiers/HubBetes.lua"):find('"points qui restent"', 1, true) ~= nil)
check("familiers : sans distance, un tiret et « Repère » dessous", src("FORGEVER_Familiers/HubFamiliers.lua"):find('or go and "—" or nil, right2 = go and ns.Tr("Repère")', 1, true) ~= nil)

-- Hauts faits : bandeaux dorés, points sur la ligne du titre, onglets décollés du bord
local ach = src("FORGEVER_HautsFaits/HubHautsFaits.lua")
check("hauts faits : titres des bandeaux dorés", ach:find("h.text:SetText(text); h.text:SetTextColor(1, 0.82, 0)", 1, true) ~= nil)
check("hauts faits : points à droite du titre, onglets décollés", ach:find('p.points:SetPoint("BOTTOMRIGHT", p, "TOPRIGHT", -6, 24)', 1, true) ~= nil and ach:find("host and 2 or 38", 1, true) ~= nil)

-- Barre de boutons : deux groupes de choix séparés ; ligne illustrée : sa seconde valeur en clair
local hubSrc = src("FORGEVER/Hub.lua")
check("barre : un vrai écart entre deux groupes à libellé", hubSrc:find('if rawget(a, "segW") and rawget(b, "segW") then return 28 end', 1, true) ~= nil)
check("ligne illustrée : la seconde valeur à droite en clair", hubSrc:find("(d.right2Strong or (d.art and not isHead)) and s.text or s.muted", 1, true) ~= nil)

-- Nombres à virgule en français
local HXdec = ns._HubDec
check("nombre seul : virgule en français", HXdec and HXdec("+42.7") == "+42,7" and HXdec("-3.5") == "-3,5" and HXdec("12.25") == "12,25", HXdec and HXdec("+42.7"))
check("texte plus long ou entier : pas touché", HXdec and HXdec("1.60.1") == "1.60.1" and HXdec("iLvl 60.2") == "iLvl 60.2" and HXdec("+47") == "+47" and HXdec(nil) == nil)
do local keep = ns.LANG; ns.LANG = "en"; check("anglais : le point reste", HXdec and HXdec("+42.7") == "+42.7"); ns.LANG = keep end

-- Carte de guilde : un fond sombre sous chaque nom, caché avec lui
local gmap = src("FORGEVER_Guilde/HubGuildeMap.lua")
check("carte de guilde : fond sombre sous les noms", gmap:find("d.labelBg:SetColorTexture(0.03, 0.04, 0.08, 0.72)", 1, true) ~= nil
  and select(2, gmap:gsub("labelBg:Hide%(%)", "")) == 2 and gmap:find("d.label:Show(); d.labelBg:Show()", 1, true) ~= nil)

-- Tableau BiS : jamais deux fois le même nom dans un emplacement (toutes les spés, les trois listes)
do
  local twice
  for key in pairs(ns.PROFILES) do
    for _, mode in ipairs({ "pre", "raid", "pvp" }) do
      local ok, b = pcall(ns.BisBoard, key, mode)
      if ok and type(b) == "table" then
        for _, r in ipairs(b.rows or {}) do
          local seen = {}
          for _, e in ipairs(r.items or {}) do
            local n = ns.ITEMS_NAME[e.id]
            if n and seen[n] then twice = twice or (key .. " " .. mode .. " " .. tostring(r.slot) .. " : " .. n) end
            if n then seen[n] = true end
          end
        end
      end
    end
  end
  check("bis : un nom n'occupe qu'une case par emplacement", twice == nil, twice)
end

-- Fondu en bas des listes (choix « Fondu ») : là tant qu'il reste des lignes dessous, parti une fois en bas
do
  ns:ShowHub("upgrades")
  local hub = WFOHubFrame
  local fr, sf = hub.scrollFade, hub.scroll
  check("fondu : posé sur la liste, sans prendre la souris", fr ~= nil and fr.t ~= nil and not (rawget(fr, "_mouse") == true))
  local kR, kO = rawget(sf, "GetVerticalScrollRange"), rawget(sf, "GetVerticalScroll")
  local range, at = 400, 0
  rawset(sf, "GetVerticalScrollRange", function() return range end)
  rawset(sf, "GetVerticalScroll", function() return at end)
  fr.sync(); check("liste plus longue que la page : le fondu est là", fr.more == true and fr:IsShown())
  at = 399; fr.sync(); check("tout en bas : plus de fondu", fr.more == false and not fr:IsShown())
  range, at = 0, 0; fr.sync(); check("liste courte : pas de fondu", fr.more == false and not fr:IsShown())
  rawset(sf, "GetVerticalScrollRange", kR); rawset(sf, "GetVerticalScroll", kO)
  check("fondu : pas d'erreur sans mesure du jeu", pcall(fr.sync))
end

-- Milliers : « 5 671 victoires honorables », et le nombre de tête d'une statistique du jeu
check("N choses : séparateur de milliers à partir de mille", ns.N(5671, "victoire", "victoires") == "5 671 victoires" and ns.N(999, "victoire", "victoires") == "999 victoires"
  and ns.N(1, "victoire", "victoires") == "1 victoire" and ns.N(1234567, "point", "points") == "1 234 567 points", ns.N(5671, "victoire", "victoires"))
do
  local hf = src("FORGEVER_HautsFaits/HubHautsFaits.lua")
  check("statistiques : le nombre de tête prend son séparateur", hf:find('val = val:gsub("^(%d%d%d%d+)(%D?)"', 1, true) ~= nil)
  local function fmt(val) return (val:gsub("^(%d%d%d%d+)(%D?)", function(d, nxt) if nxt == "/" or nxt == ":" or nxt == "." or nxt == "," then return d .. nxt end return ns.BigNum(d) .. nxt end, 1)) end
  check("statistiques : « 9301 (Humanoïdes) » → « 9 301 (Humanoïdes) », le reste intact",
    fmt("9301 (Humanoïdes)") == "9 301 (Humanoïdes)" and fmt("2009") == "2 009" and fmt("20 490") == "20 490" and fmt("--") == "--" and fmt("2026/12/29") == "2026/12/29" and fmt("1234.5") == "1234.5", fmt("9301 (Humanoïdes)"))
end

-- Détail d'une recette : une quête par ligne, et de l'air entre les lignes d'une valeur
check("recette : une quête par ligne", src("FORGEVER/RecipeBook.lua"):find('table.concat(t, "\\n", 1, math.min(2, #t))', 1, true) ~= nil)
check("recette : interligne des valeurs sur plusieurs lignes", src("FORGEVER/HubMetiers.lua"):find("if l.v.SetSpacing then l.v:SetSpacing(3) end", 1, true) ~= nil)

-- Quêtes de classe : une suite pas encore ouverte n'est pas comptée, et c'est dit
do
  local cq = src("FORGEVER_Quetes/HubQuetesClasse.lua")
  check("quêtes de classe : les suites à venir comptées à part et annoncées", cq:find("if not st.soon then sum.n = sum.n + 1 else sum.soon = sum.soon + 1 end", 1, true) ~= nil
    and cq:find('" à venir, pas comptée" .. (sum.soon > 1 and "s" or "")', 1, true) ~= nil)
end

-- Les traductions des nouveaux textes
local loc = src("FORGEVER/Locale.lua")
for _, t in ipairs({ "points qui restent", "points en trop" }) do
  check("anglais : " .. t, loc:find('["' .. t .. '"] = ', 1, true) ~= nil)
end
print(fails == 0 and "TOUT OK" or (fails .. " ÉCHEC(S)"))
if fails > 0 then os.exit(1) end
