local ADDON, ns = ...

local C_Item_ = C_Item or {}
local GetItemStatsF = C_Item_.GetItemStats or GetItemStats
local GetItemInfoInstantF = C_Item_.GetItemInfoInstant or GetItemInfoInstant
local GetDetailedILvlF = C_Item_.GetDetailedItemLevelInfo or GetDetailedItemLevelInfo
local GetItemInfoF = C_Item_.GetItemInfo or GetItemInfo
local pairs, ipairs, type, pcall, tonumber, max, min = pairs, ipairs, type, pcall, tonumber, math.max, math.min

---------------------------------------------------------------------------
-- Langue : français ou anglais, choisie au démarrage par ns.SetLanguage (Modules.lua : langue du client du jeu,
-- ou celle des Réglages). Locale.lua et QuestNames.lua, chargés juste avant, remplissent WFO_LOCALE :
-- expression française → anglais officiel du jeu, et noms anglais des quêtes. La traduction se fait à l'affichage
-- (textes de la fenêtre, infobulles, chat) : les calculs et les comparaisons gardent les textes d'origine.
---------------------------------------------------------------------------
-- (gardé ici : un ancien dossier « English » encore installé peut remplacer la variable globale plus tard)
local LOCALE = type(WFO_LOCALE) == "table" and WFO_LOCALE or nil
local PHRASES
ns.LANG = "fr"
-- Les autres langues du jeu (30/12/2026, grand chantier, point 8) : allemand, espagnol, portugais, russe (le jeu
-- n'existe pas en italien). Chacune est un module à part (FORGEVER_Lang_xx, 01/01/2027), chargé à la demande : le jeu ne
-- lit que la langue choisie. Locale_xx.lua remplit WFO_LOCALES.xx : texte français entier → texte dans la langue.
-- La base reste l'anglais (ns.LANG == "en") : un texte pas encore traduit, ou assemblé par morceaux, s'affiche en
-- anglais, jamais dans un mélange. ns.LANG2 : "de", "es", "pt", "ru", ou nil.
local OVER, OUT -- textes de la langue choisie, et ceux déjà rendus (jamais retraduits)
ns.OTHER_LANGS = { de = "deDE", es = "esES", pt = "ptBR", ru = "ruRU" }
do
  local index = {}      -- premier mot → { phrase française, … } de la plus longue à la plus courte
  local memo, memoN = {}, 0
  local langSet = false -- avant le choix, les textes créés restent prêts à être traduits
  -- Mots : lettres ASCII, chiffres et caractères accentués. Les signes UTF-8 commençant par 0xC2 (espace insécable,
  -- « », ·, °) ou 0xE2 (…, ’, –, —) séparent les mots, comme une espace : « amélioration… » se traduit.
  local function sepLead(b) return b == 194 or b == 226 end
  -- Fin du mot qui commence en ws (we : fin de la suite [%w\128-\255]+) ; un signe seul est un mot d'un caractère
  local function wordEnd(s, ws, we)
    local b = s:byte(ws)
    if sepLead(b) then return ws + (b == 194 and 1 or 2) end
    for p = ws + 1, we do if sepLead(s:byte(p)) then return p - 1 end end
    return we
  end
  local function firstWord(s)
    local ws, we = s:find("^[%w\128-\255]+")
    return ws and s:sub(ws, wordEnd(s, ws, we)) or nil
  end
  local function buildIndex()
    index = {}
    -- Même expression en début de phrase ou au milieu : variante avec l'initiale en majuscule / minuscule
    local all = {}
    for fr, en in pairs(PHRASES) do
      if type(fr) == "string" and type(en) == "string" then
        all[fr] = en
        local f1, e1 = fr:sub(1, 1), en:sub(1, 1)
        local alt = f1:match("%u") and (f1:lower() .. fr:sub(2)) or (f1:match("%l") and (f1:upper() .. fr:sub(2)))
        -- Initiale accentuée (é → É : 0xC3 0xA9 → 0xC3 0x89) : seule la variante majuscule sert (début de ligne)
        local b1, b2 = fr:byte(1, 2)
        if not alt and b1 == 195 and b2 and b2 >= 160 and b2 <= 190 and b2 ~= 183 then
          alt = string.char(195, b2 - 32) .. fr:sub(3)
          if PHRASES[alt] == nil then all[alt] = e1:upper() .. en:sub(2) end
          alt = nil
        end
        if alt and PHRASES[alt] == nil then
          all[alt] = f1:match("%u") and (e1:lower() .. en:sub(2)) or (e1:upper() .. en:sub(2))
        end
      end
    end
    for fr in pairs(all) do
      local w = firstWord(fr)
      if w then
        local l = index[w]
        if l then l[#l + 1] = fr else index[w] = { fr } end
      end
    end
    for _, l in pairs(index) do if l[2] then table.sort(l, function(a, b) return #a > #b end) end end
    PHRASES = all -- (la table lue dans Locale.lua n'est plus gardée : voir SetLanguage)
  end
  -- « en » : interface en anglais ; sinon français, et les textes anglais sont libérés de la mémoire
  -- Un texte assemblé avec des morceaux déjà traduits repasse par le moteur français → anglais à l'affichage. Ses mots
  -- ne doivent pas être repris (« la », « sur », « dos », « total » existent aussi en espagnol : « Abrir la bolsa »
  -- deviendrait « Abrir the bolsa »). FOREIGN : mots des traductions absents de tout texte français ; SHARED : mots des
  -- traductions qui existent aussi en français. Dès qu'un texte contient un mot de FOREIGN, ses mots de SHARED sont
  -- laissés tels quels ; les mots purement français restent traduits en anglais.
  local wordByte -- (défini plus bas)
  local FOREIGN, SHARED
  local function eachWord(t, fn)
    local i, n = 1, #t
    while i <= n do
      local ws, we = t:find("[%w\128-\255]+", i)
      if not ws then break end
      we = wordEnd(t, ws, we)
      local w = t:sub(ws, we)
      if w:find("[%a\128-\255]") then fn(w) end -- (un nombre n'est d'aucune langue)
      i = we + 1
    end
  end
  local function buildVocab(t)
    local french, seen = {}, {}
    local function fr(w) french[w] = true end
    for k in pairs(PHRASES) do eachWord(k, fr) end
    for k in pairs(t) do eachWord(k, fr) end
    FOREIGN, SHARED = {}, {}
    local function tr(w)
      if seen[w] then return end
      seen[w] = true
      if french[w] then SHARED[w] = true else FOREIGN[w] = true end
    end
    for _, v in pairs(t) do eachWord(v, tr) end
  end
  -- Le module d'une langue, chargé maintenant. Absent ou décoché dans la liste des addons : nil, l'addon reste en anglais
  function ns.LoadLangModule(code)
    local name = "FORGEVER_Lang_" .. code
    local load = C_AddOns and C_AddOns.LoadAddOn or LoadAddOn
    if type(WFO_LOCALES) ~= "table" and load then pcall(load, name) end
    local all = type(WFO_LOCALES) == "table" and WFO_LOCALES or nil
    WFO_LOCALES = nil
    return all
  end
  local function setOver(code)
    OVER, OUT, FOREIGN, SHARED, ns.LANG2 = nil, nil, nil, nil, nil
    local LOCALES = code and ns.LoadLangModule(code)
    local t = LOCALES and LOCALES[code]
    if type(t) ~= "table" then return end
    -- (client du Mexique : les quelques mots du jeu qui diffèrent de l'Espagne)
    if code == "es" and GetLocale and GetLocale() == "esMX" and type(LOCALES.mx) == "table" then
      for k, v in pairs(LOCALES.mx) do t[k] = v end
    end
    OVER, OUT, ns.LANG2 = t, {}, code
    for _, v in pairs(t) do OUT[v] = true end
    -- (pluriels russes, retrouvés par le mot français ou par sa traduction : ns.N reçoit l'un ou l'autre)
    ns._PLUR = nil
    if code == "ru" and type(LOCALES.ru_n) == "table" then
      ns._PLUR = {}
      for k, v in pairs(LOCALES.ru_n) do ns._PLUR[k] = v; if t[k] then ns._PLUR[t[k]] = v end end
    end
    buildVocab(t)
  end
  function ns.SetLanguage(lang)
    langSet = true
    memo, memoN = {}, 0
    local other = ns.OTHER_LANGS[lang] and lang or nil
    if other then lang = "en" end
    if lang == "en" and LOCALE and type(LOCALE.phrases) == "table" then
      PHRASES, ns.LANG = LOCALE.phrases, "en"
      ns.QUEST_NAMES_EN = type(LOCALE.quests) == "table" and LOCALE.quests or nil
      buildIndex()
      LOCALE.phrases = nil
    elseif lang == "en" and PHRASES then
      ns.LANG = "en" -- déjà en anglais (choix d'utilisation fait à la connexion) : rien à refaire
    else
      PHRASES, ns.LANG, ns.QUEST_NAMES_EN, index = nil, "fr", nil, {}
      LOCALE = nil
    end
    WFO_LOCALE = nil
    if other and ns.LANG == "en" then
      if ns.LANG2 ~= other then setOver(other) end
    else
      setOver(nil)
    end
    WFO_LOCALES = nil
    if ns.BindingNames then pcall(ns.BindingNames) end -- (noms des touches, posés au chargement : ConfortRaccourcis.lua)
  end
  local CMD_FR_EN = { souhaits = "wishlist", sortie = "event", confort = "comfort", choix = "choose", bienvenue = "choose", avenir = "upcoming",
    donjons = "dungeons", donjon = "dungeon", metiers = "professions", ["métiers"] = "professions", recettes = "recipes",
    chercher = "find", vendre = "sell", verrou = "lock", sauver = "save", progression = "progress", harmo = "attune",
    sacs = "bags", erreurs = "errors", poids = "weights", profil = "spec", equiper = "equip",
    analyse = "scan", lien = "link", maitre = "trainer", ["maître"] = "trainer", infobulle = "tooltip", aide = "help",
    hv = "ah", guilde = "guild", verif = "check", ["vérif"] = "check", atelier = "studio", rangs = "ranks" }
  wordByte = function(b) return b and not sepLead(b) and (b >= 128 or (b >= 48 and b <= 57) or (b >= 65 and b <= 90) or (b >= 97 and b <= 122)) end
  -- Texte simple (sans codes) : à chaque début de mot, l'expression connue la plus longue est remplacée
  local mixed = false -- le texte en cours contient un morceau déjà traduit dans une autre langue du jeu
  local function plain(s)
    local out, i, n = {}, 1, #s
    while i <= n do
      local ws, we = s:find("[%w\128-\255]+", i)
      if not ws then out[#out + 1] = s:sub(i); break end
      if ws > i then out[#out + 1] = s:sub(i, ws - 1) end
      we = wordEnd(s, ws, we)
      local hit
      local w = s:sub(ws, we)
      for _, c in ipairs(not (mixed and (SHARED[w] or FOREIGN[w])) and index[w] or {}) do
        local k = c
        if s:sub(ws, ws + #k - 1) == k and not wordByte(s:byte(ws + #k)) then hit = c; break end
      end
      if hit then out[#out + 1] = PHRASES[hit]; i = ws + #hit
      else out[#out + 1] = s:sub(ws, we); i = we + 1 end
    end
    return table.concat(out)
  end
  -- Nom anglais d'un objet dans un lien affiché (le lien reste un vrai lien, seul le texte montré change)
  local function linkText(id, shown)
    local en = ns.ITEMS_NAME and ns.ITEMS_NAME[tonumber(id) or 0]
    return en and ("[" .. en .. "]") or shown
  end
  -- Texte assemblé (« Liste : Avant raid », « Tissu · Donjon », « Niveau 56 », « Jambes — vide ») dans une autre langue
  -- du jeu : il est découpé à ses séparateurs, et chaque morceau doit être un texte entier connu, un texte à nombres
  -- connu (« Niveau %d »), un morceau déjà traduit, ou un mot que le français → anglais ne touche pas (nom propre,
  -- nombre). Si un seul morceau manque, rien n'est rendu : le texte entier part en anglais, jamais dans un mélange.
  local SEPS = { "\n", " · ", " — ", " – ", " → ", " : ", " / ", ", " }
  local piece
  -- Texte entier connu, tel quel ou avec l'initiale en minuscule (début de ligne mis en majuscule)
  local function whole(core)
    local o = OVER[core]
    if o then return o end
    local f = core:sub(1, 1)
    if f:match("%u") then
      o = OVER[f:lower() .. core:sub(2)]
      local of = o and o:sub(1, 1)
      if of and of:match("%l") then return of:upper() .. o:sub(2) end
    end
  end
  local function known(core)
    local o = whole(core)
    if o then return o, true end
    if OUT[core] then return core, false end
    -- Texte à nombres : « Niveau 56 » → « Niveau %d »
    if core:find("%d") then
      local nums = {}
      -- (un nombre : « 56 », « 0.1 », « 1,5 » ; jamais des chiffres collés à une lettre, « 1er », « Zone12 »)
      local tpl = core:gsub("()(%d+[%.,]?%d*)()", function(a, d, e)
        local cut = ""
        if d:find("[%.,]$") then cut, d = d:sub(-1), d:sub(1, -2) end
        local before, after = core:sub(a - 1, a - 1), core:sub(e, e)
        if before:find("[%a\128-\255]") or after:find("[%a\128-\255]") then return nil end
        nums[#nums + 1] = d
        return "%d" .. cut end)
      o = #nums > 0 and OVER[tpl]
      if o and not o:find("¦", 1, true) and not o:find("%%[%-+#0]*%d*%.?%d*[sifgxc]") then
        local k = 0
        local r, c = o:gsub("%%d", function() k = k + 1; return nums[k] or "" end)
        if c == #nums then return r, true end
      end
    end
    -- « Niveau 56 », « compétence 150 », « objets de niveau 30-35 » : un texte connu, puis des nombres
    local head, num = core:match("^(.-) (%d[%d%.,%-/]*)$")
    o = head and head ~= "" and whole(head)
    if o and not o:find("%%") then return o .. " " .. num, true end
    -- « Prix lus le 31/12 um 14:05 » : un texte connu, puis une date déjà écrite dans sa langue (ns.Date)
    head, num = core:match("^(.-) ?(%d%d[/.]%d%d[/.%d]* %D+ %d%d?:%d%d)$")
    if not num then head, num = core:match("^(.-) ?(%d%d[/.]%d%d[/.%d]*)$") end
    if num and not num:find(" à ", 1, true) then
      if head == "" or head == "am" or head == "el" or head == "em" then return core, false end
      o = whole(head) or whole(head .. " ")
      if o and not o:find("%%") then return o:gsub(" $", "") .. " " .. num, true end
    end
    -- « 4 objets » : des nombres, puis un texte connu (pas en russe : le mot s'accorde avec le nombre)
    num, head = core:match("^(%d[%d%.,]*) (.+)$")
    o = head and ns.LANG2 ~= "ru" and whole(head)
    if o and not o:find("%%") then return num .. " " .. o, true end
    if not core:find("[%a\128-\255]") then return core, false end -- (nombre, signe)
    mixed = false
    if plain(core) == core then return core, false end -- (nom propre : le français → anglais n'y touche pas)
    if ns._asmMiss then ns._asmMiss[core] = (ns._asmMiss[core] or 0) + 1 end -- (essais : les morceaux qui manquent)
    return nil
  end
  piece = function(seg, depth)
    local lead, core, tail = seg:match("^(%s*)(.-)(%s*)$")
    if core == "" then return seg, false end
    local r, tr = known(core)
    if r then return lead .. r .. tail, tr end
    if depth > 4 then return nil end
    -- « texte (détail) »
    local head, inner = core:match("^(.-) %((.+)%)$")
    if head and head ~= "" and not inner:find("[()]") then
      local a, ta = piece(head, depth + 1)
      local b, tb = a and piece(inner, depth + 1)
      if b then return lead .. a .. " (" .. b .. ")" .. tail, ta or tb end
    end
    for _, sep in ipairs(SEPS) do
      local from = core:find(sep, 1, true)
      if from then
        local out, any, i, ok = {}, false, 1, true
        while true do
          local a, e = core:find(sep, i, true)
          local part = core:sub(i, (a or 0) - 1)
          local t, tt = piece(part, depth + 1)
          if not t then ok = false; break end
          out[#out + 1] = t; any = any or tt
          if not a then break end
          i = e + 1
        end
        if ok then return lead .. table.concat(out, sep == " : " and ": " or sep) .. tail, any end
      end
    end
    return nil
  end
  local function assemble(s)
    local out, any, i, n = {}, false, 1, #s
    local function text(t)
      if t == "" then return true end
      local r, tr = piece(t, 0)
      if not r then return false end
      out[#out + 1] = r; any = any or tr
      return true
    end
    while i <= n do
      local cs = s:find("|", i, true)
      if not cs then if not text(s:sub(i)) then return nil end break end
      if cs > i and not text(s:sub(i, cs - 1)) then return nil end
      local nx, ce = s:sub(cs + 1, cs + 1)
      if nx == "H" then ce = select(2, s:find("|h.-|h", cs + 2))
      elseif nx == "T" then ce = select(2, s:find("|t", cs + 2, true))
      elseif nx == "A" then ce = select(2, s:find("|a", cs + 2, true))
      elseif nx == "c" then ce = cs + 9
      elseif nx == "r" or nx == "n" then ce = cs + 1 end
      if not ce then return nil end
      out[#out + 1] = s:sub(cs, ce)
      i = ce + 1
    end
    return any and table.concat(out) or nil
  end
  local TWIN = { place = true, places = true, chat = true, gain = true, file = true, camp = true }
  local SIGN = { le = true, la = true, les = true, des = true, du = true, de = true, un = true, une = true, et = true, est = true, ton = true, ta = true, tes = true, ce = true, cette = true, au = true, aux = true, pour = true, dans = true, sur = true, avec = true, en = true, l = true, d = true }
  local function twins(s)
    local l, hit = s:lower():gsub("%%%a", ""), false
    for w in l:gmatch("%a+") do if TWIN[w] then hit = true break end end
    if not hit or l:find("[\195-\197][\128-\191]") then return false end
    for w in l:gmatch("%a+") do
      if SIGN[w] then return false end
      local p = not TWIN[w] and PHRASES[w]
      if p and p:lower() ~= w then return false end
    end
    return true
  end
  function ns.Tr(s)
    if not PHRASES or type(s) ~= "string" or s == "" then return s end
    if OVER then
      local o = OVER[s]
      if o then return o end
      if OUT[s] then return s end
    end
    local m = memo[s]
    if m then return m end
    if OVER then
      m = assemble(s)
      if m then
        if memoN > 4000 then memo, memoN = {}, 0 end
        memo[s], memoN = m, memoN + 1
        return m
      end
    end
    -- Le texte entier est une expression connue (« %d à %d », « (aucun) »…) : une expression qui ne commence pas par une
    -- lettre n'était jamais trouvée mot à mot, et « %d victoires » devenait « %d kills » (24/12/2026)
    m = PHRASES[s]
    if m then return m end
    -- (une date déjà écrite dans la langue du joueur, au milieu d'un texte resté français : « um », « a las », « às »
    -- faisaient passer toute la phrase pour traduite, et « par », « Guilde » restaient en français)
    local whole = s
    -- (« place », « chat », « gain », « file », « camp » s'écrivent pareil en anglais : dans une phrase sans aucun autre mot
    -- français, ils ne se traduisent pas, « this place » devenait « this space » ; 01/01/2027)
    local kept
    if twins(s) then s = s:gsub("%a+", function(w) if TWIN[w:lower()] then kept = kept or {}; kept[#kept + 1] = w return "\1" .. #kept .. "\1" end end) end
    if ns.LANG2 then s = ns._PlainDate(s) end
    local plainS = s
    mixed = false
    if FOREIGN then eachWord(s, function(w) if FOREIGN[w] then mixed = true end end) end
    local out, i, n = {}, 1, #s
    while i <= n do
      -- Codes protégés : liens (|H…|h…|h), textures (|T…|t), icônes (|A…|a), couleurs (|cff…, |r), retours (|n)
      local cs = s:find("|", i, true)
      if not cs then out[#out + 1] = plain(s:sub(i)); break end
      if cs > i then out[#out + 1] = plain(s:sub(i, cs - 1)) end
      local nx = s:sub(cs + 1, cs + 1)
      local ce, done
      if nx == "H" then
        local hs, he = s:find("|h.-|h", cs + 2)
        if hs then
          local payload, shown = s:sub(cs + 2, hs - 1), s:sub(hs + 2, he - 2)
          local id = payload:match("^item:(%d+)")
          out[#out + 1] = "|H" .. payload .. "|h" .. (id and linkText(id, shown) or shown) .. "|h"
          ce, done = he, true
        end
      elseif nx == "T" then ce = select(2, s:find("|t", cs + 2, true))
      elseif nx == "A" then ce = select(2, s:find("|a", cs + 2, true)) -- icône d'atlas (|A:nom:h:l|a)
      elseif nx == "c" then ce = cs + 9
      elseif nx == "r" or nx == "n" then ce = cs + 1 end
      ce = ce or cs
      if not done then out[#out + 1] = s:sub(cs, ce) end
      i = ce + 1
    end
    -- Commandes : /wfo souhaits → /wfo wishlist… (les deux sont acceptées)
    out = { (table.concat(out):gsub("/wfo (%S+)", function(c)
      local base, tail = c:match("^([%a\128-\255]+)(.*)$")
      local en = base and CMD_FR_EN[base]
      return "/wfo " .. (en and (en .. tail) or c)
    end):gsub("(/wfo spec) liste", "%1 list")) }
    -- Typographie anglaise : pas d'espace avant « : ; ! ? », guillemets droits, « n° » → « # »
    -- Dates « le 09/12 à 23:27 » : « on 09/12 at 23:27 » (jour/mois, comme partout dans l'addon)
    local r = table.concat(out):gsub("(%d%d/%d%d) à (%d%d?[:h]%d%d)", "%1 at %2"):gsub("%f[%w]le (%d%d[/.]%d%d)", "on %1"):gsub("(%S) ([:;!?])", "%1%2"):gsub("« ", "\""):gsub(" »", "\""):gsub("«", "\""):gsub("»", "\""):gsub("n° ?", "#")
    if ns.LANG2 and whole ~= plainS and table.concat(out) == plainS then r = ns._PlainDate(r, true) end -- (rien de traduit : la date garde sa langue)
    -- « il y a 5 min » : « 5 min ago » (un jour s'écrit « d »)
    r = r:gsub("%f[%w]ago (%d+) (%a+)", function(n, u) return n .. " " .. (u == "j" and "d" or u) .. " ago" end)
    r = r:gsub("(%d) %%", "%1%%") -- « 23 % » : « 23% »
    if kept then r = r:gsub("\1(%d+)\1", function(n) return kept[tonumber(n)] end) end
    if memoN > 4000 then memo, memoN = {}, 0 end
    memo[whole], memoN = r, memoN + 1
    return r
  end
  function ns._Over(fr) return OVER and OVER[fr] or nil end
  function ns._Assemble(t) return OVER and assemble(t) or nil end -- (essais)
  -- Textes affichés traduits : un FontString ou un bouton dont SetText passe par la traduction
  local wrapped = setmetatable({}, { __mode = "k" })
  function ns.TrFS(fs)
    if (PHRASES or not langSet) and fs and fs.SetText and not wrapped[fs] then
      local set, fmt = fs.SetText, fs.SetFormattedText
      wrapped[fs] = set
      fs.SetText = function(self, t, ...) return set(self, ns.Tr(t), ...) end
      if fmt then fs.SetFormattedText = function(self, f, ...) return set(self, ns.Tr(string.format(f, ...))) end end
    end
    return fs
  end
  -- Texte déjà à l'écran (lu par GetText) reposé tel quel : retraduit, il changerait (« chat » → « cat »)
  function ns.SetShownText(fs, t)
    local set = wrapped[fs]
    if set then set(fs, t) else fs:SetText(t) end
  end
  -- Lignes d'infobulle ajoutées par l'addon
  -- (29/12/2026, capture : un carré vide devant « Dans ta liste de souhaits ») La police des infobulles du jeu n'a ni
  -- étoile, ni coche, ni croix, ni flèche : un dessin du jeu ou un signe simple à la place. Nos pages ont leur police.
  local GLYPH = { ["★"] = "|TInterface\\Common\\FavoritesIcon:14:14:0:0:64:64:2:38:2:38|t",
    ["✓"] = "|A:UI-LFG-ReadyMark:14:14|a", ["✗"] = "|A:UI-LFG-DeclineMark:14:14|a",
    ["→"] = ">", ["←"] = "<", ["►"] = ">", ["●"] = "•" }
  function ns.TipGlyphs(t)
    if type(t) ~= "string" or not t:find("\226", 1, true) then return t end
    return (t:gsub("\226[\128-\191][\128-\191]", GLYPH))
  end
  local G = ns.TipGlyphs
  function ns.TrAdd(tt, t, ...) return tt:AddLine(G(ns.Tr(t)), ...) end
  function ns.TrAdd2(tt, a, b, ...) return tt:AddDoubleLine(G(ns.Tr(a)), G(ns.Tr(b)), ...) end
  function ns.TrTip(tt, t, ...) return tt:SetText(G(ns.Tr(t)), ...) end
end

-- Mot qui n'a pas la même traduction partout (« Armes » : la spé du guerrier, ou un type d'objet) : choisi sur place
-- (autre langue du jeu : le texte français entier s'il est traduit, sinon l'anglais)
function ns.FrEn(fr, en)
  if ns.LANG ~= "en" then return fr end
  if ns.LANG2 then
    local o = ns._Over(fr)
    if o then return o end
    if en:find("%m/%d", 1, true) then return (en:gsub("%%m/%%d", "%%d/%%m")) end -- (date américaine : jamais hors de l'anglais)
  end
  return en
end
-- Date affichée : jour/mois, mois/jour seulement en anglais ; « à » dans la langue du joueur. fmt : le format français.
ns._DateAt = { de = "um", es = "a las", pt = "às", ru = "в" }
local ON = { de = "am ", es = "el ", pt = "em ", ru = "" }
-- La même date écrite en anglais (« am 31.12. um 14:05 » : « on 31.12. at 14:05 »), pour une phrase qui reste en
-- anglais ; back : l'inverse
function ns._PlainDate(s, back)
  local at, on = ns._DateAt[ns.LANG2], ON[ns.LANG2]
  if not (at and s:find("%d%d[/.]%d%d")) then return s end
  if back then
    s = s:gsub("(%d%d[/.]%d%d[/.%d]*) at (%d%d?:%d%d)", "%1 " .. at .. " %2"):gsub("%f[%w]on (%d%d[/.]%d%d)", on .. "%1")
    return s
  end
  s = s:gsub("(%d%d[/.]%d%d[/.%d]*) " .. at .. " (%d%d?:%d%d)", "%1 at %2")
  if on ~= "" then s = s:gsub("%f[%w]" .. on .. "(%d%d[/.]%d%d)", "on %1") end
  return s
end
function ns.Date(fmt, t)
  if ns.LANG == "en" then
    local code = ns.LANG2
    if not code then fmt = fmt:gsub("%%d/%%m", "%%m/%%d")
    elseif code == "de" or code == "ru" then -- (31.12. um 14:05, 31.12 в 14:05)
      fmt = fmt:gsub("%%d/%%m/", "%%d.%%m."):gsub("%%d/%%m", code == "de" and "%%d.%%m." or "%%d.%%m")
    end
    fmt = fmt:gsub("^le ", code and ON[code] or "on ")
    fmt = fmt:gsub(" à ", " " .. (ns._DateAt[ns.LANG2 or ""] or "at") .. " ")
  end
  return date(fmt, t)
end
-- « 1 objet gris vendu », « 3 objets gris vendus » (zéro : singulier en français, pluriel en anglais)
-- (capture du 29/12/2026, ma fiche de guilde : « 5671 victoires honorables » à côté de « 20 490 » ailleurs ; à partir de
-- mille, un nombre entier s'écrit avec son séparateur de milliers)
function ns.N(n, one, many)
  local shown = n
  if type(n) == "number" and n >= 1000 and n == math.floor(n) and ns.BigNum then shown = ns.BigNum(n) end
  -- Russe : trois formes (1 предмет, 2 предмета, 5 предметов) ; le pluriel traduit s'écrit « peu¦beaucoup »
  if ns.LANG2 == "ru" and type(many) == "string" and type(n) == "number" then
    one = ns._Over(one) or one
    many = ns._PLUR and ns._PLUR[many] or many
    -- (trois formes quand le français n'en a qu'une, « boss » : le mot seul est déjà un pluriel)
    local f1, f2, f3 = many:match("^(.-)¦(.-)¦(.*)$")
    if f1 then one, many = f1, f2 .. "¦" .. f3 end
    local few, lots = many:match("^(.-)¦(.*)$")
    if few then
      local d, h = math.floor(n) % 10, math.floor(n) % 100
      if n ~= math.floor(n) then return shown .. " " .. few end
      if d == 1 and h ~= 11 then return shown .. " " .. one end
      if d >= 2 and d <= 4 and (h < 12 or h > 14) then return shown .. " " .. few end
      return shown .. " " .. lots
    end
  end
  return shown .. " " .. ((n > 1 or n == 0 and ns.LANG == "en") and many or one)
end
-- Heure d'une opération de la banque, connue à une heure près
function ns.AroundHour(t) return "vers " .. date("%H", t or 0) .. ns.FrEn(" h", ":00") end

-- Début de ligne en majuscule (« niveau connu : 2 / 4 » → « Niveau connu : 2 / 4 ») : les couleurs et les icônes
-- en tête sont sautées ; « iLvl » garde sa minuscule. Le reste de la ligne ne change pas.
function ns.CapFirst(s)
  if type(s) ~= "string" or s == "" then return s end
  local i, n = 1, #s
  while i <= n do
    local c = s:sub(i, i)
    if c == " " then i = i + 1
    elseif c == "|" then
      local nx = s:sub(i + 1, i + 1)
      if nx == "c" then i = i + 10
      elseif nx == "r" then i = i + 2
      elseif nx == "T" or nx == "A" then
        local _, e = s:find(nx == "T" and "|t" or "|a", i + 2, true)
        if not e then return s end
        i = e + 1
      else return s end
    else break end
  end
  if i > n then return s end
  local b = s:byte(i)
  if b >= 97 and b <= 122 then
    if s:find("^iLvl", i) then return s end
    return s:sub(1, i - 1) .. string.char(b - 32) .. s:sub(i + 1)
  end
  -- Minuscule accentuée (é, à, ç… : 0xC3 0xA0–0xBE) → majuscule (0xC3 0x80–0x9E)
  local b2 = s:byte(i + 1)
  if b == 195 and b2 and b2 >= 160 and b2 <= 190 and b2 ~= 183 then
    return s:sub(1, i - 1) .. string.char(195, b2 - 32) .. s:sub(i + 2)
  end
  return s
end

-- Deux façons de parler au joueur (demande du 11/12/2026 : l'addon ne remplit pas la discussion) :
--  · ns.Print  : dans la discussion, seulement pour répondre à une commande tapée (/wfo …) ;
--  · ns.Notice : un mot à l'écran, quelques secondes en haut au centre, pour tout le reste.
function ns.Print(msg, ...)
  -- Appel en méthode (ns:Print(texte)) : le texte est le deuxième argument
  if msg == ns then msg = ... end
  DEFAULT_CHAT_FRAME:AddMessage("|cff33ccff[FORGEVER]|r " .. ns.Tr(tostring(msg)))
end

local NOTE_W, NOTE_MAX, NOTE_Y = 560, 3, -118 -- largeur d'un mot, combien à la fois, hauteur du plus récent
local notes, noteDriver = {}, nil             -- affichés, du plus récent au plus ancien
local notePool = {}
local NOTE_READ, NOTE_WAIT = 2.5, 12          -- affiché moins longtemps : pas lu, il reviendra ; autant en attente au plus
local noteLate = {}                           -- mots chassés avant d'être lus, du plus ancien au plus récent
local notePut
-- Bas du mot le plus récent, compté depuis le haut de l'écran. La fenêtre de FORGEVER est ouverte à cet endroit : la pile
-- passe juste au-dessus d'elle, sinon juste en dessous (capture du 02/01/2027 : un avertissement cachait son menu)
local function noteBase()
  local base, total = NOTE_Y - notes[1].h, -4
  for _, f in ipairs(notes) do total = total + f.h + 4 end
  local w = _G.WFOHubFrame
  if not (w and w:IsShown()) then return base end
  local H, W, k = UIParent:GetHeight(), UIParent:GetWidth(), UIParent:GetEffectiveScale()
  local top, bottom, left, right, s = w:GetTop(), w:GetBottom(), w:GetLeft(), w:GetRight(), w:GetEffectiveScale()
  for _, v in ipairs({ H or false, W or false, k or false, top or false, bottom or false, left or false, right or false, s or false }) do if not ns.isNum(v) then return base end end
  if k <= 0 then return base end
  s = s / k; top, bottom, left, right = top * s, bottom * s, left * s, right * s
  local half = NOTE_W / 2 + 15
  if right < W / 2 - half or left > W / 2 + half or H + base > top or H + base + total < bottom then return base end -- (elle est ailleurs)
  if top + 6 + total <= H then return top + 6 - H end
  if bottom - 6 - total >= 0 then return bottom - 6 - total - H end
  return base
end
local function noteStep()
  local now = GetTime()
  for i = #notes, 1, -1 do
    local f = notes[i]
    if now >= f.till then f:Hide(); notePool[#notePool + 1] = table.remove(notes, i) end
  end
  local y = notes[1] and noteBase()
  for _, f in ipairs(notes) do
    f:SetAlpha(math.max(0, math.min(1, (now - f.born) / 0.2, (f.till - now) / 0.6)))
    f:ClearAllPoints(); f:SetPoint("BOTTOM", UIParent, "TOP", 0, y)
    y = y + f.h + 4 -- (les plus anciens montent)
  end
  if #noteLate > 0 and #notes < NOTE_MAX then notePut(table.remove(noteLate, 1), true) return end
  if #notes == 0 and noteDriver then noteDriver:Hide() end
end
local function newNote()
  local f = table.remove(notePool)
  if f then return f end
  -- (l'allure des infobulles du jeu, comme les autres petites fenêtres posées sur le jeu)
  f = CreateFrame("Frame", nil, UIParent, "TooltipBackdropTemplate")
  if ns.Theme and ns.Theme.panel then ns.Theme.panel(f) end -- (style Battle.net)
  f:SetFrameStrata("FULLSCREEN_DIALOG"); f:EnableMouse(false)
  f.text = ns.GameText and ns.GameText(f, nil, 13) or f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  f.text:SetPoint("CENTER"); f.text:SetWidth(NOTE_W); f.text:SetJustifyH("CENTER"); f.text:SetWordWrap(true)
  return f
end
notePut = function(text, late)
  local now, f = GetTime(), nil
  -- Le même mot encore affiché : il reste plus longtemps, il ne s'écrit pas deux fois
  for i, o in ipairs(notes) do if o.said == text then f = table.remove(notes, i) break end end
  if not f then
    f = newNote()
    f.said, f.born = text, now
    if ns.SetShownText then ns.SetShownText(f.text, text) else f.text:SetText(text) end -- (déjà traduit)
    local w, h = f.text:GetStringWidth(), f.text:GetStringHeight()
    f.h = math.max(30, (ns.isNum(h) and h or 14) + 18)
    f:SetSize(math.min(NOTE_W, ns.isNum(w) and w or NOTE_W) + 30, f.h)
  end
  f.till = now + math.max(4, math.min(10, 2.5 + #text * 0.04))
  table.insert(notes, late and #notes + 1 or 1, f) -- (un mot revenu d'attente se met derrière les récents)
  while #notes > NOTE_MAX do
    local o = table.remove(notes)
    o:Hide(); notePool[#notePool + 1] = o
    if now - o.born < NOTE_READ and #noteLate < NOTE_WAIT then noteLate[#noteLate + 1] = o.said end
  end
  f:Show()
  if not noteDriver then noteDriver = CreateFrame("Frame"); noteDriver:SetScript("OnUpdate", noteStep) end
  noteDriver:Show(); noteStep()
end
ns._Notes = notes -- (tests)
-- Messages qui arrivaient tout seuls (20/12/2026 : « les alertes écran, il en faut le moins possible car cela est assez
-- ennuyant ») : plus montrés. Seuls restent à l'écran les messages qui répondent à un clic ou à une touche, et les
-- alertes dont le joueur a lui-même allumé l'option (air, recharges, conseil aux jets, amélioration ramassée, maître de
-- classe, honneur au plafond, quête de la semaine, maîtres de vol, récompense de quête, messages de spé). Le dernier est
-- gardé (tests).
-- Chacun a son option « Un mot à l'écran », coupée d'office, sous l'aide qu'il accompagne (Confort.lua, ns.ConfortSay).
function ns.NoticeAuto(key, msg)
  ns._lastAutoNotice = msg
  if ns.ConfortOn and ns:ConfortOn(key) then ns.Notice(msg) end
end
-- (whole : phrase déjà dans la langue du joueur, avec un nom propre dedans — jamais retraduite, sinon un joueur nommé
-- « Force » devenait « Strength » en anglais)
function ns.Notice(msg, whole, ...)
  if msg == ns then msg, whole = whole, ... end
  local text = whole == true and tostring(msg) or ns.Tr(tostring(msg))
  for i, t in ipairs(noteLate) do if t == text then table.remove(noteLate, i) break end end -- (dit à nouveau : il passe devant)
  notePut(text)
end

-- Question à l'écran : notre propre fenêtre, jamais celles du jeu (StaticPopup). Montrées par un addon, les fenêtres
-- du jeu gardent sa trace : « Annuler » de la déconnexion, puis d'autres actions du jeu, étaient ensuite bloqués
-- (rapports de la guilde : CancelLogout(), UNKNOWN()). o = { text, accept = "Oui", cancel = "Non", alt = nil,
-- edit = texte de départ (case à remplir), max = longueur, onAccept(texte), onAlt(), onCancel() }.
do
  local dlg, cur -- (question en cours : gardée ici, pas sur le cadre)
  local function build()
    local f = CreateFrame("Frame", "FORGEVERQuestion", UIParent, "TooltipBackdropTemplate")
    if ns.Theme and ns.Theme.panel then ns.Theme.panel(f) end -- (style Battle.net)
    f:SetFrameStrata("FULLSCREEN_DIALOG"); f:SetToplevel(true); f:EnableMouse(true); f:SetClampedToScreen(true)
    f:SetPoint("TOP", UIParent, "TOP", 0, -160); f:Hide()
    f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.text:SetPoint("TOP", 0, -18); f.text:SetWidth(330); f.text:SetJustifyH("CENTER"); f.text:SetWordWrap(true)
    f.edit = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    f.edit:SetSize(260, 22); f.edit:SetAutoFocus(true); f.edit:Hide()
    local function button(key)
      local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
      b:SetSize(110, 22)
      if ns.Theme and ns.Theme.button then ns.Theme.button(b, key == "accept") end
      b:SetScript("OnClick", function() f:Close(key) end)
      return b
    end
    f.ok, f.alt, f.no = button("accept"), button("alt"), button("cancel")
    f.edit:SetScript("OnEnterPressed", function() f:Close("accept") end)
    f.edit:SetScript("OnEscapePressed", function() f:Close("cancel") end)
    function f:Close(how)
      local o, t = cur, self.edit:IsShown() and self.edit:GetText() or nil
      cur = nil; self:Hide()
      if not o then return end
      local fn = how == "accept" and o.onAccept or how == "alt" and o.onAlt or o.onCancel
      if fn then local ok, err = pcall(fn, t and strtrim(t) or nil); if not ok and ns.LogError then pcall(ns.LogError, ns, err) end end
    end
    f:SetScript("OnHide", function(self) if cur then self:Close("cancel") end end)
    tinsert(UISpecialFrames, "FORGEVERQuestion") -- (Échap : comme « Non »)
    return f
  end
  function ns.Ask(o)
    dlg = dlg or build()
    if cur then local old = cur; cur = nil; if old.onCancel then pcall(old.onCancel) end end
    local tr = ns.Tr or function(x) return x end
    dlg.text:SetText(tr(o.text or ""))
    local y = -24 - (dlg.text:GetStringHeight() or 14)
    if o.edit ~= nil then
      dlg.edit:ClearAllPoints(); dlg.edit:SetPoint("TOP", 0, y - 4); dlg.edit:SetMaxLetters(o.max or 255)
      dlg.edit:SetText(tostring(o.edit)); dlg.edit:Show(); dlg.edit:HighlightText(); y = y - 34
    else dlg.edit:Hide() end
    local list = { dlg.ok }
    dlg.ok:SetText(tr(o.accept or YES or "Oui"))
    if o.alt then dlg.alt:SetText(tr(o.alt)); dlg.alt:Show(); list[#list + 1] = dlg.alt else dlg.alt:Hide() end
    dlg.no:SetText(tr(o.cancel or NO or "Non")); list[#list + 1] = dlg.no
    local w = #list * 116 - 6
    for i, b in ipairs(list) do b:ClearAllPoints(); b:SetPoint("TOPLEFT", dlg, "TOP", -w / 2 + (i - 1) * 116, y - 8) end
    dlg:SetSize(math.max(360, w + 30), -y + 44)
    cur = o
    dlg:Show()
  end
  function ns.AskClose() if dlg and cur then dlg:Close("cancel") end end
end
-- Les fenêtres de question du jeu (invitation, duel, résurrection, invocation…) ne sont jamais fermées par l'addon.
-- Fermées depuis notre code, elles laissaient notre trace dans la liste des fenêtres ouvertes du jeu
-- (Blizzard_StaticPopup/StaticPopup.lua, StaticPopup_CollapseTable) : la question suivante (« Détruire l'objet ? »…)
-- pouvait alors être bloquée au nom de FORGEVER. Le jeu les ferme lui-même après nos réponses (duel refusé : fin du duel ;
-- résurrection acceptée : de retour en vie), sinon elles partent d'un clic, avec Échap ou au bout d'une minute.
-- (garde : tools/test/test_taint_guard.lua)

-- Version de l'addon (fichier .toc), « ? » si le jeu ne la donne pas
function ns.WFOVersion()
  local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  local ok, v = pcall(get or function() end, ADDON, "Version")
  return ok and type(v) == "string" and v or "?"
end

-- Erreurs de l'addon : notées (pour la correction) et retenues, pour ne jamais déclencher l'avertissement
-- « Vos add-ons subissent un grand nombre d'erreurs » du jeu. Les erreurs des autres addons passent normalement.
do
  local prev = geterrorhandler and geterrorhandler()
  -- Nos fichiers : ce dossier (FORGEVER ; WowForeverOptimizer jusqu'à 3.9.4) et les anciens dossiers d'avant 3.9.4
  -- (WowForeverOptimizer_Perso, _Guilde…)
  local OURS = { "FORGEVER[_%a]*[/\\]", "WowForeverOptimizer[_%a]*[/\\]" }
  local function hasOurs(s)
    for _, p in ipairs(OURS) do if s:find(p) then return true end end
    return false
  end
  -- Ligne du gestionnaire d'erreurs lui-même dans une pile (« <FORGEVER/Core.lua:340> ») : notée à son premier appel.
  -- Les rapports de la guilde l'ont montré : avec elle, chaque pile contenait FORGEVER, et les erreurs de tous les
  -- addons (CraftersJournal, RXPGuides, Auctionator…) partaient au développeur comme les nôtres, situées « Core.lua ».
  local handlerMark
  local function withoutHandler(st)
    if type(st) ~= "string" then return nil end
    if not handlerMark then return st end
    local out = {}
    for line in st:gmatch("[^\n]+") do if not line:find(handlerMark, 1, true) then out[#out + 1] = line end end
    return table.concat(out, "\n")
  end
  -- Première ligne de code Lua de la pile (pas « [C] », pas le gestionnaire) : là où l'erreur s'est produite
  local function firstFrame(st)
    for line in (withoutHandler(st) or ""):gmatch("[^\n]+") do
      if not line:find("^%s*%[C%]") and not line:find("^%s*%[string") and line:find("%.lua") then return line end
    end
  end
  -- « Fichier.lua:12 » de notre code dans une pile d'appels (rapport au développeur)
  function ns.OurFileLine(stack)
    if type(stack) ~= "string" then return "" end
    stack = withoutHandler(stack)
    return stack:match("(FORGEVER[^%]\n]*%.lua%]?:%d+)") or stack:match("(WowForeverOptimizer[^%]\n]*%.lua%]?:%d+)") or ""
  end
  -- Dossier d'addon cité en tête d'un message d'erreur (« CraftersJournal/ProfessionUI.lua:3868: … »), sinon nil
  local function msgAddon(msg)
    local a = msg:match("AddOns[/\\]([^/\\]+)[/\\]") or msg:match("^%.*([%w_%-]+)[/\\][^:\n]-%.lua:%d+:")
    return a
  end
  -- st : pile d'appels lue par le gestionnaire (il en est retiré : avec lui, elle citerait toujours ce fichier-ci)
  local function ours(msg, st)
    if type(msg) ~= "string" then return false end
    if hasOurs(msg) then return true end
    -- « tainted by 'X' » : erreur dans le code du jeu, causée par l'addon X
    local by = msg:match("tainted by '([^']+)'")
    if by then return by == ADDON or by:find("^FORGEVER_") ~= nil or by:find("^WowForeverOptimizer") ~= nil end
    -- Erreur située dans le fichier d'un autre addon : pas la nôtre, même si FORGEVER est plus bas dans la pile
    local a = msgAddon(msg)
    if a and not a:find("^Blizzard_") then return false end
    -- Sinon : là où l'erreur s'est produite (première ligne de code de la pile)
    local f = firstFrame(st)
    return f ~= nil and hasOurs(f)
  end
  ns._ErrorIsOurs = ours -- (essais)
  function ns:LogError(msg, st)
    -- Chemin court : « Guide.lua:12 »
    msg = tostring(msg or "?"):gsub("^.-Interface[/\\]AddOns[/\\]", ""):gsub("^FORGEVER[/\\]", ""):gsub("^WowForeverOptimizer[/\\]", "")
    ns._errBuffer = ns._errBuffer or {}
    local log = (ns.db and ns.db.errLog) or ns._errBuffer
    if ns.db and not ns.db.errLog then ns.db.errLog = ns._errBuffer; log = ns.db.errLog end
    local e = log[msg] or { n = 0 }
    e.n, e.t = e.n + 1, time and time() or 0
    -- Pile relevée à la première fois, puis à la première fois de chaque version (les lignes changent)
    local v = ns.WFOVersion()
    if e.n == 1 or e.v ~= v then
      e.v = v
      -- st : donnée par le gestionnaire ; appel direct (Guide.lua, Hub.lua) : lue ici
      if st == nil then local ok, s = pcall(debugstack, 3, 8, 0); st = ok and s or nil end
      e.stack = type(st) == "string" and st:gsub("Interface[/\\]AddOns[/\\]", ""):sub(1, 600) or nil
    end
    log[msg] = e
    -- Première fois dans cette session : rapport au développeur par le canal caché de la guilde (voir GuildErrors.lua)
    if not e._sentSession and C_Timer then
      e._sentSession = true
      local where = ns.OurFileLine(e.stack)
      C_Timer.After(5, function() if ns.ReportError then pcall(ns.ReportError, ns, "E", msg, msg, where) end end)
    end
  end
  if seterrorhandler and prev then
    seterrorhandler(function(msg, ...)
      if not handlerMark then
        local okH, me = pcall(debugstack, 2, 1, 0) -- (1 = pcall, 2 = cette fonction)
        handlerMark = okH and type(me) == "string" and me:match("in function (<[^>]+>)") or nil
      end
      -- Niveaux : 1 = pcall, 2 = cette fonction, 3 = là où l'erreur s'est produite (à lire ici, pas dans une autre fonction)
      local okS, st = pcall(debugstack, 3, 8, 0)
      st = okS and withoutHandler(st) or nil
      if ours(msg, st) then
        local ok = pcall(ns.LogError, ns, msg, st)
        if ok then return end
      end
      -- Erreur d'un autre addon, laissée au jeu : seulement comptée (nom de l'addon, nombre, dernier message), pour
      -- savoir d'où viennent les erreurs du jeu (19/12/2026 : « souvent des erreurs d'addons en champ de bataille »)
      pcall(function()
        local f = firstFrame(st)
        local who = (type(msg) == "string" and (msg:match("tainted by '([^']+)'") or msgAddon(msg))) or (f and msgAddon(f)) or "?"
        if ns.db then
          ns.db.otherErrors = type(ns.db.otherErrors) == "table" and ns.db.otherErrors or {}
          local o = ns.db.otherErrors[who] or { n = 0 }
          o.n, o.t, o.last = o.n + 1, time and time() or 0, tostring(msg):sub(1, 200)
          ns.db.otherErrors[who] = o
        end
      end)
      return prev(msg, ...)
    end)
  end
end

-- Valeurs « secrètes » (restrictions Midnight) : on ne les lit jamais.
local issecret = issecretvalue
local function isNum(v)
  if issecret and issecret(v) then return false end
  return type(v) == "number"
end
ns.isNum = isNum

-- GUID d'une unité sans jamais lire une valeur secrète (unités des infobulles et des barres de nom en combat)
function ns.SafeGUID(unit)
  if unit == nil or (issecret and issecret(unit)) or not UnitGUID then return nil end
  local ok, g = pcall(UnitGUID, unit)
  if not ok or (issecret and issecret(g)) or type(g) ~= "string" then return nil end
  return g
end

-- Unité d'une barre de nom (« nameplate3 »). Sur Forever le jeu la range dans « unitToken » (Blizzard_NamePlateBase.lua) ;
-- « namePlateUnitToken », le nom d'avant, n'y existe pas (23/12/2026 : l'aperçu des drains perdait la barre de la cible)
function ns.PlateUnit(p)
  if type(p) ~= "table" then return nil end
  for _, u in ipairs({ p.unitToken or false, p.namePlateUnitToken or false, type(p.UnitFrame) == "table" and p.UnitFrame.unit or false }) do
    if not (issecret and issecret(u)) and type(u) == "string" then return u end
  end
  return nil
end

-- Couleur d'une classe, en « rrggbb », pour un texte
function ns.ClassHex(class)
  if class == "SHAMAN" then return "3399ff" end -- (son bleu se lit mal sur un fond sombre)
  local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class or ""]
  local function n(v) return math.floor(v * 255 + 0.5) end
  return c and string.format("%02x%02x%02x", n(c.r), n(c.g), n(c.b)) or "ffffff"
end

-- Cette unité, c'est moi ? (UnitIsUnit peut rendre une valeur secrète en instance : jamais lue)
function ns.IsMe(unit)
  local g = ns.SafeGUID(unit)
  return g ~= nil and g == ns.SafeGUID("player")
end

local function isStr(v)
  if issecret and issecret(v) then return false end
  return type(v) == "string"
end
ns.isStr = isStr

-- Le jeu ferme certaines de ses fonctions aux addons (« HasRestrictions » dans sa documentation : message du jour de la
-- guilde, discussion, carte, achats à l'hôtel des ventes…) pendant un combat, un boss, un donjon chronométré, un match
-- JcJ, sur certaines cartes ou quand la discussion est verrouillée. Les appeler alors affiche « action bloquée » au
-- joueur, même dans un pcall (rapport d'un membre du 13/12/2026, message du jour). Vrai si l'une de ces fermetures est
-- en cours : la fonction n'est alors pas appelée. Contrôlé par tools/forever_api/check_api.py (restricted.txt).
local RESTRICTION_TYPES = { 0, 1, 2, 3, 4, 5 } -- (Enum.AddOnRestrictionType : combat, boss, donjon chronométré, JcJ, carte, discussion)
function ns.Restricted()
  if InCombatLockdown and InCombatLockdown() then return true end
  local ra = C_RestrictedActions
  if ra and ra.IsAddOnRestrictionActive then
    local types = type(Enum) == "table" and type(Enum.AddOnRestrictionType) == "table" and Enum.AddOnRestrictionType or RESTRICTION_TYPES
    for _, t in pairs(types) do
      local ok, on = pcall(ra.IsAddOnRestrictionActive, t)
      if ok and on == true then return true end
    end
  end
  local lock = C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
  if lock then
    local ok, on = pcall(lock)
    if ok and on == true then return true end
  end
  return false
end

-- Discussion du jeu. Forever : ChatFrameUtil ; les anciens noms (ChatEdit_InsertLink, ChatFrame_OpenChat…) n'y
-- existent que si le jeu charge ses fonctions de secours (CVar loadDeprecationFallbacks), gardés en second choix.
local function chatFn(name, old)
  local f = type(ChatFrameUtil) == "table" and ChatFrameUtil[name] or _G[old]
  return type(f) == "function" and f or nil
end
-- Lien ajouté au message en cours d'écriture (zone du jeu, ou chat de guilde de l'accueil) ; faux si tu n'écris pas
function ns.InsertLink(link)
  if not link then return false end
  if ns.GuildChatLink and ns.GuildChatLink(link) then return true end
  local f = chatFn("InsertLink", "ChatEdit_InsertLink")
  return f ~= nil and f(link) and true or false
end
function ns.OpenChat(text)
  local f = chatFn("OpenChat", "ChatFrame_OpenChat")
  if f then f(text) end
  return f ~= nil
end
-- Objet dans la discussion (Maj + clic) : son vrai lien. Un objet que le jeu n'a pas encore chargé (objets à venir,
-- nouveau raid) est demandé au jeu : son lien s'il arrive dans la seconde, sinon son nom en clair « [Nom] ». Jamais de
-- faux lien coloré : le jeu refuse d'envoyer un message qui en contient un.
local function realItemLink(v) return isStr(v) and v:find("|Hitem:", 1, true) and v or nil end
local function itemLinkNow(id)
  local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if not (GetInfo and id) then return nil end
  local ok, _, l = pcall(GetInfo, id)
  return ok and realItemLink(l) or nil
end
local function shareText(text) if not ns.InsertLink(text) then ns.OpenChat(text) end end
function ns.ShareItem(id, link)
  local l = realItemLink(link) or itemLinkNow(tonumber(id))
  if l then shareText(l) return true end
  id = tonumber(id) or (isStr(link) and tonumber(link:match("item:(%d+)")))
  if not id then return false end
  if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
  local tries = 0
  local function try()
    tries = tries + 1
    local now = itemLinkNow(id)
    if now then shareText(now) return end
    if tries < 5 and C_Timer then C_Timer.After(0.2, try) return end
    local name = ns.KeptItemName(id)
    if isStr(name) then shareText("[" .. name .. "]") end
  end
  if C_Timer then C_Timer.After(0.2, try) else tries = 5; try() end
  return true
end
function ns.ActiveChat()
  local f = chatFn("GetActiveWindow", "ChatEdit_GetActiveWindow")
  return f and f() or nil
end
-- Chuchotement prêt à envoyer (Entrée) : rien ne part sans toi
function ns.WhisperReady(who, text)
  local f = chatFn("SendTell", "ChatFrame_SendTell")
  if not f then return ns.OpenChat("/w " .. who .. " " .. text) end
  f(who)
  local eb = ns.ActiveChat()
  if eb and eb.Insert then pcall(eb.Insert, eb, text) end
  return true
end

-- Lignes de la fenêtre Compétences du personnage : { name, header, expanded, rank, max } dans l'ordre du jeu.
-- Forever : C_SkillInfo (documentée ; sa fenêtre Compétences s'en sert, Camelot/SkillsFrame.lua) ;
-- l'ancienne fonction globale GetSkillLineInfo en secours.
function ns.SkillLines()
  local out = {}
  local SI = C_SkillInfo
  if SI and SI.GetNumSkillLines and SI.GetSkillLineInfo then
    local okN, n = pcall(SI.GetNumSkillLines)
    for i = 1, (okN and isNum(n)) and n or 0 do
      local ok, s = pcall(SI.GetSkillLineInfo, i)
      if ok and type(s) == "table" and isStr(s.name) then
        out[#out + 1] = { name = s.name, header = s.isHeader and true or false, expanded = not s.isCollapsed,
          rank = isNum(s.rank) and s.rank or 0, max = isNum(s.maxRank) and s.maxRank or 0 }
      end
    end
  elseif GetNumSkillLines and GetSkillLineInfo then
    local okN, n = pcall(GetNumSkillLines)
    for i = 1, (okN and isNum(n)) and n or 0 do
      local ok, name, header, expanded, rank, _, _, max = pcall(GetSkillLineInfo, i)
      if ok and isStr(name) then
        out[#out + 1] = { name = name, header = header and true or false, expanded = expanded and true or false,
          rank = isNum(rank) and rank or 0, max = isNum(max) and max or 0 }
      end
    end
  end
  return out
end

-- Recettes de la fenêtre de métier ouverte (identifiants). C_TradeSkillUI.GetAllRecipeIDs n'est pas documentée
-- pour Forever ; la fenêtre des métiers de Blizzard y lit GetFilteredRecipeIDs (Blizzard_Professions.lua),
-- qui suit les filtres de la fenêtre : servie en secours.
function ns.RecipeIDs()
  local T = C_TradeSkillUI
  if not T then return {} end
  for _, fn in ipairs({ T.GetAllRecipeIDs or false, T.GetFilteredRecipeIDs or false }) do
    if fn then
      local ok, ids = pcall(fn)
      if ok and type(ids) == "table" and #ids > 0 then return ids end
    end
  end
  return {}
end

-- Texte pour la recherche : minuscules et sans accents (string.lower de Lua 5.1 ne touche pas aux lettres
-- accentuées UTF-8 : « Équiper » ne passait pas en « équiper »)
local FOLD = {}
for plain, chars in pairs({ a = "àáâãäåÀÁÂÃÄÅ", c = "çÇ", e = "èéêëÈÉÊË", i = "ìíîïÌÍÎÏ", n = "ñÑ", o = "òóôõöøÒÓÔÕÖØ",
  u = "ùúûüÙÚÛÜ", y = "ýÿÝ", oe = "œŒ", ae = "æÆ", ss = "ß" }) do
  for ch in chars:gmatch("[\192-\223][\128-\191]") do FOLD[ch] = plain end
end
-- Nombres à virgule dans un texte déjà composé (« +1.6 % Toucher » → « +1,6 % »), sauf en anglais ; une version (3.15.1)
-- reste comme elle est
function ns.Dec(s)
  if not isStr(s) or ns.LANG == "en" or s:find("%d%.%d+%.%d") then return s end
  return (s:gsub("(%d)%.(%d)", "%1,%2"))
end
-- Bannière du PvP : celle de ton camp (le lion de l'Alliance se voyait chez la Horde, captures du 01/01/2027)
ns.PVP_ICON = UnitFactionGroup and UnitFactionGroup("player") == "Alliance" and "INV_BannerPVP_02" or "INV_BannerPVP_01"
function ns.Fold(s)
  if not isStr(s) then return "" end
  return (s:lower():gsub("[\192-\223][\128-\191]", FOLD))
end

---------------------------------------------------------------------------
-- Caches
-- Tout ce qui ne change qu'avec l'équipement, la spé, les poids ou le niveau est calculé une fois.
-- « gen » augmente à chaque invalidation, « valGen » seulement quand la valeur des objets peut changer (pas pour un
-- objet qui entre dans un sac) : les caches dépendants se vident tout seuls.
---------------------------------------------------------------------------
-- Taille des caches : de quoi garder tous les objets du jeu, plus ceux des sacs et des infobulles. Une limite plus
-- petite que la base (3 493 objets portables depuis les raids du 9 décembre) vidait le cache au milieu de chaque
-- passage, et tout était recalculé d'un coup (à-coup de 40 ms à la connexion)
local CACHE_MAX = 3000
local function cacheMax() return math.max(CACHE_MAX, (ns.ITEMS_COUNT or 0) + 1000) end
local itemInfo = {}   -- lien -> { id, loc, ench }   (ne change jamais pour un lien donné)
local itemStats = {}  -- lien -> table de stats     (idem)
local itemCount = 0
local dbInfo = {}     -- « wfo:ID » -> fiche (borné par la taille de la base : hors du cache limité)
ns.gen = 1
ns.valGen = 1
ns._measure = "" -- « + » pendant la mesure commune (Items.lua, _CommonMeasure) : ses scores sont gardés à part
local cmpCache, cmpGen, cmpCount = {}, 0, 0 -- comparaisons à l'équipement porté (infobulles, sacs)
local scoreCache, scoreGen = {}, 0  -- scores d'objets
local scoreCount = 0

-- Ce qu'une page a dressé pour s'afficher (bêtes, recettes) est rendu à la mémoire quand la fenêtre est fermée depuis une
-- minute, hors combat (02/01/2027) ; redressé tel quel au besoin.
local hubRest, hiddenAt, resting = {}, 0, false
function ns.OnHubRest(fn) hubRest[#hubRest + 1] = fn end
function ns._HubHidden()
  hiddenAt = GetTime()
  if resting or not (C_Timer and C_Timer.After) then return end
  resting = true
  local function look()
    if WFOHubFrame and WFOHubFrame:IsShown() then resting = false return end -- (rouverte : on attend la prochaine fermeture)
    local left = hiddenAt + 60 - GetTime()
    if left > 0.5 then C_Timer.After(left, look) return end
    if InCombatLockdown and InCombatLockdown() then C_Timer.After(30, look) return end
    resting = false
    for _, fn in ipairs(hubRest) do pcall(fn) end
  end
  C_Timer.After(60, look)
end

-- Un objet qu'on ne fait que noter au passage (les milliers de « … de l'aigle » de l'hôtel des ventes) : sa fiche et ses
-- caractéristiques servent le temps de la note, rien n'en est gardé (02/01/2027 : 8 Mo retenus pour une seule page)
-- Rend l'objet noté avant, à remettre ensuite : ces notes peuvent s'emboîter
local pass, passInfo, passStats
function ns._Passing(link)
  local before = pass
  pass, passInfo, passStats = link, nil, nil
  return before
end
local function remember(link, info, stats)
  if link == pass then passInfo, passStats = info or passInfo, stats or passStats return end
  if itemCount > cacheMax() then wipe(itemInfo); wipe(itemStats); itemCount = 0 end
  -- un lien déjà connu (fiche puis stats) ne compte qu'une fois
  if not itemInfo[link] and not itemStats[link] then itemCount = itemCount + 1 end
  if info then itemInfo[link] = info end
  if stats then itemStats[link] = stats end
end

-- Un objet est désigné par son lien (|Hitem:…|h) ou, pour la base intégrée, par « wfo:ID » (voir Items.lua).
local function info(link)
  local i = itemInfo[link] or dbInfo[link] or link == pass and passInfo
  if i then return i end
  if not isStr(link) then return nil end
  local dbid = tonumber(link:match("^wfo:(%d+)$") or "")
  if dbid then
    local d = ns.DBItem and ns.DBItem(dbid)
    -- La fiche de la base sert elle-même de réponse (pas de copie gardée en plus) : ne jamais écrire dedans
    if d then d.db = d; i = d else i = { id = dbid } end
    dbInfo[link] = i
    return i
  else
    local ok, itemID, _, _, equipLoc, _, _, subID = pcall(GetItemInfoInstantF, link)
    i = {
      id = ok and isNum(itemID) and itemID or nil,
      -- (le client moderne rend « INVTYPE_NON_EQUIP_IGNORE », et non une chaîne vide, pour un objet non équipable)
      loc = ok and isStr(equipLoc) and equipLoc ~= "" and equipLoc ~= "INVTYPE_NON_EQUIP_IGNORE" and equipLoc or nil,
      sub = ok and isNum(subID) and subID or nil, -- sous-classe (19 = baguette)
      ench = tonumber(link:match("item:%d+:(%d*)") or "") or 0,
    }
    -- Suffixe aléatoire (« … du singe ») : stats propres à cet exemplaire, à lire sur le client
    local suffix = tonumber(link:match("item:%d+:%-?%d*:%-?%d*:%-?%d*:%-?%d*:%-?%d*:(%-?%d*)") or "") or 0
    -- Dans Forever la variante est une liste de bonus du lien (Variantes.lua) : connue, ses caractéristiques s'ajoutent à
    -- celles de la base ; inconnue sur un objet à variantes, tout se lit sur le client
    local plain = suffix == 0
    if plain and i.id and ns.VariantOfLink then
      local okV, list, bonus = pcall(ns.VariantOfLink, link, i.id)
      if okV and list then i.var = list
      elseif okV and bonus and ns.VARIANT_ITEMS and ns.VARIANT_ITEMS[i.id] then plain = false end
    end
    if i.id and plain and ns.DBItem then i.db = ns.DBItem(i.id) end
    if i.db then i.loc = i.loc or i.db.loc; i.ilvl = i.db.ilvl; i.sub = i.sub or i.db.sub end
  end
  remember(link, i)
  return i
end
ns.ItemInfo = info

function ns.GetEquipLoc(link) local i = info(link); return i and i.loc end
function ns.GetItemID(link) local i = info(link); return i and i.id end
function ns.GetEnchantID(link) local i = info(link); return i and i.ench or 0 end

-- Niveau d'objet (ilvl réel si le client le fournit)
function ns.GetItemLevel(link)
  if not isStr(link) then return nil end
  local i = info(link)
  if i and i.ilvl then return i.ilvl end
  local lvl
  if GetDetailedILvlF then
    local ok, v = pcall(GetDetailedILvlF, link)
    if ok and isNum(v) and v > 0 then lvl = v end
  end
  if not lvl and GetItemInfoF then
    local ok, _, _, _, v = pcall(GetItemInfoF, link)
    if ok and isNum(v) and v > 0 then lvl = v end
  end
  if i and lvl then i.ilvl = lvl end
  return lvl
end

---------------------------------------------------------------------------
-- Base de données et options
---------------------------------------------------------------------------
-- (Depuis le 22/12/2026, un nouveau joueur a aussi ns.START_ON.) Depuis la 3.10, tout ce qui ajoute quelque chose au jeu est coupé au départ : chacun allume ce qu'il veut (demande du
-- 12/12/2026 : « toutes les fonctionnalités autres que celles de base dans WoW doivent être des options à activer
-- volontairement »). Restent allumés : les boutons de la minicarte (ouvrir l'addon), le partage de ta fiche avec la
-- guilde (sinon les pages Guilde restent vides) et les sous-options, qui suivent leur fonction. Ceux qui avaient déjà
-- l'addon gardent leurs réglages (ns.ON_BEFORE_3_10, ns:InitDB).
ns.DEFAULT_OPTS = {
  tooltip = false,        -- score dans les infobulles
  tooltipBis = false,     -- infobulle : classes et spés pour qui l'objet est BiS (d'avant raid, 5 sources)
  tooltipSpecs = false,  -- rang et gain pour les autres spés de la classe (désactivé par défaut : infobulle plus légère)
  bagArrows = false,      -- flèche verte sur les améliorations dans les sacs
  setArrows = false,      -- flèche bleue sur ce qui améliore l'ensemble enregistré d'une autre spé
  setPrompt = false,      -- en changeant de spé, bouton pour mettre son équipement
  charSheet = false,      -- étoile et cases d'enchantement en couleur sur la fiche du personnage
  questReward = false,    -- meilleure récompense de quête
  lootAlert = false,      -- alerte quand on ramasse une amélioration
  lootSound = true,      -- son avec l'alerte
  lootToast = false,      -- objets reçus affichés un instant à l'écran, avec leur prix de revente
  autoEquip = false,     -- équiper tout seul les améliorations déjà liées (hors combat)
  rollAdvice = false,     -- conseil aux jets de dés de butin de groupe
  minimap = true,        -- bouton « Mon personnage » sur la minimap
  minimapGuild = true,   -- bouton « Guilde » sur la minimap
  npcLoot = false,        -- butin utile dans l'infobulle des PNJ et des boss
  dungeonWindow = false,
  bossAlert = false,      -- alerte avant un boss qui peut faire tomber une amélioration  -- petite fenêtre en donjon : boss et butin qui t'améliore
  sellJunk = false,       -- vendre les objets gris chez le marchand
  trainerAlert = false,   -- rappel des sorts à apprendre au passage de niveau    -- lire ses recettes à la connexion (partagées avec la guilde)
  autoRepair = false,     -- réparer automatiquement chez le marchand (fonds de la guilde d'abord, si autorisé)
  itemCounts = false,     -- infobulle : quantité de l'objet sur chaque personnage et dans la banque de guilde
  shareErrors = false,    -- envoyer les erreurs de l'addon au développeur, par le canal caché de la guilde
  manaAdjust = true,     -- intelligence ajustée à ton usage réel du mana (classes physiques)
  petAlert = false,       -- chasseur : rappel quand le familier est malheureux
  cdAlert = false,        -- annonce quand un temps de recharge de fabrication est prêt
  mapShare = false,       -- envoyer ta position à la guilde (onglet « Carte ») ; sinon, la guilde voit seulement ta zone
  mapPins = false,        -- membres de la guilde en ligne sur la carte du monde du jeu
  ahShare = true,         -- envoyer à la guilde les prix de l'hôtel des ventes que tu lis (GuildAH.lua) ; allumé pour tous le 25/12/2026
  ahTab = false,          -- onglet « FORGEVER » dans la fenêtre de l'hôtel des ventes du jeu (AHTab.lua)
  guildBankShare = false, -- envoyer à la guilde le contenu de la banque de guilde quand tu l'ouvres (GuildBank.lua)
  recordShare = true,    -- envoyer ta fiche à la guilde (équipement, métiers, talents…) ; coupé : elle est retirée chez les autres
  specMessages = false,   -- mots « Spé détectée… » à l'écran (à la connexion, changement d'arbre)
  updateNotes = false,    -- fenêtre des nouveautés à la première connexion après une mise à jour (WhatsNew.lua)
  fadeMoving = false,     -- fenêtre de l'addon transparente quand ton personnage se déplace (Hub.lua)
  scoreEffects = true,   -- note d'un objet : son effet chiffré compte (ItemEffectsData.lua)
  tooltipRank = true,    -- infobulle : rang de l'objet parmi les objets du jeu pour son emplacement
}

-- Allumés au départ jusqu'à la 3.9.10 : gardés allumés une fois pour ceux qui avaient déjà l'addon, et proposés d'un clic
-- (Réglages › Général › « Tout allumer »). Options (ns.DEFAULT_OPTS) et réglages des pages Réglages (WFO_DB.confort).
ns.ON_BEFORE_3_10 = {
  "ahShare", "ahTab", "arrow", "autoRepair", "bagArrows", "bookAlert", "bossAlert", "breathAlert",
  "cameraZoom", "cdAlert", "charSheet", "chatHistory", "copyChat", "craftTimeLeft", "dockTimer", "dungeonWindow",
  "durability", "fadeMoving", "flightMapNow", "flightRemind", "flightTimes", "guildBankShare", "itemCounts",
  "lootAlert", "lowRank", "mapButton", "mapFog", "mapLandmarks", "mapPins", "mapShare",
  "mapZoneLevel", "moveWindows", "nodeSkillTip", "npcLoot", "petAlert", "petTeach", "questDropTip",
  "questItem", "questReward", "questSellCoin", "questShare", "questXP", "quickLoot", "quiverAmmo", "recipeTip",
  "restock", "rollAdvice", "sellJunk", "setArrows", "setPrompt", "shareErrors", "specMessages", "spellbookTrainer",
  "tooltip", "tooltipBis", "trainerAlert", "updateNotes"
}

-- Allumés d'office chez un nouveau joueur (accord du 22/12/2026) : des aides qui informent ou protègent. Rien qui joue
-- à sa place, rien qui partage, rien qui change l'écran du jeu. Écrits dans sa sauvegarde neuve : les valeurs de départ
-- (ns.DEFAULT_OPTS, « def ») ne bougent pas, et ceux qui avaient déjà l'addon gardent leurs réglages.
ns.START_ON = { "bagArrows", "tooltip", "bossDrops", "questReward", "charSheet", "lootAlert", "destroyWarn", "buyBack",
  "durability", "trainerAlert", "questXP", "mapZoneLevel", "homeClass", "ahTab", "updateNotes",
  "rareAlert", -- (alerte des rares : accord du 23/12/2026)
  -- (accord du 01/01/2027 : des aides visibles seulement au survol, ou au moment où elles servent)
  "talentPlanNext", "homeNow", "questDropTip", "nodeSkillTip", "flightTimes", "craftTimeLeft", "breathAlert", "petAlert", "ahOutbid" }
-- Allumé au départ chez ce joueur : l'ancien départ (avant la 3.10) ou celui des nouveaux joueurs
local startSets = {}
function ns.StartsOn(k)
  local db = ns.db
  local list = db and ((db.startOn and ns.ON_BEFORE_3_10) or (db.startNew and ns.START_ON))
  if not list then return false end
  if not startSets[list] then local s = {}; for _, x in ipairs(list) do s[x] = true end; startSets[list] = s end
  return startSets[list][k] == true
end

-- Ancienne sauvegarde. Jusqu'à 3.9.4 le dossier de l'addon s'appelait WowForeverOptimizer, et le jeu range la sauvegarde
-- d'un addon sous le nom de son dossier (SavedVariables\WowForeverOptimizer.lua). Le paquet garde donc un petit dossier
-- WowForeverOptimizer, sans code et « chargé à la demande », qui déclare cette ancienne sauvegarde (WFO_DB).
-- Première connexion sous FORGEVER (pas encore de FORGEVER.lua : WFO_DB vide) : il est chargé une fois, et WFO_DB reprend
-- tous les réglages et données ; à la déconnexion le jeu écrit FORGEVER.lua, et les connexions suivantes ne le chargent plus.
ns.OLD_SAVE_FOLDER = "WowForeverOptimizer"
function ns:LoadOldSave()
  if WFO_DB ~= nil or ADDON == ns.OLD_SAVE_FOLDER then return false end
  local A = C_AddOns or {}
  local load, enable = A.LoadAddOn or LoadAddOn, A.EnableAddOn or EnableAddOn
  if type(load) ~= "function" then return false end
  local ok, loaded, reason = pcall(load, ns.OLD_SAVE_FOLDER)
  -- Décoché dans la liste des addons : coché le temps de reprendre la sauvegarde (le dossier n'a pas de code)
  if ok and not loaded and reason == "DISABLED" and type(enable) == "function" then
    pcall(enable, ns.OLD_SAVE_FOLDER)
    ok, loaded = pcall(load, ns.OLD_SAVE_FOLDER)
  end
  ns.oldSaveLoaded = (ok and loaded and type(WFO_DB) == "table") and true or false
  return ns.oldSaveLoaded
end

function ns:InitDB()
  -- Rien de sauvegardé : un nouveau joueur. Il part avec quelques aides (ns.START_ON) et saute les reprises des anciennes versions
  -- (elles allumaient par exemple la vente des objets gris)
  local fresh = type(WFO_DB) ~= "table" or next(WFO_DB) == nil
  WFO_DB = type(WFO_DB) == "table" and WFO_DB or {}
  local db = WFO_DB
  if fresh then db.optsV = 14 end
  -- Une valeur du mauvais type (sauvegarde retouchée ou réparée à la main) empêchait tout l'addon de démarrer : celle-là
  -- seule est oubliée, le reste est gardé
  for _, k in ipairs({ "override", "weights", "caps", "opts", "confort", "ah", "minimap", "minimapGuild", "minimapBar" }) do
    if db[k] ~= nil and type(db[k]) ~= "table" then db[k] = nil end
  end
  for _, k in ipairs({ "minimap", "minimapGuild", "minimapBar" }) do
    if db[k] and db[k].angle ~= nil and type(db[k].angle) ~= "number" then db[k].angle = nil end
  end
  if db.optsV ~= nil then db.optsV = tonumber(db.optsV) end
  db.override = db.override or {}
  db.weights = db.weights or {}
  db.caps = db.caps or {}
  for k, v in pairs(ns.DEFAULT_CAPS) do
    if db.caps[k] == nil then db.caps[k] = v end
  end
  db.opts = db.opts or {}
  if db.tooltip ~= nil then db.opts.tooltip = db.tooltip; db.tooltip = nil end -- ancienne option (v1)
  -- 3.10 : ce qui était allumé au départ le reste pour ceux qui avaient déjà l'addon (une fois ; ce qu'ils avaient
  -- coupé reste coupé). Avant la recopie des options : elles ne sont pas encore toutes rangées chez un très ancien joueur
  if (db.optsV or 0) < 11 then
    db.confort = db.confort or {}
    for _, k in ipairs(ns.ON_BEFORE_3_10) do
      if ns.DEFAULT_OPTS[k] ~= nil then
        if db.opts[k] == nil then db.opts[k] = true end
      elseif db.confort[k] == nil then
        -- (noté : pas un choix du joueur ; la reprise des réglages de OneForAll peut encore le remplacer, Confort.lua)
        db.confort[k] = true; db.frozen310 = db.frozen310 or {}; db.frozen310[k] = true
      end
    end
    db.startOn = true -- (ns.StartsOn : en revenant d'un mode, les options reprennent ces valeurs-là)
  end
  if fresh then
    db.confort = db.confort or {}; db.startNew = true
    for _, k in ipairs(ns.START_ON) do
      if ns.DEFAULT_OPTS[k] ~= nil then db.opts[k] = true
      else db.confort[k] = true; db.frozen310 = db.frozen310 or {}; db.frozen310[k] = true end -- (pas un choix du joueur)
    end
  end
  for k, v in pairs(ns.DEFAULT_OPTS) do
    if db.opts[k] == nil then db.opts[k] = v end
  end
  -- v3.6 : marchand automatique par défaut (une seule fois ; ensuite, le choix du joueur est gardé)
  if (db.optsV or 0) < 2 then db.opts.sellJunk = true; db.opts.autoRepair = true; db.optsV = 2 end
  -- v3.9 : autres spés masquées dans l'infobulle par défaut (une seule fois ; réactivable dans Réglages)
  if (db.optsV or 0) < 3 then db.opts.tooltipSpecs = false; db.optsV = 3 end
  -- v3.9 : retour au thème d'origine (le thème « World of Warcraft » essayé est retiré)
  if (db.optsV or 0) < 5 then if db.skin == "wow" then db.skin = nil end; db.optsV = 5 end
  -- 3.9.1 : nouveau thème « Polaire » par défaut (une fois ; les autres thèmes restent au choix)
  if (db.optsV or 0) < 6 then db.skin = "polar"; db.optsV = 6 end
  -- 3.9.3 : détection des monstres rares et des trésors retirée de l'addon : réglages, journaux et envoi au site
  -- effacés
  for _, k in ipairs({ "rareMark", "rareShare", "rareAlert", "rareSound", "treasureAlert", "rareBossAlert" }) do db.opts[k] = nil end
  -- Après la 3.9.5 : portraits 3D des cadres (personnage, familier, cible) retirés à la demande : réglages effacés,
  -- les cadres gardent l'image du jeu
  for _, k in ipairs({ "portrait3D", "petPortrait3D", "targetPortrait3D" }) do db.opts[k] = nil end
  -- Après la 3.9.7 : plus de résumé du donjon dans la discussion en y entrant (la fenêtre du donjon le montre)
  db.opts.instanceSummary = nil
  db.rares, db.treasures, db.syncRares = nil, nil, nil
  -- Après la 3.10.2 : jeux de la guilde retirés à la demande (« ça surcharge pour rien ») : parties, place de la
  -- fenêtre, dernier jeu choisi, option, bouton du menu et info de la barre oubliés, profils de réglages compris ;
  -- lueur sur le sort d'un buff manquant dans les barres retirée aussi (« juste le message dans le cadre avec l'icône »)
  -- 19/12/2026 : tri des sacs à l'ouverture retiré (« le tri automatique est inutile », il bloquait le jeu une seconde)
  -- 21/12/2026 : quêtes suggérées sur la carte et chez les PNJ, tournée de la flèche et étoile des quêtes, coupées
  -- depuis la 3.10.2, retirées (« Supprime les modules inutiles », choix : aides de quêtes en pause)
  local GONE = { "guildGames", "buffBar", "bagSort", "mapQuests", "mapQuestGivers", "mapQuestTurnins", "mapQuestsContinent", "mapQuestsGrey", "mapQuestNoRoutes",
    "npcQuestTip", "questTour", "questTourLow", "questValue", "hubRecent" } -- (hubRecent, 01/01/2027 : l'accueil n'a plus de liste à gauche)
  db.gameStats, db.jeuxPos, db.jeu, db.hubRecent = nil, nil, nil, nil
  if type(db.frozen310) == "table" then for _, k in ipairs(GONE) do db.frozen310[k] = nil end end
  local function drop(list, key)
    if type(list) ~= "table" then return end
    for i = #list, 1, -1 do if list[i] == key then table.remove(list, i) end end
  end
  local function forgetGames(confort, layout)
    if type(confort) == "table" then for _, k in ipairs(GONE) do confort[k] = nil end end
    if type(layout) ~= "table" then return end
    if type(layout.hiddenPages) == "table" then layout.hiddenPages["g:games"] = nil end
    drop(type(layout.navOrder) == "table" and layout.navOrder.guild, "g:games")
    local bar = layout.toolBar
    if type(bar) == "table" then
      if type(bar.items) == "table" then bar.items.games = nil end
      drop(bar.order, "games")
    end
  end
  forgetGames(db.confort, db)
  for _, p in pairs(type(db.profiles) == "table" and db.profiles or {}) do
    if type(p) == "table" then forgetGames(p.c, p.l) end
  end
  -- Relevé des traductions du jeu (/wfo harvest, outil du développeur) : gardé 7 jours
  if type(db.harvest) == "table" then
    for loc, h in pairs(db.harvest) do
      if type(h) ~= "table" or (tonumber(h.t) or 0) < time() - 7 * 86400 then db.harvest[loc] = nil end
    end
    if next(db.harvest) == nil then db.harvest = nil end
  end
  -- 3.9.3 : site compagnon fermé : exports pour son synchroniseur et code de guilde effacés (les prix des
  -- marchands, « syncVendor », restent : l'addon s'en sert)
  for _, k in ipairs({ "syncChars", "syncGuild", "syncGuildKey", "syncBank", "syncAH", "syncInv", "syncAt",
      "syncItems", "syncItemsN", "syncScanV" }) do db[k] = nil end
  for _, g in pairs(type(db.guild) == "table" and db.guild or {}) do if type(g) == "table" then g.gkey = nil end end
  -- Après la 3.9.7 : prix des marchands gardés à l'unité. Les anciens étaient ceux du lot entier (5 fioles, 200 flèches…)
  -- et rien ne dit lesquels : effacés une fois, ils reviennent à la prochaine visite de chaque marchand
  if (db.optsV or 0) < 10 then db.syncVendor = nil; db.optsV = 10 end
  if db.optsV < 11 then db.optsV = 11 end -- (3.10 : réglages de départ repris plus haut)
  -- Après la 3.10.2 : cartes des buffs en icônes seules pour tout le monde, une fois (demandé le 13/12/2026 : « plus
  -- discret ») ; qui veut revoir le nom le rallume dans Réglages › Rappels › Buffs. Profils de réglages compris
  if db.optsV < 12 then
    if type(db.confort) == "table" then db.confort.buffIconOnly = nil end
    for _, pr in pairs(type(db.profiles) == "table" and db.profiles or {}) do
      if type(pr) == "table" and type(pr.c) == "table" then pr.c.buffIconOnly = nil end
    end
    db.optsV = 12
  end
  -- 20/12/2026 : reprise des réglages de l'autre addon corrigée (Gear Score, gain sur tout l'équipement, liste BiS,
  -- opacité de la barre, lignes des Célestins) : relue une fois, seulement pour ce que le joueur n'a pas réglé ici
  if db.optsV < 13 then
    if type(db.confortSeen) == "table" then
      for _, k in ipairs({ "gearScore", "tipMode", "bisTipList", "infoBarAlpha", "lmSkyborne" }) do db.confortSeen[k] = nil end
    end
    db.optsV = 13
  end
  -- 20/12/2026 : cartes des buffs avec leur nom pour tout le monde, une fois (« tu peux les remettre avec le texte ») ;
  -- qui veut les icônes seules les rallume dans Réglages › Rappels › Buffs. Profils de réglages compris
  if db.optsV < 14 then
    if type(db.confort) == "table" then db.confort.buffIconOnly = nil end
    for _, pr in pairs(type(db.profiles) == "table" and db.profiles or {}) do
      if type(pr) == "table" and type(pr.c) == "table" then pr.c.buffIconOnly = nil end
    end
    db.optsV = 14
  end
  -- 25/12/2026 : prix de l'hôtel des ventes envoyés à la guilde, allumé une fois pour tous (« mes membres de guilde ont
  -- tous des prix différents » : coupé au départ, presque personne n'envoyait ; accord « Oui, allume-les »). Ensuite, le
  -- choix du joueur est gardé.
  if not db.ahShareAll then db.opts.ahShare = true; db.ahShareAll = 1 end
  -- 25/12/2026 : objets reçus qui s'affichent à l'écran en remontant, coupés une fois pour tous (« désactiver les loot
  -- qui s'affichent à l'écran avec une translation vers le haut, pour tous, par défaut »), profils de réglages compris.
  -- Qui les veut les rallume dans Réglages ; son choix est ensuite gardé.
  if not db.lootToastOff then
    db.opts.lootToast = false
    for _, pr in pairs(type(db.profiles) == "table" and db.profiles or {}) do
      if type(pr) == "table" and type(pr.o) == "table" and pr.o.lootToast ~= nil then pr.o.lootToast = false end
    end
    db.lootToastOff = 1
  end
  -- 29/12/2026 : l'argent des ventes en route en bas du sac, coupé une fois pour tous (« du coup pas besoin de les
  -- afficher ici, mais bien compter dans la parenthèse grise avec les objets à vendre du sac » : il est sur la lettre du
  -- jeu et dans le total gris). Qui le veut le rallume dans Réglages ; son choix est ensuite gardé.
  if not db.bagSalesOff then
    if type(db.confort) == "table" then db.confort.bagSales = false end
    db.bagSalesOff = 1
  end
  -- 29/12/2026 : bouton de la minicarte à 115 % au départ, chez tout le monde (« par défaut le bouton de mini carte soit
  -- à 115 % chez tout le monde, avec toujours la possibilité de la changer dans les options »). Une seule fois : qui
  -- était à l'ancienne taille de départ (100 %) passe à 115 % ; une autre taille déjà choisie est gardée, et le choix
  -- fait ensuite aussi.
  if not db.minimap115 then
    if type(db.confort) == "table" and (tonumber(db.confort.minimapSize) or 100) == 100 then db.confort.minimapSize = nil end
    db.minimap115 = 1
  end
  -- 23/12/2026 : cadre de recherche en cours, essayé puis retiré avant d'être publié
  if type(db.confort) == "table" then db.confort.queueCard = nil end
  db.queueMoved = nil
  -- 23/12/2026 : bouton de cible des quêtes retiré (demandé) : son réglage et sa place oubliés
  if type(db.confort) == "table" then db.confort.questTarget = nil end
  if type(db.confortPos) == "table" then db.confortPos.cibleQuete = nil end
  -- 01/01/2027 : « Dire le rang moyen au raid » retiré (demandé) : le jeu ferme la discussion aux addons dès l'entrée en
  -- champ de bataille, le message n'est jamais parti. Le rang moyen reste à l'écran.
  if type(db.confort) == "table" then db.confort.bgRankSay = nil end
  db.bgRankSay = nil
  -- Erreurs notées pendant le chargement, avant que la sauvegarde soit lue : ajoutées au journal
  local early = ns._errBuffer
  if type(db.errLog) ~= "table" and (db.errLog ~= nil or early) then db.errLog = {} end
  if early and early ~= db.errLog then
    for msg, e in pairs(early) do
      local old = db.errLog[msg]
      if type(old) == "table" then e.n = e.n + (tonumber(old.n) or 0) end
      db.errLog[msg] = e
    end
  end
  ns._errBuffer = nil
  self.db = db
  self.opts = db.opts
  self.charKey = nil
  self:RefreshCharKey()
end

-- Nom du personnage connecté. Sur Forever, UnitName rend le prénom puis le nom de famille (à la place du
-- royaume des autres versions du jeu) : warcraft.wiki.gg, API UnitName (forever 1.60.1). Le nom de famille est
-- gardé pour ce personnage (GUID) : sa clé ne change plus d'une connexion à l'autre, même s'il arrive tard.
-- Ta ligne dans un tableau des scores : « Prénom », « Prénom Nom » (nom complet sur Forever) ou « …-Royaume »
-- (audit du 19/12/2026 : comparer au seul prénom ratait la ligne quand le tableau donne le nom complet)
function ns.IsMyName(name)
  if not isStr(name) then return false end
  local base = name:match("^[^%-]+") or name
  local first, last = UnitName("player")
  if not isStr(first) then return false end
  return base == first or (isStr(last) and last ~= "" and base == first .. " " .. last) or false
end
function ns:PlayerFullName()
  local first, last = UnitName("player")
  if not isStr(first) or first == "" then return nil end
  local db = self.db
  local guid = UnitGUID and UnitGUID("player")
  if isStr(last) and last ~= "" then
    if db and isStr(guid) then db.surnames = db.surnames or {}; db.surnames[guid] = last end
  elseif db and db.surnames and isStr(guid) then
    last = db.surnames[guid]
  end
  return (isStr(last) and last ~= "") and (first .. " " .. last) or first
end

-- Clé d'un personnage passée du prénom seul (« Drakotan- ») au nom complet (« Drakotan Hurlesang- ») : ses données
-- suivent, une fois (tables de la sauvegarde rangées par personnage, jeux de talents « #2 » compris, et artisans
-- des recettes). Déjà là sous le nom complet : on garde celles-là.
function ns:MigrateCharKey(old, new)
  local db = self.db
  if not (db and isStr(old) and isStr(new) and old ~= new) then return 0 end
  local moved = 0
  local function move(t, a, b)
    if type(t) ~= "table" or t[a] == nil then return end
    if t[b] == nil then t[b] = t[a] end
    t[a] = nil
    moved = moved + 1
  end
  for name, t in pairs(db) do
    if type(t) == "table" and name ~= "guild" and name ~= "gchars" then
      move(t, old, new)
      move(t, old .. "#2", new .. "#2")
    end
  end
  for _, c in pairs(db.crafts or {}) do if type(c) == "table" then move(c.by, old, new) end end
  return moved
end

-- Clé du personnage : « Prénom Nom-Royaume » (royaume vide sur Forever). Nom de famille pas encore lu au
-- chargement : relu à la connexion, et les données gardées au prénom seul suivent.
function ns:RefreshCharKey()
  local realm = (GetRealmName and GetRealmName()) or "?"
  local first = UnitName("player") or "?"
  local key = (self:PlayerFullName() or first) .. "-" .. realm
  local old = self.charKey
  if old == key then return key end
  self:MigrateCharKey(old or (first .. "-" .. realm), key)
  self.charKey = key
  if old and self.InvalidateCaches then pcall(self.InvalidateCaches, self, "profil") end
  return key
end

-- (Cohabitation.lua : une option laissée à un autre addon ne travaille plus, sa valeur reste gardée)
function ns:Opt(name)
  if ns.YieldedOpt and ns.YieldedOpt(name) then return false end
  return self.opts and self.opts[name]
end

---------------------------------------------------------------------------
-- Profil (spé)
---------------------------------------------------------------------------
-- Fureur : « deux mains » ou « deux armes », d'après l'arme portée en main droite (nil : pas d'arme connue)
function ns:FuryWeaponKey()
  local link = GetInventoryItemLink and GetInventoryItemLink("player", 16)
  local GetInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  if not (isStr(link) and GetInstant) then return nil end
  local ok, _, _, _, loc = pcall(GetInstant, link)
  if not (ok and isStr(loc)) then return nil end
  return (loc == "INVTYPE_2HWEAPON") and "WARRIOR_FURY_2H" or "WARRIOR_FURY"
end

-- Arme changée d'un guerrier Fureur sans choix manuel : la spé détectée change (deux mains / deux armes)
function ns:WeaponStyleChanged()
  local k = self._detected
  if k ~= "WARRIOR_FURY" and k ~= "WARRIOR_FURY_2H" then return false end
  local w = self:FuryWeaponKey()
  return w ~= nil and w ~= k
end

local detectBase
function ns:DetectProfileKey()
  self._split = nil
  local k = detectBase(self)
  if k == "WARRIOR_FURY" then k = self:FuryWeaponKey() or k end
  return k
end

detectBase = function(self)
  local _, class = UnitClass("player")
  local cinfo = ns.CLASSES[class]
  if not cinfo then return "GENERIC" end

  -- Forever : arbre de talents (Traits) — l'arbre qui a le plus de points décide (la « spécialisation » du
  -- client ne suit pas les talents dépensés)
  local okT, trees = pcall(self.TraitTrees, self)
  if okT and type(trees) == "table" and #trees > 0 then
    local bestIdx, bestPts = nil, 0
    local pts = { 0, 0, 0 }
    for _, t in ipairs(trees) do
      if (t.spent or 0) > bestPts then bestIdx, bestPts = t.tab, t.spent end
      if isNum(t.tab) and t.tab >= 1 and t.tab <= 3 then pts[t.tab] = t.spent or 0 end
    end
    -- Répartition des points (« 31/20/0 ») : montrée avec la spé détectée
    if bestPts > 0 then self._split = table.concat(pts, "/") end
    if bestIdx and cinfo.tabs[bestIdx] then self._detectedByPoints = true; self._detectedTree = bestIdx; return cinfo.tabs[bestIdx] end
  end
  self._detectedByPoints = false
  self._detectedTree = nil

  -- Client moderne : spécialisation choisie. Forever : C_SpecializationInfo.GetSpecialization, lue seulement si le
  -- jeu permet de choisir une spé pour la classe (même règle que la fiche du personnage de Blizzard,
  -- Camelot/PaperDollFrame.lua : IsSpecSelectionEnabled) ; l'ancienne fonction globale en secours
  local S = C_SpecializationInfo
  local specFn = S and S.GetSpecialization
  if specFn and S.IsSpecSelectionEnabled then
    local _, _, classID = UnitClass("player")
    local okE, on = pcall(S.IsSpecSelectionEnabled, classID)
    if not (okE and on) then specFn = nil end
  end
  specFn = specFn or GetSpecialization
  if specFn then
    local ok, idx = pcall(specFn)
    if ok and isNum(idx) and idx > 0 and cinfo.specs[idx] then
      return cinfo.specs[idx]
    end
  end

  -- Arbres de talents : celui qui a le plus de points
  if GetNumTalentTabs and GetTalentTabInfo then
    local ok, n = pcall(GetNumTalentTabs)
    if ok and isNum(n) and n > 0 then
      local bestIdx, bestPts = nil, 0
      for i = 1, n do
        local r = { pcall(GetTalentTabInfo, i) }
        if r[1] then
          local pts
          -- Format récent : id, nom, description, icône, points…  / ancien : nom, icône, points…
          if isNum(r[6]) then pts = r[6] elseif isNum(r[4]) then pts = r[4] end
          if pts and pts > bestPts then bestIdx, bestPts = i, pts end
        end
      end
      if bestIdx and cinfo.tabs[bestIdx] then self._detectedByPoints = true; self._detectedTree = bestIdx; return cinfo.tabs[bestIdx] end
    end
  end

  return cinfo.default
end

-- Arbre de talents d'un profil (HUNTER_SV_MELEE → arbre de HUNTER_SV) ; builds hybrides (deux arbres) : aucun
local EXTRA_TREE = { DRUID_BEAR = 2, PALADIN_SHOCK = 1 }
local function treeOfKey(key)
  local p = ns.PROFILES[key]
  local c = p and ns.CLASSES[p.class]
  if EXTRA_TREE[key] and c then return EXTRA_TREE[key] end
  for i, t in ipairs(c and c.tabs or {}) do
    if key == t or key:sub(1, #t + 1) == t .. "_" then return i end
  end
end
ns._TreeOfKey = treeOfKey

-- Nom de la spé sans la classe : « Chasseur – Maîtrise des bêtes » → « Maîtrise des bêtes »
function ns.SpecShortName(key)
  -- Ensemble à ton nom (« n:Résistance au feu ») : son nom
  if type(key) == "string" and key:sub(1, 2) == "n:" then return key:sub(3) end
  local p = ns.PROFILES[key]
  local n = p and p.name or tostring(key or "")
  return n:match("– (.+)$") or n
end

-- Spé en cours, pour l'afficher : nom, nom court, automatique ou choisie, répartition des points, arbre des talents
function ns:SpecState()
  local p, key = self:GetProfile()
  local auto = not self:HasOverride()
  return { key = key, name = p.name, short = ns.SpecShortName(key), auto = auto, split = self._split,
    tree = self._detectedTree, detected = self._detected, byWeapon = auto and (key == "WARRIOR_FURY" or key == "WARRIOR_FURY_2H") }
end

-- Choix de spé proposés (menu de l'en-tête, Tableau de bord) : « Automatique », puis les spés de la classe dans
-- l'ordre des arbres, variantes comprises ; « mine » : dans l'arbre où sont tes points
function ns:SpecChoices()
  local st = self:SpecState()
  local _, class = UnitClass("player")
  local list = { { key = "AUTO", label = "Automatique", checked = st.auto } }
  local prevTree = false
  for _, key in ipairs(ns.PROFILE_ORDER) do
    local p = ns.PROFILES[key]
    if p and p.class == class then
      local tr = treeOfKey(key)
      list[#list + 1] = { key = key, label = ns.SpecShortName(key), checked = (not st.auto) and key == st.key,
        mine = st.tree ~= nil and tr == st.tree, gap = prevTree ~= false and tr ~= prevTree }
      prevTree = tr
    end
  end
  return list, st
end

-- Ce que tu prépares : avant raid, raid ou JcJ (BisMode, Items.lua). Un seul choix, gardé pour chaque jeu de talents ;
-- classements, étoiles, gains, sacs et enchantements le suivent (demandé le 22/12/2026)
ns.GEAR_MODES = { { "pre", "Avant raid" }, { "raid", "Raid" }, { "pvp", "PvP" } }
function ns.GearModeName(m)
  m = m or ns:BisMode()
  for _, x in ipairs(ns.GEAR_MODES) do if x[1] == m then return x[2] end end
end
-- Spé ou choix changé : tout ce qui est affiché hors de la fenêtre FORGEVER est redessiné (fiche du personnage, sacs)
function ns:GearChoiceChanged()
  if self.RefreshUI then self:RefreshUI() end
  if self._DungeonSpecChanged then pcall(self._DungeonSpecChanged) end
  if self.ScheduleBagArrows then pcall(self.ScheduleBagArrows, self) end
  if self.UpdateCharacterSheet then pcall(self.UpdateCharacterSheet, self) end
end
function ns:PickGearMode(m)
  if m ~= self:BisMode() then self:SetBisMode(m); self:GearChoiceChanged() end
  if self.RefreshHub then pcall(self.RefreshHub, self) end
end

-- Choix dans le menu : « AUTO » ou une spé ; un mot à l'écran, fenêtre redessinée
function ns:PickSpec(key)
  if key == "AUTO" then self:SetOverride(nil) else self:SetOverride(key) end
  local st = self:SpecState()
  if ns.Notice then
    ns.Notice(st.auto and ("Spé détectée automatiquement : " .. st.name .. ".") or ("Spé choisie : " .. st.name .. ". « Automatique » la fait de nouveau suivre tes talents."))
  end
  if self.RefreshHub then pcall(self.RefreshHub, self) end
end

-- Arbre qui se joue de plusieurs façons (chat ou ours, Survie à distance ou en mêlée…) : rappel une seule fois par
-- personnage et par arbre, tant que la spé est automatique (la Fureur suit l'arme portée : pas de rappel)
function ns:SpecVariantHint()
  if not (self.db and self.charKey) then return end
  local st = self:SpecState()
  if not (st.auto and st.tree and not st.byWeapon) then return end
  local others = {}
  local _, class = UnitClass("player")
  for _, key in ipairs(ns.PROFILE_ORDER) do
    local p = ns.PROFILES[key]
    if p and p.class == class and key ~= st.key and treeOfKey(key) == st.tree then others[#others + 1] = "« " .. ns.SpecShortName(key) .. " »" end
  end
  if #others == 0 then return end
  self.db.specHint = self.db.specHint or {}
  local gk = self:TalentGroupKey()
  local seen = self.db.specHint[gk]
  if type(seen) ~= "table" then seen = { [seen or ""] = true }; self.db.specHint[gk] = seen end
  if seen[st.key] or seen[st.tree] then return end
  seen[st.key], seen[st.tree] = true, true
  if ns.Notice and not (ns.opts and ns.opts.specMessages == false) then
    ns.Notice("Spé détectée d'après tes talents : « " .. st.short .. " ». Tu joues cet arbre autrement ? Choisis " .. table.concat(others, " ou ")
      .. " : clic sur ta spé, sur l'accueil (/wfo).")
  end
end

-- Clé du jeu de talents actif de ce personnage : la clé du personnage pour le premier (données déjà gardées),
-- « …#2 » pour le second (double spé). Choix de spé, plan de talents et build suivi sont propres à chaque jeu.
-- Lu une fois par image : un classement complet la demande près de 20 000 fois. Relu aussi à chaque InvalidateCaches
-- (changement de talents ou de spé dans la même image).
local groupAt, groupChar, groupKey
function ns:TalentGroupKey()
  local k = self.charKey or "?"
  local now = GetTime()
  if groupAt == now and groupChar == k then return groupKey end
  local function call(f) if not f then return nil end local ok, v = pcall(f); return ok and tonumber(v) or nil end
  -- Forever : C_SpecializationInfo.GetActiveSpecGroup (documentée) ; les anciennes fonctions globales en secours
  local S = C_SpecializationInfo
  local g = call(S and S.GetActiveSpecGroup) or call(GetActiveTalentGroup) or call(GetActiveSpecGroup) or 1
  groupAt, groupChar, groupKey = now, k, (g and g > 1) and (k .. "#" .. g) or k
  return groupKey
end
function ns.ForgetTalentGroup() groupAt = nil end

function ns:HasOverride()
  local key = self.db and self.db.override[self:TalentGroupKey()]
  return key ~= nil and ns.PROFILES[key] ~= nil
end

-- Détection de la spé : mise en cache (elle lit les arbres de talents), recalculée aux changements de talents
function ns:GetProfileKey()
  local gk = self:TalentGroupKey()
  local k = self._detected
  -- Double spé : spé détectée pour l'autre jeu de talents (le jeu vient d'en changer) → relue pour celui-ci
  if self._detectedGroup and self._detectedGroup ~= gk then
    k = nil
    self._groupSwapAt = GetTime and GetTime() or nil
  end
  if not k then
    k = self:DetectProfileKey(); self._detected, self._detectedGroup = k, gk
    -- Talents pas encore lus par le jeu (juste après la connexion) : nouvel essai quelques secondes plus tard
    if not self._detectedByPoints and C_Traits and C_Timer and (self._detectRetry or 0) < 6 then
      self._detectRetry = (self._detectRetry or 0) + 1
      C_Timer.After(3, function()
        if self._detected == k and not self._detectedByPoints then
          self:InvalidateCaches("profil")
          if self:GetProfileKey() ~= k and self.RefreshHub then pcall(self.RefreshHub, self) end
        end
      end)
    end
  end
  local ov = self.db and self.db.override[gk]
  if ov ~= nil and ns.PROFILES[ov] then
    -- Spé choisie à la main : gardée, même d'un autre arbre, tant que tes points restent dans l'arbre où ils
    -- étaient au moment du choix ; talents passés dans un autre arbre depuis → le choix manuel est retiré et la spé
    -- détectée reprend (message une fois). Ancien choix sans arbre noté : l'arbre de la spé choisie.
    local made = self.db.overrideTree and self.db.overrideTree[gk]
    -- Juste après un changement de jeu de talents, les points peuvent arriver en retard : rien n'est retiré pendant 2 s
    local settled = not (self._groupSwapAt and GetTime and GetTime() - self._groupSwapAt < 2)
    local to, td = made or treeOfKey(ov), treeOfKey(k)
    local po, pd = ns.PROFILES[ov], ns.PROFILES[k]
    if settled and self._detectedByPoints and to and td and to ~= td and po and pd and po.class == pd.class then
      self.db.override[gk] = nil
      if self.db.overrideTree then self.db.overrideTree[gk] = nil end
      local p = ns.PROFILES[k]
      if ns.Notice and not (ns.opts and ns.opts.specMessages == false) then ns.Notice("Tes talents ont changé d'arbre : spé détectée « " .. (p and p.name or k) .. " » (le choix manuel est retiré).") end
    else
      return ov
    end
  end
  return k
end

function ns:GetProfile()
  local key = self:GetProfileKey()
  return ns.PROFILES[key] or ns.PROFILES.GENERIC, key
end

function ns:SetOverride(key)
  if key ~= nil and not ns.PROFILES[key] then return false end
  self.db.override[self:TalentGroupKey()] = key
  -- Arbre de tes points au moment du choix : le choix tient tant que tes talents n'en changent pas
  self.db.overrideTree = self.db.overrideTree or {}
  local tree
  if key ~= nil then
    local okD = pcall(self.DetectProfileKey, self)
    tree = okD and self._detectedByPoints and self._detectedTree or nil
  end
  self.db.overrideTree[self:TalentGroupKey()] = tree
  self:InvalidateCaches("profil")
  self:GearChoiceChanged() -- (fenêtre du donjon, sacs, étoiles : recalculés pour la spé choisie)
  return true
end

-- Spés de la classe du joueur (pour comparer un objet dans chacune)
function ns:ClassProfileKeys()
  if self._classKeys then return self._classKeys end
  local _, class = UnitClass("player")
  local list = {}
  for _, key in ipairs(ns.PROFILE_ORDER) do
    if ns.PROFILES[key].class == class then list[#list + 1] = key end
  end
  self._classKeys = list
  return list
end

---------------------------------------------------------------------------
-- Poids
---------------------------------------------------------------------------
-- Montée de niveau (sous 60) : forme des poids à ce niveau, d'après LevelWeightsData.lua. FORGEVER garde ses poids du
-- niveau 60 (simulations) : chaque stat suit le rapport « niveau / 60 » de la courbe, et ce qui compte en plus pendant
-- la montée (Endurance, Esprit, armure…) s'ajoute. Rien sous le niveau 10 avant les talents : courbe « sans talents ».
local function levelShape(key, lvl)
  local p = ns.PROFILES[key]
  local data = p and ns.LEVEL_WEIGHTS and ns.LEVEL_WEIGHTS[p.class]
  local tree = data and ns._TreeOfKey and ns._TreeOfKey(key)
  if p and p.class == "DRUID" and tostring(key):find("BEAR", 1, true) then tree = 4 end
  local spec = tree and data[tree]
  if not spec then return nil end
  local keys = (lvl < 10 and data.lev) or spec.k
  if not (keys and keys[1]) then return nil end
  local a, b
  for _, kf in ipairs(keys) do
    if kf[1] <= lvl then a = kf elseif not b then b = kf end
  end
  local shape
  if not a then shape = keys[1][2] -- (avant le premier point : le premier)
  else
    local to, at = b and b[2] or spec.raid, b and b[1] or 60
    local t = math.max(0, math.min(1, (lvl - a[1]) / math.max(1, at - a[1])))
    shape = {}
    for k, v in pairs(a[2]) do shape[k] = v + ((to[k] or 0) - v) * t end
    for k, v in pairs(to) do if shape[k] == nil then shape[k] = v * t end end
  end
  return shape, spec.raid
end
ns._LevelShape = levelShape -- (tests)
local function levelWeights(self, key, w)
  if not (ns.ConfortOn and ns:ConfortOn("levelWeights")) then return nil end
  local lvl = UnitLevel and UnitLevel("player")
  local p = ns.PROFILES[key]
  if not (ns.isNum(lvl) and lvl < 60 and p and p.class == ns:PlayerInfo().class) then return nil end
  self._lvlW = self._lvlW or {}
  local c = self._lvlW[key]
  if c and c.lvl == lvl and c.base == w then return c.w end
  local out = ns._WeightsAt(key, lvl, w)
  if out then self._lvlW[key] = { lvl = lvl, base = w, w = out } end
  return out
end
-- Poids d'une spé à un niveau donné, d'après ceux du niveau 60 (nil : pas de courbe pour elle)
function ns._WeightsAt(key, lvl, w)
  local shape, raid = levelShape(key, lvl)
  if not shape then return nil end
  local out = {}
  for k, v in pairs(w) do
    local r = raid[k] and raid[k] > 0 and shape[k] and (shape[k] / raid[k]) or 1
    out[k] = v * r
  end
  for k, v in pairs(shape) do
    local extra = v - (raid[k] or 0)
    if extra > 0 and k ~= "HIT" and not (w[k] and w[k] > 0) then out[k] = (out[k] or 0) + extra end
  end
  return out
end
-- Tes propres poids : un jeu pour le JcE, un autre pour le JcJ (« … |pvp »), chacun gardé quand tu changes de choix
local function ownKey(self, key) return self.BisMode and self:BisMode() == "pvp" and (key .. "|pvp") or key end
-- noLevel : sans l'adaptation à ton niveau (Réglages › Scores adaptés à ton niveau)
function ns:GetWeights(key, noLevel)
  key = key or self:GetProfileKey()
  local ok = ownKey(self, key)
  local custom = self.db and self.db.weights[ok]
  if custom then return custom, true end
  -- Choix JcJ : les poids JcJ de la spé (BisConsensus.lua, PVP_WEIGHTS), valables à tout niveau
  local pvp = ok ~= key and ns.PVP_WEIGHTS and ns.PVP_WEIGHTS[key]
  if pvp then return pvp, false end
  local p = ns.PROFILES[key] or ns.PROFILES.GENERIC
  local w = p.w
  -- Intelligence ajustée à ton usage du mana (classes physiques), voir Mana.lua
  local f = ns.ManaFactor and self.db and self:ManaFactor(key) or 1
  if f < 0.999 and p.w.INT then
    local c = self._adjW and self._adjW[key]
    if not (c and c.f == f) then
      local adj = {}
      for k, v in pairs(p.w) do adj[k] = v end
      adj.INT = p.w.INT * f
      self._adjW = self._adjW or {}
      self._adjW[key] = { f = f, w = adj }
      c = self._adjW[key]
    end
    w = c.w
  end
  return not noLevel and levelWeights(self, key, w) or w, false
end

function ns:SetWeights(key, weights)
  self.db.weights[ownKey(self, key)] = weights
  self:InvalidateCaches("poids")
end

function ns:ResetWeights(key)
  self.db.weights[ownKey(self, key)] = nil
  self:InvalidateCaches("poids")
end

-- "STR=1, AGI=0.5, HIT=15"  ->  table
function ns:ParseWeights(text)
  local base = {}
  local cur = self:GetWeights()
  for k, v in pairs(cur) do base[k] = v end
  local count = 0
  for stat, val in tostring(text):gmatch("(%a+)%s*[=:]%s*(-?[%d%.]+)") do
    stat = stat:upper()
    local num = tonumber(val)
    if ns.STAT_LABELS[stat] and num then
      base[stat] = num
      count = count + 1
    end
  end
  return base, count
end

---------------------------------------------------------------------------
-- Invalidation
---------------------------------------------------------------------------
ns.ratingCache = {}
ns.measured = {}

-- what : "equip" (équipement), "bags", "profil", "poids", "level", nil = tout
function ns:InvalidateCaches(what)
  self.gen = self.gen + 1
  ns.ForgetTalentGroup()
  -- Un changement de sac ne change la valeur d'aucun objet : scores, comparaisons et listes d'améliorations sont gardés.
  -- Seule exception : une pièce portée que le jeu n'avait pas encore chargée (comptée 0) → tout est refait, cinq fois
  -- au plus (une pièce sans aucune stat reste illisible).
  if what ~= "bags" then self._unreadTries = 0
  elseif self._wornUnread then self._unreadTries = (self._unreadTries or 0) + 1 end
  if what ~= "bags" or (self._wornUnread and self._unreadTries <= 5) then self.valGen = self.valGen + 1 end
  self._wornUnread = nil
  if what == nil or what == "equip" or what == "level" or what == "profil" then
    wipe(self.ratingCache)
    self.hitCache = nil
    self.expCache = nil
    self._equipped = nil
  end
  if what == nil or what == "profil" then self._detected = nil; self._classKeys = nil end
  if what == nil or what == "level" then self._usable = nil; self._player = nil end
  if what == nil or what == "bags" or what == "level" then self._bags = nil end
  -- Arme à deux mains portée : la comparaison d'une arme à une main dépend de ta meilleure main gauche des sacs ; refaite
  -- seulement si celle-ci (ou la meilleure main droite) a changé
  if what == "bags" and self._handSig then
    local sig = self:_HandSig()
    if sig ~= self._handSig then self._handSig = sig; self.valGen = self.valGen + 1 end
  end
  -- Classement fixe par emplacement (SlotRank, SlotTop, BisFloor) : refait quand les poids ou le niveau changent. Il est
  -- rangé par spé : changer de talents garde ceux déjà faits.
  if what == nil or what == "poids" or what == "level" then
    self._slotRanks = nil
    if self._rankIdx then self._rankIdx.heads = nil end -- ex aequo des sources, départagés par les poids
  end
end

---------------------------------------------------------------------------
-- Conversions de score
---------------------------------------------------------------------------
local CR_CANDIDATES = {
  HIT = { "CR_HIT", "CR_HIT_MELEE", "CR_HIT_SPELL", "CR_HIT_RANGED" },
  CRIT = { "CR_CRIT", "CR_CRIT_MELEE", "CR_CRIT_SPELL", "CR_CRIT_RANGED" },
  HASTE = { "CR_HASTE", "CR_HASTE_MELEE", "CR_HASTE_SPELL", "CR_HASTE_RANGED" },
  EXP = { "CR_EXPERTISE" },
}

function ns:RatingPerPercent(stat)
  local cached = self.ratingCache[stat]
  if cached then return cached end
  local ratio
  local api = GetCombatRating and GetCombatRatingBonus
  local measurable = api and not InCombatLockdown()
  if measurable then
    for _, name in ipairs(CR_CANDIDATES[stat] or {}) do
      local id = _G[name]
      if isNum(id) then
        local ok1, rating = pcall(GetCombatRating, id)
        local ok2, bonus = pcall(GetCombatRatingBonus, id)
        if ok1 and ok2 and isNum(rating) and isNum(bonus) and rating > 0 and bonus > 0 then
          ratio = rating / bonus
          break
        end
      end
    end
  end
  self.measured[stat] = ratio ~= nil
  ratio = ratio or ns.RATING_FALLBACK[stat] or 10
  -- En combat, la mesure est impossible : la valeur par défaut n'est pas gardée en cache
  -- (elle l'est si le client n'a pas du tout l'API : rien de mieux à attendre)
  if measurable or not api then self.ratingCache[stat] = ratio
  else self._combatScored = true end -- scores calculés avec la valeur par défaut : refaits à la fin du combat (Main.lua)
  return ratio
end

-- Toucher actuel (en points de score) pour le type melee / ranged / spell.
-- Base : le toucher de ton équipement, additionné objet par objet (identique en combat et hors combat).
-- S'y ajoute ce que le jeu compte en plus (talents, effets actifs) : GetHitModifier inclut ou non l'équipement
-- selon le client ; on prend sa part au-delà de l'équipement. Le bonus « de combat » du jeu n'est jamais
-- additionné en plus (il recompterait le même toucher : c'est ce qui faisait varier les scores).
function ns:HitBreakdown(hitType)
  local per = self:RatingPerPercent("HIT")
  per = (isNum(per) and per > 0) and per or 1
  local gear = 0
  local e = self:Equipped()
  for _, l in pairs(e.links or {}) do gear = gear + (self:HitOf(l) or 0) end
  local gearPct = gear / per
  local modF = (hitType == "spell") and GetSpellHitModifier or GetHitModifier
  local extra, mod = 0, nil
  if modF then
    local ok, m = pcall(modF)
    if ok and isNum(m) and m >= 0 and m < 40 then
      mod = m
      extra = (m >= gearPct - 0.05) and (m - gearPct) or m
      if extra < 0 then extra = 0 end
      -- (relevé pour trancher une fois : le jeu compte-t-il l'équipement dans ce nombre ? WFO_DB.checked.hit)
      local db = ns.db
      if db and not (InCombatLockdown and InCombatLockdown()) then
        db.checked = db.checked or {}
        db.checked.hit = db.checked.hit or {}
        db.checked.hit[hitType or "melee"] = { mod = math.floor(m * 100 + 0.5) / 100, gear = math.floor(gearPct * 100 + 0.5) / 100 }
      end
    end
  end
  return gearPct + extra, gearPct, extra, mod
end

function ns:GetCurrentHit(hitType)
  self.hitCache = self.hitCache or {}
  local c = self.hitCache[hitType]
  if c then return c.rating, c.pct end
  local pct = self:HitBreakdown(hitType)
  local rating = pct * self:RatingPerPercent("HIT")
  if InCombatLockdown and InCombatLockdown() then self._combatScored = true
  else self.hitCache[hitType] = { rating = rating, pct = pct } end
  return rating, pct
end

---------------------------------------------------------------------------
-- Stats et score d'un objet
---------------------------------------------------------------------------
local EMPTY = {}
function ns:GetItemStatTable(link)
  if not isStr(link) then return nil end
  local t = itemStats[link] or link == pass and passStats
  if t then return t, t._raw end
  -- Base intégrée (fichiers du jeu) : mêmes valeurs pour l'objet porté, en sac ou à aller chercher
  local i = info(link)
  if i and i.db and not i.var then return i.db.stats, nil end
  if i and i.db then
    -- Objet à variante (« de la chouette ») : les caractéristiques de la base plus celles de sa variante
    local vs = ns.VariantStats and ns.VariantStats(i.id, i.var)
    if vs then
      t = {}
      for k, v in pairs(i.db.stats) do t[k] = v end
      for k, v in pairs(vs) do t[k] = (t[k] or 0) + v end
      remember(link, nil, t)
      return t, nil
    end
  end
  if not GetItemStatsF then return nil end
  local ok, raw = pcall(GetItemStatsF, link)
  if not ok or type(raw) ~= "table" then return nil end
  t = {}
  local any = false
  for key, val in pairs(raw) do
    local stat = ns.STAT_KEYS[key]
    if stat and isNum(val) then t[stat] = (t[stat] or 0) + val; any = true end
  end
  -- Le client renvoie une table vide tant que l'objet n'est pas chargé : pas de stats (nil), rien en cache
  if not any and next(raw) == nil then return nil end
  t._raw = raw; remember(link, nil, t)
  return t, raw
end

function ns:HitOf(link)
  if not link then return 0 end
  local t = self:GetItemStatTable(link)
  if not t then return 0 end
  -- (« toucher avec les armes à distance » : compte pour qui tire, 24/12/2026)
  local far = t.RHIT
  if far then
    local p = ns.PROFILES[self:GetProfileKey()]
    if not (p and p.dps == "ranged") then far = nil end
  end
  return (t.HIT or 0) + (far or 0)
end

---------------------------------------------------------------------------
-- Objectif d'expertise (24/12/2026). L'expertise retire de l'esquive (et de la parade, de face) à la cible ; au-delà de
-- ce que la cible a, elle ne sert plus. Contre un boss (3 niveaux de plus), d'après le code de WoWSims Forever
-- (sim/core/target.go et spell_result.go, révision 4226019 du 23/12/2026) : esquive 6,5 %, parade 14 % ; 10 points
-- d'expertise = 1 %. Qui frappe de dos vise donc 6,5 % ; un tank, de face, 14 %. Réglable : /wfo cap exp 6.5,
-- /wfo cap exptank 14 (0 = aucun objectif). Comme pour le toucher, l'expertise au-delà de l'objectif ne compte plus
-- dans la note d'un objet.
---------------------------------------------------------------------------
function ns:ExpOf(link)
  if not link then return 0 end
  local t = self:GetItemStatTable(link)
  return (t and t.EXP) or 0
end
-- Spé qui tape avec deux armes : voleurs, spés « deux armes » (si tu sais les manier)
function ns:DualWields(profile)
  if type(profile) ~= "table" or profile.hit ~= "melee" then return false end
  if profile.class == "ROGUE" then return true end
  return profile.weapons == "dw" and self:CanDW() and true or false
end
-- Plafond de toucher (en %) de cette spé : contre un boss, ou contre un joueur quand tu prépares le JcJ ; deux armes :
-- la tranche des coups blancs en plus (voir ns.DEFAULT_CAPS, Data.lua). 0 : spé sans toucher.
function ns:HitCap(profile)
  if type(profile) ~= "table" or not profile.hit then return 0 end
  local caps = self.db and self.db.caps or ns.DEFAULT_CAPS
  local pvp = self.BisMode and self:BisMode() == "pvp"
  local cap = pvp and caps["pvp" .. profile.hit] or caps[profile.hit]
  if not isNum(cap) then cap = ns.DEFAULT_CAPS[(pvp and "pvp" or "") .. profile.hit] or 0 end
  if cap > 0 and self:DualWields(profile) then cap = cap + (isNum(caps.dw) and caps.dw or ns.DEFAULT_CAPS.dw) end
  return cap
end
-- L'objectif (en %) de cette spé, ou nil : spé qui ne compte pas l'expertise, objectif coupé, ou choix JcJ (l'esquive
-- d'un joueur n'a pas de valeur fixe). Toute spé dont les poids comptent l'expertise en a un (le chasseur en alternance
-- mêlée / distance aussi : avant le 24/12/2026 son expertise comptait sans limite).
function ns:ExpCap(profile, w)
  if type(profile) ~= "table" then return nil end
  if self.BisMode and self:BisMode() == "pvp" then return nil end
  if not w then
    for k, p in pairs(ns.PROFILES) do if p == profile then w = self:GetWeights(k) break end end
  end
  if not (w and isNum(w.EXP) and w.EXP ~= 0) then return nil end
  local caps = self.db and self.db.caps
  local cap = caps and caps[profile.threat and "exptank" or "exp"]
  return isNum(cap) and cap > 0 and cap or nil
end
-- Ton expertise : en points d'objet et en %. Ce que dit le jeu (talents et race compris), au moins ce que porte ton
-- équipement.
function ns:GetCurrentExp()
  local c = self.expCache
  if c then return c.rating, c.pct end
  local rpp = self:RatingPerPercent("EXP")
  local gear = 0
  for _, l in pairs(self:Equipped().links) do gear = gear + self:ExpOf(l) end
  local pct
  if GetExpertisePercent then
    local ok, a = pcall(GetExpertisePercent)
    if ok and isNum(a) then pct = a end
  end
  if not pct and GetCombatRatingBonus and isNum(_G.CR_EXPERTISE) then
    local ok, a = pcall(GetCombatRatingBonus, _G.CR_EXPERTISE)
    if ok and isNum(a) then pct = a end
  end
  pct = max(pct or 0, gear / rpp)
  local rating = pct * rpp
  if InCombatLockdown and InCombatLockdown() then self._combatScored = true
  else self.expCache = { rating = rating, pct = pct } end
  return rating, pct
end

-- Poids d'un point de PROC (dégâts par seconde d'un effet d'objet) pour une spé : celui du DPS d'arme, ou à défaut
-- 14 points de puissance d'attaque (1 DPS). 0 quand l'effet ne partirait pas : lanceur de sorts, druide, objet de
-- mêlée pour qui tire, arme à distance pour qui frappe ; 0 aussi quand l'option est coupée.
function ns.ProcWeight(self, profile, w, equipLoc)
  if self.Opt and self:Opt("scoreEffects") == false then return 0 end
  if not profile or profile.class == "DRUID" then return 0 end
  local isRanged = equipLoc and ns.RANGED_LOCS[equipLoc] or false
  if profile.dps ~= (isRanged and "ranged" or "melee") then return 0 end
  local d = w.DPS
  if isNum(d) and d > 0 then return d end
  local ap = isRanged and (w.RAP or w.AP) or w.AP
  return isNum(ap) and ap > 0 and ap * 14 or 0
end

-- opts.slot : emplacement visé (16/17 pour les armes)
-- opts.replacedHit : toucher de l'objet qui serait retiré (pour le plafond)
function ns:ScoreItem(link, opts)
  opts = opts or EMPTY
  local key = opts.profileKey or self:GetProfileKey()
  local rh = opts.replacedHit or 0
  local rexp = opts.replacedExp or 0
  if scoreGen ~= self.valGen then wipe(scoreCache); scoreGen = self.valGen; scoreCount = 0 end
  local ck = link .. "\1" .. (opts.slot or 0) .. "\1" .. rh .. "\1" .. key .. (opts.intrinsic and "\1i" or "") .. (rexp ~= 0 and ("\1" .. rexp) or "") .. ns._measure
  local hit = scoreCache[ck]
  if hit then return hit, itemStats[link] end

  local stats = self:GetItemStatTable(link)
  if not stats then
    for _, l in pairs(self:Equipped().links) do if l == link then self._wornUnread = true end end
    return nil
  end
  local profile = ns.PROFILES[key] or ns.PROFILES.GENERIC
  local w = self:GetWeights(key)
  -- Objet de la base à enchantement aléatoire : noté avec sa meilleure variante pour cette spé (Variantes.lua)
  if ns.VariantBest and link:sub(1, 4) == "wfo:" then
    local vb = ns.VariantBest(self, tonumber(link:sub(5)), key, w)
    if vb then stats = vb.merged end
  end
  local equipLoc = ns.GetEquipLoc(link)
  -- Arme de jet portée par un chasseur : ne compte pas (n'importe quel arc, fusil ou arbalète la remplace)
  if ns.IsExcludedLoc(equipLoc) then scoreCache[ck] = 0; return 0, itemStats[link] end
  local score = 0

  local SCHOOL = ns.SCHOOL_STATS
  for rawStat, val in pairs(stats) do
    -- (toucher / critique d'une seule sorte : compté comme toucher ou critique par la spé qui s'en sert, sinon pas du tout)
    local stat = rawStat
    if SCHOOL[rawStat] then stat = ns.SchoolStat(rawStat, profile) or "_raw" end
    local weight = stat ~= "_raw" and w[stat] or 0
    -- Effet chiffré de l'objet (24/12/2026, ItemEffectsData.lua) : des dégâts par seconde, comptés comme du DPS d'arme
    -- pour qui tape avec (mêlée pour un objet de mêlée, distance pour une arme à distance). Jamais pour un druide
    -- (les effets d'arme ne partent pas en forme animale) ni pour qui ne tape pas.
    if stat == "PROC" then weight = ns.ProcWeight(self, profile, w, equipLoc) end
    if weight ~= 0 then
      local v = val
      -- « intrinsic » : valeur propre de l'objet, sans tenir compte du toucher déjà porté (classement stable)
      if stat == "HIT" and profile.hit and not opts.intrinsic then
        local capPct = self:HitCap(profile)
        local capRating = capPct * self:RatingPerPercent("HIT")
        local current = self:GetCurrentHit(profile.hit)
        local room = max(0, capRating - (current - rh))
        v = min(val, room)
      elseif stat == "EXP" and not opts.intrinsic then
        -- Expertise : seule la part sous l'objectif compte (voir ns:ExpCap)
        local capPct = self:ExpCap(profile, w)
        if capPct then
          local room = max(0, capPct * self:RatingPerPercent("EXP") - (self:GetCurrentExp() - rexp))
          v = min(val, room)
        end
      end
      if ns.PERCENT_STATS[stat] then
        weight = weight / self:RatingPerPercent(stat)
      elseif stat == "DPS" then
        local isRanged = equipLoc and ns.RANGED_LOCS[equipLoc] or false
        local wantRanged = profile.dps == "ranged"
        if isRanged ~= wantRanged then weight = weight * 0.1 end
        if opts.slot == 17 then weight = weight * 0.5 end
      end
      score = score + weight * v
    end
  end
  -- Vitesse de l'arme (poids à toi seulement, par seconde : positif pour une arme lente, négatif pour une rapide)
  local ws = w.SPEED
  if ws and ws ~= 0 and equipLoc and (ns.TWOH_LOCS[equipLoc] or ns.MH_LOCS[equipLoc] or ns.OH_LOCS[equipLoc] or ns.RANGED_LOCS[equipLoc]) then
    local d = ns.DBItem and ns.DBItem(ns.GetItemID(link) or 0)
    if d and ns.isNum(d.speed) and d.speed > 0 then score = score + ws * d.speed end
  end
  -- Pièce mise en tête pour cette spé (choix des sources ou set WoWSims) : au moins la valeur que lui donne le classement (rang),
  -- pour que gain, améliorations, infobulle et rang disent la même chose
  if not opts.intrinsic and ns.BisFloor then
    local okF, floor = pcall(ns.BisFloor, self, link, key, opts)
    if okF and ns.isNum(floor) and floor > score then score = floor end
  end
  if scoreCount < cacheMax() and link ~= pass then scoreCache[ck] = score; scoreCount = scoreCount + 1 end
  return score, stats
end

---------------------------------------------------------------------------
-- Ensembles (bonus officiels des fichiers du jeu, voir SetsData.lua)
---------------------------------------------------------------------------
-- Score d'un tableau de stats (sans plafond de toucher) pour le profil donné
-- d : l'objet de la base dont ce sont les stats ; mêmes règles que ScoreItem : DPS d'une arme du mauvais type (mêlée ou
-- distance) compté au dixième, effet chiffré et vitesse de l'arme
function ns:StatsScore(stats, key, w, d)
  key = key or self:GetProfileKey()
  w = w or self:GetWeights(key)
  local s = 0
  local SCHOOL, profile = ns.SCHOOL_STATS, ns.PROFILES[key]
  for rawStat, val in pairs(stats or EMPTY) do
    local stat = rawStat
    if SCHOOL[rawStat] then stat = ns.SchoolStat(rawStat, profile) or "_raw" end
    local weight = w[stat] or 0
    if d and stat == "PROC" then weight = ns.ProcWeight(self, profile, w, d.loc) end
    if weight ~= 0 then
      if ns.PERCENT_STATS[stat] then weight = weight / self:RatingPerPercent(stat)
      elseif d and stat == "DPS" and profile and (ns.RANGED_LOCS[d.loc or ""] or false) ~= (profile.dps == "ranged") then weight = weight * 0.1 end
      s = s + weight * val
    end
  end
  local ws, loc = w.SPEED, d and d.loc
  if ws and ws ~= 0 and loc and ns.isNum(d.speed) and d.speed > 0
    and (ns.TWOH_LOCS[loc] or ns.MH_LOCS[loc] or ns.OH_LOCS[loc] or ns.RANGED_LOCS[loc]) then s = s + ws * d.speed end
  return s
end

function ns:SetBonusValue(setId, count, key)
  local set = ns.SETS and ns.SETS[setId]
  if not set or count < 2 then return 0 end
  local s = 0
  for _, b in ipairs(set.b) do
    if b[1] <= count then s = s + self:StatsScore(b[2], key) end
  end
  return s
end

function ns:ItemSetID(link)
  local id = ns.GetItemID(link)
  return id and ns.ITEM_SET and ns.ITEM_SET[id] or nil
end

---------------------------------------------------------------------------
-- Équipement porté (instantané mis en cache jusqu'au prochain changement d'équipement)
---------------------------------------------------------------------------
function ns:Equipped()
  local e = self._equipped
  if e then return e end
  e = { links = {}, sets = {}, setOf = {} }
  local seen = {}
  for slot = 1, 19 do
    local link = GetInventoryItemLink("player", slot)
    if isStr(link) then
      e.links[slot] = link
      local id = ns.GetItemID(link)
      local sid = id and ns.ITEM_SET and ns.ITEM_SET[id]
      if sid then
        e.setOf[slot] = sid
        if not seen[id] then seen[id] = true; e.sets[sid] = (e.sets[sid] or 0) + 1 end
      end
    end
  end
  self._equipped = e
  return e
end

function ns:EquippedLink(slot) return self:Equipped().links[slot] end

-- Pièces de chaque ensemble portées (en ignorant les emplacements donnés)
function ns:EquippedSetCounts(exclude)
  local e = self:Equipped()
  if not exclude then return e.sets end
  -- (deux pièces identiques comptent pour une : en retirer une laisse le compte de l'autre)
  local counts, seen = {}, {}
  for sid in pairs(e.sets) do counts[sid] = 0 end
  for slot, sid in pairs(e.setOf) do
    local id = ns.GetItemID(e.links[slot]) or slot
    if not exclude[slot] and not seen[id] then seen[id] = true; counts[sid] = (counts[sid] or 0) + 1 end
  end
  return counts, seen
end

-- Variation des bonus d'ensemble si « link » remplace les emplacements « slots »
function ns:SetDelta(link, slots, key)
  if not ns.SETS then return 0 end
  key = key or self:GetProfileKey()
  local e = self:Equipped()
  local sid = link and self:ItemSetID(link)
  local touched
  for _, sl in ipairs(slots) do
    if e.setOf[sl] then touched = true end
  end
  if not sid and not touched then return 0 end -- cas courant : aucun ensemble en jeu
  local exclude = {}
  for _, sl in ipairs(slots) do exclude[sl] = true end
  local before = e.sets
  local after, left = self:EquippedSetCounts(exclude)
  if sid and not left[ns.GetItemID(link) or 0] then after[sid] = (after[sid] or 0) + 1 end
  local delta, seen = 0, {}
  for k in pairs(before) do seen[k] = true end
  for k in pairs(after) do seen[k] = true end
  for k in pairs(seen) do
    local a, b = after[k] or 0, before[k] or 0
    if a ~= b then delta = delta + self:SetBonusValue(k, a, key) - self:SetBonusValue(k, b, key) end
  end
  return delta
end

-- Compare un objet à ce qui est porté. Renvoie newScore, oldScore, label (résultat mis en cache)
-- Gain en % de la pièce portée. Rien de compté à cet emplacement (vide, ou bijou à effet) : en % d'une pièce ordinaire de
-- ton équipement ; avant, « +100 % » pour tout, un bijou vert de niveau 38 comme le meilleur (vu le 23/12/2026)
local typical = {}
function ns:GainPct(gain, old, key)
  if old and old > 0 then return gain / old * 100 end
  key = key or self:GetProfileKey()
  local e = self:Equipped()
  if typical.gen ~= self.valGen or typical.e ~= e then typical = { gen = self.valGen, e = e } end
  if not typical[key] then
    local s, n = 0, 0
    for slot, l in pairs(e.links) do
      local v = self:ScoreItem(l, { slot = slot, replacedHit = self:HitOf(l), replacedExp = self:ExpOf(l), profileKey = key })
      if ns.isNum(v) and v > 0 then s, n = s + v, n + 1 end
    end
    typical[key] = n > 0 and s / n or 0
  end
  return typical[key] > 0 and gain / typical[key] * 100 or 100
end
function ns:CompareToEquipped(link, key)
  key = key or self:GetProfileKey()
  if cmpGen ~= self.valGen or cmpCount > cacheMax() then wipe(cmpCache); cmpGen, cmpCount = self.valGen, 0 end
  local ck = link .. "\1" .. key .. ns._measure
  local c = cmpCache[ck]
  if c then return c[1], c[2], c[3] end
  -- (objet de la base : la comparaison gardée suffit, sa note dans cet emplacement ne resservira pas)
  local keep, before = link ~= pass, pass
  if keep and isStr(link) and link:sub(1, 4) == "wfo:" then ns._Passing(link) end
  local n, o, w = self:CompareRaw(link, key)
  if pass ~= before then ns._Passing(before) end
  -- « pas comparable » n'est pas gardé : l'objet peut être chargé par le client un peu plus tard
  if n ~= nil and keep then cmpCache[ck] = { n, o, w }; cmpCount = cmpCount + 1 end
  return n, o, w
end

-- Pourquoi une amélioration bat ta pièce alors que ta pièce est meilleure dans l'absolu (rang fixe) :
-- c'est que ton toucher dépasse déjà le plafond et que celui de ta pièce est en partie perdu. Renvoie le texte, ou nil.
function ns:UpgradeContext(id)
  local link = "wfo:" .. tostring(id)
  local loc = ns.GetEquipLoc(link)
  local slots = loc and ns.LOC_SLOTS[loc]
  if not (slots and #slots == 1) then return nil end
  local cur = self:Equipped().links[slots[1]]
  if not cur then return nil end
  local key = self:GetProfileKey()
  local ic = self:ScoreItem(link, { profileKey = key, intrinsic = true })
  local iw = self:ScoreItem(cur, { profileKey = key, intrinsic = true })
  if not (ns.isNum(ic) and ns.isNum(iw)) or ic > iw + 0.05 then return nil end
  if (self:HitOf(cur) or 0) <= 0 then return nil end
  -- Le toucher doit vraiment être la cause : profil avec plafond de toucher, pas de bonus d'ensemble en jeu,
  -- et ta pièce perd bien de la valeur une fois le toucher au-dessus du plafond compté
  local profile = self:GetProfile()
  if not profile.hit then return nil end
  if math.abs(self:SetDelta(link, slots, key) or 0) > 0.05 then return nil end
  local real = self:ScoreItem(cur, { slot = slots[1], replacedHit = self:HitOf(cur), replacedExp = self:ExpOf(cur), profileKey = key })
  if not (ns.isNum(real) and real < iw - 0.05) then return nil end
  return "Dans l'absolu, ta pièce vaut plus que celle-ci ; celle-ci rapporte plus seulement parce que ton toucher dépasse déjà le plafond et qu'une partie du toucher de ta pièce est perdue."
end

-- Style d'armes à respecter pour cette spé, ou nil : « 2h » quand tu portes une arme à deux mains, « dw » si tu sais
-- manier deux armes, « shield » ; rien quand une spé à deux armes ou à bouclier porte une arme à deux mains
function ns:WeaponStyle(key)
  local style = ns.PROFILES[key] and ns.PROFILES[key].weapons
  if not style then return nil end
  local mh = self:Equipped().links[16]
  local twoHanded = mh and ns.TWOH_LOCS[ns.GetEquipLoc(mh) or ""] and true or false
  if style == "2h" then return twoHanded and style or nil end
  if twoHanded or (style == "dw" and not self:CanDW()) then return nil end
  return style
end
function ns:CompareRaw(link, key)
  local equipLoc = ns.GetEquipLoc(link)
  if not equipLoc then return nil end
  if ns.IsExcludedLoc(equipLoc) then return nil end
  local slots = ns.LOC_SLOTS[equipLoc]
  if not (slots or ns.TWOH_LOCS[equipLoc] or ns.MH_LOCS[equipLoc] or ns.OH_LOCS[equipLoc]) then return nil end
  -- Stats illisibles (objet pas encore chargé par le client) : pas comparable plutôt qu'un score de 0
  if not self:GetItemStatTable(link) then return nil end
  local e = self:Equipped()
  local function eq(slot) return e.links[slot] end
  -- Objet unique que tu portes déjà : jamais proposé une deuxième fois à l'autre doigt, bijou ou main
  local id = tonumber(tostring(link):match("^wfo:(%d+)") or tostring(link):match("item:(%d+)"))
  local d = id and ns.DBItem(id)
  local function twin(l) return l ~= nil and (l == link or d ~= nil and d.unique and tonumber(tostring(l):match("item:(%d+)")) == id) end
  -- Même famille « Unique - Équipé » qu'un objet porté (deux chevalières des Guetteurs…) : il ne peut que le remplacer
  local function clash(l)
    local o = l and tonumber(tostring(l):match("item:(%d+)"))
    return o ~= nil and id ~= nil and ns.ItemClash(id, o)
  end
  local function score(l, slot, replaced)
    if not l then return 0 end
    return self:ScoreItem(l, { slot = slot, replacedHit = self:HitOf(replaced), replacedExp = self:ExpOf(replaced), profileKey = key }) or 0
  end

  -- Style d'armes de la spé (même règle que les améliorations et le meilleur set des sacs) : une spé à arme à deux mains
  -- qui en porte une ne se voit pas conseiller une arme à une main (ses poids ne savent pas comparer les deux), une spé
  -- à deux armes ou à bouclier pas d'arme à deux mains. L'objet que tu portes reste toujours noté.
  local style = self:WeaponStyle(key)
  if style and link ~= eq(16) and link ~= eq(17) then
    if style == "2h" then
      if ns.MH_LOCS[equipLoc] or ns.OH_LOCS[equipLoc] then return nil end
    elseif ns.TWOH_LOCS[equipLoc] then return nil
    elseif style == "dw" and ns.OH_LOCS[equipLoc] and equipLoc ~= "INVTYPE_WEAPONOFFHAND" then return nil
    elseif style == "shield" and ns.OH_LOCS[equipLoc] and equipLoc ~= "INVTYPE_SHIELD" then return nil end
  end

  if slots and #slots == 1 then
    local s = slots[1]
    local cur = eq(s)
    return score(link, s, cur) + self:SetDelta(link, { s }, key), score(cur, s, cur), ns.SLOT_NAMES[s]
  elseif slots and #slots == 2 then
    local a, b = eq(slots[1]), eq(slots[2])
    if twin(a) or twin(b) then
      local v = score(link, slots[1], link)
      return v, v, "porté"
    end
    local ca, cb = clash(a), clash(b)
    if ca or cb then
      local s, cur = ca and slots[1] or slots[2], ca and a or b
      if self:IsLocked(s) then return nil end
      return score(link, s, cur) + self:SetDelta(link, { s }, key), score(cur, s, cur), ns.SLOT_NAMES[s]
    end
    -- Emplacement verrouillé : son objet reste en place, seul l'autre peut être remplacé (les deux : rien)
    local la, lb = self:IsLocked(slots[1]), self:IsLocked(slots[2])
    if la and lb then return nil end
    local sa, sb = score(a, slots[1], a), score(b, slots[2], b)
    local worst, worstScore, worstSlot = a, sa, slots[1]
    if la or (not lb and sb < sa) then worst, worstScore, worstSlot = b, sb, slots[2] end
    return score(link, worstSlot, worst) + self:SetDelta(link, { worstSlot }, key), worstScore, ns.SLOT_NAMES[worstSlot]
  elseif ns.TWOH_LOCS[equipLoc] then
    local mh, oh = eq(16), eq(17)
    local old = score(mh, 16, mh) + score(oh, 17, oh)
    local repHit = self:HitOf(mh) + self:HitOf(oh)
    local new = (self:ScoreItem(link, { slot = 16, replacedHit = repHit, replacedExp = self:ExpOf(mh) + self:ExpOf(oh), profileKey = key }) or 0) + self:SetDelta(link, { 16, 17 }, key)
    return new, old, "deux mains"
  elseif ns.MH_LOCS[equipLoc] then
    local mh, oh = eq(16), eq(17)
    if mh and mh ~= link and ns.TWOH_LOCS[ns.GetEquipLoc(mh) or ""] and not self:IsLocked(16) then
      -- Arme à deux mains portée : l'arme à une main va avec la meilleure main gauche de tes sacs ou de ta banque
      -- (sinon elle sortirait toujours perdante face à l'arme entière)
      local other = not self:IsLocked(17) and self:_BestHand(17, link)
      local new = score(link, 16, mh) + (other and score(other, 17, nil) or 0) + self:SetDelta(link, { 16, 17 }, key)
      return new, score(mh, 16, mh), "deux mains"
    end
    local new, old, where = score(link, 16, mh) + self:SetDelta(link, { 16 }, key), score(mh, 16, mh), ns.SLOT_NAMES[16]
    -- Deux armes : une arme à une main peut aussi aller en main gauche (on garde le meilleur gain)
    local ohLoc = oh and ns.GetEquipLoc(oh)
    if equipLoc == "INVTYPE_WEAPON" and link ~= mh and self:CanDW() and style ~= "shield" and not (mh and ns.TWOH_LOCS[ns.GetEquipLoc(mh) or ""])
       and (not oh or ohLoc == "INVTYPE_WEAPON" or ohLoc == "INVTYPE_WEAPONOFFHAND") and not self:IsLocked(17) then
      if oh == link or d and d.unique and (twin(oh) or twin(mh)) then
        local v = score(link, 17, link)
        return v, v, "porté"
      end
      local n2, o2 = score(link, 17, oh) + self:SetDelta(link, { 17 }, key), score(oh, 17, oh)
      if self:IsLocked(16) or n2 - o2 > new - old then new, old, where = n2, o2, ns.SLOT_NAMES[17] end
    end
    return new, old, where
  elseif ns.OH_LOCS[equipLoc] then
    -- Arme de main gauche seule : il faut savoir manier deux armes
    if equipLoc == "INVTYPE_WEAPONOFFHAND" and not self:CanDW() then return nil end
    local mh = eq(16)
    if mh and ns.TWOH_LOCS[ns.GetEquipLoc(mh) or ""] then
      -- Arme à deux mains portée : la main gauche va avec la meilleure arme à une main de tes sacs ou de ta banque
      local other = not self:IsLocked(16) and self:_BestHand(16, link)
      return score(link, 17, mh) + (other and score(other, 16, nil) or 0) + self:SetDelta(link, { 16, 17 }, key), score(mh, 16, mh), "deux mains"
    end
    local oh = eq(17)
    return score(link, 17, oh) + self:SetDelta(link, { 17 }, key), score(oh, 17, oh), ns.SLOT_NAMES[17]
  end
  return nil
end

-- Meilleure pièce de tes sacs ou de ta banque pour la main droite (une main seulement) ou la main gauche, hors « except » ;
-- gardée jusqu'au prochain changement des sacs ou de l'équipement
function ns:_HandSig()
  local t = {}
  for _, slot in ipairs({ 16, 17 }) do
    local n = 0
    for _, o in ipairs(self:OwnedForSlot(slot) or {}) do
      if not (slot == 16 and ns.TWOH_LOCS[ns.GetEquipLoc(o.link) or ""]) then t[#t + 1] = o.link; n = n + 1 end
      if n >= 2 then break end
    end
    t[#t + 1] = "|"
  end
  return table.concat(t)
end
function ns:_BestHand(slot, except)
  local c = self._bestHand
  if not c or c.gen ~= self.gen or c.bags ~= self._bags then c = { gen = self.gen }; self._bestHand = c; self._handSig = self:_HandSig() end
  local k = slot .. ":" .. tostring(except)
  if c[k] == nil then
    c[k] = false
    for _, o in ipairs(self:OwnedForSlot(slot) or {}) do
      if o.link ~= except and not (slot == 16 and ns.TWOH_LOCS[ns.GetEquipLoc(o.link) or ""]) then c[k] = o.link; break end
    end
    c.bags = self._bags
  end
  return c[k] or nil
end

-- Objets écartés (24/12/2026, « liste noire ») : un objet que tu ne veux pas (introuvable, trop cher, pas ton goût) sort de
-- tes conseils : plus de rang, plus de gain, plus de flèche, plus proposé dans les listes. Par personnage. Rien n'est
-- supprimé : la fiche de l'objet et Réglages › Équipement le remettent.
-- Rangés dans WFO_DB.itemsOff (le premier nom, « blocked », était celui d'un ancien relevé effacé à chaque connexion :
-- les objets écartés repartaient au /reload ; corrigé le 24/12/2026, Main.lua les déplace).
-- Écarter tout un boss ou tout un donjon (24/12/2026) : WFO_DB.sourcesOff[personnage]["d:zone:pnj"] ou ["d:zone"] ; tout
-- son butin sort des conseils d'un coup, sans toucher à la liste des objets.
local function charTable(self, name)
  if not (self.db and self.charKey) then return {} end
  self.db[name] = type(self.db[name]) == "table" and self.db[name] or {}
  local b = self.db[name][self.charKey]
  if type(b) ~= "table" then b = {}; self.db[name][self.charKey] = b end
  return b
end
function ns:Blocked() return charTable(self, "itemsOff") end
function ns:BlockedSources() return charTable(self, "sourcesOff") end
-- Clé d'un boss (zone et pnj) ou d'un donjon entier (zone seule)
function ns.SourceKey(zid, npc) return "d:" .. tostring(zid) .. (npc and (":" .. tostring(npc)) or "") end
function ns:IsSourceBlocked(zid, npc)
  local all = self.db and self.db.sourcesOff
  local b = all and self.charKey and all[self.charKey]
  if not b then return false end
  return b[ns.SourceKey(zid)] == true or (npc ~= nil and b[ns.SourceKey(zid, npc)] == true) or false
end
local srcOff, srcAny -- [objet] = vrai ou faux, refait quand la liste change ; srcAny : au moins un boss ou donjon écarté
function ns:SetSourceBlocked(zid, npc, on)
  if not (zid and self.db and self.charKey) then return end
  self:BlockedSources()[ns.SourceKey(zid, npc)] = on and true or nil
  srcOff, srcAny = nil, nil
  self._slotRanks = nil
  if self._rankIdx then self._rankIdx.heads, self._rankIdx.headHands = nil, nil end -- (le choix suivant des guides prend la place)
  self.valGen = (self.valGen or 0) + 1
end
function ns:IsBlocked(id)
  if id == nil or not (self.db and self.charKey) then return false end
  local all = self.db.itemsOff
  local b = all and all[self.charKey]
  if b and b[id] == true then return true end
  if srcAny == nil or srcOff == nil or srcOff.who ~= self.charKey then
    local s = self.db.sourcesOff and self.db.sourcesOff[self.charKey]
    srcAny, srcOff = (type(s) == "table" and next(s) ~= nil) or false, { who = self.charKey }
  end
  if not srcAny then return false end
  local off = srcOff[id]
  if off == nil then
    off = false
    local d = ns.DBItem and ns.DBItem(id)
    local kind, zid, npc = ns.ParseSource(d and d.src)
    if kind == "d" and zid ~= "" then off = self:IsSourceBlocked(zid, npc ~= "" and npc or nil) end
    srcOff[id] = off
  end
  return off
end
function ns:SetBlocked(id, on)
  if not ns.isNum(id) or not (self.db and self.charKey) then return end
  self:Blocked()[id] = on and true or nil
  self._slotRanks = nil -- (classements et comparaisons à refaire)
  if self._rankIdx then self._rankIdx.heads, self._rankIdx.headHands = nil, nil end -- (le choix suivant des guides prend la place)
  self.valGen = (self.valGen or 0) + 1
end
-- Gain (en %) d'un objet par rapport à l'équipement porté ; nil si pas comparable
function ns:UpgradeGain(link, key)
  if self:IsBlocked(ns.GetItemID(link)) then return nil end -- (objet écarté : jamais un conseil)
  local new, old, where = self:CompareToEquipped(link, key)
  if not isNum(new) or where == "porté" then return nil end
  local diff = new - (old or 0)
  local pct = (old and old > 0) and (diff / old * 100) or (diff > 0 and self:GainPct(diff, 0, key) or 0)
  return diff, pct, where
end

---------------------------------------------------------------------------
-- Enchantements et niveau d'objet de l'équipement porté
---------------------------------------------------------------------------
-- Emplacements enchantables dans Forever (tête et jambes : arcanums ; épaules : inscriptions)
ns.ENCHANT_SLOTS = { [1] = true, [2] = true, [3] = true, [5] = true, [7] = true, [8] = true, [9] = true, [10] = true, [15] = true, [16] = true }

function ns:IsEnchantable(slot, link)
  if ns.ENCHANT_SLOTS[slot] then return true end
  local loc = ns.GetEquipLoc(link)
  if slot == 17 then return loc ~= nil end -- arme, bouclier ou objet tenu (« Enchanter main gauche »)
  if slot == 18 then
    -- lunette : arcs, fusils et arbalètes ; pas les baguettes (même emplacement INVTYPE_RANGEDRIGHT, sous-classe 19)
    local i = info(link)
    return (loc == "INVTYPE_RANGED" or loc == "INVTYPE_RANGEDRIGHT") and not (i and i.sub == 19)
  end
  return false
end

function ns:MissingEnchants()
  local e = self:Equipped()
  local list = {}
  for slot = 1, 18 do
    local link = e.links[slot]
    -- Seulement s'il existe quelque chose d'utile pour ta spé (épaules d'un chasseur : seulement des résistances)
    if link and self:IsEnchantable(slot, link) and ns.GetEnchantID(link) == 0 then
      local ok, best, score = pcall(self.BestEnchant, self, slot, link)
      -- Lunette : dégâts à distance, non comptés en stats mais toujours utiles
      if slot == 18 or not ok or (best and (score or 0) > 0) then list[#list + 1] = slot end
    end
  end
  return list
end

function ns:AverageItemLevel()
  local e = self:Equipped()
  local sum, n = 0, 0
  for slot = 1, 18 do
    if slot ~= 4 then
      local link = e.links[slot]
      local lvl = link and ns.GetItemLevel(link)
      if lvl then
        local w = (slot == 16 and ns.TWOH_LOCS[ns.GetEquipLoc(link) or ""]) and 2 or 1
        sum, n = sum + lvl * w, n + w
      end
    end
  end
  return n > 0 and sum / n or 0
end
