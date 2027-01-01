local ADDON, ns = ...

-- Confort : infobulles. Bonus verts raccourcis, désenchantement, recettes, compétence des herbes et des filons, infobulle
-- à la souris, cible des joueurs. Comportements étudiés dans OneForAll (GPL-3), écrits ici pour FORGEVER. Les lignes sur
-- un objet passent par Tooltip.lua (ns.TOOLTIP_EXTRA) : même titre « FORGEVER », même ordre, rien en double.
-- En combat, le jeu cache des textes aux addons (valeurs « secrètes ») : ils ne sont jamais lus ni comparés.

local CORNERS = {
  { "TOPLEFT", "En haut à gauche" }, { "TOP", "En haut" }, { "TOPRIGHT", "En haut à droite" },
  { "BOTTOMLEFT", "En bas à gauche" }, { "BOTTOM", "En bas" }, { "BOTTOMRIGHT", "En bas à droite" },
}

ns.ConfortDefine("infobulles", "Objets", {
  { key = "shortStats", label = "Bonus verts en version courte", desc = "« Équipé : Augmente de 1 % vos chances de toucher » devient « +1 % Toucher ». Les lignes que l'addon ne connaît pas restent telles quelles.", def = false, ofa = "shortStats" },
  { key = "tipItemLevel", label = "Niveau d'objet", desc = "Le niveau de la pièce, dans son infobulle.", def = false, ofa = "tipItemLevel" },
  { key = "deValue", label = "Valeur du désenchantement", desc = "Ce que rapportent en moyenne ses composants à l'hôtel des ventes. Une estimation, avec tes prix.", def = false, ofa = "deValue" },
  { key = "tipPrices", label = "Prix au marchand et à l'hôtel des ventes", desc = "Ce que l'objet rapporte au marchand et à l'hôtel des ventes, à la pièce et pour la pile, et où l'acheter moins cher.", def = true },
  { key = "tipCraft", label = "Coût de fabrication et bénéfice", desc = "Sur un objet que tu sais fabriquer : ce que coûtent ses composants, et ce qu'il te rapporte.", def = true },
  { key = "tipOnePrice", parent = "tipPrices", label = "Un seul prix au marchand", desc = "La ligne « Prix de vente » du jeu laisse sa place à la ligne « Marchand » de FORGEVER, qui donne le prix d'une pièce puis celui de la pile.", def = true },
  { key = "sellWhere", label = "Où vendre l'équipement", desc = "Marchand ou hôtel des ventes, le plus rentable. Compte aussi ce qu'un enchanteur paierait pour les composants.", def = false },
  { key = "deMats", label = "Composants du désenchantement", desc = "Ce que l'objet peut donner, et avec quelles chances (celles de WoW Classic, corrigées par tes résultats).", def = false, ofa = "deMats" },
  { key = "deLearn", label = "Apprendre de tes désenchantements", desc = "Les chances et la valeur se corrigent d'après ce que tu obtiens vraiment en désenchantant.", def = true,
    more = { { key = "deForget", kind = "action", button = "Oublier…", run = function() ns.DisenchantAskForget() end } } },
  { key = "recipeTip", label = "Qui connaît cette recette", desc = "Sur un plan, une formule ou un patron : toi, tes personnages et les artisans de ta guilde.", def = false, ofa = "recipeTip" },
  { key = "bossDrops", label = "D'où vient l'objet", desc = "Le boss qui le donne, ou la quête, le marchand… même quand le score n'est pas affiché.", def = false, ofa = "bossDrops", ofaDef = true },
  { key = "questLeftTip", label = "Objet de quête : à garder ou à supprimer", desc = "Dit dans l'infobulle si ses quêtes sont finies ou abandonnées (tu peux le supprimer), ou pour quelle quête il sert encore.", def = false,
    hide = function() return not ns.QuestLeftover end }, -- (module Sacs décoché : l'interrupteur ne ferait rien)
  { key = "ownBetter", label = "Tu possèdes mieux", desc = "Dit dans l'infobulle quand une pièce de tes sacs ou de ta banque est meilleure pour ta spé.", def = false, ofa = "gearValue", ofaDef = true },
  { key = "crateTip", label = "Caisses et commissions", desc = "Le lot le moins cher d'une caisse détournée, si ton personnage a déjà fait une commission d'artisan, et ce que peut contenir la caisse de Terremine.", def = false },
  { key = "hideAppearance", label = "Cacher « Apparence non collectée »", desc = "Retire cette ligne du jeu dans l'infobulle des objets.", def = false, ofa = "hideAppearance" },
})
ns.ConfortDefine("infobulles", "Dans le monde", {
  { key = "nodeSkillTip", label = "Compétence des herbes et des filons", desc = "Au survol : le niveau de métier qu'il faut pour les récolter, et le tien.", def = false, ofa = "nodeSkillTip", ofaDef = true },
  { key = "unitTarget", label = "Cible des joueurs", desc = "Au survol d'un joueur : qui il a pris pour cible.", def = false, ofa = "unitTarget" },
  { key = "mailIconSales", changed = function() if ns._MailIconSync then ns._MailIconSync() end end, label = "Tes ventes sur la lettre de la minicarte", desc = "Au survol de la lettre du jeu : tes ventes en route, leur montant et la somme, et les objets qui t'attendent à la boîte.", def = true }, -- (allumé pour tous : « les infos sur la lettre doivent être on pour tout le monde », 29/12/2026)
  { key = "mailIconKeep", parent = "mailIconSales", label = "Garder la lettre tant qu'il reste du courrier", desc = "Courrier lu mais pas ramassé : la lettre reste, avec ce qu'il y a dedans.", def = true, changed = function() if ns._MailIconSync then ns._MailIconSync() end end },
})
-- Lettre du jeu près de la minicarte (29/12/2026, « j'aimerais que la somme et les ventes soient affichées sur la lettre
-- du jeu officiel ») : nos lignes s'ajoutent à l'infobulle du jeu, après la sienne (HookScript : rien n'est remplacé).
do
  local hooked = false
  local function mailFrame()
    local c = type(MinimapCluster) == "table" and MinimapCluster.IndicatorFrame
    local f = type(c) == "table" and c.MailFrame or nil
    if type(f) ~= "table" then f = _G["MiniMapMailFrame"] end
    return type(f) == "table" and type(f.HookScript) == "function" and f or nil
  end
  local function onEnter(self)
    if not (ns.db and ns:ConfortOn("mailIconSales") and ns.SalesTip) then return end
    local ok, o = pcall(function() return ns.SalesPending and ns:SalesPending() end)
    o = ok and o or nil
    -- (y a-t-il quelque chose à dire ? des ventes, des marques d'un maître de guerre, ou des objets restés à la boîte)
    local items = false
    local okS, a, b, c = pcall(GetLatestThreeSenders or function() end)
    if okS and ns.BattleMailMark then for _, s in ipairs({ a or false, b or false, c or false }) do if s and ns.BattleMailMark(s) then items = true end end end
    local okR, r = pcall(ns.MyInventory, ns)
    if okR and type(r) == "table" and ((type(r.mail) == "table" and next(r.mail)) or (type(r.mailWait) == "table" and next(r.mailWait))) then items = true end
    if not (o or items) then return end
    local tt = GameTooltip
    -- (lettre gardée par nous, courrier déjà lu : le jeu écrirait « courrier non lu » ; notre titre à la place)
    local read = type(HasNewMail) == "function" and not HasNewMail()
    if read then
      tt:SetOwner(self, "ANCHOR_BOTTOMLEFT")
      if tt.ClearLines then tt:ClearLines() end
      ns.TrAdd(tt, "Courrier à ramasser", 1, 0.82, 0); tt:AddLine(" ")
    elseif not (tt.IsOwned and tt:IsOwned(self)) then tt:SetOwner(self, "ANCHOR_BOTTOMLEFT") else tt:AddLine(" ") end
    local wrote = o and ns.SalesTip(tt, o)
    if items and ns.MailItemsTip then pcall(ns.MailItemsTip, tt, wrote and true or false) end
    tt:Show()
  end
  ns._MailIconTip = onEnter -- (tests)
  local function hook()
    if hooked then return end
    local f = mailFrame()
    if not f then return end
    hooked = pcall(f.HookScript, f, "OnEnter", onEnter)
  end
  ns._MailIconHook = hook
  -- La lettre reste tant qu'il y a quelque chose à ramasser (29/12/2026, « j'ai lu ma boîte sans ramasser mais la lettre a
  -- disparu, il faudrait la laisser avec ce qui est dedans ») : le jeu ne la montre que pour du courrier non lu. Courrier
  -- lu mais de l'argent ou des objets restés dedans (relevés à l'ouverture de la boîte) : on la remontre ; plus rien : on
  -- la recache, seulement si c'est nous qui l'avions montrée.
  local kept = false
  -- Au-dessus de la carte (30/12/2026, capture : boîte pleine de marques, pas de lettre ; minicarte carrée) : la lettre du
  -- jeu est au coin haut gauche, que la carte carrée recouvre. Son cadre passe devant la carte, jamais derrière.
  local function raise(f)
    local c = type(MinimapCluster) == "table" and MinimapCluster.IndicatorFrame
    if type(c) ~= "table" then c = f end
    if not (type(Minimap) == "table" and Minimap.GetFrameLevel and c.GetFrameLevel and c.SetFrameLevel) then return end
    local okM, lm = pcall(Minimap.GetFrameLevel, Minimap)
    local okC, lc = pcall(c.GetFrameLevel, c)
    if okM and okC and ns.isNum(lm) and ns.isNum(lc) and lc <= lm + 5 then pcall(c.SetFrameLevel, c, lm + 10) end
    local okS, sm = pcall(Minimap.GetFrameStrata, Minimap)
    if okS and ns.isStr(sm) and c.GetFrameStrata and c.SetFrameStrata and c:GetFrameStrata() ~= sm then
      local ORDER = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5 }
      if (ORDER[c:GetFrameStrata()] or 9) < (ORDER[sm] or 0) then pcall(c.SetFrameStrata, c, sm) end
    end
  end
  -- Notre lettre (30/12/2026, deuxième capture : « j'ai du courrier dans la boîte, déjà lu, mais pas d'enveloppe ») : la sonde
  -- a répondu que la lettre du jeu est montrée, devant la carte, opaque… et qu'on ne la voit pas. On ne compte plus sur
  -- elle : une lettre à nous, devant tout ce qui touche à la minicarte, avec la même infobulle.
  -- (30/12/2026, « l'enveloppe doit être exactement la même que celle du jeu officiel », « et au même endroit que si
  -- c'était la vraie ») : son dessin est recopié sur celui de la lettre du jeu (même image, même découpe, même taille),
  -- à défaut l'image officielle de la lettre de la minicarte ; elle occupe le cadre même de la lettre du jeu. Dessin ou
  -- place introuvables : pas de lettre approchante, rien n'est posé (et c'est noté dans la sonde).
  local own
  local function iconDrawn(f)
    local ic = _G["MiniMapMailIcon"]
    if type(ic) ~= "table" then ic = type(f) == "table" and rawget(f, "MailIcon") or nil end
    if type(ic) ~= "table" then return nil end -- (pas su)
    local function g(m) if type(ic[m]) == "function" then local ok, v = pcall(ic[m], ic); if ok then return v end end end
    local a = g("GetAlpha")
    return g("IsVisible") and true and not (ns.isNum(a) and a < 0.05) or false
  end
  local MAIL_ART = "UI-HUD-Minimap-Mail-Up" -- (image de la lettre de la minicarte, interface du jeu)
  local function gameIcon(f)
    local ic = _G["MiniMapMailIcon"]
    if type(ic) ~= "table" then ic = type(f) == "table" and rawget(f, "MailIcon") or nil end
    return type(ic) == "table" and ic or nil
  end
  local function call(o, m)
    if type(o) == "table" and type(o[m]) == "function" then return pcall(o[m], o) end
    return false
  end
  -- Le dessin de la lettre du jeu, recopié ; rend sa largeur et sa hauteur, ou nil s'il est introuvable
  local function copyArt(tex, f)
    local ic = gameIcon(f)
    local done = false
    local okA, atlas = call(ic, "GetAtlas")
    if okA and ns.isStr(atlas) and atlas ~= "" then done = ns.GameArt and ns.GameArt(tex, atlas) or false end
    if not done then
      local okT, file = call(ic, "GetTexture")
      if okT and file ~= nil and file ~= "" then
        tex:SetTexture(file)
        local okC, a, b, c, d, e, g, h, i = call(ic, "GetTexCoord")
        if okC and ns.isNum(a) then pcall(tex.SetTexCoord, tex, a, b, c, d, e, g, h, i) end
        done = true
      end
    end
    if not done then done = ns.GameArt and ns.GameArt(tex, MAIL_ART) or false end
    if not done then return nil end
    local okW, w = call(ic, "GetWidth")
    local okH, h = call(ic, "GetHeight")
    if okW and okH and ns.isNum(w) and ns.isNum(h) and w >= 4 and h >= 4 then return w, h end
    local okI, info = pcall(function() return C_Texture.GetAtlasInfo(MAIL_ART) end)
    if okI and type(info) == "table" and ns.isNum(info.width) and ns.isNum(info.height) then return info.width, info.height end
    return 19.5, 15 -- (taille de cette image dans l'interface du jeu)
  end
  local function letter(show, f, unread)
    if not show then if own then own:Hide() end return end
    if type(Minimap) ~= "table" then return end
    if not own then
      own = CreateFrame("Button", nil, Minimap)
      own.t = own:CreateTexture(nil, "OVERLAY")
      own:SetScript("OnEnter", function(self)
        if type(HasNewMail) == "function" and HasNewMail() then
          GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
          if GameTooltip.ClearLines then GameTooltip:ClearLines() end
          GameTooltip:AddLine(ns.isStr(HAVE_MAIL) and HAVE_MAIL or ns.FrEn("Tu as du courrier non lu", "You have unread mail"), 1, 1, 1)
          GameTooltip:Show()
        end
        onEnter(self)
      end)
      own:SetScript("OnLeave", function() GameTooltip:Hide() end)
      ns._MailOwnLetter = own -- (tests)
    end
    if own.SetFrameStrata then pcall(own.SetFrameStrata, own, "MEDIUM") end
    local okL, lm = pcall(Minimap.GetFrameLevel, Minimap)
    if own.SetFrameLevel then pcall(own.SetFrameLevel, own, (okL and ns.isNum(lm) and lm or 1) + 20) end
    -- Le même dessin que la lettre du jeu, sinon rien
    local w, h = copyArt(own.t, f)
    if not w then own.why = "art"; own:Hide() return end
    -- La place même de la lettre du jeu : son cadre, et son dessin là où il est dans ce cadre
    local okX, x = call(f, "GetLeft")
    local okY, y = call(f, "GetTop")
    if not (okX and okY and ns.isNum(x) and ns.isNum(y)) then own.why = "place"; own:Hide() return end
    local okW, fw = call(f, "GetWidth")
    local okH, fh = call(f, "GetHeight")
    own:SetSize(okW and ns.isNum(fw) and fw >= 4 and fw or w, okH and ns.isNum(fh) and fh >= 4 and fh or h)
    own:ClearAllPoints()
    if not pcall(own.SetPoint, own, "TOPLEFT", f, "TOPLEFT", 0, 0) then own.why = "place"; own:Hide() return end
    local ic = gameIcon(f)
    local okL, il = call(ic, "GetLeft")
    local okT, it = call(ic, "GetTop")
    own.t:ClearAllPoints(); own.t:SetSize(w, h)
    if okL and okT and ns.isNum(il) and ns.isNum(it) then own.t:SetPoint("TOPLEFT", own, "TOPLEFT", il - x, it - y)
    else own.t:SetPoint("CENTER") end
    own.why, own.at = nil, "game"
    own.unread = unread and true or false
    own:Show()
  end
  -- Ce que le jeu répond vraiment, gardé dans la sauvegarde pour vérifier (lu par moi, jamais montré)
  local function probe(f, want, unread)
    local function g(o, m) if type(o) == "table" and type(o[m]) == "function" then local ok, v = pcall(o[m], o); if ok then return v end end end
    local c = type(MinimapCluster) == "table" and MinimapCluster.IndicatorFrame or nil
    ns.db.mailProbe = { t = time(), unread = unread and true or false, want = want and true or false, shown = g(f, "IsShown") and true or false,
      visible = g(f, "IsVisible") and true or false, level = g(f, "GetFrameLevel"), strata = g(f, "GetFrameStrata"), left = g(f, "GetLeft"), top = g(f, "GetTop"),
      alpha = g(f, "GetAlpha"), boxShown = g(c, "IsShown") and true or false, boxLevel = g(c, "GetFrameLevel"), boxStrata = g(c, "GetFrameStrata"),
      mapLevel = g(Minimap, "GetFrameLevel"), mapStrata = g(Minimap, "GetFrameStrata"), mapLeft = g(Minimap, "GetLeft"), mapTop = g(Minimap, "GetTop"),
      square = ns:ConfortOn("mmSquare") and true or false, name = g(f, "GetName"),
      w = g(f, "GetWidth"), h = g(f, "GetHeight"), icon = iconDrawn(f), ours = own ~= nil and (own:IsShown() and true or own.why) or false }
  end
  local function sync()
    local f = mailFrame()
    if not (f and ns.db and type(HasNewMail) == "function") then return end
    -- (réglages coupés et rien de gardé par nous : on ne touche ni à la lettre du jeu ni à la sauvegarde)
    if not kept and not (ns:ConfortOn("mailIconSales") and ns:ConfortOn("mailIconKeep")) then letter(false, f, false) return end
    raise(f)
    if HasNewMail() then
      kept = false
      -- (courrier non lu : le jeu s'en occupe ; sa lettre pas dessinée : la nôtre à sa place)
      letter(ns:ConfortOn("mailIconSales") and ns:ConfortOn("mailIconKeep") and iconDrawn(f) == false, f, true)
      probe(f, false, true)
      return
    end
    local want = false
    if ns:ConfortOn("mailIconSales") and ns:ConfortOn("mailIconKeep") then
      local ok, o = pcall(function() return ns.SalesPending and ns:SalesPending() end)
      if ok and type(o) == "table" and (o.here or 0) > 0 then want = true end
      local okR, r = pcall(ns.MyInventory, ns)
      if okR and type(r) == "table" and ((type(r.mail) == "table" and next(r.mail)) or (type(r.mailWait) == "table" and next(r.mailWait))) then want = true end
    end
    letter(want, f, false)
    if not (want or kept) then probe(f, false, false) return end
    kept = want
    pcall(f.SetShown, f, want)
    local c = type(MinimapCluster) == "table" and MinimapCluster.IndicatorFrame
    if type(c) == "table" and type(rawget(c, "Layout") or (getmetatable(c) and c.Layout)) == "function" then pcall(c.Layout, c) end
    -- (une lettre que le jeu avait rendue transparente ou cachée avec son cadre : remontrée entière)
    if want then
      if type(c) == "table" and c.Show then pcall(c.Show, c) end
      if f.SetAlpha then pcall(f.SetAlpha, f, 1) end
    end
    probe(f, want, false)
  end
  ns._MailIconSync = sync
  local w = CreateFrame("Frame")
  for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "UPDATE_PENDING_MAIL", "MAIL_INBOX_UPDATE", "MAIL_CLOSED" }) do pcall(w.RegisterEvent, w, e) end
  w:SetScript("OnEvent", function()
    hook()
    -- (après le relevé de la boîte et la mise à jour du jeu)
    if C_Timer and C_Timer.After then C_Timer.After(0.3, sync) else sync() end
  end)
end
ns.ConfortDefine("infobulles", "Infobulle à la souris", {
  { key = "tipMouse", label = "Infobulles à côté de la souris", desc = "Au lieu du coin de l'écran. La liste règle de quel côté elles se placent.", def = false, ofa = "tipMouse",
    more = { { key = "tipMousePos", kind = "choice", options = CORNERS, def = "BOTTOMRIGHT", ofa = "tipMousePos", ofaDef = "BOTTOMRIGHT" } } },
  { key = "tipMouseNoDungeon", parent = "tipMouse", label = "Pas en donjon ni en raid", desc = "Là, elles restent à leur place habituelle.", def = false, ofa = "tipMouseNoDungeon" },
  { key = "tipMouseNoPvP", parent = "tipMouse", label = "Pas en champ de bataille", desc = "Là aussi, la place habituelle.", def = false, ofa = "tipMouseNoPvP" },
  { key = "tipMouseNoCombat", parent = "tipMouse", label = "Pas en combat", desc = "Elles reviennent à la souris après le combat.", def = false, ofa = "tipMouseNoCombat" },
  { key = "tipMouseNoFade", parent = "tipMouse", label = "Sans fondu", desc = "L'infobulle disparaît tout de suite quand la souris s'en va.", def = false, ofa = "tipMouseNoFade" },
})
-- Déjà dans l'addon : les mêmes réglages que la page Options, réunis ici
ns.ConfortDefine("equip", "Dans tes sacs", {
  { key = "bagArrows", opt = "bagArrows", label = "Flèche sur les améliorations", desc = "Flèche verte sur les objets de tes sacs qui t'améliorent." },
  { key = "arrowTiers", parent = "bagArrows", label = "Flèche jaune pour une armure plus légère", desc = "Le vert reste pour le meilleur type d'armure de ta classe. Aussi sur les récompenses de quête.", def = false, ofa = "arrowTiers" },
  { key = "setArrows", opt = "setArrows", parent = "bagArrows", label = "Flèche bleue pour tes autres spés", desc = "Sur un objet qui améliore l'équipement enregistré d'une autre spé ; deux flèches, verte et bleue, quand il améliore aussi ta spé." },
}, 10)
ns.ConfortDefine("equip", "Ton équipement", {
  { key = "blockedList", kind = "action", button = "Liste…", label = "Objets écartés", desc = "Les objets que tu ne veux plus te faire conseiller, pour ce personnage. Pour en écarter un : sa fiche, « Ne plus me le conseiller ».",
    run = function() ns:ShowConfortList("blocked") end },
  { key = "scoreEffects", opt = "scoreEffects", label = "Compter les effets des objets", desc = "Les dégâts d'un effet (éclair d'une arme, attaque en plus d'un bijou) entrent dans la note de l'objet.",
    tip = "Une estimation : les dégâts moyens de l'effet, comptés comme des dégâts d'arme. Les autres effets (étourdir, ralentir, soigner) ne sont pas notés.",
    changed = function() ns._slotRanks = nil; ns.valGen = (ns.valGen or 0) + 1; if ns.RefreshHub then pcall(ns.RefreshHub, ns) end end },
  { key = "charSheet", opt = "charSheet", label = "Fiche du personnage enrichie", desc = "Une étoile sur tes meilleures pièces et l'enchantement de chaque pièce à côté.",
    tip = "Enchantement en vert : le meilleur ; en or : il existe mieux ; en rouge : il en manque un." },
  { key = "charSheetLook", parent = "charSheet", label = "Comme la page Équipement", desc = "Le décor de ta race en couleurs, des pièces au bord fin et le gain possible sur chacune.", def = true,
    changed = function() if ns.UpdateCharacterSheet then pcall(ns.UpdateCharacterSheet, ns) end end },
  { key = "gearScore", label = "Gear Score", desc = "Le nombre que les joueurs connaissent, d'après le niveau et la qualité de chaque pièce portée. Sur ta fiche, la page Équipement, tes ensembles et tes personnages.",
    def = false, ofa = "gearScore", ofaDef = true, changed = function() if ns.RefreshHub then pcall(ns.RefreshHub, ns) end; if ns.UpdateCharacterSheet then pcall(ns.UpdateCharacterSheet, ns) end end },
  { key = "levelWeights", label = "Scores adaptés à ton niveau", desc = "Avant le niveau 60, l'Endurance et l'Esprit comptent plus, et chaque stat pèse ce qu'elle vaut à ton niveau.",
    def = false, changed = function() ns._lvlW = nil; if ns.InvalidateCaches then ns:InvalidateCaches("poids") end; if ns.RefreshHub then pcall(ns.RefreshHub, ns) end end },
  { key = "setPrompt", opt = "setPrompt", label = "Proposer l'équipement de la spé", desc = "Quand tu changes de spé, un bouton met son équipement en un clic." },
  { key = "setBar", label = "Barre d'ensembles", desc = "Tes ensembles à l'écran (raid, PvP…) : un clic change tout ton équipement. « + » enregistre ce que tu portes. Glisse une case pour la déplacer.", def = false },
  { key = "setSpec", label = "Mettre un ensemble choisit sa spé", desc = "Les scores et les flèches suivent alors cette spé. « Automatique » les remet sur tes talents.", def = false, ofa = "gearSetSpec", ofaDef = true },
  { key = "setQuick", label = "Maj + clic droit : dans un ensemble", desc = "Sur une pièce de tes sacs : la mettre et la garder dans l'ensemble de ta spé, ou la garder pour un autre ensemble. Tu es prévenu si elle va se lier à toi.", def = false, ofa = "gearSetQuick", ofaDef = true },
  { key = "autoEquip", opt = "autoEquip", label = "Équiper les améliorations liées", desc = "Hors combat, équipe seul un objet déjà lié qui t'améliore." },
  { key = "autoEquipSay", parent = "autoEquip", label = "Un mot à l'écran", desc = "Combien de pièces viennent d'être mises.", def = true },
  { key = "manaAdjust", opt = "manaAdjust", label = "Intelligence selon ton usage du mana", desc = "Pour les classes qui utilisent peu de mana (chasseur, chaman amélioration…).", hide = ns.ClassHide("HUNTER", "PALADIN", "SHAMAN", "DRUID") },
}, 20)
-- (les lignes gardées par Tooltip.lua ne se refont que quand valGen avance)
local function tipLinesChanged() ns.gen, ns.valGen = (ns.gen or 0) + 1, (ns.valGen or 0) + 1 end
ns.ConfortDefine("infobulles", "Ce que l'objet vaut pour toi", {
  { key = "tooltip", opt = "tooltip", label = "Score dans les infobulles", desc = "Ton gain ou ta perte avec l'objet, comparé à ce que tu portes." },
  { key = "tipShort", parent = "tooltip", label = "Version courte", desc = "Une ligne pour une pièce sans intérêt pour toi, et rien que la page ou tes sacs te montrent déjà. Garde Maj enfoncé pour tout le détail.", def = true, changed = function() tipLinesChanged() end },
  { key = "tooltipRank", opt = "tooltipRank", parent = "tooltip", label = "Rang de l'objet", desc = "Sa place parmi tous les objets du jeu pour cet emplacement, pour ta spé." },
  { key = "tipMode", parent = "tooltip", kind = "choice", def = "item", label = "Le gain se compte", desc = "Par rapport à la pièce que tu portes, ou sur tout ton équipement.", ofa = "gvMode", ofaDef = "overall",
    options = { { "item", "Sur la pièce portée" }, { "overall", "Sur tout l'équipement" }, { "both", "Les deux" } },
    fromOfa = function(v) return (v == "item" or v == "overall" or v == "both") and v or nil end,
    changed = function() tipLinesChanged() end },
  { key = "tooltipSpecs", opt = "tooltipSpecs", parent = "tooltip", label = "Rang pour les autres spés", desc = "Ajoute une ligne par spécialisation de ta classe.",
    more = { { key = "tooltipSpecsPick", kind = "action", button = "Choisir…", run = function() ns:ShowTipSpecChoice() end } } },
  { key = "tooltipBis", opt = "tooltipBis", label = "BiS par classe et spé", desc = "Pour quelles classes et spés l'objet est dans les 5 premiers d'avant raid, d'après 5 sources (guides et simulation)." },
  { key = "bisTipList", parent = "tooltipBis", kind = "choice", def = "pre", label = "Quelle liste", desc = "Celle d'avant raid, celle qui compte le butin de raid (palier 1), celle du PvP, ou plusieurs.", ofa = "bisTipList",
    options = { { "pre", "Avant raid" }, { "raid", "Raid" }, { "pvp", "PvP" }, { "both", "Avant raid et raid" }, { "all", "Les trois" } },
    -- (là-bas : « preraid » ou « t1 », palier 1)
    fromOfa = function(v) return ({ preraid = "pre", t1 = "raid", pre = "pre", raid = "raid", both = "both" })[v] end, changed = function() ns._bisSpecs = nil end },
  { key = "bisTipClass", parent = "tooltipBis", label = "Seulement ta classe", desc = "Les autres classes ne sont pas citées.", def = false, ofa = "bisTipClass" },
  { key = "bisTipSpec", parent = "tooltipBis", label = "Seulement ta spé", desc = "Celle choisie pour les scores de l'addon.", def = false, ofa = "bisTipSpec" },
  { key = "itemCounts", opt = "itemCounts", label = "Quantité sur tes personnages", desc = "Combien tu en as sur chaque personnage (sacs, banque, courrier, ventes) et dans la banque de guilde. Aussi pour les monnaies." },
  { key = "itemCountsShift", parent = "itemCounts", label = "Seulement avec Maj", desc = "Les quantités n'apparaissent que si tu gardes Maj enfoncé.", def = false },
  { key = "itemCountsAllFactions", parent = "itemCounts", label = "Aussi tes personnages de l'autre camp", desc = "Sinon, seulement ceux de ton camp.", def = false },
  { key = "itemCountsByName", parent = "itemCounts", label = "Personnages par ordre alphabétique", desc = "Sinon, celui qui en a le plus d'abord.", def = false },
  { key = "npcLoot", opt = "npcLoot", label = "Butin des PNJ et des boss", desc = "Au survol, leurs objets qui t'améliorent." },
}, 10)

---------------------------------------------------------------------------
-- Outils communs
---------------------------------------------------------------------------
local function num(v) return ns.isNum(v) and v or nil end
local function secret(v) return issecretvalue and issecretvalue(v) or false end
local function inCombat() return InCombatLockdown and InCombatLockdown() and true or false end
local function ask(f, ...)
  if type(f) ~= "function" then return nil end
  local ok, v = pcall(f, ...)
  if ok and not secret(v) then return v end
end
-- Ligne à deux colonnes : le côté droit est un nom ou un prix, déjà dans la bonne langue
local function row(tooltip, left, right, r, g, b)
  tooltip:AddDoubleLine(ns.Tr(left), right, r or 1, g or 1, b or 1, 1, 1, 1)
end
-- Branche une fonction sur les infobulles du jeu, une seule fois et seulement quand l'option sert (le jeu ne sait pas
-- débrancher : la fonction regarde elle-même si l'option est encore active)
local plugged = {}
local function plug(name, method, kind, fn)
  local T = TooltipDataProcessor
  if plugged[name] or type(T) ~= "table" or type(T[method]) ~= "function" or kind == nil then return end
  plugged[name] = true
  T[method](kind, fn)
end
local function tipType(name) return Enum and Enum.TooltipDataType and Enum.TooltipDataType[name] end

---------------------------------------------------------------------------
-- Bonus verts raccourcis (textes : ConfortCadresData.lua)
---------------------------------------------------------------------------
-- Seulement les infobulles du jeu : d'autres addons lisent les bonus dans les leurs, cachées, et il leur faut le vrai texte
local SHORT_TIPS = { GameTooltip = true, ItemRefTooltip = true, ShoppingTooltip1 = true, ShoppingTooltip2 = true,
  ItemRefShoppingTooltip1 = true, ItemRefShoppingTooltip2 = true, EmbeddedItemTooltip = true }
local HEAD = { fr = "^Équip[^%s:]*%s*:%s*", en = "^Equip%s*:%s*" }
-- Bonus d'un ensemble (« Complet : … », « (3) Complet : … ») : raccourci aussi, en gardant ces premiers mots
local SET = { fr = "^%(?%d*%)?%s*Complet%s*:%s*", en = "^%(?%d*%)?%s*Set%s*:%s*" }
local function shortLang()
  local l = GetLocale and GetLocale()
  return l == "frFR" and "fr" or ((l == "enUS" or l == "enGB") and "en") or nil
end
local shortMemo, shortN = {}, 0
local function shorten(text, lang)
  local s = text:gsub("\194\160", " "):gsub("\226\128\175", " "):gsub("\226\128\153", "'"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
  local body, n = s:gsub(HEAD[lang], "")
  local set = n == 0 and s:match(SET[lang]) or nil
  if set then body = s:sub(#set + 1) end
  local equip = n > 0 or set ~= nil
  body = body:gsub("%s+$", ""):gsub("%.+$", "")
  if lang == "fr" then
    body = body:gsub("^%u", string.lower):gsub("(%d),(%d)", "%1.%2"):gsub("(%d)%s+%%", "%1%%")
    -- Deux tournures dans le jeu : « augmente vos chances… de 1% » et « augmente de 1 % vos chances… »
    body = body:gsub(ns.SHORT_FLIP[1], ns.SHORT_FLIP[2])
  else
    body = body:lower()
  end
  body = body:gsub("(%d)%.0%%", "%1%%")
  for _, rule in ipairs(ns.SHORT_STATS[lang]) do
    if equip or rule.free then
      local out, hit = body:gsub(rule[1], rule[2])
      if hit > 0 then
        if lang == "fr" then out = out:gsub("(%d)%.(%d)", "%1,%2") end
        if rule.name then
          -- Nom d'une compétence ou d'un ennemi : sa majuscule revient (chaque mot en anglais, le premier en français)
          if lang == "fr" then out = out:gsub("^(%+%S+ )(.+)$", function(a, b) return a .. ns.CapFirst(b) end)
          else out = out:gsub("%f[%a]%l", string.upper):gsub(ns.SHORT_SMALL[1], ns.SHORT_SMALL[2]) end
        end
        return (set or "") .. out
      end
    end
  end
end
local function shortStat(text, lang)
  local known = shortMemo[text]
  if known == nil then
    if shortN > 600 then shortMemo, shortN = {}, 0 end
    known = shorten(text, lang) or false
    shortMemo[text], shortN = known, shortN + 1
  end
  return known
end
ns._ConfortShort = function(text, lang) return shorten(text, lang or shortLang() or "fr") end -- (tests)
ns.ConfortWhen("shortStats", function(on)
  if not on then return end
  plug("short", "AddTooltipPostCall", tipType("Item"), function(tooltip)
    local lang = ns:ConfortOn("shortStats") and shortLang()
    local name = lang and type(tooltip) == "table" and tooltip.GetName and tooltip:GetName()
    if not (name and SHORT_TIPS[name]) then return end
    for i = 2, num(ask(tooltip.NumLines, tooltip)) or 0 do
      local fs = rawget(_G, name .. "TextLeft" .. i)
      local text = fs and fs:GetText()
      if ns.isStr(text) and text ~= "" then
        local out = shortStat(text, lang)
        if out then fs:SetText(out) end
      end
    end
  end)
end)

---------------------------------------------------------------------------
-- Ligne « Apparence non collectée »
---------------------------------------------------------------------------
ns.ConfortWhen("hideAppearance", function(on)
  if not on then return end
  local T = TooltipDataProcessor
  plug("look", "AddLinePreCall", type(T) == "table" and T.AllTypes, function(_, line)
    local text = type(line) == "table" and line.leftText
    if not (ns:ConfortOn("hideAppearance") and ns.isStr(text)) then return end
    -- (les deux phrases du jeu : apparence inconnue, ou connue grâce à un autre objet)
    return text == rawget(_G, "TRANSMOGRIFY_TOOLTIP_APPEARANCE_UNKNOWN") or text == rawget(_G, "TRANSMOGRIFY_TOOLTIP_ITEM_UNKNOWN_APPEARANCE_KNOWN") or nil
  end)
end)

---------------------------------------------------------------------------
-- Désenchantement (chances : ConfortCadresData.lua)
---------------------------------------------------------------------------
local WEAPON, ARMOR, RECIPE = 2, 4, 9 -- Enum.ItemClass
local NOT_GEAR = { INVTYPE_BODY = true, INVTYPE_TABARD = true, INVTYPE_BAG = true, INVTYPE_AMMO = true, INVTYPE_QUIVER = true }
-- Ce que donne un objet : { { composant, chance, min, max }, … } ou rien s'il ne se désenchante pas
-- Champs en plus : key (palier, pour ce que tu as appris : DesenchantAppris.lua), unsure (taux encore mal connus sur
-- Forever), salvager (compté avec le Récupérateur arcanique)
local function copyParts(row, key)
  local out = { unsure = row.unsure, key = key }
  for i, p in ipairs(row) do if type(p) == "table" then out[#out + 1] = { p[1], p[2], p[3], p[4] } end end
  return out
end
function ns.DisenchantParts(quality, ilvl, weapon, id, salvager)
  if not (quality and ilvl) or ilvl < 5 then return nil end
  if id and ns.DISENCHANT_OWN_LOOT and ns.DISENCHANT_OWN_LOOT[id] then return nil end
  local like = quality == 3 and id and ns.DISENCHANT_LIKE_GREEN[id]
  if like then quality, ilvl = 2, like end
  local kind = weapon and "w" or "a"
  if quality == 3 then
    for _, g in ipairs(ns.DISENCHANT_RARE_LOW) do
      if ilvl <= g[1] then return copyParts(g[weapon and 3 or 2], kind .. "3:" .. g[1]) end
    end
  elseif quality == 4 and ilvl >= 56 then
    for _, g in ipairs(ns.DISENCHANT_EPIC_HIGH) do
      if ilvl <= g[1] then return copyParts(g[2], "4:" .. g[1]) end
    end
  end
  if quality == 2 then
    for _, g in ipairs(ns.DISENCHANT_GREEN) do
      if ilvl <= g[1] then
        local essence = weapon and ns.DISENCHANT_WEAPON_ESSENCE[g[1]] or g[5]
        -- (24/12/2026, relu sur warcraft.wiki.gg « Disenchanting tables ») l'éclat : 5 %, mais 10 % de 21 à 25 et
        -- 3 % sur les armes à partir de 51 ; le composant le moins courant prend le reste
        local much = g[8] and 0.75 or 0.8
        local shard = not g[8] and 0 or g[1] == 25 and 0.10 or (weapon and g[1] >= 55) and 0.03 or 0.05
        local few = math.floor((1 - much - shard) * 100 + 0.5) / 100
        local out = { { g[2], weapon and few or much, g[3], g[4] }, { essence, weapon and much or few, g[6], g[7] } }
        if g[8] then out[3] = { g[8], shard, 1, 1 } end
        table.sort(out, function(a, b) return a[2] > b[2] end)
        if like then out.unsure = true -- (un bleu à part : il ne dit rien des autres, pas de palier)
        else
          out.key = kind .. "2:" .. g[1]
          if salvager then
            out.salvager, out.key = true, out.key .. "+"
            for _, p in ipairs(out) do if p[4] > p[3] then p[4] = p[4] + 1 end end
          end
        end
        return out
      end
    end
  end
  for _, g in ipairs(ns.DISENCHANT_HIGH[quality] or {}) do
    if ilvl <= g[1] then
      local out = { key = (quality == 3 and "3:" or "4:") .. g[1], unsure = g.unsure }
      for i = 2, #g do out[#out + 1] = { g[i][1], g[i][2], g[i][3], g[i][4] } end
      return out
    end
  end
end
-- Es-tu à côté d'un Récupérateur arcanique ? nil : impossible à savoir (combat)
function ns.NearSalvager()
  local f = C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID
  if type(f) ~= "function" or (InCombatLockdown and InCombatLockdown()) then return nil end
  local ok, aura = pcall(f, ns.SALVAGER_BUFF)
  if not ok then return nil end
  return aura ~= nil
end
-- Valeur moyenne ; second retour : un composant n'a pas de prix connu
function ns:DisenchantValue(parts)
  local total, missing = 0, false
  for _, p in ipairs(parts or {}) do
    local price = self:AHPrice(p[1])
    if not price then
      -- (essence sans prix : celui de sa jumelle, trois inférieures valant une supérieure)
      for low, high in pairs(ns.ESSENCE_PAIRS) do
        if p[1] == low then local o = self:AHPrice(high); price = o and o / 3
        elseif p[1] == high then local o = self:AHPrice(low); price = o and o * 3 end
      end
    end
    if price then total = total + price * p[2] * (p[5] or (p[3] + p[4]) / 2)
    elseif p[2] >= 0.05 then missing = true end
  end
  return total, missing
end
local function itemParts(link)
  local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if not f then return nil end
  local id = type(link) == "number" and link or type(link) == "string" and tonumber(link:match("item:(%d+)"))
  if id and ns.NO_DISENCHANT[id] then return nil end -- (le jeu refuse : baguettes d'enchanteur, équipement JcJ…)
  local ok, _, _, quality, ilvl, _, _, _, _, loc, _, price, class = pcall(f, link)
  if not ok or (class ~= WEAPON and class ~= ARMOR) or NOT_GEAR[loc or ""] then return nil end
  -- Sans prix chez le marchand (Bénédiction, charmes de Zul'Gurub, récompenses de quête…) : le jeu ne laisse pas
  -- désenchanter. Aucune valeur plutôt qu'une valeur trompeuse (conseil de vente, affaires de l'HV, à la chaîne).
  if price == 0 then return nil end
  local parts = ns.DisenchantParts(num(quality), num(ilvl), class == WEAPON, id, ns.NearSalvager() == true)
  -- (corrigé par ce que tes propres désenchantements ont donné : DesenchantAppris.lua)
  if parts and ns.DisenchantLearned then parts = ns.DisenchantLearned(parts) end
  return parts
end
ns._ItemDisenchantParts = itemParts
-- (bonnes affaires de l'hôtel des ventes) valeur moyenne, et vrai s'il manque un prix
function ns:DisenchantOf(link)
  local parts = itemParts(link)
  if parts then return self:DisenchantValue(parts) end
end
-- Ce qu'il faut savoir de ces chances : comptées avec le Récupérateur, tirées de tes résultats, ou encore mal connues
function ns.DisenchantNoteText(parts)
  local out = {}
  if parts.salvager then out[#out + 1] = ns.FrEn("avec le ", "with the ") .. tostring(ns.CraftItemName and ns.CraftItemName(ns.SALVAGER_ITEM) or ns.FrEn("Récupérateur arcanique", "Arcane Salvager")) end
  if parts.learned == "own" then out[#out + 1] = string.format(ns.FrEn("d'après tes %d désenchantements", "from your %d disenchants"), parts.own)
  elseif parts.unsure then out[#out + 1] = ns.FrEn("chances encore mal connues sur Forever", "chances not well known on Forever yet")
  -- (tables de WoW Classic, ConfortCadresData.lua : jamais présentées comme sûres sur Forever)
  elseif parts.learned == "blend" then out[#out + 1] = string.format(ns.FrEn("chances de WoW Classic, corrigées par tes %d désenchantements", "WoW Classic chances, adjusted by your %d disenchants"), parts.own)
  else out[#out + 1] = ns.FrEn("chances de WoW Classic", "WoW Classic chances") end
  if #out == 0 then return nil end
  return ns.CapFirst(table.concat(out, ", "))
end
local function chanceText(c)
  local p = c * 100
  -- (une décimale sous 1 % et entre 99 et 100 % : « 100 % » à côté d'un « 0,5 % » faisait 100,5 % en tout)
  local t = (p >= 1 and not (p > 99 and p < 100)) and string.format("%d", math.floor(p + 0.5)) or string.format("%.1f", p)
  return ns.LANG == "en" and (t .. "%") or (t:gsub("%.", ",") .. " %")
end
ns._DisChanceText = chanceText -- (tests)
-- Où vendre une pièce pas encore liée (Crafting.lua, SellAdvice)
local function whereLine(tooltip, id, link, head, bound)
  if bound or not ns:ConfortOn("sellWhere") then return end
  local okA, a = pcall(ns.SellAdvice, ns, id, link)
  if not okA then return end
  if not (a and a.best) then return end
  head()
  if a.best == "vendor" then row(tooltip, "Où le vendre", "|cffffd100" .. ns.FrEn("Marchand, ", "Vendor, ") .. ns.MoneyShort(a.sell) .. "|r") return true end
  row(tooltip, "Où le vendre", "|cff40ff40" .. ns.FrEn("Hôtel des ventes, ", "Auction house, ") .. (a.guess and ns.FrEn("environ ", "about ") or "") .. ns.MoneyShort(a.ah) .. "|r")
  if a.guess or a.wanted then
    tooltip:AddLine(ns.FrEn("Recherché par les enchanteurs : ", "Wanted by enchanters: ") .. ns.MoneyShort(a.mats) .. ns.FrEn(" de composants", " of materials"), 0.6, 0.6, 0.6)
  end
  return true
end
ns._WhereLine = whereLine -- (une ligne à la place des deux prix de vente : Tooltip.lua)
local function disenchantLines(tooltip, _, link, head)
  local value, mats = ns:ConfortOn("deValue"), ns:ConfortOn("deMats")
  if not (value or mats) then return end
  local parts = itemParts(link)
  if not parts then return end
  local total, missing = ns:DisenchantValue(parts)
  if value and total >= 1 then
    head()
    row(tooltip, "Désenchantement", ns.Tr(missing and "au moins " or "environ ") .. ns.MoneyShort(total))
  elseif mats then
    head()
    ns.TrAdd(tooltip, "Désenchantement", 1, 1, 1)
  end
  if not mats then return end
  for _, p in ipairs(parts) do
    local n = p[3] == p[4] and tostring(p[3]) or (p[3] .. "-" .. p[4])
    tooltip:AddDoubleLine("  " .. tostring(ns.CraftItemName(p[1])) .. " ×" .. n, chanceText(p[2]), 0.75, 0.75, 0.75, 0.75, 0.75, 0.75)
  end
  -- D'où viennent ces chances, en une ligne grise
  local note = ns.DisenchantNoteText(parts)
  if note then tooltip:AddLine("  " .. note, 0.55, 0.55, 0.55) end
end

---------------------------------------------------------------------------
-- Plans, formules, patrons : qui connaît la recette
---------------------------------------------------------------------------
-- Sort enseigné par chaque recette à lire (RecipesData, 4e champ), dressé au premier survol d'une recette
local taught
local function taughtBy(id)
  if not taught then
    taught = {}
    for _, rows in pairs(ns.RECIPES or {}) do
      for _, raw in ipairs(rows) do
        local spell, book = raw:match("^(%d+)|%d*|%d*|(%d+)|")
        if book then taught[tonumber(book)] = tonumber(spell) end
      end
    end
  end
  return taught[id]
end
ns.RecipeTaughtBy = taughtBy
local function recipeLines(tooltip, id, _, head)
  if not ns:ConfortOn("recipeTip") then return end
  local f = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
  if not f then return end
  local ok, _, _, _, _, _, class = pcall(f, id)
  if not ok or class ~= RECIPE then return end
  local spell = taughtBy(id)
  local e = spell and ns:RecipeByCode("s" .. spell)
  if not e then return end
  local mine = {}
  if ns:RecipeKnown(e) then mine[1] = ns.Tr("toi") end
  for _, who in ipairs(ns:RecipeAlts(e)) do mine[#mine + 1] = who end
  head()
  row(tooltip, "Recette connue par", #mine > 0 and ("|cff40ff40" .. table.concat(mine, ", ") .. "|r") or ("|cff9d9d9d" .. ns.Tr("aucun de tes personnages") .. "|r"))
  -- Tes autres personnages qui ont ce métier sans la connaître : ceux qui peuvent l'apprendre, ceux à qui il manque
  -- de la compétence (« Thalya 210 / 250 »)
  local known = {}
  for _, who in ipairs(mine) do known[who] = true end
  local can, later = {}, {}
  for name, rec in pairs(ns.MyChars and ns:MyChars() or {}) do
    local short = ns.ShortName and ns.ShortName(name) or name
    if name ~= ns.charKey and not known[short] then
      for _, p in ipairs(type(rec) == "table" and type(rec.profs) == "table" and rec.profs or {}) do
        if ns.RecipeLineOf and ns.RecipeLineOf(p.n) == e.line and ns.isNum(p.r) then
          if p.r >= (e.skill or 0) then can[#can + 1] = short else later[#later + 1] = short .. " " .. p.r .. " / " .. (e.skill or 0) end
        end
      end
    end
  end
  table.sort(can); table.sort(later)
  if #can > 0 then row(tooltip, "Peut l'apprendre", "|cff40ff40" .. table.concat(can, ", ") .. "|r") end
  if #later > 0 then row(tooltip, "Compétence trop basse", "|cffffa040" .. table.concat(later, ", ") .. "|r") end
  if not (IsInGuild and IsInGuild()) then return end
  local guild = {}
  for _, who in ipairs(ns:RecipeKnowers(e)) do
    if not ns:IsMyCharName(who) then guild[#guild + 1] = ns.ShortName(who) end
  end
  table.sort(guild)
  local text = table.concat(guild, ", ", 1, math.min(3, #guild)) .. (#guild > 3 and (" +" .. (#guild - 3)) or "")
  row(tooltip, "Dans la guilde", #guild > 0 and ("|cff40c0ff" .. text .. "|r") or ("|cff9d9d9d" .. ns.Tr("aucun artisan connu") .. "|r"))
end

-- Lignes sur un objet, appelées par Tooltip.lua après les prix
local function markLine(tooltip, id, _, head)
  if not ns:ConfortOn("markSigns") then return end
  local kept = ns.ConfortIsKept(id)
  if not kept and not ns.ConfortIsJunk(id) then return end
  head()
  if kept then ns.TrAdd(tooltip, "Marqué : à garder", 0.45, 0.85, 0.5) else ns.TrAdd(tooltip, "Marqué : à vendre", 1, 0.82, 0) end
end
-- Objet de quête dont les quêtes sont finies ou abandonnées (ConfortSacs.lua)
local function leftLine(tooltip, id, _, head)
  if not (ns:ConfortOn("questLeftTip") and ns.QuestLeftover) then return end
  if ns.QuestLeftover(id) then
    head()
    ns.TrAdd(tooltip, "Quête finie : tu peux le supprimer", 0.62, 0.62, 0.62)
    return
  end
  -- (28/12/2026) sinon, à quoi il sert encore : sa quête, dans ton journal ou pas encore prise
  local state, q = ns.QuestItemState(id)
  if not state then return end
  head()
  local name = ns.QuestTitle and ns.QuestTitle(q, nil)
  local what = name and ("« " .. name .. " »") or ns.FrEn("une quête", "a quest")
  if state == "now" then tooltip:AddLine(ns.FrEn("À garder : pour ", "Keep: for ") .. what .. ns.FrEn(", dans ton journal", ", in your quest log"), 0.45, 0.85, 0.5, true)
  else tooltip:AddLine(ns.FrEn("À garder : pour ", "Keep: for ") .. what .. ns.FrEn(", pas encore prise", ", not taken yet"), 1, 0.82, 0.3, true) end
end
-- Une pièce de tes sacs ou de ta banque meilleure que cet objet pour ta spé (Ensembles.lua)
local function ownLine(tooltip, _, link, head, _, lines)
  -- (version courte : déjà moins bonne que ce que tu portes, inutile d'en dire plus)
  if lines and (lines.useless or lines.worse) then return end
  if not (ns:ConfortOn("ownBetter") and ns.OwnBetter) then return end
  local b = ns:OwnBetter(link)
  if not b then return end
  head()
  tooltip:AddLine("|cffff8080" .. ns.Tr("Tu possèdes mieux :") .. "|r " .. b.link .. " |cff9a9a9a· " .. ns.Tr(b.where == "bank" and "banque" or "sacs") .. "|r")
end
ns.TOOLTIP_EXTRA = { disenchantLines, recipeLines, markLine, leftLine, ownLine }

---------------------------------------------------------------------------
-- Herbes et filons : compétence nécessaire
---------------------------------------------------------------------------
local nodes
local function nodeSkill(text)
  if not nodes then
    nodes = {}
    for line, list in pairs(ns.NODE_SKILLS) do
      for _, n in ipairs(list) do
        for i = 2, 3 do nodes[ns.Fold(n[i])] = { line, n[1] } end
      end
    end
  end
  local n = nodes[ns.Fold((text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("^%s+", ""):gsub("%s+$", "")))]
  if n then return n[1], n[2] end
end
ns._ConfortNode = nodeSkill -- (tests)
local nodeDone
local function shows(f, tooltip)
  if type(f) ~= "function" then return false end
  local ok, v = pcall(f, tooltip)
  return ok and (secret(v) or v ~= nil)
end
local function nodeLine(tooltip)
  if nodeDone or not ns:ConfortOn("nodeSkillTip") then return end
  -- Objet ou unité : pas une plante. (Sur la minicarte, le jeu cache ce texte aux addons : rien à y ajouter.)
  if shows(tooltip.GetUnit, tooltip) or shows(tooltip.GetItem, tooltip) then return end
  local fs = rawget(_G, "GameTooltipTextLeft1")
  local text = fs and fs:GetText()
  if not ns.isStr(text) or text == "" then return end
  local line, need = nodeSkill(text)
  if not line then return end
  nodeDone = true
  local label, rank = ns.RecipeLineLabel(line) .. " " .. need, ns:MyProfessionRanks()[line]
  if rank then
    local ok = rank >= need
    ns.TrAdd2(tooltip, label, "la tienne : " .. rank, ok and 0.25 or 1, ok and 1 or 0.3, 0.25, 1, 1, 1)
  else
    ns.TrAdd(tooltip, label, 0.62, 0.62, 0.62)
  end
  tooltip:Show()
end
local nodeHooked
ns.ConfortWhen("nodeSkillTip", function(on)
  if not on or nodeHooked or not (GameTooltip and GameTooltip.HookScript) then return end
  nodeHooked = true
  GameTooltip:HookScript("OnShow", function(tt) pcall(nodeLine, tt) end)
  GameTooltip:HookScript("OnTooltipCleared", function() nodeDone = nil end)
  GameTooltip:HookScript("OnHide", function() nodeDone = nil end)
end)

---------------------------------------------------------------------------
-- Cible des joueurs
---------------------------------------------------------------------------
local SEEN, AIM = "mouseover", "mouseovertarget"
local function targetLine(tooltip, data)
  if not ns:ConfortOn("unitTarget") or tooltip ~= GameTooltip then return end
  if ask(UnitIsPlayer, SEEN) ~= true or ask(UnitExists, AIM) ~= true then return end
  -- Infobulle d'un autre joueur que celui sous la souris : rien
  local guid = type(data) == "table" and data.guid
  if ns.isStr(guid) and guid ~= (ns.SafeGUID(SEEN) or guid) then return end
  local name = ask(UnitName, AIM)
  if not ns.isStr(name) or name == "" then return end
  -- Le jeu écrit déjà « Cible : Danavar » (client Forever) : la nôtre ferait doublon (18/12/2026 : « 2x cible ? »)
  local tname = tooltip.GetName and tooltip:GetName()
  for i = 2, (tooltip.NumLines and tooltip:NumLines()) or 0 do
    local fs = tname and _G[tname .. "TextLeft" .. i]
    local ok, t = pcall(function() return fs and fs:GetText() end)
    if ok and ns.isStr(t) and not (issecretvalue and issecretvalue(t)) and t:find(name, 1, true) and t:find(":", 1, true) then return end
  end
  local r, g, b = 1, 1, 1
  if ask(UnitIsUnit, AIM, "player") == true then
    name, r, g, b = ns.Tr("Toi"), 1, 0.35, 0.3
  elseif ask(UnitIsPlayer, AIM) == true then
    local ok, _, class = pcall(UnitClass, AIM)
    local c = ok and ns.isStr(class) and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if c then r, g, b = c.r, c.g, c.b end
  end
  tooltip:AddDoubleLine(ns.Tr("Cible"), name, 1, 0.82, 0, r, g, b)
end
ns.ConfortWhen("unitTarget", function(on)
  if on then plug("target", "AddTooltipPostCall", tipType("Unit"), function(tt, data) pcall(targetLine, tt, data) end) end
end)

---------------------------------------------------------------------------
-- Infobulle à la souris
---------------------------------------------------------------------------
-- Un cadre d'un pixel suit la souris et l'infobulle s'y accroche : elle n'est replacée qu'une fois, quand le jeu
-- l'ouvre. Le suivi ne tourne que tant qu'elle est affichée.
local PLACE = { -- coin de l'infobulle accroché, écart (en bas, on laisse la place du curseur)
  TOPLEFT = { "BOTTOMRIGHT", -4, 6 }, TOP = { "BOTTOM", 0, 8 }, TOPRIGHT = { "BOTTOMLEFT", 4, 6 },
  BOTTOMLEFT = { "TOPRIGHT", -4, -20 }, BOTTOM = { "TOP", 0, -24 }, BOTTOMRIGHT = { "TOPLEFT", 18, -20 },
}
local mouse
local function mouseHere()
  if not ns:ConfortOn("tipMouse") then return false end
  if inCombat() and ns:ConfortOn("tipMouseNoCombat") then return false end
  local inside, kind
  if IsInInstance then inside, kind = IsInInstance() end
  if inside and (kind == "party" or kind == "raid" or kind == "scenario") and ns:ConfortOn("tipMouseNoDungeon") then return false end
  if inside and (kind == "pvp" or kind == "arena") and ns:ConfortOn("tipMouseNoPvP") then return false end
  return true
end
local function mouseMove(f)
  local x, y = GetCursorPosition()
  local scale = UIParent:GetEffectiveScale()
  if not (num(x) and num(y) and num(scale)) or scale == 0 then return end
  f:ClearAllPoints()
  f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale, y / scale)
end
local function mouseStart(tooltip)
  if not mouse then
    mouse = CreateFrame("Frame", nil, UIParent)
    mouse:SetSize(1, 1); mouse:Hide()
    mouse:SetScript("OnUpdate", function(self, dt)
      -- (le jeu place l'infobulle juste avant de la remplir : un court délai avant de conclure qu'elle est fermée)
      if ask(GameTooltip.IsShown, GameTooltip) then self.gone = 0 else
        self.gone = self.gone + dt
        if self.gone > 0.3 then self:Hide(); return end
      end
      if not self.still then mouseMove(self) end
    end)
    ns._ConfortMouse = mouse -- (tests)
  end
  local p = PLACE[ns:Confort("tipMousePos")] or PLACE.BOTTOMRIGHT
  mouse.gone, mouse.still = 0, false
  mouseMove(mouse)
  mouse:Show()
  tooltip:ClearAllPoints()
  tooltip:SetPoint(p[1], mouse, "CENTER", p[2], p[3])
end
local mouseHooked
ns.ConfortWhen("tipMouse", function(on)
  if not on then if mouse then mouse:Hide() end return end
  if mouseHooked or not (hooksecurefunc and GetCursorPosition and GameTooltip and type(GameTooltip_SetDefaultAnchor) == "function") then return end
  mouseHooked = true
  hooksecurefunc("GameTooltip_SetDefaultAnchor", function(tooltip)
    if tooltip == GameTooltip and mouseHere() then mouseStart(tooltip) elseif mouse and tooltip == GameTooltip then mouse:Hide() end
  end)
  if type(GameTooltip.FadeOut) == "function" then
    hooksecurefunc(GameTooltip, "FadeOut", function(tooltip)
      if not (mouse and mouse:IsShown() and ns:ConfortOn("tipMouse")) then return end
      -- Sans fondu : fermée tout de suite. Avec : elle s'efface là où elle est, sans courir après la souris.
      if ns:ConfortOn("tipMouseNoFade") then tooltip:Hide() else mouse.still = true end
    end)
  end
end)

-- Spés montrées dans les infobulles (Réglages › Rang pour les autres spés › Choisir…), pour ce personnage
local specWin
local function hiddenSpecs() local c = ns.ConfortChar(); c.tipSpecsHidden = c.tipSpecsHidden or {}; return c.tipSpecsHidden end
local function drawSpecs()
  local rows, mine = {}, ns:GetProfileKey()
  for _, k in ipairs(ns:ClassProfileKeys()) do if k ~= mine then rows[#rows + 1] = k end end
  specWin:List(rows, function(r, k)
    r:Fill(k, { check = not hiddenSpecs()[k], name = ns.SpecShortName(k), icon = "Interface\\Icons\\INV_Misc_Note_01",
      click = function() hiddenSpecs()[k] = (not hiddenSpecs()[k]) or nil; tipLinesChanged(); drawSpecs() end })
  end, "Ta classe n'a pas d'autre spé.")
end
function ns:ShowTipSpecChoice()
  if specWin and specWin:IsShown() then specWin:Hide() return end
  if not specWin then
    specWin = ns.ToolWindow("FORGEVERTipSpecs", "Spés dans les infobulles", 360, 74, 8, function() drawSpecs() end)
    specWin.hint:SetText("Coche celles dont tu veux une ligne. Ta spé actuelle est toujours montrée.")
  end
  specWin:Show(); drawSpecs()
end
