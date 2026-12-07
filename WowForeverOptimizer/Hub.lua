local ADDON, ns = ...

-- Fenêtre principale : bannière étoilée, navigation par sections avec compteurs, pages à onglets, panneau de
-- détail, vue armurerie avec le personnage en 3D, interrupteurs dans les réglages.
-- Textures dessinées par tools/art/make_art.mjs (Media\*.tga) ; police Inter (Media\Fonts, licence OFL).
-- Clic : détail · Maj + clic : lien dans le chat · clic droit : liste de souhaits.

local W, H = 1000, 680
local HEADER_H, NAV_W, FOOTER_H, PAD = 84, 212, 48, 20
local DETAIL_W, DETAIL_GAP = 292, 14
local ROW_H, HEAD_ROW_H = 40, 30
local LIST_TOP = -100 -- haut des listes, sous le titre, le sous-titre et les onglets
local showTiles
local BODY_W = W - NAV_W - 2 * PAD
local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
local WHITE = "Interface\\Buttons\\WHITE8x8"
local hub

-- Menu : regroupé par usage (ton personnage, objets, monde, activités, compte)
local NAV = {
  { section = "Mon personnage" },
  { "home", "Tableau de bord", "Interface\\Icons\\INV_Misc_Book_09" },
  { "gear", "Équipement", "Interface\\Icons\\INV_Chest_Plate06" },
  { "upgrades", "Améliorations", "Interface\\Icons\\Spell_ChargePositive" },
  { "progress", "Progression", "Interface\\Icons\\INV_Misc_PocketWatch_01" },
  { "talents", "Talents", "Interface\\Icons\\Ability_Marksmanship" },
  { "trainer", "Sorts à apprendre", "Interface\\Icons\\INV_Misc_Book_11" },
  { "pet", "Familier", "Interface\\Icons\\Ability_Hunter_BeastTaming", hunter = true },
  { section = "Objets" },
  { "lookup", "Recherche", "Interface\\Icons\\INV_Misc_Spyglass_02" },
  { "wish", "Liste de souhaits", "Interface\\Icons\\INV_Misc_Note_01" },
  { "bags", "Sacs et banque", "Interface\\Icons\\INV_Misc_Bag_08" },
  { "ah", "Hôtel des ventes", "Interface\\Icons\\INV_Misc_Coin_02" },
  { section = "Monde" },
  { "instances", "Donjons et raids", "Interface\\Icons\\INV_Misc_Key_10" },
  { "rares", "Monstres rares", "Interface\\Icons\\INV_Misc_Head_Dragon_Bronze" },
  { "attune", "Harmonisations", "Interface\\Icons\\INV_Misc_Key_03" },
  { "upcoming", "Prochaines mises à jour", "Interface\\Icons\\INV_Misc_PocketWatch_02" },
  { section = "Activités" },
  { "profs", "Métiers", "Interface\\Icons\\Trade_BlackSmithing" },
  { "pvp", "JcJ", "Interface\\Icons\\INV_BannerPVP_02" },
  { section = "Compte et guilde" },
  { "chars", "Mes personnages", "Interface\\Icons\\Achievement_Character_Orc_Male" },
  { "guild", "Guilde", "Interface\\Icons\\INV_Shirt_GuildTabard_01" },
  { "settings", "Réglages", "Interface\\Icons\\INV_Misc_Gear_01" },
}
-- Mode « guilde seulement » : un menu à part, rien de l'optimiseur (onglets de la guilde en pages du menu)
local GUILD_NAV = {
  { section = "Ma guilde" },
  { "g:overview", "Vue d'ensemble", "Interface\\Icons\\INV_Shirt_GuildTabard_01", desc = "En ligne, prochaine sortie, composition" },
  { "g:members", "Membres", "Interface\\Icons\\Achievement_Character_Orc_Male", desc = "Personnages, rerolls, rôles, iLvl" },
  { "g:me", "Ma fiche", "Interface\\Icons\\INV_Misc_Note_02", desc = "Ton rôle et ce que la guilde voit de toi" },
  { section = "Sorties" },
  { "g:events", "Raids et sorties", "Interface\\Icons\\INV_Misc_Head_Dragon_01", desc = "Inscriptions et disponibilités" },
  { "g:att", "Accès", "Interface\\Icons\\INV_Misc_Key_03", desc = "Clés et harmonisations de chacun" },
  { "g:gear", "Équipement", "Interface\\Icons\\INV_Chest_Plate06", desc = "Niveau d'équipement par rôle" },
  { "g:tasks", "Effort de guilde", "Interface\\Icons\\INV_Misc_Herb_BlackLotus", desc = "Tâches des officiers et parts de chacun" },
  { section = "Artisanat" },
  { "g:crafts", "Artisans", "Interface\\Icons\\Trade_BlackSmithing", desc = "Qui fabrique quoi, par métier" },
  { "g:specs", "Spécialités", "Interface\\Icons\\Trade_Engineering", desc = "Spécialisations de métier" },
  { "g:cds", "Recharges", "Interface\\Icons\\INV_Misc_PocketWatch_01", desc = "Transmutations, étoffes : prêtes ou non" },
  { "g:bank", "Banque", "Interface\\Icons\\INV_Misc_Bag_08", desc = "Contenu, historique, dons" },
  { section = "Addon" },
  { "settings", "Réglages", "Interface\\Icons\\INV_Misc_Gear_01", desc = "Utilisation, alertes, icône" },
}
local function guildOnly() return ns.db and ns.db.usageMode == "guild" end
ns.GuildOnlyMode = guildOnly

function ns.NavPageKeys()
  local t = {}
  for _, n in ipairs(NAV) do if n[1] then t[#t + 1] = n[1] end end
  return t
end
local CATEGORIES = {
  { "all", "Tout" }, { "bags", "Sacs" }, { "dungeon", "Donjons" }, { "raid", "Raids" }, { "quest", "Quêtes" },
  { "rep", "Réputation" }, { "craft", "Métiers" }, { "vendor", "Vendeurs" }, { "pvp", "JcJ" }, { "ah", "HV" },
}
local CATEGORY_NAMES = { dungeon = "Donjon", raid = "Raid", quest = "Quête", rep = "Réputation", craft = "Métier",
  vendor = "Vendeur", pvp = "JcJ", world = "Monde extérieur", other = "Autre" }
local QCOLOR = { [0] = { 0.62, 0.62, 0.62 }, [1] = { 1, 1, 1 }, [2] = { 0.12, 1, 0 }, [3] = { 0, 0.44, 0.87 }, [4] = { 0.64, 0.21, 0.93 }, [5] = { 1, 0.5, 0 } }
-- Les armes n'ont pas d'entrée dans ns.LOC_SLOTS
local WEAPON_LOC_NAMES = { INVTYPE_WEAPON = "Une main", INVTYPE_WEAPONMAINHAND = "Main droite", INVTYPE_2HWEAPON = "Deux mains",
  INVTYPE_WEAPONOFFHAND = "Main gauche", INVTYPE_SHIELD = "Bouclier", INVTYPE_HOLDABLE = "Tenu en main gauche" }
-- Pages qui ont le panneau de détail à droite, et ce qu'il dit tant que rien n'est choisi
local DETAIL_PAGES = {
  gear = "Choisis un emplacement autour de ton personnage.",
  upgrades = "Choisis une amélioration pour voir d'où elle vient et ce qu'elle te rapporte.",
  lookup = "Choisis un objet pour voir d'où il vient et ce qu'il te rapporte.",
  ah = "Choisis une offre pour voir son détail.",
  wish = "Choisis un objet de ta liste.",
  instances = "Choisis un objet pour voir ce qu'il te rapporte.",
  upcoming = "Choisis un objet pour voir ce qu'il te rapporte.",
}
local SEARCH_HINTS = { guildBank = "Chercher un membre ou un objet…", instances = "Chercher un donjon ou un raid…", bags = "Chercher sur tes persos…", lookup = "Chercher un objet du jeu…", settings = "Chercher un réglage…", guild = "Chercher une recette ou un métier…" }
-- Réglages : sections et icônes (une option nouvelle sans section va dans « Autres »)
local OPTION_SECTIONS = {
  { "Infobulles", { "tooltip", "tooltipRank", "tooltipSpecs", "itemCounts", "npcLoot" } },
  { "Sacs et personnage", { "bagArrows", "charSheet", "autoEquip", "manaAdjust" } },
  { "Butin, quêtes et donjons", { "questReward", "lootAlert", "lootSound", "rollAdvice", "instanceSummary" } },
  { "Marchand et hôtel des ventes", { "sellJunk", "autoRepair", "ahAutoScan" } },
  { "Monstres rares et trésors", { "rareAlert", "rareSound", "rareMark", "rareShare", "treasureAlert" } },
  { "Classe et métiers", { "trainerAlert", "petAlert", "cdAlert", "autoRecipes" } },
  { "Interface", { "minimap" } },
}
local OPTION_ICONS = {
  tooltip = "Interface\\Icons\\INV_Scroll_03", tooltipRank = "Interface\\Icons\\INV_Misc_Trophy_03", ahAutoScan = "Interface\\Icons\\INV_Misc_Coin_01", tooltipSpecs = "Interface\\Icons\\INV_Scroll_04", npcLoot = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01",
  bagArrows = "Interface\\Icons\\INV_Misc_Bag_08", charSheet = "Interface\\Icons\\INV_Chest_Plate06", questReward = "Interface\\Icons\\INV_Misc_Note_01",
  lootAlert = "Interface\\Icons\\INV_Misc_Coin_02", lootSound = "Interface\\Icons\\INV_Misc_Horn_01", autoEquip = "Interface\\Icons\\INV_Sword_04",
  rollAdvice = "Interface\\Icons\\INV_Misc_Gem_Pearl_04", instanceSummary = "Interface\\Icons\\INV_Misc_Head_Dragon_01",
  cdAlert = "Interface\\Icons\\INV_Misc_PocketWatch_01", sellJunk = "Interface\\Icons\\INV_Misc_Coin_01", autoRepair = "Interface\\Icons\\Trade_BlackSmithing", minimap = "Interface\\Icons\\INV_Misc_Map_01",
}

---------------------------------------------------------------------------
-- Thèmes
---------------------------------------------------------------------------
local SKINS = {
  night = { label = "Nuit étoilée", bg = { 0.051, 0.063, 0.106 }, header = { 0.078, 0.098, 0.172 }, side = { 0.043, 0.053, 0.09 },
    panel = { 0.071, 0.088, 0.149 }, row = { 0.082, 0.102, 0.17 }, hover = { 0.115, 0.14, 0.225 }, border = { 0.16, 0.19, 0.29 },
    text = { 0.92, 0.93, 0.97 }, muted = { 0.57, 0.62, 0.74 }, accent = { 0.98, 0.76, 0.34 }, art = { 0.78, 0.85, 1 }, artA = 0.85 },
  gold = { label = "Taverne", bg = { 0.065, 0.058, 0.048 }, header = { 0.135, 0.098, 0.055 }, side = { 0.054, 0.047, 0.038 },
    panel = { 0.088, 0.077, 0.062 }, row = { 0.096, 0.084, 0.067 }, hover = { 0.145, 0.118, 0.082 }, border = { 0.29, 0.225, 0.135 },
    text = { 0.95, 0.91, 0.84 }, muted = { 0.70, 0.64, 0.54 }, accent = { 1, 0.80, 0.40 }, art = { 1, 0.74, 0.4 }, artA = 0.5 },
  emerald = { label = "Émeraude", bg = { 0.035, 0.07, 0.055 }, header = { 0.05, 0.12, 0.09 }, side = { 0.03, 0.058, 0.045 },
    panel = { 0.055, 0.1, 0.078 }, row = { 0.062, 0.11, 0.086 }, hover = { 0.085, 0.15, 0.115 }, border = { 0.14, 0.28, 0.2 },
    text = { 0.9, 0.97, 0.92 }, muted = { 0.58, 0.72, 0.64 }, accent = { 0.36, 1, 0.6 }, art = { 0.7, 1, 0.82 }, artA = 0.6 },
  dark = { label = "Graphite", bg = { 0.05, 0.055, 0.065 }, header = { 0.085, 0.09, 0.105 }, side = { 0.043, 0.047, 0.055 },
    panel = { 0.075, 0.08, 0.095 }, row = { 0.082, 0.088, 0.104 }, hover = { 0.115, 0.122, 0.145 }, border = { 0.18, 0.19, 0.23 },
    text = { 0.9, 0.9, 0.92 }, muted = { 0.6, 0.62, 0.68 }, accent = { 0.3, 0.8, 1 }, art = { 0.85, 0.9, 1 }, artA = 0.35 },
}
-- « Polaire » (défaut) : ardoise neutre, filets d'1 px, aucun décor, un seul accent bleu froid.
-- Inspiré de la mise en page sobre de Polestar et des réglages en cartes de OneForAll.
SKINS.polar = { label = "Polaire", flat = true,
  bg = { 0.102, 0.110, 0.122 }, header = { 0.118, 0.126, 0.140 }, side = { 0.082, 0.088, 0.098 },
  panel = { 0.125, 0.133, 0.148 }, row = { 0.113, 0.121, 0.134 }, hover = { 0.155, 0.166, 0.184 }, border = { 0.195, 0.207, 0.226 },
  text = { 0.965, 0.972, 0.982 }, muted = { 0.620, 0.645, 0.685 }, accent = { 0.36, 0.69, 1.0 }, art = { 1, 1, 1 }, artA = 0 }
local slotMenu -- liste déroulante des emplacements (page Améliorations)
local SKIN_ORDER = { "polar", "night", "gold", "emerald", "dark" }
local function skin() return SKINS[(ns.db and ns.db.skin) or "polar"] or SKINS.polar end
local function accent()
  if ns.db and ns.db.accent == "class" then
    local _, class = UnitClass("player")
    local c = (C_ClassColor and C_ClassColor.GetClassColor and C_ClassColor.GetClassColor(class)) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class])
    if c then return { c.r, c.g, c.b } end
  end
  return skin().accent
end
local function rgb(c, a) return c[1], c[2], c[3], a or 1 end

---------------------------------------------------------------------------
-- Police Inter (repli sur la police du jeu si le fichier n'est pas encore connu du client)
---------------------------------------------------------------------------
local FONT_FILES = { regular = MEDIA .. "Fonts\\Inter-Regular.ttf", medium = MEDIA .. "Fonts\\Inter-Medium.ttf", bold = MEDIA .. "Fonts\\Inter-SemiBold.ttf" }
-- Modèles du jeu (ils gardent leur couleur par défaut) → graisse et taille
local TEMPLATE_FONT = { GameFontNormal = { "medium", 13 }, GameFontHighlight = { "regular", 13 }, GameFontHighlightSmall = { "regular", 11 },
  GameFontNormalLarge = { "bold", 16 }, GameFontNormalHuge = { "bold", 24 }, GameFontDisableSmall = { "regular", 10 } }
local function setFont(obj, kind, size)
  local ok, res = pcall(obj.SetFont, obj, FONT_FILES[kind] or FONT_FILES.regular, size, "")
  if ok and res ~= false then return end
  local base = _G.GameFontHighlight
  local path, _, flags = base and base:GetFont()
  if path then obj:SetFont(path, size, flags) end
end
-- Toutes les chaînes créées, avec leur police : un texte posé pendant que le jeu charge une police
-- personnalisée reste parfois invisible (rien n'est redessiné tant qu'il ne change pas). On les repose
-- quelques instants après l'affichage (voir refreshFonts).
local allTexts = setmetatable({}, { __mode = "k" })
local function text(parent, template, size, kind)
  template = template or "GameFontHighlight"
  local fs = parent:CreateFontString(nil, "OVERLAY", template)
  local def = TEMPLATE_FONT[template] or TEMPLATE_FONT.GameFontHighlight
  setFont(fs, kind or def[1], size or def[2])
  fs:SetJustifyH("LEFT")
  allTexts[fs] = { kind or def[1], size or def[2] }
  return fs
end
local function refreshFonts()
  for fs, f in pairs(allTexts) do
    if fs.GetText and fs:IsVisible() then
      local t = fs:GetText()
      setFont(fs, f[1], f[2])
      if t and t ~= "" then fs:SetText(" "); fs:SetText(t) end
    end
  end
end

---------------------------------------------------------------------------
-- Formes : rectangles arrondis, ombre, dégradés
---------------------------------------------------------------------------
-- Rectangle aux coins arrondis : 4 quarts de disque (Media\circle) + 3 bandes. « inset » : retrait depuis le bord.
local function roundRect(owner, layer, sub, r, inset)
  inset = inset or 0
  local o = { t = {} }
  local function tex(file)
    local t = owner:CreateTexture(nil, layer, nil, sub)
    t:SetTexture(file)
    o.t[#o.t + 1] = t
    return t
  end
  for _, c in ipairs({ { "TOPLEFT", 0, 0.5, 0, 0.5, 1, -1 }, { "TOPRIGHT", 0.5, 1, 0, 0.5, -1, -1 },
                       { "BOTTOMLEFT", 0, 0.5, 0.5, 1, 1, 1 }, { "BOTTOMRIGHT", 0.5, 1, 0.5, 1, -1, 1 } }) do
    local t = tex(MEDIA .. "circle")
    t:SetTexCoord(c[2], c[3], c[4], c[5])
    t:SetSize(r, r)
    t:SetPoint(c[1], owner, c[1], c[6] * inset, c[7] * inset)
  end
  local mid = tex(WHITE)
  mid:SetPoint("TOPLEFT", owner, "TOPLEFT", inset + r, -inset); mid:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT", -inset - r, inset)
  local left = tex(WHITE)
  left:SetPoint("TOPLEFT", owner, "TOPLEFT", inset, -inset - r); left:SetPoint("BOTTOMRIGHT", owner, "BOTTOMLEFT", inset + r, inset + r)
  local right = tex(WHITE)
  right:SetPoint("TOPRIGHT", owner, "TOPRIGHT", -inset, -inset - r); right:SetPoint("BOTTOMLEFT", owner, "BOTTOMRIGHT", -inset - r, inset + r)
  function o:SetColor(cr, cg, cb, ca) for _, t in ipairs(self.t) do t:SetVertexColor(cr, cg, cb, ca or 1) end end
  function o:SetShown(v) for _, t in ipairs(self.t) do if v then t:Show() else t:Hide() end end end
  return o
end
-- Cadre arrondi : bordure d'un pixel + fond
local function box(owner, layer, r)
  local b = { border = roundRect(owner, layer, 0, r), fill = roundRect(owner, layer, 1, r - 1, 1) }
  function b:SetColors(fill, border, fa)
    self.fill:SetShown(true)
    self.fill:SetColor(fill[1], fill[2], fill[3], fa or 1)
    if border then self.border:SetShown(true); self.border:SetColor(rgb(border)) else self.border:SetShown(false) end
  end
  function b:SetShown(v) self.border:SetShown(v); self.fill:SetShown(v) end
  return b
end
-- Dégradé d'un bord vers l'autre : « right » = opaque à gauche ; « down » = opaque en haut ; « up » = opaque en bas
local function fade(owner, layer, sub, dir)
  local t = owner:CreateTexture(nil, layer, nil, sub)
  t:SetTexture(MEDIA .. "fade")
  if dir == "down" then t:SetTexCoord(0, 0, 1, 0, 0, 1, 1, 1)
  elseif dir == "up" then t:SetTexCoord(1, 0, 0, 0, 1, 1, 0, 1)
  elseif dir == "left" then t:SetTexCoord(1, 0, 0, 1) end
  return t
end
-- Ombre portée douce autour de la fenêtre (9 morceaux de Media\shadow)
local function shadow(owner)
  local S, O, F = 30, 22, 0.25
  local function piece(l, r, t, b)
    local x = owner:CreateTexture(nil, "BACKGROUND", nil, -8)
    x:SetTexture(MEDIA .. "shadow"); x:SetTexCoord(l, r, t, b)
    return x
  end
  local tl = piece(0, F, 0, F); tl:SetSize(S, S); tl:SetPoint("TOPLEFT", -O, O)
  local tr = piece(1 - F, 1, 0, F); tr:SetSize(S, S); tr:SetPoint("TOPRIGHT", O, O)
  local bl = piece(0, F, 1 - F, 1); bl:SetSize(S, S); bl:SetPoint("BOTTOMLEFT", -O, -O)
  local br = piece(1 - F, 1, 1 - F, 1); br:SetSize(S, S); br:SetPoint("BOTTOMRIGHT", O, -O)
  local t = piece(F, 1 - F, 0, F); t:SetPoint("TOPLEFT", tl, "TOPRIGHT"); t:SetPoint("BOTTOMRIGHT", tr, "BOTTOMLEFT")
  local b = piece(F, 1 - F, 1 - F, 1); b:SetPoint("TOPLEFT", bl, "TOPRIGHT"); b:SetPoint("BOTTOMRIGHT", br, "BOTTOMLEFT")
  local l = piece(0, F, F, 1 - F); l:SetPoint("TOPLEFT", tl, "BOTTOMLEFT"); l:SetPoint("BOTTOMRIGHT", bl, "TOPRIGHT")
  local r = piece(1 - F, 1, F, 1 - F); r:SetPoint("TOPLEFT", tr, "BOTTOMLEFT"); r:SetPoint("BOTTOMRIGHT", br, "TOPRIGHT")
  local c = piece(F, 1 - F, F, 1 - F); c:SetPoint("TOPLEFT", tl, "BOTTOMRIGHT"); c:SetPoint("BOTTOMRIGHT", br, "TOPLEFT")
end

---------------------------------------------------------------------------
-- Boutons : « primary » (doré plein), « secondary » (contour), « ghost » (texte seul), « tab » (onglet souligné),
-- « cell » (case de couleur libre, grille des disponibilités)
---------------------------------------------------------------------------
local function styleButton(b)
  local s, a = skin(), accent()
  local st = b.style
  if st == "primary" then
    local k = b.hover and 1 or 0.9
    b.box:SetColors({ a[1] * k, a[2] * k, a[3] * k }, { a[1] * 0.7, a[2] * 0.7, a[3] * 0.7 })
    b.text:SetTextColor(0.1, 0.08, 0.04)
    b.line:Hide()
  elseif st == "tab" then
    if b.hover and not b.active then b.box:SetColors(s.hover, nil, 0.7) else b.box:SetShown(false) end
    b.text:SetTextColor(rgb(b.active and a or (b.hover and s.text or s.muted)))
    b.line:SetVertexColor(rgb(a))
    if b.active then b.line:Show() else b.line:Hide() end
  elseif st == "ghost" then
    if b.hover then b.box:SetColors(s.hover, nil, 0.8) else b.box:SetShown(false) end
    b.text:SetTextColor(rgb(b.hover and s.text or s.muted))
    b.line:Hide()
  elseif st == "cell" then
    b.box:SetColors(b.cellBg or s.row, b.hover and a or (b.cellBorder or s.border))
    b.text:SetTextColor(rgb(s.text))
    b.line:Hide()
  else
    b.box:SetColors(b.hover and s.hover or s.row, (b.hover or b.active) and a or s.border)
    b.text:SetTextColor(rgb(b.active and a or s.text))
    b.line:Hide()
  end
  b:SetAlpha(b.disabled and 0.45 or 1)
end

local function makeButton(parent, label, w, h, onClick, style)
  local b = CreateFrame("Button", nil, parent)
  h = h or 28
  b:SetSize(w, h)
  b.style, b.hover, b.active, b.disabled, b.tip, b.cellBg, b.cellBorder = style or "secondary", false, false, false, false, false, false
  b.box = box(b, "BACKGROUND", math.min(6, math.floor(h / 2)))
  b.text = text(b, "GameFontHighlight", 12, "medium")
  b.text:SetPoint("CENTER", 0, 0); b.text:SetJustifyH("CENTER"); b.text:SetText(label or "")
  b.line = b:CreateTexture(nil, "ARTWORK"); b.line:SetTexture(WHITE); b.line:SetHeight(2)
  b.line:SetPoint("BOTTOMLEFT", 8, -1); b.line:SetPoint("BOTTOMRIGHT", -8, -1); b.line:Hide()
  b:SetScript("OnEnter", function(self)
    self.hover = true; styleButton(self)
    if self.tip then GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:AddLine(self.tip, 1, 1, 1, true); GameTooltip:Show() end
  end)
  b:SetScript("OnLeave", function(self) self.hover = false; styleButton(self); if self.tip then GameTooltip:Hide() end end)
  b:SetScript("OnClick", onClick)
  function b:SetActive(on) self.active = on and true or false; styleButton(self) end
  function b:SetUsable(on) self.disabled = not on; if self.SetEnabled then self:SetEnabled(on and true or false) end; styleButton(self) end
  function b:Restyle() styleButton(self) end
  styleButton(b)
  return b
end
-- Compatibilité avec le code des pages (grille des disponibilités)
local function flatButton(parent, label, w, h, onClick) return makeButton(parent, label, w, h, onClick, "secondary") end
local function paint(f, bg, border)
  if not f.box then return end
  f.style, f.cellBg, f.cellBorder = "cell", bg, border or false
  styleButton(f)
end

-- Pastille arrondie (étiquettes du détail, version)
local function pill(parent)
  local p = CreateFrame("Frame", nil, parent)
  p:SetHeight(20)
  p.box = roundRect(p, "BACKGROUND", 0, 10)
  p.text = text(p, "GameFontHighlightSmall", 11, "medium")
  p.text:SetPoint("CENTER", 0, 0); p.text:SetJustifyH("CENTER")
  function p:Set(label, color)
    self.text:SetText(label)
    local tw = self.text:GetStringWidth()
    self:SetWidth((ns.isNum(tw) and tw > 0) and math.ceil(tw + 18) or (#label * 6 + 18))
    self.box:SetColor(color[1], color[2], color[3], 0.18)
    self.text:SetTextColor(color[1], color[2], color[3])
    self:Show()
  end
  return p
end

---------------------------------------------------------------------------
-- Objets : icône, nom, couleur
---------------------------------------------------------------------------
local function itemIcon(id, link)
  local f = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
  if f and id then local ok, ic = pcall(f, id); if ok and ic then return ic end end
  return "Interface\\Icons\\INV_Misc_QuestionMark"
end

local function itemName(id, link)
  local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if GetInfo then
    local ok, name, l, q = pcall(GetInfo, link or id)
    if ok and ns.isStr(name) then return name, q, l end
  end
  if C_Item and C_Item.RequestLoadItemDataByID and id then pcall(C_Item.RequestLoadItemDataByID, id) end
  local d = id and ns.DBItem(id)
  -- En attendant la réponse du serveur : le nom anglais de la base plutôt que « Objet 12345 »
  local en = id and ns.ITEMS_NAME and ns.ITEMS_NAME[id]
  return en or "Objet en chargement…", d and d.q or 2, nil
end

local function categoryOf(d)
  local t, z = ns.ParseSource(d.src)
  if t == "d" then
    local kind = ns.INSTANCES and ns.INSTANCES[tonumber(z) or 0]
    return kind == 2 and "raid" or (kind == 1 and "dungeon" or "world")
  end
  return ({ q = "quest", r = "rep", c = "craft", v = "vendor", p = "pvp" })[t] or "other"
end

local function slotsOf(loc)
  if not loc then return nil end
  if ns.LOC_SLOTS[loc] then return ns.LOC_SLOTS[loc] end
  if loc == "INVTYPE_WEAPON" then return { 16, 17 } end
  if loc == "INVTYPE_WEAPONMAINHAND" or loc == "INVTYPE_2HWEAPON" then return { 16 } end
  if loc == "INVTYPE_WEAPONOFFHAND" or loc == "INVTYPE_SHIELD" or loc == "INVTYPE_HOLDABLE" then return { 17 } end
end

local function linkInChat(link)
  if not link then return end
  if not (ChatEdit_InsertLink and ChatEdit_InsertLink(link)) and ChatFrame_OpenChat then ChatFrame_OpenChat(link) end
end

---------------------------------------------------------------------------
-- Liste de souhaits
---------------------------------------------------------------------------
function ns:Wishlist()
  self.db.wish = self.db.wish or {}
  local w = self.db.wish[self.charKey]
  if not w then w = {}; self.db.wish[self.charKey] = w end
  return w
end
function ns:ToggleWish(id)
  if not id then return end
  local w = self:Wishlist()
  w[id] = not w[id] or nil
  local name = itemName(id)
  ns.Print(name .. (w[id] and " ajouté à ta liste de souhaits." or " retiré de ta liste de souhaits."))
  self:RefreshHub()
end

---------------------------------------------------------------------------
-- Panneau de détail (à droite des listes)
---------------------------------------------------------------------------
local function buildDetail(f)
  local p = CreateFrame("Frame", nil, f.body)
  p:SetWidth(DETAIL_W)
  p:SetPoint("TOPRIGHT", f.body, "TOPRIGHT", 0, LIST_TOP); p:SetPoint("BOTTOMRIGHT", f.body, "BOTTOMRIGHT", 0, 0)
  p.box = box(p, "BACKGROUND", 8)
  p.art = p:CreateTexture(nil, "BORDER", nil, 0); p.art:SetTexture(MEDIA .. "stars"); p.art:SetTexCoord(0.5, 0.875, 0, 1)
  p.art:SetPoint("TOPLEFT", 1, -1); p.art:SetPoint("TOPRIGHT", -1, -1); p.art:SetHeight(96)
  p.artFade = fade(p, "BORDER", 1, "up"); p.artFade:SetAllPoints(p.art)
  p.iconBorder = p:CreateTexture(nil, "ARTWORK", nil, 1); p.iconBorder:SetTexture(WHITE); p.iconBorder:SetSize(54, 54); p.iconBorder:SetPoint("TOPLEFT", 18, -22)
  p.glow = p:CreateTexture(nil, "ARTWORK", nil, 0); p.glow:SetTexture(MEDIA .. "glow"); p.glow:SetSize(130, 130); p.glow:SetPoint("CENTER", p.iconBorder, "CENTER")
  p.icon = p:CreateTexture(nil, "ARTWORK", nil, 2); p.icon:SetSize(50, 50); p.icon:SetPoint("CENTER", p.iconBorder, "CENTER"); p.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  p.name = text(p, "GameFontNormal", 15, "bold"); p.name:SetPoint("TOPLEFT", p.iconBorder, "TOPRIGHT", 12, -2); p.name:SetWidth(DETAIL_W - 104)
  p.name:SetWordWrap(true)
  if p.name.SetMaxLines then p.name:SetMaxLines(2) end
  p.kind = text(p, "GameFontHighlightSmall", 11); p.kind:SetPoint("TOPLEFT", p.name, "BOTTOMLEFT", 0, -4); p.kind:SetWidth(DETAIL_W - 104)
  p.tags, p.lines = {}, {}
  p.primary = makeButton(p, "", DETAIL_W - 32, 32, nil, "primary"); p.primary:SetPoint("BOTTOM", 0, 54)
  p.secondary = makeButton(p, "", DETAIL_W - 32, 30, nil, "secondary"); p.secondary:SetPoint("BOTTOM", 0, 16)
  p.empty = text(p, "GameFontHighlight", 12); p.empty:SetPoint("CENTER", 0, 20); p.empty:SetWidth(DETAIL_W - 60); p.empty:SetJustifyH("CENTER")
  p:Hide()
  return p
end

-- info : { icon, name, q, nameColor, kind, tags = { { texte, couleur } }, lines = { { libellé, valeur, couleur } }, primary = { texte, fn }, secondary = { … } }
local function setDetail(info)
  local p, s, a = hub.detail, skin(), accent()
  local show = info ~= nil
  for _, x in ipairs({ p.icon, p.iconBorder, p.name, p.kind, p.glow }) do if show then x:Show() else x:Hide() end end
  for _, t in ipairs(p.tags) do t:Hide() end
  for _, l in ipairs(p.lines) do l.k:Hide(); l.v:Hide(); if l.sep then l.sep:Hide(); l.ib:Hide(); l.ic:Hide() end end
  if show and info.primary then p.primary:Show() else p.primary:Hide() end
  if show and info.secondary then p.secondary:Show() else p.secondary:Hide() end
  if not show then
    p.empty:SetText(hub.detailEmpty or ""); p.empty:SetTextColor(rgb(s.muted)); p.empty:Show()
    return
  end
  p.empty:Hide()
  p.icon:SetTexture(info.icon)
  local qc = QCOLOR[info.q or 1] or QCOLOR[1]
  p.iconBorder:SetVertexColor(qc[1], qc[2], qc[3], 1)
  p.glow:SetVertexColor(qc[1], qc[2], qc[3], 0.35)
  local nc = info.nameColor or qc
  p.name:SetText(info.name or ""); p.name:SetTextColor(nc[1], nc[2], nc[3])
  p.kind:SetText(info.kind or ""); p.kind:SetTextColor(rgb(s.muted))
  -- Étiquettes, sur une ou plusieurs lignes
  local x, y = 18, -92
  local nh, kh = p.name:GetStringHeight(), p.kind:GetStringHeight()
  if ns.isNum(nh) and ns.isNum(kh) then y = math.min(-92, -(24 + nh + 4 + kh + 12)) end
  for i, tg in ipairs(info.tags or {}) do
    local t = p.tags[i]
    if not t then t = pill(p); p.tags[i] = t end
    t:Set(tg[1], tg[2] or a)
    local tw = t:GetWidth()
    tw = (ns.isNum(tw) and tw > 0) and tw or 80
    if x > 18 and x + tw > DETAIL_W - 16 then x, y = 18, y - 26 end
    t:ClearAllPoints(); t:SetPoint("TOPLEFT", p, "TOPLEFT", x, y)
    x = x + tw + 6
  end
  y = y - ((info.tags and #info.tags > 0) and 36 or 4)
  -- Lignes « libellé : valeur »
  -- Place jusqu'aux boutons du bas : au-delà, les lignes sont coupées (jamais par-dessus les boutons)
  local ph = p:GetHeight()
  local limit = (ns.isNum(ph) and ph > 200) and -(ph - ((info.primary and 64 or 0) + (info.secondary and 44 or 0) + 16)) or nil
  for i, kv in ipairs(info.lines or {}) do
    if limit and y < limit + 14 then break end
    local l = p.lines[i]
    if not l then
      l = { k = text(p, "GameFontHighlightSmall", 11), v = text(p, "GameFontHighlight", 12) }
      l.v:SetWidth(DETAIL_W - 120); l.v:SetWordWrap(true)
      p.lines[i] = l
    end
    -- Bloc pleine largeur : titre de section, puis contenu (avec icône éventuelle) sur toute la largeur
    local blk = kv.block
    local ix = (blk and kv.icon) and 40 or 0
    if not l.sep then
      l.sep = p:CreateTexture(nil, "ARTWORK"); l.sep:SetTexture(WHITE); l.sep:SetHeight(1)
      l.ib = p:CreateTexture(nil, "ARTWORK", nil, 1); l.ib:SetTexture(WHITE); l.ib:SetSize(34, 34)
      l.ic = p:CreateTexture(nil, "ARTWORK", nil, 2); l.ic:SetSize(30, 30); l.ic:SetPoint("CENTER", l.ib, "CENTER"); l.ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    l.sep:Hide(); l.ib:Hide(); l.ic:Hide()
    if blk and i > 1 then
      l.sep:ClearAllPoints(); l.sep:SetPoint("TOPLEFT", p, "TOPLEFT", 18, y + 6); l.sep:SetPoint("TOPRIGHT", p, "TOPRIGHT", -18, y + 6)
      l.sep:SetVertexColor(1, 1, 1, 0.07); l.sep:Show()
    end
    l.k:SetText(kv[1]); l.k:SetTextColor(rgb(blk and a or s.muted)); l.k:ClearAllPoints(); l.k:SetPoint("TOPLEFT", p, "TOPLEFT", 18, y - 1); l.k:Show()
    l.v:SetText(kv[2] or ""); l.v:SetTextColor(rgb(kv[3] or s.text)); l.v:ClearAllPoints()
    if blk then
      y = y - 18
      l.v:SetWidth(DETAIL_W - 36 - ix); l.v:SetPoint("TOPLEFT", p, "TOPLEFT", 18 + ix, y)
      if kv.icon then
        local qc = QCOLOR[kv.q or 1] or QCOLOR[1]
        l.ib:ClearAllPoints(); l.ib:SetPoint("TOPLEFT", p, "TOPLEFT", 18, y); l.ib:SetVertexColor(qc[1], qc[2], qc[3], 1); l.ib:Show()
        l.ic:SetTexture(kv.icon); l.ic:Show()
      end
    else
      l.v:SetWidth(DETAIL_W - 120); l.v:SetPoint("TOPLEFT", p, "TOPLEFT", 104, y)
    end
    l.v:Show()
    local hgt = l.v:GetStringHeight()
    hgt = (ns.isNum(hgt) and hgt > 0) and hgt or 14
    if blk then hgt = math.max(hgt, kv.icon and 34 or 0) + 6 end
    if limit and y - hgt < limit then
      -- Coupe la valeur à la place qui reste
      local room = y - limit
      if room < 14 then l.k:Hide(); l.v:Hide(); break end
      l.v:SetHeight(room); l.v:SetMaxLines(math.max(1, math.floor(room / 14)))
    elseif l.v.SetMaxLines then l.v:SetMaxLines(0); l.v:SetHeight(0) end
    y = y - math.max(20, hgt + 8)
  end
  if info.primary then p.primary.text:SetText(info.primary[1]); p.primary:SetScript("OnClick", info.primary[2]); p.primary:Restyle() end
  if info.secondary then p.secondary.text:SetText(info.secondary[1]); p.secondary:SetScript("OnClick", info.secondary[2]); p.secondary:Restyle() end
end

-- Couleur de texte d'une qualité d'objet
local function qhex(q)
  local c = QCOLOR[q or 1] or QCOLOR[1]
  return string.format("|cff%02x%02x%02x", math.floor(c[1] * 255), math.floor(c[2] * 255), math.floor(c[3] * 255))
end
local GREY, GREEN, RED = "|cff9a9a9a", "|cff4dff66", "|cffff6060"

-- Étiquette de rang fixe pour ta spé (« Rang 16 / 82 »), colorée selon la place
local function rankTag(link)
  if not link then return nil end
  local ok, r, t = pcall(ns.SlotRank, ns, link)
  if not (ok and ns.isNum(r) and ns.isNum(t) and t > 1) then return nil end
  local f = (r - 1) / (t - 1)
  local col = r == 1 and { 1, 0.82, 0.25 } or f <= 0.1 and { 0.3, 1, 0.4 } or f <= 0.35 and { 0.55, 0.85, 1 } or { 0.75, 0.75, 0.75 }
  return { (r == 1 and "★ " or "") .. string.format("Rang %d / %d pour ta spé", r, t), col }, r, t
end

-- Qui peut fabriquer l'objet : toi, tes personnages (recettes lues), ta guilde (addon)
local function craftersOf(id)
  if not id then return {} end
  local out, seen = {}, {}
  local function add(n)
    n = tostring(n):match("^[^%-]+") or tostring(n)
    if not seen[n] then seen[n] = true; out[#out + 1] = n end
  end
  local c = ns.db and ns.db.crafts and ns.db.crafts[id]
  if c and c.by then for who in pairs(c.by) do if who == ns.charKey then add("toi") else add(who) end end end
  if ns.GuildMembers then
    local ok, members = pcall(ns.GuildMembers, ns)
    local code = "i" .. id
    for n, m in pairs(ok and members or {}) do
      for _, list in pairs(m.recipes or {}) do
        if ("," .. tostring(list) .. ","):find("," .. code .. ",", 1, true) then add(n); break end
      end
    end
  end
  return out
end
ns.HubCraftersOf = craftersOf

-- Détail d'un objet (amélioration, résultat de recherche, offre de l'HV, souhait, sacs) : en sections
-- « Pour ta spé », « Comment l'obtenir », « Tu portes »
local function itemDetail(d)
  local id = d.id or (d.link and ns.GetItemID(d.link))
  local db = id and ns.DBItem(id)
  local name, q, link = itemName(id, d.link)
  link = d.link or link
  local loc = db and db.loc
  local slots = slotsOf(loc)
  local info = { icon = d.icon or itemIcon(id, link), name = name, q = q, tags = {}, lines = {} }
  local kind = {}
  local where = loc and (WEAPON_LOC_NAMES[loc] or (slots and ns.SLOT_NAMES[slots[1]]))
  if where then kind[#kind + 1] = where end
  if db and db.ilvl and db.ilvl > 0 then kind[#kind + 1] = "iLvl " .. db.ilvl end
  if db and db.req and db.req > 1 then kind[#kind + 1] = "niveau " .. db.req end
  info.kind = table.concat(kind, " · ")
  local okg, diff, pct = pcall(ns.UpgradeGain, ns, link or ("wfo:" .. tostring(id)))
  if not okg then diff, pct = nil, nil end
  local wear = db and ns:CanWear(db)
  if wear then local rt = rankTag(link or ("wfo:" .. tostring(id))); if rt then info.tags[#info.tags + 1] = rt end end
  if db then info.tags[#info.tags + 1] = { CATEGORY_NAMES[categoryOf(db)] or "Autre", accent() } end
  if db and not ns:IsOpen(db) then info.tags[#info.tags + 1] = { "Bientôt", { 1, 0.55, 0.2 } } end
  if db and ns.PvPRankRequired and ns:PvPRankRequired(db) > ns:PvPRank() then
    info.tags[#info.tags + 1] = { string.format("Rang JcJ %d requis", ns:PvPRankRequired(db)), { 1, 0.55, 0.2 } }
  end
  if db and not wear then info.tags[#info.tags + 1] = { "Pas pour toi", { 1, 0.4, 0.4 } } end
  if id and ns:Wishlist()[id] then info.tags[#info.tags + 1] = { "Liste de souhaits", accent() } end

  -- Pour ta spé
  if ns.isNum(pct) or ns.isNum(diff) then
    local t
    if ns.isNum(pct) and pct > 0.05 then t = GREEN .. string.format("+%.0f %% par rapport à ce que tu portes", pct) .. "|r"
    elseif ns.isNum(pct) and pct < -0.05 then t = RED .. string.format("%.0f %% par rapport à ce que tu portes", pct) .. "|r"
    else t = GREY .. "Équivalent à ce que tu portes|r" end
    if ns.isNum(diff) then t = t .. "\n" .. GREY .. string.format("%+.1f points de score", diff) .. "|r" end
    if db and db.stats and db.stats.INT and ns.ManaFactor then
      local f, n, pm = ns:ManaFactor()
      if n and n >= 5 and f < 0.999 then
        t = t .. "\n" .. GREY .. string.format("Intelligence comptée à %.0f %% (%d combats, %.0f %% finis sous 20 %% de mana)", f * 100, n, (pm or 0) * 100) .. "|r"
      end
    end
    info.lines[#info.lines + 1] = { "Pour ta spé", t, block = true }
  end

  -- Comment l'obtenir : source, conditions, HV, fabrication
  local how = { db and ns:SourceText(db) or (d.sub or "Source inconnue") }
  local rq = id and ns.RepRequirement and ns:RepRequirement(id)
  if rq and not tostring(how[1]):find(rq.name, 1, true) then
    how[#how + 1] = (rq.ok and GREEN .. "✓ " or RED .. "✗ ") .. "Réputation " .. rq.name .. " : " .. rq.needText
      .. (rq.curText and (" (tu es " .. rq.curText .. ")") or "") .. "|r"
  end
  if id and C_TooltipInfo and C_TooltipInfo.GetItemByID then
    local okT, tip = pcall(C_TooltipInfo.GetItemByID, id)
    if okT and type(tip) == "table" and type(tip.lines) == "table" then
      local seen = {}
      for _, l in ipairs(tip.lines) do
        local t = ns.isStr(l.leftText) and l.leftText or ""
        if (t:find("^Requi") or t:find("^Nécessite") or t:find("^Niveau %d+ requis") or t:find("^Rang ")) and not seen[t] then
          seen[t] = true
          local c = l.leftColor
          local red = type(c) == "table" and ns.isNum(c.r) and c.r > 0.9 and ns.isNum(c.g) and c.g < 0.3
          how[#how + 1] = red and (RED .. "✗ " .. t .. "|r") or (GREEN .. "✓ " .. t .. "|r")
        end
      end
    end
  end
  local price = id and ns.AHPrice and ns:AHPrice(id)
  if price then how[#how + 1] = "Hôtel des ventes : " .. ns.MoneyText(price) end
  if id and ns.CraftTooltipLines then
    local okC, cl = pcall(ns.CraftTooltipLines, ns, id)
    if okC and cl then
      for _, x in ipairs(cl) do how[#how + 1] = GREY .. tostring(x[1]) .. " :|r " .. tostring(x[2]) end
      if cl.note then how[#how + 1] = GREY .. cl.note .. "|r" end
    end
  end
  local who = craftersOf(id)
  if #who > 0 then
    local g = {}
    for i = 1, math.min(#who, 4) do g[i] = who[i] end
    how[#how + 1] = GREEN .. "Peut le fabriquer : " .. table.concat(g, ", ") .. (#who > 4 and (" +" .. (#who - 4)) or "") .. "|r"
  end
  info.lines[#info.lines + 1] = { "Comment l'obtenir", table.concat(how, "\n"), block = true }

  -- Tu portes : pièce actuelle avec son icône et son rang
  if slots then
    for _, sl in ipairs(slots) do
      local l = ns:Equipped().links[sl]
      if l then
        local cid = ns.GetItemID(l)
        local cn, cq = itemName(cid, l)
        local il = ns.GetItemLevel(l)
        local _, r, t = rankTag(l)
        local sub = {}
        if il then sub[#sub + 1] = "iLvl " .. il end
        if r then sub[#sub + 1] = string.format("rang %d / %d", r, t) end
        info.lines[#info.lines + 1] = { "Tu portes", qhex(cq) .. cn .. "|r" .. (#sub > 0 and ("\n" .. GREY .. table.concat(sub, " · ") .. "|r") or ""),
          block = true, icon = itemIcon(cid, l), q = cq }
      end
    end
    local any = false
    for _, sl in ipairs(slots) do if ns:Equipped().links[sl] then any = true end end
    if not any then info.lines[#info.lines + 1] = { "Tu portes", GREY .. "Rien à cet emplacement|r", block = true } end
  end
  if id then
    info.primary = { ns:Wishlist()[id] and "Retirer de ma liste de souhaits" or "Ajouter à ma liste de souhaits", function() ns:ToggleWish(id) end }
  end
  if link then info.secondary = { "Lien dans le chat", function() linkInChat(link) end } end
  return info
end

---------------------------------------------------------------------------
-- Lignes des listes (réutilisées)
---------------------------------------------------------------------------
local showDetail -- (définie plus bas : elle dépend de la vue armurerie)

local function rowKey(d) return d and (d.key or (d.id and ("i" .. d.id)) or d.link or d.title) end

local function paintRow(r)
  local s, a = skin(), accent()
  if r.isHead then r.bg:SetShown(false); r.sel:Hide(); return end
  local sel = r.data and hub.selKey and rowKey(r.data) == hub.selKey
  if sel or r.hover then r.bg:SetColor(rgb(s.hover, sel and 1 or 0.7)); r.bg:SetShown(true) else r.bg:SetShown(false) end
  r.sel:SetVertexColor(rgb(a))
  if sel then r.sel:Show() else r.sel:Hide() end
end

local function rowOnEnter(self)
  self.hover = true; paintRow(self)
  local d = self.data
  if not d or self.isHead then return end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  -- « hyper » : objet avec son enchantement (« item:ID:ENCH »), pour la fiche d'un membre de la guilde
  if d.link then GameTooltip:SetHyperlink(d.link)
  elseif d.hyper then GameTooltip:SetHyperlink(d.hyper)
  elseif d.spellID then GameTooltip:SetSpellByID(d.spellID)
  elseif d.id then GameTooltip:SetHyperlink("item:" .. d.id)
  elseif d.tip then GameTooltip:AddLine(d.tip, 1, 1, 1, true) end
  local extra = type(d.extraTip) == "function" and d.extraTip() or d.extraTip
  if extra then GameTooltip:AddLine(extra, 0.6, 0.8, 1, true) end
  for _, l in ipairs(d.tipLines or {}) do GameTooltip:AddLine(l, 1, 1, 1, true) end
  if d.id and not d.noWish then
    GameTooltip:AddLine((hub.detailOn and "Clic : détail · " or "") .. "clic droit : liste de souhaits", 0.5, 0.5, 0.5)
    GameTooltip:AddLine("Maj + clic : lien · Ctrl + clic : essayer · Alt + clic : liens web", 0.5, 0.5, 0.5)
  end
  GameTooltip:Show()
end
local function rowOnLeave(self)
  self.hover = false; paintRow(self)
  GameTooltip:Hide()
end
local function rowOnClick(self, button)
  local d = self.data
  if not d or self.isHead then return end
  if button == "RightButton" and d.onRightClick then d.onRightClick() return end
  if button == "RightButton" and d.id and not d.noWish then ns:ToggleWish(d.id) return end
  -- Ctrl + clic : essayer l'objet sur ton personnage (cabine d'essayage du jeu), comme partout dans le jeu
  if IsControlKeyDown and IsControlKeyDown() and (d.id or d.link) then
    local _, _, link = itemName(d.id, d.link)
    link = d.link or link or ("item:" .. tostring(d.id))
    local ok = false
    if DressUpItemLink then ok = pcall(DressUpItemLink, link) end
    if not ok and DressUpLink then pcall(DressUpLink, link) end
    -- La cabine d'essayage passe devant cette fenêtre (sinon elle s'ouvre derrière)
    local dr = _G.DressUpFrame
    if dr and dr.IsShown and dr:IsShown() then pcall(dr.SetFrameStrata, dr, "DIALOG"); pcall(dr.Raise, dr) end
    return
  end
  -- Alt + clic : liens Wowhead et JudgeHype à copier
  if IsAltKeyDown and IsAltKeyDown() and (d.id or d.link) then
    ns:ShowItemLinks(d.id or ns.GetItemID(d.link))
    return
  end
  if IsShiftKeyDown and IsShiftKeyDown() and (d.link or d.id) then
    local _, _, link = itemName(d.id, d.link)
    linkInChat(d.link or link)
    return
  end
  if d.onClick then d.onClick() return end
  if hub.detailOn and (d.id or d.link) then
    -- Le panneau de détail n'apparaît qu'avec une ligne choisie (la liste prend toute la largeur sinon) ;
    -- re-clic sur la ligne choisie : panneau refermé
    if hub.detailShown and hub.selKey == rowKey(d) then hub.selKey = false; ns:ShowHub(hub.page) return end
    local relayout = not hub.detailShown
    hub.selKey, hub.selData = rowKey(d), d
    if relayout then ns:ShowHub(hub.page) return end
    showDetail(d)
    for _, r in ipairs(hub.rows) do if r:IsShown() then paintRow(r) end end
  end
end

local function makeRow(parent)
  local r = CreateFrame("Button", nil, parent)
  r:SetHeight(ROW_H - 2)
  r.hover, r.isHead, r.data = false, false, false
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r.bg = roundRect(r, "BACKGROUND", 0, 6); r.bg:SetShown(false)
  r.sep = r:CreateTexture(nil, "BACKGROUND", nil, 1); r.sep:SetTexture(WHITE); r.sep:SetHeight(1)
  r.sep:SetPoint("BOTTOMLEFT", 8, -1); r.sep:SetPoint("BOTTOMRIGHT", -8, -1)
  r.sel = r:CreateTexture(nil, "ARTWORK", nil, 2); r.sel:SetTexture(WHITE); r.sel:SetWidth(3)
  r.sel:SetPoint("TOPLEFT", 0, -7); r.sel:SetPoint("BOTTOMLEFT", 0, 7); r.sel:Hide()
  r.iconBorder = r:CreateTexture(nil, "ARTWORK", nil, 0); r.iconBorder:SetTexture(WHITE); r.iconBorder:SetSize(30, 30); r.iconBorder:SetPoint("LEFT", 10, 0)
  r.icon = r:CreateTexture(nil, "ARTWORK", nil, 1); r.icon:SetSize(28, 28); r.icon:SetPoint("CENTER", r.iconBorder, "CENTER"); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  r.name = text(r, "GameFontNormal", 13, "medium"); r.name:SetWordWrap(false)
  r.sub = text(r, "GameFontHighlightSmall", 11); r.sub:SetWordWrap(false)
  r.sub:SetPoint("BOTTOMLEFT", r.iconBorder, "BOTTOMRIGHT", 10, 1); r.sub:SetPoint("RIGHT", r, "RIGHT", -140, 0)
  r.right = text(r, "GameFontHighlight", 13, "bold"); r.right:SetPoint("TOPRIGHT", -12, -5); r.right:SetJustifyH("RIGHT")
  r.right2 = text(r, "GameFontHighlightSmall", 11); r.right2:SetPoint("BOTTOMRIGHT", -12, 5); r.right2:SetJustifyH("RIGHT")
  r.bar = r:CreateTexture(nil, "BORDER"); r.bar:SetTexture(WHITE); r.bar:SetHeight(2)
  r.bar:SetPoint("BOTTOMLEFT", r.iconBorder, "BOTTOMRIGHT", 10, -4)
  r.star = r:CreateTexture(nil, "OVERLAY"); r.star:SetTexture(MEDIA .. "circle"); r.star:SetSize(9, 9)
  r.star:SetPoint("TOPLEFT", r.iconBorder, "TOPLEFT", -3, 3); r.star:Hide()
  -- Titre de section
  r.head = text(r, "GameFontNormal", 11, "bold"); r.head:SetPoint("BOTTOMLEFT", 6, 7)
  r.headCount = text(r, "GameFontHighlightSmall", 11, "medium"); r.headCount:SetPoint("BOTTOMRIGHT", -10, 7); r.headCount:SetJustifyH("RIGHT")
  -- Interrupteur (réglages)
  local sw = CreateFrame("Frame", nil, r)
  sw:SetSize(38, 20); sw:SetPoint("RIGHT", -12, 0)
  sw.track = roundRect(sw, "ARTWORK", 0, 10)
  sw.knob = sw:CreateTexture(nil, "ARTWORK", nil, 3); sw.knob:SetTexture(MEDIA .. "circle"); sw.knob:SetSize(14, 14)
  sw:Hide()
  r.switch = sw
  r:SetScript("OnEnter", rowOnEnter)
  r:SetScript("OnLeave", rowOnLeave)
  r:SetScript("OnClick", rowOnClick)
  return r
end

local function setSwitch(sw, on)
  local s, a = skin(), accent()
  if on then sw.track:SetColor(rgb(a)) else sw.track:SetColor(rgb(s.border)) end
  sw.knob:ClearAllPoints()
  if on then sw.knob:SetPoint("RIGHT", sw, "RIGHT", -3, 0); sw.knob:SetVertexColor(1, 1, 1)
  else sw.knob:SetPoint("LEFT", sw, "LEFT", 3, 0); sw.knob:SetVertexColor(0.72, 0.75, 0.82) end
  sw:Show()
end

-- data : { id, link, icon, title, quality, sub, right, rightColor, right2, pct, onClick, tip, toggle } ou { header, count }
local function fillRow(r, d)
  r.data = d
  -- Nom d'objet pas encore chargé par le jeu : recalculé à chaque affichage (arrive quelques instants après)
  if d.titleItem then d.title = (d.titlePrefix or "") .. ns:ItemLinkOrName(d.titleItem) end
  local s = skin()
  local isHead = d.header ~= nil
  r.isHead = isHead
  for _, x in ipairs({ r.icon, r.iconBorder, r.name, r.sub, r.right, r.right2 }) do if isHead then x:Hide() else x:Show() end end
  r.sep:SetVertexColor(rgb(s.border, isHead and 0.9 or 0.45))
  if isHead then
    r.head:SetText(d.header); r.head:SetTextColor(rgb(accent())); r.head:Show()
    r.headCount:SetText(d.count and tostring(d.count) or ""); r.headCount:SetTextColor(rgb(s.muted)); r.headCount:Show()
    r.bar:Hide(); r.star:Hide(); r.switch:Hide()
    r:EnableMouse(false)
    paintRow(r)
    r:Show()
    return
  end
  r.head:Hide(); r.headCount:Hide()
  r:EnableMouse(true)
  local name, q
  if d.title then name, q = d.title, d.quality or 1 else name, q = itemName(d.id, d.link) end
  r.icon:SetTexture(d.icon or itemIcon(d.id, d.link))
  r.name:SetText(name or "")
  local c = d.titleColor or QCOLOR[q or 1] or QCOLOR[1]
  r.name:SetTextColor(c[1], c[2], c[3])
  local plain = d.title and not d.id
  local qc = plain and s.border or (QCOLOR[q or 1] or QCOLOR[1])
  r.iconBorder:SetVertexColor(qc[1], qc[2], qc[3], 1)
  local sub = d.sub or ""
  r.sub:SetText(sub); r.sub:SetTextColor(rgb(s.muted))
  -- Sans sous-titre, le nom est centré verticalement
  r.name:ClearAllPoints()
  if sub == "" then r.name:SetPoint("LEFT", r.iconBorder, "RIGHT", 10, 0) else r.name:SetPoint("TOPLEFT", r.iconBorder, "TOPRIGHT", 10, -1) end
  r.name:SetPoint("RIGHT", r, "RIGHT", d.toggle ~= nil and -70 or -140, 0)
  if d.toggle ~= nil then
    r.right:SetText(""); r.right2:SetText("")
    setSwitch(r.switch, d.toggle)
  else
    r.switch:Hide()
    r.right:SetText(d.right or "")
    if d.rightColor then r.right:SetTextColor(unpack(d.rightColor)) else r.right:SetTextColor(rgb(s.text)) end
    r.right2:SetText((type(d.right2) == "function" and d.right2() or d.right2) or "")
    r.right2:SetTextColor(rgb(s.muted))
  end
  local w = r:GetWidth()
  w = (ns.isNum(w) and w > 0) and w or (BODY_W - 20)
  if d.pct and d.pct > 0 then
    r.bar:SetWidth(math.max(2, math.min(1, d.pct / 100) * math.max(10, w - 190)))
    local bc = d.barColor
    if bc then r.bar:SetVertexColor(bc[1], bc[2], bc[3], 0.75) else r.bar:SetVertexColor(0.12, 1, 0.2, 0.55) end
    r.bar:Show()
  else
    r.bar:Hide()
  end
  if d.id and ns:Wishlist()[d.id] then r.star:SetVertexColor(rgb(accent())); r.star:Show() else r.star:Hide() end
  paintRow(r)
  r:Show()
end

---------------------------------------------------------------------------
-- Vue armurerie (page Équipement) : le personnage en 3D, ses emplacements autour
---------------------------------------------------------------------------
local ARMORY_LEFT = { 1, 2, 3, 15, 5, 4, 19, 9 }
local ARMORY_RIGHT = { 10, 6, 7, 8, 11, 12, 13, 14 }
local ARMORY_BOTTOM = { 16, 17, 18 }
local SLOT_FRAME = { [1] = "HeadSlot", [2] = "NeckSlot", [3] = "ShoulderSlot", [4] = "ShirtSlot", [5] = "ChestSlot", [6] = "WaistSlot",
  [7] = "LegsSlot", [8] = "FeetSlot", [9] = "WristSlot", [10] = "HandsSlot", [11] = "Finger0Slot", [12] = "Finger1Slot", [13] = "Trinket0Slot",
  [14] = "Trinket1Slot", [15] = "BackSlot", [16] = "MainHandSlot", [17] = "SecondaryHandSlot", [18] = "RangedSlot", [19] = "TabardSlot" }
local EXTRA_SLOT_NAMES = { [4] = "Chemise", [19] = "Tabard" }
local function slotLabel(slot) return ns.SLOT_NAMES[slot] or EXTRA_SLOT_NAMES[slot] or "" end
local function slotLink(slot) return ns:Equipped().links[slot] or (GetInventoryItemLink and GetInventoryItemLink("player", slot)) end

local function makeSlot(parent, slot, side)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(40, 40)
  b.slot = slot
  b.glow = b:CreateTexture(nil, "BACKGROUND"); b.glow:SetTexture(MEDIA .. "glow"); b.glow:SetSize(76, 76); b.glow:SetPoint("CENTER"); b.glow:Hide()
  b.border = b:CreateTexture(nil, "BORDER"); b.border:SetTexture(WHITE); b.border:SetAllPoints()
  b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetPoint("TOPLEFT", 1, -1); b.icon:SetPoint("BOTTOMRIGHT", -1, 1); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  b.ilvl = text(b, "GameFontHighlightSmall", 10, "bold"); b.ilvl:SetPoint("TOPRIGHT", -2, -2); b.ilvl:SetJustifyH("RIGHT")
  b.dot = b:CreateTexture(nil, "OVERLAY"); b.dot:SetTexture(MEDIA .. "circle"); b.dot:SetSize(10, 10); b.dot:SetPoint("TOPLEFT", -3, 3)
  b.dot:SetVertexColor(1, 0.25, 0.25); b.dot:Hide()
  -- Gain possible, du côté du personnage
  -- Case d'enchantement à côté de la pièce (icône de l'enchantement, « + » s'il manque), comme une armurerie
  local e = CreateFrame("Button", nil, parent.over or parent)
  e:SetSize(19, 19)
  -- Contour fin (couche du dessous, 1 px plus grande) puis fond sombre par-dessus : une case, pas un carré plein
  e.edge = e:CreateTexture(nil, "BACKGROUND", nil, 0); e.edge:SetPoint("TOPLEFT", -1, 1); e.edge:SetPoint("BOTTOMRIGHT", 1, -1); e.edge:SetTexture(WHITE)
  e.bg = e:CreateTexture(nil, "BACKGROUND", nil, 1); e.bg:SetAllPoints(); e.bg:SetTexture(WHITE); e.bg:SetVertexColor(0.06, 0.07, 0.09, 0.95)
  e.icon = e:CreateTexture(nil, "ARTWORK"); e.icon:SetAllPoints(); e.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  e.plus = text(e, "GameFontHighlight", 11, "bold"); e.plus:SetPoint("CENTER", 0, 1); e.plus:SetText("+")
  if side == "left" then e:SetPoint("BOTTOMLEFT", b, "BOTTOMRIGHT", 3, 0)
  elseif side == "right" then e:SetPoint("BOTTOMRIGHT", b, "BOTTOMLEFT", -3, 0)
  else e:SetPoint("BOTTOM", b, "TOP", 0, 3) end
  e:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(self.title or "", 1, 1, 1)
    if self.sub then GameTooltip:AddLine(self.sub, 0.7, 0.7, 0.7, true) end
    GameTooltip:AddLine("Clic : détail de l'emplacement", 0.5, 0.5, 0.5)
    GameTooltip:Show()
  end)
  e:SetScript("OnLeave", function() GameTooltip:Hide() end)
  e:SetScript("OnClick", function() hub.selKey = "slot:" .. slot; ns:ShowHub("gear") end)
  e:Hide()
  b.ench = e
  -- Sur un calque au-dessus du personnage 3D (son arme passait par-dessus les pourcentages)
  -- Gain possible : petit, en bas de la pièce (comme la fiche du jeu), pour laisser la place au personnage
  b.gainBg = b:CreateTexture(nil, "OVERLAY", nil, 1); b.gainBg:SetTexture(WHITE); b.gainBg:SetVertexColor(0, 0, 0, 0.7)
  b.gainBg:SetPoint("BOTTOMLEFT", 1, 1); b.gainBg:SetPoint("BOTTOMRIGHT", -1, 1); b.gainBg:SetHeight(12); b.gainBg:Hide()
  b.gain = text(b, "GameFontHighlightSmall", 10, "bold")
  b.gain:SetPoint("BOTTOM", b, "BOTTOM", 0, 2); b.gain:SetJustifyH("CENTER")
  local ok, _, tex = pcall(GetInventorySlotInfo, SLOT_FRAME[slot])
  b.emptyTex = (ok and tex) or "Interface\\Icons\\INV_Misc_QuestionMark"
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetScript("OnEnter", function(self)
    local l = slotLink(self.slot)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    -- Pièce portée : infobulle de l'objet porté (pas de comparaison automatique avec… lui-même)
    local shown = false
    if l and GameTooltip.SetInventoryItem then shown = pcall(GameTooltip.SetInventoryItem, GameTooltip, "player", self.slot) end
    if l and not shown then GameTooltip:SetHyperlink(l) elseif not l then GameTooltip:AddLine(slotLabel(self.slot) .. " — vide", 1, 1, 1) end
    GameTooltip:AddLine("Clic : détail · Alt + clic droit : verrouiller · Maj + clic : lien", 0.5, 0.5, 0.5)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:SetScript("OnClick", function(self, button)
    if button == "RightButton" and IsAltKeyDown and IsAltKeyDown() and ns.SLOT_NAMES[self.slot] then ns:ToggleLock(self.slot); ns:RefreshHub() return end
    if IsShiftKeyDown and IsShiftKeyDown() then linkInChat(slotLink(self.slot)) return end
    hub.selKey = "slot:" .. self.slot
    ns:ShowHub("gear")
  end)
  return b
end

-- Arbres de talents dessinés comme dans le jeu : trois colonnes, icônes placées par palier et colonne,
-- flèches des prérequis, rang prévu / maximum. Clic : +1 point prévu · clic droit : −1.
local TREE_TINT = { { 0.10, 0.16, 0.30 }, { 0.22, 0.17, 0.30 }, { 0.10, 0.24, 0.22 } }
local function buildTalentGrid(f)
  local g = CreateFrame("Frame", nil, f.body)
  g:SetPoint("TOPLEFT", f.body, "TOPLEFT", 0, LIST_TOP)
  g:SetPoint("BOTTOMRIGHT", f.body, "BOTTOMRIGHT", 0, 0)
  g.panels, g.buttons, g.lines = {}, {}, {}
  for i = 1, 3 do
    local p = CreateFrame("Frame", nil, g)
    p.bg = p:CreateTexture(nil, "BACKGROUND")
    p.bg:SetAllPoints()
    p.icon = p:CreateTexture(nil, "ARTWORK")
    p.icon:SetSize(26, 26); p.icon:SetPoint("TOPLEFT", 8, -6)
    p.title = text(p, "GameFontNormal", 13, "medium"); p.title:SetPoint("LEFT", p.icon, "RIGHT", 8, 0)
    p.count = text(p, "GameFontHighlightSmall", 11); p.count:SetPoint("TOPRIGHT", -8, -12)
    g.panels[i] = p
  end
  g:Hide()
  return g
end

local function talentButton(g, i)
  local b = g.buttons[i]
  if b then return b end
  b = CreateFrame("Button", nil, g)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.grid = g
  b.border = b:CreateTexture(nil, "BACKGROUND"); b.border:SetPoint("TOPLEFT", -2, 2); b.border:SetPoint("BOTTOMRIGHT", 2, -2)
  b.tex = b:CreateTexture(nil, "ARTWORK"); b.tex:SetAllPoints(); pcall(b.tex.SetTexCoord, b.tex, 0.08, 0.92, 0.08, 0.92)
  b.rankBg = b:CreateTexture(nil, "OVERLAY"); b.rankBg:SetSize(22, 14); b.rankBg:SetPoint("BOTTOMRIGHT", 4, -4)
  b.rank = text(b, "GameFontHighlightSmall", 11, "medium"); b.rank:SetPoint("CENTER", b.rankBg, "CENTER", 0, 0)
  b:SetScript("OnEnter", function(self)
    local e = self.e
    if not e then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    local shown = false
    if e.spell and GameTooltip.SetSpellByID then shown = pcall(GameTooltip.SetSpellByID, GameTooltip, e.spell) end
    if not shown then GameTooltip:AddLine(e.name, 1, 1, 1) end
    GameTooltip:AddLine(" ")
    local cmp = self.grid.cmp
    if cmp then
      local want = cmp[e] or 0
      GameTooltip:AddLine(string.format("Toi : %d/%d · build : %d/%d", e.rank, e.max, want, e.max), 1, 0.82, 0)
      if want > e.rank then GameTooltip:AddLine(string.format("À prendre : %d point(s)", want - e.rank), 0.3, 1, 0.4)
      elseif e.rank > want then GameTooltip:AddLine(string.format("En trop par rapport au build : %d point(s)", e.rank - want), 1, 0.4, 0.4) end
    else
      GameTooltip:AddLine(string.format("Appris %d/%d · prévu %d/%d", e.rank, e.max, ns:PlannedRank(e), e.max), 1, 0.82, 0)
      if self.why then GameTooltip:AddLine(self.why, 0.6, 0.6, 0.6, true) end
      GameTooltip:AddLine("Clic : +1 point prévu · clic droit : −1", 0.6, 0.6, 0.6)
    end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:SetScript("OnClick", function(self, btn)
    if not self.e or self.grid.cmp then return end
    ns:PlanTalent(self.tree, self.e, btn == "RightButton" and -1 or 1)
    ns:ShowHub("talents")
  end)
  g.buttons[i] = b
  return b
end

local function talentLine(g, i)
  local l = g.lines[i]
  if not l then l = g:CreateTexture(nil, "BORDER"); g.lines[i] = l end
  return l
end

-- cmp (facultatif) : rang visé par talent (build conseillé) ; l'arbre montre alors tes rangs face au build
local function drawTalentGrid(g, trees, cmp)
  g.cmp = cmp or false
  for _, b in ipairs(g.buttons) do b:Hide() end
  for _, l in ipairs(g.lines) do l:Hide() end
  local W = g:GetWidth(); if not (ns.isNum(W) and W > 100) then W = BODY_W - 16 end
  local H = g:GetHeight(); if not (ns.isNum(H) and H > 100) then H = 420 end
  local gap = 8
  local pw = (W - gap * 2) / 3
  local maxTier = 1
  for _, t in ipairs(trees) do for _, e in ipairs(t.talents) do if e.tier > maxTier then maxTier = e.tier end end end
  local top = 40
  local cell = math.floor(math.min((pw - 16) / 4, (H - top - 8) / maxTier))
  local size = math.max(18, math.floor(cell * 0.70))
  local nb, nl = 0, 0
  local gold, green, grey = { 1, 0.82, 0 }, { 0.3, 1, 0.4 }, { 0.35, 0.35, 0.35 }
  for ti = 1, 3 do
    local p, t = g.panels[ti], trees[ti]
    p:ClearAllPoints()
    p:SetPoint("TOPLEFT", g, "TOPLEFT", (ti - 1) * (pw + gap), 0)
    p:SetSize(pw, H)
    if t then
      p:Show()
      local c = TREE_TINT[ti]
      pcall(p.bg.SetColorTexture, p.bg, c[1], c[2], c[3], 0.55)
      p.icon:SetTexture(t.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
      p.title:SetText(t.name)
      local planned = 0
      for _, e in ipairs(t.talents) do planned = planned + (cmp and (cmp[e] or 0) or ns:PlannedRank(e)) end
      if cmp then
        p.count:SetText(t.spent .. " / " .. (planned == t.spent and "|cff40ff40" or "|cffffd100") .. planned .. "|r")
      else
        p.count:SetText(t.spent .. (planned ~= t.spent and (" → |cffffd100" .. planned .. "|r") or ""))
      end
      local x0 = (ti - 1) * (pw + gap) + (pw - cell * 4) / 2
      local function pos(tier, col)
        local cx = x0 + (col - 1) * cell + cell / 2
        local cy = top + (tier - 1) * cell + cell / 2
        return cx, cy
      end
      -- Flèches des prérequis (sous les icônes)
      for _, e in ipairs(t.talents) do
        local pres = e.prereqs or (e.prereq and { e.prereq }) or {}
        for _, pq in ipairs(pres) do
          local sx, sy = pos(pq.tier, pq.column)
          local ex, ey = pos(e.tier, e.column)
          local src
          for _, o in ipairs(t.talents) do if o.tier == pq.tier and o.column == pq.column then src = o end end
          local col = (src and math.max(src.rank, cmp and (cmp[src] or 0) or ns:PlannedRank(src)) >= src.max) and gold or grey
          if sx ~= ex then
            nl = nl + 1
            local l = talentLine(g, nl)
            l:ClearAllPoints()
            l:SetPoint("TOPLEFT", g, "TOPLEFT", math.min(sx, ex), -(sy - 1))
            l:SetSize(math.abs(ex - sx), 3)
            pcall(l.SetColorTexture, l, col[1], col[2], col[3], 0.9); l:Show()
          end
          if sy ~= ey then
            nl = nl + 1
            local l = talentLine(g, nl)
            l:ClearAllPoints()
            l:SetPoint("TOPLEFT", g, "TOPLEFT", ex - 1, -sy)
            l:SetSize(3, ey - sy)
            pcall(l.SetColorTexture, l, col[1], col[2], col[3], 0.9); l:Show()
          end
        end
      end
      -- Icônes
      for _, e in ipairs(t.talents) do
        nb = nb + 1
        local b = talentButton(g, nb)
        b.e, b.tree = e, t
        local cx, cy = pos(e.tier, e.column)
        b:ClearAllPoints()
        b:SetSize(size, size)
        b:SetPoint("CENTER", g, "TOPLEFT", cx, -cy)
        b.tex:SetTexture(e.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        if cmp then
          local want = cmp[e] or 0
          local red = { 1, 0.35, 0.35 }
          local active = e.rank > 0 or want > 0
          pcall(b.tex.SetDesaturated, b.tex, not active)
          local bc = (want > e.rank and green) or (e.rank > want and red) or (active and gold) or grey
          pcall(b.border.SetColorTexture, b.border, bc[1], bc[2], bc[3], 1)
          pcall(b.rankBg.SetColorTexture, b.rankBg, 0, 0, 0, 0.85)
          local hex = (want > e.rank and "40ff40") or (e.rank > want and "ff5959") or "ffd100"
          b.rankBg:SetWidth(want ~= e.rank and 30 or 22)
          b.rank:SetText(want ~= e.rank and string.format("|cff%s%d/%d|r", hex, e.rank, want) or tostring(e.rank))
          b.rankBg:SetShown(active); b.rank:SetShown(active)
          b:Show()
        else
        local pr = ns:PlannedRank(e)
        local canUp, why = ns:CanPlanUp(trees, t, e)
        b.why = (not canUp and pr < e.max) and why or nil
        local active = e.rank > 0 or pr > 0
        pcall(b.tex.SetDesaturated, b.tex, not active and not canUp)
        local bc = (pr > e.rank and green) or (e.rank > 0 and gold) or (canUp and { 0.6, 0.6, 0.6 }) or grey
        pcall(b.border.SetColorTexture, b.border, bc[1], bc[2], bc[3], 1)
        pcall(b.rankBg.SetColorTexture, b.rankBg, 0, 0, 0, 0.85)
        b.rank:SetText(pr > e.rank and string.format("|cff40ff40%d|r", pr) or tostring(e.rank))
        b.rank:SetTextColor(bc[1], bc[2], bc[3])
        b.rankBg:SetWidth(22)
        b.rankBg:SetShown(active or canUp)
        b.rank:SetShown(active or canUp)
        b:Show()
        end
      end
    else
      p:Hide()
    end
  end
end

-- Fond de la cabine d'essayage du jeu (image 318×383 en quatre morceaux), à la hauteur du cadre, centré et rogné
local DRESS_PIECES = { { 0, 0, 256, 255, 1, 255 / 256 }, { 256, 0, 62, 255, 62 / 64, 255 / 256 },
  { 0, -255, 256, 128, 1, 1 }, { 256, -255, 62, 128, 62 / 64, 1 } }
local DRESS_ALT = { Gnome = "Dwarf", Troll = "Orc", Goblin = "Orc", Worgen = "Human" }
local PANEL_RGB = { 0.045, 0.045, 0.055 }
local function raceBackdrop(parent, H)
  local clip = CreateFrame("Frame", nil, parent)
  clip:SetPoint("TOPLEFT", 3, -3); clip:SetPoint("BOTTOMRIGHT", -3, 3)
  clip:SetFrameLevel((parent:GetFrameLevel() or 1) + 1)
  if clip.SetClipsChildren then pcall(clip.SetClipsChildren, clip, true) end
  local h = math.max(1, H - 6)
  local sc = h / 383
  local pic = CreateFrame("Frame", nil, clip); pic:SetSize(318 * sc, h); pic:SetPoint("CENTER")
  local tex = {}
  local function load(name)
    local ok = true
    for k, pp in ipairs(DRESS_PIECES) do
      local t = tex[k] or pic:CreateTexture(nil, "BACKGROUND"); tex[k] = t
      if t:SetTexture("Interface\\DressUpFrame\\DressUpBackground-" .. name .. k) == false then ok = false end
      t:SetSize(pp[3] * sc, pp[4] * sc); t:SetPoint("TOPLEFT", pp[1] * sc, pp[2] * sc); t:SetTexCoord(0, pp[5], 0, pp[6])
    end
    return ok
  end
  local race = UnitRace and select(2, UnitRace("player")) or "Human"
  if not load(race or "Human") and DRESS_ALT[race] then load(DRESS_ALT[race]) end
  -- Assombri, fondu en bas et en haut dans le fond du cadre (nom lisible, pas de bord net)
  local ov = CreateFrame("Frame", nil, clip); ov:SetAllPoints(); ov:SetFrameLevel(pic:GetFrameLevel() + 1)
  local shade = ov:CreateTexture(nil, "BACKGROUND"); shade:SetAllPoints(); pcall(shade.SetColorTexture, shade, 0, 0, 0, 0.42)
  local r, g, b = PANEL_RGB[1], PANEL_RGB[2], PANEL_RGB[3]
  local fade = ov:CreateTexture(nil, "ARTWORK"); fade:SetPoint("BOTTOMLEFT"); fade:SetPoint("BOTTOMRIGHT"); fade:SetHeight(h * 0.38)
  pcall(fade.SetColorTexture, fade, 1, 1, 1, 1)
  if not (CreateColor and pcall(fade.SetGradient, fade, "VERTICAL", CreateColor(r, g, b, 1), CreateColor(r, g, b, 0))) then fade:Hide() end
  local STOPS = { { 0, 0.92 }, { 18, 0.85 }, { 38, 0.6 }, { 62, 0.25 }, { 90, 0 } }
  for k = 1, #STOPS - 1 do
    local y1, a1, y2, a2 = STOPS[k][1], STOPS[k][2], STOPS[k + 1][1], STOPS[k + 1][2]
    local t = ov:CreateTexture(nil, "ARTWORK"); pcall(t.SetColorTexture, t, 1, 1, 1, 1)
    t:SetPoint("TOPLEFT", 0, -y1); t:SetPoint("TOPRIGHT", 0, -y1); t:SetHeight(y2 - y1)
    if not (CreateColor and pcall(t.SetGradient, t, "VERTICAL", CreateColor(r, g, b, a2), CreateColor(r, g, b, a1))) then pcall(t.SetColorTexture, t, r, g, b, (a1 + a2) / 2) end
  end
  return clip
end

local function buildArmory(f)
  local a = CreateFrame("Frame", nil, f.body)
  a:SetPoint("TOPLEFT", f.body, "TOPLEFT", 0, LIST_TOP)
  a:SetPoint("BOTTOMRIGHT", f.body, "BOTTOMRIGHT", -(DETAIL_W + DETAIL_GAP), 0)
  -- Cadre du personnage, taille fixe (350 × 481 au plus), centré : décor de la race sur tout le cadre, personnage,
  -- pièces de 38 px en deux colonnes, armes en bas, case d'enchantement de 19 px à côté de chaque pièce
  local H = a:GetHeight()
  if not (ns.isNum(H) and H > 200) then H = 481 end
  H = math.min(481, H - 18)
  local box = CreateFrame("Frame", nil, a)
  box:SetSize(350, H); box:SetPoint("TOP", a, "TOP", 0, 0)
  a.box = box
  a.panel = box:CreateTexture(nil, "BACKGROUND", nil, -4); a.panel:SetAllPoints(); a.panel:SetTexture(WHITE)
  a.panel:SetVertexColor(PANEL_RGB[1], PANEL_RGB[2], PANEL_RGB[3], 0.97)
  a.panelEdge = {}
  for k, pt in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 1 }, { "TOPLEFT", "BOTTOMLEFT", 1, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 1, nil } }) do
    local t = box:CreateTexture(nil, "BORDER"); t:SetTexture(WHITE); t:SetPoint(pt[1]); t:SetPoint(pt[2])
    if pt[3] then t:SetWidth(pt[3]) else t:SetHeight(pt[4]) end
    a.panelEdge[k] = t
  end
  a.bg = raceBackdrop(box, H)
  local top = CreateFrame("Frame", nil, box); top:SetAllPoints(); top:SetFrameLevel(a.bg:GetFrameLevel() + 4)
  a.header = text(top, "GameFontNormal", 13, "medium"); a.header:SetPoint("TOP", 0, -10); a.header:SetJustifyH("CENTER")
  local m = CreateFrame("DressUpModel", nil, box)
  m:SetPoint("TOPLEFT", 58, -40); m:SetPoint("BOTTOMRIGHT", -58, 60)
  m:SetFrameLevel(a.bg:GetFrameLevel() + 4)
  m:EnableMouse(true); pcall(m.EnableMouseWheel, m, true)
  m.facing, m.zoom = 0, 0
  -- Glisser pour tourner le personnage, molette pour zoomer
  m:SetScript("OnMouseDown", function(self) self.dragX = GetCursorPosition() end)
  m:SetScript("OnMouseUp", function(self) self.dragX = nil end)
  m:SetScript("OnHide", function(self) self.dragX = nil end)
  m:SetScript("OnMouseWheel", function(self, delta)
    self.zoom = math.max(0, math.min(0.9, (self.zoom or 0) + delta * 0.1))
    pcall(self.SetPortraitZoom, self, self.zoom)
  end)
  m:SetScript("OnUpdate", function(self)
    if not self.dragX then return end
    local x = GetCursorPosition()
    self.facing = self.facing + (x - self.dragX) * 0.012
    self.dragX = x
    pcall(self.SetFacing, self, self.facing)
  end)
  a.model = m
  a.summary = text(a, "GameFontHighlightSmall", 11, "medium"); a.summary:SetPoint("TOP", box, "BOTTOM", 0, -4); a.summary:SetJustifyH("CENTER")
  a.halo = box:CreateTexture(nil, "BACKGROUND"); a.halo:Hide()
  a.floor = box:CreateTexture(nil, "BACKGROUND"); a.floor:Hide()
  a.backdrop = box:CreateTexture(nil, "BACKGROUND"); a.backdrop:Hide()
  a.slots = {}
  box.over = CreateFrame("Frame", nil, box)
  box.over:SetAllPoints(box)
  box.over:SetFrameLevel((m:GetFrameLevel() or 1) + 5)
  a.over = box.over
  for _, slot in ipairs(ARMORY_LEFT) do a.slots[slot] = makeSlot(box, slot, "left") end
  for _, slot in ipairs(ARMORY_RIGHT) do a.slots[slot] = makeSlot(box, slot, "right") end
  for _, slot in ipairs(ARMORY_BOTTOM) do a.slots[slot] = makeSlot(box, slot, "bottom") end
  local step = math.min(46, math.max(40, (H - 40 - 60) / 7.2))
  for i, slot in ipairs(ARMORY_LEFT) do
    local b = a.slots[slot]; b:SetSize(38, 38); b:SetFrameLevel(box.over:GetFrameLevel()); b:SetPoint("TOPLEFT", box, "TOPLEFT", 12, -40 - (i - 1) * step)
  end
  for i, slot in ipairs(ARMORY_RIGHT) do
    local b = a.slots[slot]; b:SetSize(38, 38); b:SetFrameLevel(box.over:GetFrameLevel()); b:SetPoint("TOPRIGHT", box, "TOPRIGHT", -12, -40 - (i - 1) * step)
  end
  for i, slot in ipairs(ARMORY_BOTTOM) do
    local b = a.slots[slot]; b:SetSize(38, 38); b:SetFrameLevel(box.over:GetFrameLevel()); b:SetPoint("BOTTOM", box, "BOTTOM", (i - 2) * 46, 14)
  end
  a.layout = function() end
  a:Hide()
  return a
end

local function bestBySlot()
  local best = {}
  local ok, list = pcall(ns.BestInGame, ns, 1)
  for _, r in ipairs(ok and list or {}) do
    for _, sl in ipairs(r.group.slots) do best[sl] = r.list[1] end
  end
  return best
end

local function updateArmory()
  local a, s, acc = hub.armory, skin(), accent()
  local best = bestBySlot()
  local advice = {}
  local okA, adv = pcall(ns.EnchantAdvice, ns)
  for _, x in ipairs(okA and adv or {}) do advice[x.slot] = x end
  for slot, b in pairs(a.slots) do
    local link = slotLink(slot)
    if link then
      local id = ns.GetItemID(link)
      local _, q = itemName(id, link)
      local qc = QCOLOR[q or 1] or QCOLOR[1]
      b.icon:SetTexture(itemIcon(id, link)); b.border:SetVertexColor(qc[1], qc[2], qc[3], 1)
      b.ilvl:SetText("") -- niveau d'objet dans l'infobulle (présentation épurée, comme une armurerie)
    else
      b.icon:SetTexture(b.emptyTex); b.border:SetVertexColor(rgb(s.border)); b.ilvl:SetText("")
    end
    local locked = ns.SLOT_NAMES[slot] and ns:IsLocked(slot)
    b.icon:SetDesaturated(locked and true or false)
    local x = advice[slot]
    b.dot:Hide() -- la case « + » à côté de la pièce le dit déjà
    -- Case d'enchantement : l'enchantement posé, ou « + » quand quelque chose d'utile manque
    local e = b.ench
    local curId = link and ns.GetEnchantID(link) or 0
    local missingUseful = x and x.status == "missing"
    if e and link and (curId > 0 or missingUseful) then
      if curId > 0 then
        local en = ns.EnchantByEffect and ns.EnchantByEffect(curId)
        local tex = en and ((en.item and itemIcon(en.item)) or (C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(en.spell)))
        e.icon:SetTexture(tex or "Interface\\Icons\\INV_Enchant_EssenceMagicLarge"); e.icon:Show(); e.plus:Hide()
        e.edge:SetVertexColor(0.28, 0.25, 0.20, 0.9)
        e.title = en and ns:EnchantName(en) or "Bonus appliqué"
        local st = en and ns:EnchantStatsText(en) or ""
        e.sub = (st ~= "" and st or nil)
        if x and x.status == "better" and x.best then e.sub = (e.sub and (e.sub .. "\n") or "") .. "Mieux possible : " .. ns:EnchantName(x.best) end
      else
        e.icon:Hide(); e.plus:Show(); e.plus:SetTextColor(0.85, 0.7, 0.35)
        e.edge:SetVertexColor(0.28, 0.25, 0.20, 0.9)
        local okW, w = pcall(ns.EnchantSlotWord, ns, slot, link)
        e.title = "Sans " .. ((okW and w) or "enchantement")
        e.sub = x.best and ("Le meilleur : " .. ns:EnchantName(x.best)) or nil
      end
      e:Show()
    elseif e then
      e:Hide()
    end
    local up = best[slot]
    if locked then b.gain:SetText("verr."); b.gain:SetTextColor(rgb(s.muted)); b.gainBg:Show()
    elseif up then b.gain:SetText(string.format("+%.0f%%", up.pct)); b.gain:SetTextColor(0.3, 1, 0.4); b.gainBg:Show()
    else b.gain:SetText(""); b.gainBg:Hide() end
    if hub.selKey == "slot:" .. slot then b.glow:SetVertexColor(acc[1], acc[2], acc[3], 0.55); b.glow:Show() else b.glow:Hide() end
  end
  for _, t in ipairs(a.panelEdge or {}) do t:SetVertexColor(rgb(s.border)) end
  local _, cls = UnitClass("player")
  local cc = (C_ClassColor and C_ClassColor.GetClassColor and cls and C_ClassColor.GetClassColor(cls)) or nil
  local spec = (ns:GetProfile() or {}).name or ""
  local dash = spec:find(" – ", 1, true)
  if dash then spec = spec:sub(dash + #" – ") end
  a.header:SetText(string.format("|cffffd100%s|r  |cffb0b0b0Niveau %d  ·  %s|r", UnitName("player") or "", UnitLevel("player") or 0, spec))
  pcall(a.model.SetUnit, a.model, "player")
  local okP, p = pcall(ns.Progress, ns)
  if okP and p then
    a.summary:SetText(string.format("iLvl %.1f  ·  %.0f %% du meilleur possible", p.ilvl or 0, p.pct or 0))
    a.summary:SetTextColor(rgb(s.muted))
  end
end

local function OK_GAIN(pct)
  return string.format("|cff4dff66+%.0f %% pour ta spé|r", pct or 0)
end
local function slotDetail(slot)
  local link = slotLink(slot)
  local id = link and ns.GetItemID(link)
  local name, q = nil, 0
  if link then name, q = itemName(id, link) end
  local ilvl = link and ns.GetItemLevel(link)
  local info = { icon = link and itemIcon(id, link) or hub.armory.slots[slot].emptyTex, name = name or (slotLabel(slot) .. " — vide"), q = q,
    kind = slotLabel(slot) .. (ilvl and (" · iLvl " .. ilvl) or ""), tags = {}, lines = {} }
  if not ns.SLOT_NAMES[slot] then
    info.lines[1] = { "Emplacement", "Sans effet sur les caractéristiques : l'addon ne le compare pas." }
    if link then info.secondary = { "Lien dans le chat", function() linkInChat(link) end } end
    setDetail(info)
    return
  end
  local okA, adv = pcall(ns.EnchantAdvice, ns)
  local x
  for _, e in ipairs(okA and adv or {}) do if e.slot == slot then x = e end end
  -- Classement fixe de la pièce portée pour ta spé
  local rt = rankTag(link)
  if rt then info.tags[#info.tags + 1] = rt end
  if x then
    local G, OK = "|cff9a9a9a", "|cff4dff66"
    -- Nom (couleur), effet en clair, nature si elle n'est pas déjà dans le titre, et comment l'avoir
    local function ench(e, color, showKind)
      local st = ns:EnchantStatsText(e)
      local kind = ns:EnchantKind(e)
      local t = (color or "") .. ns:EnchantName(e) .. (color and "|r" or "")
      if st ~= "" then t = t .. "\n" .. G .. st .. "|r" end
      if showKind and kind ~= "Enchantement" then t = t .. "\n" .. G .. kind .. "|r" end
      return t
    end
    local function how(e)
      local ok, h = pcall(ns.EnchantHowTo, ns, e)
      return ok and h and ("\n" .. G .. h .. "|r") or ""
    end
    local word, label = ns:EnchantSlotWord(slot, link)
    local generic = not label:find("^Lunette") and not label:find("^Renfort") and not label:find("^Pièce")
    if x.status == "missing" or x.status == "better" then
      if x.status == "missing" then
        info.tags[#info.tags + 1] = { "Sans " .. word, { 1, 0.35, 0.35 } }
        info.lines[#info.lines + 1] = { label .. " actuel", "|cffff6060Aucun|r", block = true }
      else
        info.tags[#info.tags + 1] = { "Meilleur possible : " .. word:gsub(" ni ", " / "), accent() }
        info.lines[#info.lines + 1] = { label .. " actuel", ench(x.cur, nil, generic), block = true }
      end
      info.lines[#info.lines + 1] = { "Le meilleur", ench(x.best, OK, generic) .. how(x.best), block = true }
      if x.easy then info.lines[#info.lines + 1] = { "Plus facile à avoir", ench(x.easy, nil, generic) .. how(x.easy), block = true } end
    else
      local v = x.cur and ench(x.cur, OK, generic) or (OK .. "Bonus appliqué|r")
      info.lines[#info.lines + 1] = { label, v .. "\n" .. OK .. "✓ Déjà le meilleur que tu puisses avoir|r", block = true }
    end
  end
  if ns:IsLocked(slot) then info.tags[#info.tags + 1] = { "Verrouillé", skin().muted } end
  local up = bestBySlot()[slot]
  if up then
    local uid = up.d.id
    local un, uq = itemName(uid)
    local qc = QCOLOR[uq or 1] or QCOLOR[1]
    local hex = string.format("|cff%02x%02x%02x", math.floor(qc[1] * 255), math.floor(qc[2] * 255), math.floor(qc[3] * 255))
    local db = ns.DBItem(uid)
    local il = db and db.ilvl
    local v = hex .. un .. "|r\n" .. OK_GAIN(up.pct) .. (il and ("  |cff9a9a9a· iLvl " .. il .. "|r") or "") .. "\n|cff9a9a9a" .. ns:SourceText(up.d) .. "|r"
    -- Objet fabriqué : coût en achetant les composants
    local okC, cl = pcall(ns.CraftTooltipLines, ns, uid)
    if okC and type(cl) == "table" and cl[1] then v = v .. "\n|cff9a9a9a" .. tostring(cl[1][1]) .. " : " .. tostring(cl[1][2]) .. "|r" end
    local price = ns.AHPrice and ns:AHPrice(uid)
    if price then v = v .. "\n|cff9a9a9aÀ l'HV : " .. ns.MoneyText(price) .. "|r" end
    local who = craftersOf(uid)
    if #who > 0 then v = v .. "\n|cff4dff66Peut la fabriquer : " .. table.concat(who, ", ", 1, math.min(#who, 4)) .. "|r" end
    info.lines[#info.lines + 1] = { "Meilleure amélioration", v, block = true, icon = itemIcon(uid), q = uq }
  else
    info.lines[#info.lines + 1] = { "Amélioration", "|cff4dff66✓ Tu portes déjà la meilleure pièce disponible.|r", block = true }
  end
  info.primary = { "Voir les améliorations", function() hub.filterSlot = slot; hub.category = "all"; ns:ShowHub("upgrades") end }
  info.secondary = { ns:IsLocked(slot) and "Libérer l'emplacement" or "Verrouiller l'emplacement", function() ns:ToggleLock(slot); ns:RefreshHub() end }
  setDetail(info)
end

showDetail = function(d)
  if not d then return setDetail(nil) end
  setDetail(itemDetail(d))
end
ns._HubItemDetail = itemDetail -- (tests)

---------------------------------------------------------------------------
-- Recherche de l'en-tête : la page qui la reçoit
---------------------------------------------------------------------------
local resetScroll
local function searchTarget()
  if hub.page == "settings" or hub.page == "lookup" or hub.page == "bags" or (hub.page == "instances" and not hub.instSel) then return hub.page end
  if hub.page == "guild" and (hub.gtab == "crafts" or hub.gtab == "bank" or hub.gtab == "members" or hub.gtab == "gear") then return "guild" end
  return "lookup"
end
local function onSearch(q)
  local target = searchTarget()
  if target ~= hub.page then hub.selKey = false end
  hub.page = target -- (sans passer par le changement de page, qui viderait la recherche)
  hub.query = q
  resetScroll()
  ns:ShowHub(target)
end
local function styleSearch(sb)
  local s, a = skin(), accent()
  sb.box:SetColors(s.panel, sb.focus and a or s.border)
  sb:SetTextColor(rgb(s.text))
  sb.hint:SetTextColor(rgb(s.muted))
  local empty = sb:GetText() == ""
  if empty then sb.hint:Show(); sb.clear:Hide() else sb.hint:Hide(); sb.clear:Show() end
  sb.icon:SetVertexColor(rgb(sb.focus and a or s.muted))
end

---------------------------------------------------------------------------
-- Construction de la fenêtre
---------------------------------------------------------------------------
local function build()
  local f = CreateFrame("Frame", "WFOHubFrame", UIParent)
  f:SetSize(W, H)
  f:SetPoint("CENTER")
  f:SetFrameStrata("HIGH")
  if f.SetToplevel then f:SetToplevel(true) end
  f:SetMovable(true); f:EnableMouse(true); f:SetClampedToScreen(true)
  f:Hide()
  tinsert(UISpecialFrames, "WFOHubFrame")
  f:HookScript("OnHide", function() if slotMenu then slotMenu:Hide() end end)
  -- Champs lus avant d'être remplis (false plutôt que nil)
  f.selKey, f.selData, f.detailOn, f.detailEmpty, f.thumb = false, false, false, false, false
  f.detailShown = false
  f.attOpen, f.attKind = {}, "all" -- harmonisations : chaînes dépliées, filtre
  -- Donjons (instance choisie, filtre), objets à venir, banque de guilde (vue)
  f.instSel, f.instMine, f.instFilter, f.upMine, f.gbView = false, false, "level", true, "log"
  f.instTab, f.instBoss = "boss", false
  f.profSel, f.talTab, f.fontPending = false, nil, false
  f.profCost, f.profCd, f.costOpen, f.profSrc = false, false, false, false
  f.gAllLevels, f.gEvView, f.gCraftView, f.gGearAll = false, false, false, false
  f.instView, f.instOff, f.bossOff, f.lootOff, f._portraitRedraw, f.instQuest = false, 0, 0, 0, false, false
  f.ahVendor = false
  f.rareTab, f.rareOpen = "zone", false
  f.talBuild = false
  f.auditToken, f.shots, f.lastShot, f.lastShotT = 0, 0, false, 0
  f.gFilter, f.gSort, f.gMember, f.gMaxOnly = false, "ilvl", false, false -- guilde : filtre, tri, fiche ouverte
  shadow(f)
  f.frameBox = box(f, "BACKGROUND", 10)

  -- Bannière : ciel étoilé, médaillon, nom, recherche et boutons
  local hd = CreateFrame("Frame", nil, f)
  hd:SetPoint("TOPLEFT", 1, -1); hd:SetPoint("TOPRIGHT", -1, -1); hd:SetHeight(HEADER_H)
  hd:EnableMouse(true); hd:RegisterForDrag("LeftButton")
  hd:SetScript("OnDragStart", function() f:StartMoving() end)
  hd:SetScript("OnDragStop", function()
    f:StopMovingOrSizing()
    local p, _, rp, x, y = f:GetPoint()
    ns.db.hubPos = { p, rp, x, y }
  end)
  f.header = hd
  hd.base = roundRect(hd, "BACKGROUND", 2, 9) -- coins du haut arrondis…
  hd.baseLow = hd:CreateTexture(nil, "BACKGROUND", nil, 2); hd.baseLow:SetTexture(WHITE) -- … bas droit
  hd.baseLow:SetPoint("TOPLEFT", 0, -20); hd.baseLow:SetPoint("BOTTOMRIGHT", 0, 0)
  hd.art = hd:CreateTexture(nil, "BACKGROUND", nil, 3); hd.art:SetTexture(MEDIA .. "stars")
  hd.art:SetPoint("TOPLEFT", 0, 0); hd.art:SetPoint("BOTTOMRIGHT", 0, 0)
  hd.art:SetTexCoord(0, 1, 0, HEADER_H / ((W - 2) * 128 / 1024))
  hd.fadeL = fade(hd, "BACKGROUND", 4, "right"); hd.fadeL:SetPoint("TOPLEFT"); hd.fadeL:SetPoint("BOTTOMLEFT"); hd.fadeL:SetWidth(440)
  hd.fadeB = fade(hd, "BACKGROUND", 5, "up"); hd.fadeB:SetPoint("BOTTOMLEFT"); hd.fadeB:SetPoint("BOTTOMRIGHT"); hd.fadeB:SetHeight(28)
  hd.line = hd:CreateTexture(nil, "ARTWORK"); hd.line:SetTexture(WHITE); hd.line:SetHeight(1)
  hd.line:SetPoint("BOTTOMLEFT", 0, 0); hd.line:SetPoint("BOTTOMRIGHT", 0, 0)
  hd.glow = hd:CreateTexture(nil, "ARTWORK", nil, 0); hd.glow:SetTexture(MEDIA .. "glow"); hd.glow:SetSize(120, 120); hd.glow:SetPoint("CENTER", hd, "LEFT", 48, 0)
  hd.medal = hd:CreateTexture(nil, "ARTWORK", nil, 1); hd.medal:SetTexture(MEDIA .. "medallion"); hd.medal:SetSize(56, 56); hd.medal:SetPoint("CENTER", hd, "LEFT", 48, 0)
  hd.logo = hd:CreateTexture(nil, "ARTWORK", nil, 2); hd.logo:SetTexture("Interface\\Icons\\INV_Misc_Gear_01"); hd.logo:SetPoint("CENTER", hd.medal, "CENTER")
  local masked = false
  if hd.CreateMaskTexture then
    local ok, m = pcall(hd.CreateMaskTexture, hd)
    if ok and m and hd.logo.AddMaskTexture then
      m:SetTexture(MEDIA .. "circle", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
      m:SetAllPoints(hd.logo)
      hd.logo:AddMaskTexture(m)
      masked = true
    end
  end
  if masked then hd.logo:SetSize(42, 42) else hd.logo:SetSize(30, 30); hd.logo:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
  hd.brand = text(hd, "GameFontNormal", 20, "bold"); hd.brand:SetPoint("LEFT", hd.medal, "RIGHT", 14, 9); hd.brand:SetText("FOREVER OPTIMIZER")
  hd.tagline = text(hd, "GameFontHighlightSmall", 11); hd.tagline:SetPoint("TOPLEFT", hd.brand, "BOTTOMLEFT", 1, -4)
  f.title, f.subtitle = hd.brand, hd.tagline

  -- Boutons de droite : taille, thème, fermer
  local function cycleSkin()
    local cur = (ns.db.skin or "polar")
    local idx = 1
    for i, k in ipairs(SKIN_ORDER) do if k == cur then idx = i end end
    ns.db.skin = SKIN_ORDER[idx % #SKIN_ORDER + 1]
    ns:RebuildHub()
  end
  local function setScale(v)
    -- Jamais plus grand que l'écran (sinon le bas de la fenêtre sort de l'écran)
    local maxS = 1.5
    local uh = UIParent and UIParent.GetHeight and UIParent:GetHeight()
    local fh = f.GetHeight and f:GetHeight()
    if ns.isNum(uh) and ns.isNum(fh) and fh > 0 then maxS = math.min(maxS, (uh - 20) / fh) end
    ns.db.hubScale = math.max(0.7, math.min(maxS, v))
    f:SetScale(ns.db.hubScale)
    f.scaleText:SetText(string.format("%d %%", math.floor(ns.db.hubScale * 100 + 0.5)))
  end
  local close = makeButton(hd, "×", 30, 30, function() f:Hide() end, "ghost"); close:SetPoint("RIGHT", -14, 0)
  setFont(close.text, "regular", 20); close.tip = "Fermer (Échap)"
  local theme = makeButton(hd, "Thème", 62, 30, cycleSkin, "ghost"); theme:SetPoint("RIGHT", close, "LEFT", -4, 0)
  theme.tip = "Changer de thème : Nuit étoilée, Taverne, Émeraude, Graphite"
  local plus = makeButton(hd, "+", 28, 30, function() setScale((ns.db.hubScale or 1) + 0.05) end, "ghost"); plus:SetPoint("RIGHT", theme, "LEFT", -6, 0)
  plus.tip = "Agrandir la fenêtre"
  f.scaleText = text(hd, "GameFontHighlightSmall", 11, "medium"); f.scaleText:SetWidth(42); f.scaleText:SetJustifyH("CENTER")
  f.scaleText:SetPoint("RIGHT", plus, "LEFT", 0, 0)
  -- Clic sur le pourcentage : retour à 100 %
  local reset = CreateFrame("Button", nil, hd)
  reset:SetAllPoints(f.scaleText)
  reset:SetScript("OnClick", function() setScale(1) end)
  reset:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:AddLine("Clic : revenir à 100 %", 1, 1, 1); GameTooltip:Show() end)
  reset:SetScript("OnLeave", function() GameTooltip:Hide() end)
  local minus = makeButton(hd, "−", 28, 30, function() setScale((ns.db.hubScale or 1) - 0.05) end, "ghost"); minus:SetPoint("RIGHT", f.scaleText, "LEFT", 0, 0)
  minus.tip = "Réduire la fenêtre"
  f.headerButtons = { close, theme, plus, minus }

  -- Recherche (objets du jeu, réglages, recettes de la guilde)
  local sb = CreateFrame("EditBox", "WFOHubSearch", hd)
  sb:SetSize(250, 32); sb:SetPoint("RIGHT", minus, "LEFT", -12, 0)
  sb:SetAutoFocus(false); sb:SetMaxLetters(60)
  setFont(sb, "regular", 13)
  sb:SetTextInsets(30, 28, 0, 0)
  sb.focus = false
  sb.box = box(sb, "BACKGROUND", 8)
  sb.icon = sb:CreateTexture(nil, "ARTWORK"); sb.icon:SetTexture("Interface\\Common\\UI-Searchbox-Icon"); sb.icon:SetSize(14, 14); sb.icon:SetPoint("LEFT", 10, -1)
  sb.hint = text(sb, "GameFontHighlight", 12); sb.hint:SetPoint("LEFT", 30, 0)
  sb.clear = makeButton(sb, "×", 22, 22, function() sb:SetText(""); sb:ClearFocus(); onSearch("") end, "ghost"); sb.clear:SetPoint("RIGHT", -4, 0)
  sb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  sb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  sb:SetScript("OnEditFocusGained", function(self) self.focus = true; styleSearch(self) end)
  sb:SetScript("OnEditFocusLost", function(self) self.focus = false; styleSearch(self) end)
  sb:SetScript("OnTextChanged", function(self, user) styleSearch(self); if user then onSearch(self:GetText()) end end)
  f.searchBox = sb

  -- Navigation par sections
  local nav = CreateFrame("Frame", nil, f)
  nav:SetPoint("TOPLEFT", 1, -HEADER_H - 1); nav:SetPoint("BOTTOMLEFT", 1, 1); nav:SetWidth(NAV_W)
  nav.bgRound = roundRect(nav, "BACKGROUND", 1, 9) -- seul le coin bas gauche reste arrondi
  nav.bgTop = nav:CreateTexture(nil, "BACKGROUND", nil, 1); nav.bgTop:SetTexture(WHITE); nav.bgTop:SetPoint("TOPLEFT"); nav.bgTop:SetPoint("BOTTOMRIGHT", 0, 20)
  nav.bgRight = nav:CreateTexture(nil, "BACKGROUND", nil, 1); nav.bgRight:SetTexture(WHITE); nav.bgRight:SetPoint("TOPLEFT", NAV_W / 2, 0); nav.bgRight:SetPoint("BOTTOMRIGHT")
  nav.edge = nav:CreateTexture(nil, "ARTWORK"); nav.edge:SetTexture(WHITE); nav.edge:SetWidth(1); nav.edge:SetPoint("TOPRIGHT"); nav.edge:SetPoint("BOTTOMRIGHT")
  f.nav = nav
  f.navButtons, f.navSections = {}, {}
  -- Hauteurs ajustées pour que toutes les pages tiennent au-dessus de la version (17 pages, 5 sections) ;
  -- s'il en manque encore, la liste défile à la molette au lieu de déborder de la fenêtre
  -- Pages réservées à une classe (Familier : chasseur)
  local _, myClass = UnitClass("player")
  local navList = {}
  -- Pages masquées dans Réglages > Pages du menu (jamais le tableau de bord ni les réglages)
  local hidden = (ns.db and ns.db.hiddenPages) or {}
  if guildOnly() then
    for _, n in ipairs(GUILD_NAV) do navList[#navList + 1] = n end
  else
    local noGuild = ns.UsageMode and ns:UsageMode() == "gear"
    for _, n in ipairs(NAV) do
      if n.section == "Compte et guilde" and noGuild then navList[#navList + 1] = { section = "Compte" }
      elseif n.section or ((not n.hunter or myClass == "HUNTER") and not hidden[n[1]] and not (noGuild and n[1] == "guild")) then navList[#navList + 1] = n end
    end
  end
  -- Retire les titres de section restés sans page
  for i = #navList, 1, -1 do
    if navList[i].section and (i == #navList or navList[i + 1].section) then table.remove(navList, i) end
  end
  local pages, sections = 0, 0
  for _, n in ipairs(navList) do if n.section then sections = sections + 1 else pages = pages + 1 end end
  local avail = H - HEADER_H - 2 - 46 - 8
  local secH = 20
  local rowH = math.max(22, math.min(31, math.floor((avail - sections * secH) / pages)))
  if rowH >= 29 then secH = 26 end
  -- Peu de pages (guilde seulement, pages masquées) : lignes sur deux niveaux, nom + description, pour remplir
  -- le menu sans le laisser à moitié vide
  local rich = false
  if guildOnly() or math.floor((avail - sections * 30) / pages) >= 46 then
    local rh = math.floor((avail - sections * 30) / pages)
    if rh >= 40 then rich, secH, rowH = true, 30, math.min(54, rh) end
  end
  local list = CreateFrame("Frame", nil, nav)
  list:SetPoint("TOPLEFT", 0, -8); list:SetPoint("BOTTOMRIGHT", 0, 46)
  if list.SetClipsChildren then list:SetClipsChildren(true) end
  local inner = CreateFrame("Frame", nil, list)
  inner:SetPoint("TOPLEFT"); inner:SetSize(NAV_W, pages * rowH + sections * secH + 8)
  list:EnableMouseWheel(true)
  list:SetScript("OnMouseWheel", function(self, d)
    local over = math.max(0, inner:GetHeight() - (self:GetHeight() or 0))
    local cur = tonumber((select(5, inner:GetPoint(1)))) or 0
    local nv = math.max(0, math.min(over, cur - d * 30))
    inner:ClearAllPoints(); inner:SetPoint("TOPLEFT", 0, nv)
  end)
  local y = -4
  for _, n in ipairs(navList) do
    if n.section then
      local t = text(inner, "GameFontHighlightSmall", 11, "medium"); t:SetPoint("TOPLEFT", 22, y - (secH - 14)); t:SetText(n.section)
      f.navSections[#f.navSections + 1] = t
      y = y - secH
    else
      local b = CreateFrame("Button", nil, inner)
      b:SetSize(NAV_W - 16, rowH - 1); b:SetPoint("TOPLEFT", 8, y)
      b.hover = false
      b.bg = roundRect(b, "BACKGROUND", 0, 6); b.bg:SetShown(false)
      b.bar = b:CreateTexture(nil, "ARTWORK"); b.bar:SetTexture(WHITE); b.bar:SetWidth(3)
      b.bar:SetPoint("TOPLEFT", -8, -3); b.bar:SetPoint("BOTTOMLEFT", -8, 3); b.bar:Hide()
      b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(18, 18); b.icon:SetPoint("LEFT", 12, 0); b.icon:SetTexture(n[3]); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
      b.label = text(b, "GameFontHighlight", 13, "medium"); b.label:SetPoint("LEFT", b.icon, "RIGHT", 10, 0); b.label:SetText(n[2])
      b.desc = false
      if rich then
        b.icon:SetSize(26, 26)
        b.label:ClearAllPoints(); b.label:SetPoint("BOTTOMLEFT", b.icon, "RIGHT", 10, 1)
        local d = n.desc or ({ home = "Résumé et priorités", gear = "Ton personnage et ses pièces", upgrades = "Meilleures pièces à obtenir",
          progress = "Avancement vers le meilleur", talents = "Arbres et builds conseillés", trainer = "Sorts que tu peux apprendre",
          pet = "Familiers et techniques", lookup = "Tous les objets du jeu", wish = "Objets que tu vises", bags = "Ce que tu as sur toi",
          ah = "Prix, bonnes affaires, reventes", instances = "Boss, butin, quêtes", rares = "Où et quand", attune = "Clés et quêtes d'accès",
          upcoming = "Ce qui arrive bientôt", profs = "Recettes et coûts", pvp = "Rang et récompenses", chars = "Tous tes personnages",
          guild = "Membres, artisans, raids", settings = "Utilisation, alertes" })[n[1]]
        if d then
          b.desc = text(b, "GameFontHighlightSmall", 10); b.desc:SetPoint("TOPLEFT", b.icon, "RIGHT", 10, -2); b.desc:SetText(d)
          b.desc:SetWidth(NAV_W - 16 - 58); b.desc:SetWordWrap(false)
        else
          b.label:ClearAllPoints(); b.label:SetPoint("LEFT", b.icon, "RIGHT", 10, 0)
        end
      end
      b.badge = CreateFrame("Frame", nil, b); b.badge:SetSize(28, 18); b.badge:SetPoint("RIGHT", -8, 0)
      b.badge.box = roundRect(b.badge, "ARTWORK", 0, 9)
      b.badge.text = text(b.badge, "GameFontHighlightSmall", 10, "bold"); b.badge.text:SetPoint("CENTER", 0, 0); b.badge.text:SetJustifyH("CENTER")
      b.badge:Hide()
      b.key = n[1]
      b:SetScript("OnClick", function() ns:ShowHub(n[1]) end)
      b:SetScript("OnEnter", function(self) self.hover = true; if hub then ns.StyleNavButton(self) end end)
      b:SetScript("OnLeave", function(self) self.hover = false; if hub then ns.StyleNavButton(self) end end)
      f.navButtons[n[1]] = b
      y = y - rowH
    end
  end
  f.version = text(nav, "GameFontHighlightSmall", 11)
  f.version:SetPoint("BOTTOMLEFT", 22, 18)
  f.version:SetText("Version " .. ((C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version")) or (GetAddOnMetadata and GetAddOnMetadata(ADDON, "Version")) or ""))
  f.versionPill = pill(nav); f.versionPill:SetPoint("LEFT", f.version, "RIGHT", 8, 0)

  -- Pied de fenêtre : actions, profil, fermer
  local ft = CreateFrame("Frame", nil, f)
  ft:SetPoint("BOTTOMLEFT", NAV_W + 1, 1); ft:SetPoint("BOTTOMRIGHT", -1, 1); ft:SetHeight(FOOTER_H)
  ft.line = ft:CreateTexture(nil, "ARTWORK"); ft.line:SetTexture(WHITE); ft.line:SetHeight(1)
  ft.line:SetPoint("TOPLEFT", PAD, 0); ft.line:SetPoint("TOPRIGHT", -PAD, 0)
  f.footer, f.footerButtons = ft, {}
  local prev
  for _, act in ipairs({ { "Rapport détaillé", function() ns:ShowReport() end }, { "Guide", function() ns:ShowGuide() end },
      { "Exporter", function() ns:ShowExport() end }, { "Recharger l'interface", function() ReloadUI() end } }) do
    local b = makeButton(ft, act[1], 110, 28, act[2], "ghost")
    local tw = b.text:GetStringWidth()
    b:SetWidth((ns.isNum(tw) and tw > 0) and math.ceil(tw + 20) or 110)
    if prev then b:SetPoint("LEFT", prev, "RIGHT", 2, 0) else b:SetPoint("LEFT", PAD - 10, 0) end
    prev = b
    f.footerButtons[#f.footerButtons + 1] = b
  end
  f.closeButton = makeButton(ft, "Fermer", 84, 30, function() f:Hide() end, "secondary"); f.closeButton:SetPoint("RIGHT", -PAD, 0)
  f.profileText = text(ft, "GameFontHighlightSmall", 11, "medium"); f.profileText:SetPoint("RIGHT", f.closeButton, "LEFT", -14, 0)
  f.profileText:SetJustifyH("RIGHT"); f.profileText:SetWidth(230); f.profileText:SetWordWrap(false)

  -- Contenu : titre, sous-titre, onglets, liste
  local body = CreateFrame("Frame", nil, f)
  body:SetPoint("TOPLEFT", NAV_W + PAD, -(HEADER_H + 16)); body:SetPoint("BOTTOMRIGHT", -PAD, FOOTER_H + 8)
  f.body = body
  f.pageTitle = text(body, "GameFontNormalLarge", 22, "bold"); f.pageTitle:SetPoint("TOPLEFT", 0, 0)
  f.pageSub = text(body, "GameFontHighlightSmall", 12); f.pageSub:SetPoint("TOPLEFT", 0, -31); f.pageSub:SetPoint("RIGHT", body, "RIGHT", 0, 0)
  f.pageSub:SetWordWrap(false)
  f.toolbar = CreateFrame("Frame", nil, body)
  f.toolbar:SetPoint("TOPLEFT", 0, -55); f.toolbar:SetPoint("TOPRIGHT", 0, -55); f.toolbar:SetHeight(30)
  f.toolLine = body:CreateTexture(nil, "ARTWORK"); f.toolLine:SetTexture(WHITE); f.toolLine:SetHeight(1)
  f.toolLine:SetPoint("TOPLEFT", 0, -87); f.toolLine:SetPoint("TOPRIGHT", 0, -87)
  f.toolButtons = {}

  -- Tuiles de l'accueil
  f.cards = {}
  for i = 1, 4 do
    local c = CreateFrame("Frame", nil, body)
    c:SetSize((BODY_W - 36) / 4, 76)
    c.box = box(c, "BACKGROUND", 8)
    c.icon = c:CreateTexture(nil, "ARTWORK"); c.icon:SetSize(26, 26); c.icon:SetPoint("TOPRIGHT", -12, -12); c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    c.value = text(c, "GameFontNormalHuge", 24, "bold"); c.value:SetPoint("TOPLEFT", 14, -11)
    c.label = text(c, "GameFontHighlightSmall", 11); c.label:SetPoint("BOTTOMLEFT", 14, 12); c.label:SetPoint("RIGHT", c, "RIGHT", -10, 0)
    c.label:SetWordWrap(false)
    c.bar = c:CreateTexture(nil, "ARTWORK"); c.bar:SetTexture(WHITE); c.bar:SetHeight(3); c.bar:SetPoint("BOTTOMLEFT", 8, 4)
    c:Hide()
    f.cards[i] = c
  end

  -- Liste défilante (barre de défilement fine)
  local sf = CreateFrame("ScrollFrame", "WFOHubScroll", body, "UIPanelScrollFrameTemplate")
  local content = CreateFrame("Frame", nil, sf)
  content:SetSize(BODY_W - 20, 10)
  sf:SetScrollChild(content)
  f.scroll, f.content, f.rows = sf, content, {}
  local bar = (type(sf.ScrollBar) == "table" and sf.ScrollBar) or _G["WFOHubScrollScrollBar"]
  if type(bar) == "table" then
    local bname = bar.GetName and bar:GetName()
    for _, k in ipairs({ "ScrollUpButton", "ScrollDownButton" }) do
      local btn = (type(bar[k]) == "table" and bar[k]) or (bname and _G[bname .. k])
      if btn then btn:SetAlpha(0); btn:EnableMouse(false) end
    end
    local thumb = bar.GetThumbTexture and bar:GetThumbTexture()
    for _, rg in ipairs({ bar:GetRegions() }) do if rg ~= thumb and rg.SetAlpha then rg:SetAlpha(0) end end
    if thumb then thumb:SetTexture(WHITE); thumb:SetWidth(4); f.thumb = thumb end
  end
  f.free = text(content, "GameFontHighlight", 13)
  f.free:SetPoint("TOPLEFT", 4, -4)
  f.free:SetWidth(BODY_W - 40)
  f.free:SetJustifyV("TOP")
  if f.free.SetSpacing then f.free:SetSpacing(4) end

  f.detail = buildDetail(f)
  f.armory = buildArmory(f)
  f.talGrid = buildTalentGrid(f)

  if ns.db.hubPos then
    local p = ns.db.hubPos
    f:ClearAllPoints(); f:SetPoint(p[1], UIParent, p[2], p[3], p[4])
  end
  f:SetScale(ns.db.hubScale or 1)
  f.scaleText:SetText(string.format("%d %%", math.floor((ns.db.hubScale or 1) * 100 + 0.5)))
  return f
end

---------------------------------------------------------------------------
-- Couleurs du thème sur toute la fenêtre
---------------------------------------------------------------------------
function ns.StyleNavButton(b)
  local s, a = skin(), accent()
  local gk = tostring(hub.gtab)
  if gk == "crafts" then gk = ({ spec = "specs", cd = "cds" })[hub.gCraftView or "list"] or "crafts" end
  local on = hub.page == b.key or (hub.page == "guild" and b.key == "g:" .. gk)
  if b.desc then b.desc:SetTextColor(rgb(s.muted)); b.desc:SetAlpha((on or b.hover) and 1 or 0.8) end
  if on then b.bg:SetColor(rgb(s.hover)); b.bg:SetShown(true)
  elseif b.hover then b.bg:SetColor(rgb(s.hover, 0.55)); b.bg:SetShown(true)
  else b.bg:SetShown(false) end
  b.bar:SetVertexColor(rgb(a))
  if on then b.bar:Show() else b.bar:Hide() end
  b.label:SetTextColor(rgb(on and a or s.text))
  b.icon:SetDesaturated(not on and not b.hover)
  b.icon:SetAlpha((on or b.hover) and 1 or 0.7)
  b.badge.box:SetColor(rgb(on and a or s.border))
  if on then b.badge.text:SetTextColor(0.1, 0.08, 0.04) else b.badge.text:SetTextColor(rgb(s.text)) end
end

local function applySkin()
  local s, a = skin(), accent()
  hub.frameBox:SetColors(s.bg, s.border)
  local hd = hub.header
  hd.base:SetColor(rgb(s.header)); hd.baseLow:SetVertexColor(rgb(s.header))
  hd.art:SetVertexColor(s.art[1], s.art[2], s.art[3], s.artA)
  hd.fadeL:SetVertexColor(rgb(s.header)); hd.fadeB:SetVertexColor(rgb(s.bg))
  hd.line:SetVertexColor(a[1], a[2], a[3], 0.3)
  hd.glow:SetVertexColor(a[1], a[2], a[3], s.flat and 0 or 0.22)
  -- Thème épuré : nom en casse normale, filet neutre sous l'en-tête
  local brand = guildOnly() and "Forever Guilde" or "Forever Optimizer"
  if s.flat then
    hd.brand:SetText(brand)
    hd.line:SetVertexColor(rgb(s.border))
  else
    hd.brand:SetText(brand:upper())
  end
  hd.brand:SetTextColor(rgb(s.text)); hd.tagline:SetTextColor(rgb(s.muted))
  for _, b in ipairs(hub.headerButtons) do b:Restyle() end
  hub.scaleText:SetTextColor(rgb(s.muted))
  styleSearch(hub.searchBox)
  hub.searchBox.clear:Restyle()
  local nav = hub.nav
  nav.bgRound:SetColor(rgb(s.side)); nav.bgTop:SetVertexColor(rgb(s.side)); nav.bgRight:SetVertexColor(rgb(s.side))
  nav.edge:SetVertexColor(rgb(s.border, 0.8))
  for _, t in ipairs(hub.navSections) do t:SetTextColor(rgb(s.muted)) end
  for _, b in pairs(hub.navButtons) do ns.StyleNavButton(b) end
  hub.version:SetTextColor(rgb(s.muted)); hub.versionPill:Set("Forever", a)
  hub.footer.line:SetVertexColor(rgb(s.border, 0.8))
  for _, b in ipairs(hub.footerButtons) do b:Restyle() end
  hub.closeButton:Restyle()
  hub.profileText:SetTextColor(rgb(s.muted))
  hub.pageTitle:SetTextColor(rgb(s.text)); hub.pageSub:SetTextColor(rgb(s.muted))
  hub.toolLine:SetVertexColor(rgb(s.border, 0.8))
  for _, b in ipairs(hub.toolButtons) do b:Restyle() end
  for _, c in ipairs(hub.cards) do c.box:SetColors(s.panel, s.border) end
  local p = hub.detail
  p.box:SetColors(s.panel, s.border)
  p.art:SetVertexColor(s.art[1], s.art[2], s.art[3], s.artA * 0.8)
  p.artFade:SetVertexColor(rgb(s.panel))
  p.primary:Restyle(); p.secondary:Restyle()
  if hub.thumb then hub.thumb:SetVertexColor(a[1], a[2], a[3], 0.55) end
  hub.free:SetTextColor(rgb(s.text))
end

-- Compteurs de la navigation (calculs déjà en cache)
local function updateBadges()
  local counts = {}
  local ok, ups = pcall(ns.AllUpgrades, ns)
  if ok and type(ups) == "table" and #ups > 0 then counts.upgrades = #ups end
  local ok2, set = pcall(ns.ComputeBestSet, ns)
  if ok2 and type(set) == "table" and set.changes and #set.changes > 0 then counts.home = #set.changes end
  local n = 0
  for _ in pairs(ns:Wishlist()) do n = n + 1 end
  if n > 0 then counts.wish = n end
  if ns.AHUpgrades then
    local ok3, ah = pcall(ns.AHUpgrades, ns)
    if ok3 and type(ah) == "table" and #ah > 0 then counts.ah = #ah end
  end
  for key, b in pairs(hub.navButtons) do
    local c = counts[key]
    if c then
      b.badge.text:SetText(""); b.badge.text:SetText(c > 99 and "99+" or tostring(c))
      local tw = b.badge.text:GetStringWidth()
      b.badge:SetWidth(math.max(22, ((ns.isNum(tw) and tw > 0) and tw or 14) + 12))
      b.badge:Show()
    else
      b.badge:Hide()
    end
  end
end

---------------------------------------------------------------------------
-- Remplissage des pages
---------------------------------------------------------------------------
local function clearToolbar()
  for _, b in ipairs(hub.toolButtons) do b:Hide() end
end
-- Nouvelle liste (page, catégorie, onglet, recherche) : on repart du haut
resetScroll = function()
  if hub.scroll.SetVerticalScroll then hub.scroll:SetVerticalScroll(0) end
end
-- « active » booléen : onglet ou bascule (souligné) ; nil : bouton d'action (contour)
local function toolButton(i, label, w, onClick, active)
  local b = hub.toolButtons[i]
  if not b then b = makeButton(hub.toolbar, label, w, 28, onClick, "secondary"); hub.toolButtons[i] = b end
  b.style = (active == nil) and "secondary" or "tab"
  b.text:SetText(label)
  -- Largeur mesurée sur le texte affiché
  local tw = b.text.GetStringWidth and b.text:GetStringWidth()
  b:SetWidth((ns.isNum(tw) and tw > 0) and math.ceil(tw + (b.style == "tab" and 22 or 28)) or w)
  b:SetScript("OnClick", onClick)
  b.hover = false
  -- Les boutons sont partagés entre les pages : celui que la page HV désactive doit revivre ailleurs
  b:SetUsable(true)
  b:ClearAllPoints()
  if i == 1 then b:SetPoint("LEFT", 0, 0)
  else
    local prevB = hub.toolButtons[i - 1]
    b:SetPoint("LEFT", prevB, "RIGHT", (b.style ~= prevB.style) and 14 or (b.style == "tab" and 2 or 6), 0)
  end
  b:SetActive(active and true or false)
  b:Show()
  return b
end

-- Barre d'onglets trop longue pour la fenêtre : marges et écarts réduits, puis texte un peu plus petit
local function fitToolbar()
  local avail = hub.toolbar:GetWidth()
  if not (ns.isNum(avail) and avail > 0) then return end
  local shown = {}
  for i, b in ipairs(hub.toolButtons) do
    if b:IsShown() then shown[#shown + 1] = b end
    if b.text.SetScale then b.text:SetScale(1) end
  end
  local function total(pad, gapMul)
    local w = 0
    for i, b in ipairs(shown) do
      local tw = (b.text:GetStringWidth() or 0) * (b.text.GetScale and b.text:GetScale() or 1)
      w = w + tw + pad(b)
      if i > 1 then local p = shown[i - 1]; w = w + ((b.style ~= p.style) and 14 or (b.style == "tab" and 2 or 6)) * gapMul end
    end
    return w
  end
  local normal = function(b) return b.style == "tab" and 22 or 28 end
  if total(normal, 1) <= avail then return end
  local tight = function(b) return b.style == "tab" and 12 or 16 end
  local scale = 1
  if total(tight, 0.5) > avail then
    scale = 0.88
    for _, b in ipairs(shown) do if b.text.SetScale then b.text:SetScale(scale) end end
  end
  for i, b in ipairs(shown) do
    b:SetWidth(math.ceil((b.text:GetStringWidth() or 0) * scale + tight(b)))
    if i > 1 then
      local p = shown[i - 1]
      b:ClearAllPoints()
      b:SetPoint("LEFT", p, "RIGHT", math.floor(((b.style ~= p.style) and 14 or (b.style == "tab" and 2 or 6)) * 0.5), 0)
    end
  end
end

local function placeList(top)
  hub.scroll:ClearAllPoints()
  hub.scroll:SetPoint("TOPLEFT", hub.body, "TOPLEFT", 0, top or LIST_TOP)
  hub.scroll:SetPoint("BOTTOMRIGHT", hub.body, "BOTTOMRIGHT", hub.detailShown and -(DETAIL_W + DETAIL_GAP + 16) or -16, 0)
end

local function showRows(list, emptyText)
  local content = hub.content
  for _, r in ipairs(hub.rows) do r:Hide() end
  hub.free:SetText("")
  local width = hub.scroll:GetWidth()
  if not (ns.isNum(width) and width > 0) then width = BODY_W - 16 - (hub.detailShown and (DETAIL_W + DETAIL_GAP) or 0) end
  content:SetWidth(width)
  local y = 0
  hub.selData = false
  for i, d in ipairs(list) do
    local r = hub.rows[i]
    if not r then r = makeRow(content); hub.rows[i] = r end
    local h = d.header and HEAD_ROW_H or ROW_H
    r:SetHeight(h - 2)
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", 0, -y)
    r:SetPoint("RIGHT", content, "RIGHT", 0, 0)
    fillRow(r, d)
    if hub.selKey and not d.header and rowKey(d) == hub.selKey then hub.selData = d end
    y = y + h
  end
  if #list == 0 and emptyText then hub.free:SetText(emptyText); hub.free:SetTextColor(rgb(skin().muted)) end
  content:SetHeight(math.max(10, y))
end

local function showText(str)
  for _, r in ipairs(hub.rows) do r:Hide() end
  hub.free:SetText(str)
  hub.free:SetTextColor(rgb(skin().text))
  hub.content:SetHeight(hub.free:GetStringHeight() + 20)
end

local function gainRight(x)
  return string.format("+%.1f", x.gain), { 0.12, 1, 0.2 }, string.format("+%.0f %%", x.pct)
end

local PAGE_FUNCS = {}

-- Quatre cases de chiffres clés en haut de page : { valeur, libellé, icône, pourcentage (barre) }
showTiles = function(tiles)
  local s, a = skin(), accent()
  local cw = (BODY_W - 36) / 4
  for i, c in ipairs(hub.cards) do
    local t = tiles[i]
    if t then
      c:ClearAllPoints()
      c:SetPoint("TOPLEFT", hub.body, "TOPLEFT", (i - 1) * (cw + 12), LIST_TOP)
      c.value:SetText(""); c.value:SetText(t[1]); c.value:SetTextColor(rgb(t[5] or a))
      c.label:SetText(t[2]); c.label:SetTextColor(rgb(s.muted))
      c.icon:SetTexture(t[3])
      c.box:SetColors(s.panel, s.border)
      if t[4] then
        c.bar:SetWidth(math.max(2, math.min(1, t[4] / 100) * (cw - 16)))
        c.bar:SetVertexColor(rgb(a)); c.bar:Show()
      else
        c.bar:Hide()
      end
      c:Show()
    else
      c:Hide()
    end
  end
end

PAGE_FUNCS.home = function()
  local p = ns:Progress()
  local profile = ns:GetProfile()
  local s, a = skin(), accent()
  hub.pageTitle:SetText("Tableau de bord")
  hub.pageSub:SetText(profile.name .. " · niveau " .. (UnitLevel("player") or "?") .. " · " .. (ns.ITEMS_COUNT or 0) .. " objets du jeu analysés")
  clearToolbar()
  toolButton(1, "Équiper le meilleur", 170, function() ns:EquipBest() end)
  toolButton(2, "Enregistrer l'ensemble", 130, function() ns:SaveEquipmentSet() end)
  local bags = ns:ComputeBestSet()
  local tiles = {
    { string.format("%.0f %%", p.pct), "Vers le meilleur possible", "Interface\\Icons\\Spell_ChargePositive", p.pct },
    { string.format("%.1f", p.ilvl), "Niveau d'objet moyen", "Interface\\Icons\\INV_Chest_Plate06" },
    { tostring(#bags.changes), "Améliorations en sac", "Interface\\Icons\\INV_Misc_Bag_08" },
    { tostring(#ns:MissingEnchants()), "À enchanter / renforcer", "Interface\\Icons\\INV_Enchant_EssenceMagicLarge" },
  }
  showTiles(tiles)
  placeList(LIST_TOP - 88)
  local list = {}
  local function head(label, n) list[#list + 1] = { header = label, count = n } end
  -- Rappels : sacs presque pleins, équipement abîmé
  local todo = {}
  local free = 0
  if C_Container and C_Container.GetContainerNumFreeSlots then
    for bag = 0, (NUM_BAG_SLOTS or 4) do local ok, n = pcall(C_Container.GetContainerNumFreeSlots, bag); if ok and ns.isNum(n) then free = free + n end end
  end
  local worst = 1
  if GetInventoryItemDurability then
    for slot = 1, 18 do
      local ok, cur, max = pcall(GetInventoryItemDurability, slot)
      if ok and ns.isNum(cur) and ns.isNum(max) and max > 0 then worst = math.min(worst, cur / max) end
    end
  end
  if C_Container and free <= 4 then
    todo[#todo + 1] = { title = "Sacs presque pleins (" .. free .. " place(s) libre(s))", quality = 1, icon = "Interface\\Icons\\INV_Misc_Bag_08",
      sub = "Passe chez un marchand. Objets inutiles à vendre : voir le rapport détaillé.", rightColor = { 1, 0.5, 0.2 }, right = "!" }
  end
  if worst < 0.25 then
    todo[#todo + 1] = { title = string.format("Équipement abîmé (%.0f %%)", worst * 100), quality = 1, icon = "Interface\\Icons\\Trade_BlackSmithing",
      sub = "Répare avant ton prochain donjon.", right = "!", rightColor = { 1, 0.3, 0.3 } }
  end
  if #todo > 0 then
    head("À faire maintenant", #todo)
    for _, x in ipairs(todo) do list[#list + 1] = x end
  end
  -- Pendant que tu es ici : améliorations qui s'obtiennent dans la zone actuelle
  local okz, here, zone = pcall(ns.ZoneUpgrades, ns, 3)
  if okz and type(here) == "table" and #here > 0 then
    head("Pendant que tu es ici · " .. (zone or ""), #here)
    for _, x in ipairs(here) do
      local r, rc, r2 = gainRight(x)
      list[#list + 1] = { id = x.d.id, sub = ns:SourceText(x.d), right = r, rightColor = rc, right2 = r2, pct = x.pct }
    end
  end
  if #bags.changes > 0 then
    head("Dans tes sacs", #bags.changes)
    for _, c in ipairs(bags.changes) do
      list[#list + 1] = { link = c.link, id = ns.GetItemID(c.link), sub = "Remplace " .. (ns.SLOT_NAMES[c.target] or ""),
        right = string.format("+%.1f", c.newScore - c.oldScore), rightColor = { 0.12, 1, 0.2 }, right2 = c.bound and "à équiper" or "lié quand équipé" }
    end
  end
  local ups = ns:AllUpgrades()
  if #ups > 0 then
    head("Meilleures améliorations à aller chercher", #ups)
    for i, x in ipairs(ups) do
      if i > 12 then break end
      local r, rc, r2 = gainRight(x)
      list[#list + 1] = { id = x.d.id, sub = ns:SourceText(x.d), right = r, rightColor = rc, right2 = r2, pct = x.pct }
    end
  end
  showRows(list, "Tu portes déjà le meilleur équipement disponible en jeu. Bravo !")
end

-- Équipement : vue armurerie (personnage en 3D et emplacements), détail de l'emplacement choisi à droite
PAGE_FUNCS.gear = function()
  hub.pageTitle:SetText("Équipement")
  hub.pageSub:SetText("Clic sur une pièce : ce qu'on peut y appliquer et sa meilleure amélioration. Glisse le personnage pour le tourner.")
  clearToolbar()
  toolButton(1, "Équiper le meilleur", 140, function() ns:EquipBest() end)
  toolButton(2, "Enregistrer l'ensemble", 130, function() ns:SaveEquipmentSet() end)
  hub.scroll:Hide()
  for _, r in ipairs(hub.rows) do r:Hide() end
  hub.armory:Show()
  updateArmory()
  local slot = type(hub.selKey) == "string" and tonumber(hub.selKey:match("^slot:(%d+)$"))
  if slot then slotDetail(slot) else setDetail(nil) end
end

-- Petite liste déroulante générique : entries = { { valeur, libellé }, … }
local choiceMenu
local function openChoiceMenu(anchor, entries, onPick)
  if not choiceMenu then
    choiceMenu = CreateFrame("Frame", nil, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    choiceMenu:SetFrameStrata("FULLSCREEN_DIALOG")
    pcall(choiceMenu.SetBackdrop, choiceMenu, { bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    pcall(choiceMenu.SetBackdropColor, choiceMenu, 0.09, 0.1, 0.11, 0.98)
    pcall(choiceMenu.SetBackdropBorderColor, choiceMenu, 0.25, 0.27, 0.3, 1)
    choiceMenu:EnableMouse(true)
    choiceMenu.items = {}
  end
  if choiceMenu:IsShown() and choiceMenu.anchor == anchor then choiceMenu:Hide() return end
  for _, b in ipairs(choiceMenu.items) do b:Hide() end
  for i, e in ipairs(entries) do
    local b = choiceMenu.items[i]
    if not b then
      b = CreateFrame("Button", nil, choiceMenu)
      b:SetSize(180, 20)
      b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(); pcall(b.hl.SetColorTexture, b.hl, 1, 1, 1, 0.08)
      b.t = text(b, "GameFontHighlight", 13); b.t:SetPoint("LEFT", 8, 0)
      choiceMenu.items[i] = b
    end
    b:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 20)
    b.t:SetText(e[2])
    b:SetScript("OnClick", function() choiceMenu:Hide(); onPick(e[1]) end)
    b:Show()
  end
  choiceMenu:SetSize(188, 8 + #entries * 20)
  choiceMenu.anchor = anchor
  choiceMenu:ClearAllPoints(); choiceMenu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
  choiceMenu:Show()
end
ns._CloseChoiceMenu = function() if choiceMenu then choiceMenu:Hide() end end

-- Choix de l'emplacement (page Améliorations) : petite liste déroulante sous le bouton
local GROUP_LABEL = { head = "Tête", neck = "Cou", shoulder = "Épaules", back = "Dos", chest = "Torse", wrist = "Poignets",
  hands = "Mains", waist = "Taille", legs = "Jambes", feet = "Pieds", finger = "Anneaux", trinket = "Bijoux",
  mh = "Main droite", oh = "Main gauche", ranged = "Distance / relique" }
local function openSlotMenu(anchor)
  if not slotMenu then
    slotMenu = CreateFrame("Frame", nil, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    slotMenu:SetFrameStrata("FULLSCREEN_DIALOG")
    pcall(slotMenu.SetBackdrop, slotMenu, { bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
      edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border", tile = true, tileSize = 16, edgeSize = 16,
      insets = { left = 4, right = 4, top = 4, bottom = 4 } })
    slotMenu:EnableMouse(true)
    slotMenu.items = {}
    local entries = { { nil, "Tous" } }
    for _, g in ipairs(ns.ITEM_GROUPS) do entries[#entries + 1] = { g.slots[1], GROUP_LABEL[g.key] or g.key } end
    for i, e in ipairs(entries) do
      local b = CreateFrame("Button", nil, slotMenu)
      b:SetSize(170, 20)
      b:SetPoint("TOPLEFT", 8, -8 - (i - 1) * 20)
      b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints()
      pcall(b.hl.SetColorTexture, b.hl, 1, 0.82, 0, 0.18)
      b.t = text(b, "GameFontHighlight", 13); b.t:SetPoint("LEFT", 6, 0); b.t:SetText(e[2])
      b:SetScript("OnClick", function()
        hub.filterSlot = e[1]; slotMenu:Hide(); resetScroll(); ns:ShowHub("upgrades")
      end)
      slotMenu.items[i] = b
    end
    slotMenu:SetSize(186, 16 + #entries * 20)
    slotMenu:SetScript("OnHide", function() end)
  end
  if slotMenu:IsShown() then slotMenu:Hide() return end
  slotMenu:ClearAllPoints()
  slotMenu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
  slotMenu:Show()
end

PAGE_FUNCS.upgrades = function()
  hub.category = hub.category or "all"
  local slotFilter = hub.filterSlot
  hub.pageTitle:SetText("Améliorations")
  hub.pageSub:SetText((slotFilter and ("Emplacement : " .. (ns.SLOT_NAMES[slotFilter] or "") .. " · ") or "") ..
    "De la plus forte à la plus faible, pour ta classe, ta faction et ton niveau.")
  clearToolbar()
  for i, c in ipairs(CATEGORIES) do
    toolButton(i, c[2], c[1] == "all" and 44 or (#c[2] * 7 + 16), function() hub.category = c[1]; resetScroll(); ns:ShowHub("upgrades") end, hub.category == c[1])
  end
  -- Emplacement : tous, ou un seul (liste déroulante)
  local slotLabel = "tous"
  if slotFilter then
    for _, g in ipairs(ns.ITEM_GROUPS) do for _, sl in ipairs(g.slots) do if sl == slotFilter then slotLabel = GROUP_LABEL[g.key] or slotLabel end end end
  end
  toolButton(#CATEGORIES + 1, "Emplacement : " .. slotLabel, 150, function(self) openSlotMenu(self) end)
  local list = {}
  local wantSlots
  if slotFilter then
    for _, g in ipairs(ns.ITEM_GROUPS) do
      for _, sl in ipairs(g.slots) do if sl == slotFilter then wantSlots = g.locs end end
    end
  end
  local cat = hub.category
  if cat == "bags" then
    for _, c in ipairs(ns:ComputeBestSet().changes) do
      if not slotFilter or c.target == slotFilter then
        list[#list + 1] = { link = c.link, id = ns.GetItemID(c.link), sub = "Dans tes sacs · " .. (ns.SLOT_NAMES[c.target] or ""),
          right = string.format("+%.1f", c.newScore - c.oldScore), rightColor = { 0.12, 1, 0.2 } }
      end
    end
  elseif cat == "ah" then
    for _, x in ipairs(ns:AHUpgrades()) do
      local d = x.d or (x.id and ns.DBItem(x.id))
      if not wantSlots or (d and wantSlots[d.loc]) then
        list[#list + 1] = { id = x.id, link = x.link, sub = "Hôtel des ventes · " .. ns.MoneyText(x.price),
          right = string.format("+%.1f", x.gain), rightColor = { 0.12, 1, 0.2 }, right2 = string.format("+%.0f %%", x.pct), pct = x.pct }
      end
    end
  else
    for _, x in ipairs(ns:AllUpgrades()) do
      if (cat == "all" or categoryOf(x.d) == cat) and (not wantSlots or wantSlots[x.d.loc]) then
        local price = ns:AHPrice(x.d.id)
        local r, rc, r2 = gainRight(x)
        list[#list + 1] = { id = x.d.id, sub = ns:SourceText(x.d) .. (price and (" · HV " .. ns.MoneyText(price)) or ""),
          right = r, rightColor = rc, right2 = r2, pct = x.pct }
        if #list >= 150 then break end
      end
    end
  end
  showRows(list, "Rien dans cette catégorie. Essaie « Tout » ou un autre emplacement.")
end

-- Budgets proposés (en pièces d'or) ; 0 = sans limite
local AH_BUDGETS = { 0, 10, 25, 50, 100, 250, 500, 1000 }
PAGE_FUNCS.ah = function()
  local ups, t = ns:AHUpgrades()
  local budget = (ns.db.ahBudget or 0) * 10000
  local byValue = ns.db.ahSort == "value"
  hub.pageTitle:SetText("Hôtel des ventes")
  hub.pageSub:SetText((ns:IsAHOpen() and "Hôtel des ventes ouvert : lance le scan pour lire les objets équipables en vente."
    or ((t and t > 0) and ("Scan du " .. date("%d/%m à %H:%M", t) .. " (ouvre l'HV pour l'actualiser).")
    or "Ouvre l'hôtel des ventes (commissaire-priseur), puis lance le scan."))
    .. " Le budget choisit le meilleur achat.")
  clearToolbar()
  local b = toolButton(1, ns:IsScanning() and "Scan en cours…" or "Scanner", 90, function() ns:ScanAH() end, ns:IsAHOpen())
  b:SetUsable(ns:IsAHOpen() and not ns:IsScanning())
  toolButton(2, "Budget : " .. ((ns.db.ahBudget or 0) > 0 and ns.MoneyText(budget) or "illimité"), 140, function()
    local cur, nxt = ns.db.ahBudget or 0, 1
    for i, v in ipairs(AH_BUDGETS) do if v == cur then nxt = i % #AH_BUDGETS + 1 end end
    ns.db.ahBudget = AH_BUDGETS[nxt]; resetScroll(); ns:ShowHub("ah")
  end)
  toolButton(3, byValue and "Tri : meilleur rapport gain / prix" or "Tri : plus gros gain", 170, function()
    ns.db.ahSort = byValue and "gain" or "value"; resetScroll(); ns:ShowHub("ah")
  end)
  toolButton(4, "Bonnes affaires", 110, function() ns.db.ahDeals = not ns.db.ahDeals; resetScroll(); ns:ShowHub("ah") end, ns.db.ahDeals)
  toolButton(5, "Comparer marchand / HV", 120, function() hub.ahVendor = not hub.ahVendor; resetScroll(); ns:ShowHub("ah") end, hub.ahVendor and true or false)
  if ns.ahStatus then toolButton(6, ns.ahStatus, 200, function() end) end
  if hub.ahVendor then
    -- Comparaison marchand / hôtel des ventes : achat, revente, et où vendre ce que tu as dans tes sacs
    local M = ns.MoneyText
    local resale, cheaper, bags = ns:PriceCompareList()
    hub.pageSub:SetText("Prix marchand comparé à l'HV (après la commission de 5 %).")
    local vl = {}
    local function vrow(c, right, right2, color)
      local adv = table.concat(c.advice or {}, " ")
      return { id = c.id, sub = (c.buy and ("Marchand " .. M(c.buy) .. " · ") or "") .. "HV " .. M(math.floor(c.ah + 0.5))
          .. (c.sell and (" · rachat " .. M(c.sell)) or "") .. (c.count and (" · " .. c.count .. " dans tes sacs") or ""),
        right = right, right2 = right2, rightColor = color, tipLines = { adv } }
    end
    vl[#vl + 1] = { header = "Dans tes sacs : où vendre", count = #bags }
    for i, c in ipairs(bags) do
      if i > 60 then break end
      if c.better then vl[#vl + 1] = vrow(c, "+" .. M(math.floor(c.better * c.count + 0.5)), "à l'HV", { 0.3, 1, 0.4 })
      else vl[#vl + 1] = vrow(c, M(c.sell * c.count), "au marchand", { 1, 0.82, 0 }) end
    end
    vl[#vl + 1] = { header = "Revente rentable : acheter au marchand, vendre à l'HV", count = #resale }
    for i, c in ipairs(resale) do if i <= 60 then vl[#vl + 1] = vrow(c, "+" .. M(math.floor(c.resale + 0.5)), "par unité", { 0.3, 1, 0.4 }) end end
    vl[#vl + 1] = { header = "Moins cher à l'HV que chez le marchand", count = #cheaper }
    for i, c in ipairs(cheaper) do if i <= 60 then vl[#vl + 1] = vrow(c, "−" .. M(math.floor(c.save + 0.5)), "par unité", { 0.3, 1, 0.4 }) end end
    showRows(vl, "Pas encore de prix à comparer : scanne l'HV (et « Prix des composants » dans Métiers), et passe chez des marchands.")
    return
  end
  local function row(x, prefix)
    local wish = ns:Wishlist()[x.id]
    local perGold = x.price and x.price > 0 and (x.gain / (x.price / 10000)) or nil
    return { id = x.id, link = x.link, sub = (prefix or "") .. (wish and "|cffffd100Liste de souhaits|r · " or "")
        .. (x.deal and string.format("|cff00ff00Bonne affaire −%.0f %%|r · ", x.deal) or "") .. ns.MoneyText(x.price)
        .. (x.avg and (" (moy. " .. ns.MoneyText(x.avg) .. ")") or "")
        .. ((x.count or 1) > 1 and (" · " .. x.count .. " en vente") or "") .. " · vs " .. (x.where or ""),
      right = string.format("+%.1f", x.gain), rightColor = { 0.12, 1, 0.2 },
      right2 = string.format("+%.0f %%", x.pct) .. (perGold and string.format(" · %.1f/po", perGold) or ""), pct = x.pct }
  end
  local list = {}
  -- Meilleur achat pour le budget (un objet par emplacement)
  if budget > 0 and #ups > 0 then
    local plan, used, gain = ns:AHBudgetPlan(budget)
    if #plan > 0 then
      list[#list + 1] = { header = string.format("Meilleur achat pour %s : +%.1f pour %s", ns.MoneyText(budget), gain, ns.MoneyText(used)), count = #plan }
      for _, x in ipairs(plan) do list[#list + 1] = row(x) end
    end
  end
  -- Toutes les offres dans le budget (prix unitaire)
  local all = {}
  for _, x in ipairs(ups) do
    if (budget == 0 or (x.price and x.price <= budget)) and (not ns.db.ahDeals or x.deal) then all[#all + 1] = x end
  end
  if byValue then
    table.sort(all, function(a, c) return a.gain / math.max(1, a.price or 1) > c.gain / math.max(1, c.price or 1) end)
  end
  list[#list + 1] = { header = budget > 0 and ("Toutes les améliorations à " .. ns.MoneyText(budget) .. " ou moins") or "Toutes les améliorations en vente", count = #all }
  for i, x in ipairs(all) do
    if i > 200 then break end
    list[#list + 1] = row(x)
  end
  showRows(list, (t and t > 0) and "Aucune amélioration en vente au dernier scan." or "Pas encore de scan. Ouvre l'hôtel des ventes puis clique sur « Scanner ».")
end

PAGE_FUNCS.wish = function()
  hub.pageTitle:SetText("Liste de souhaits")
  hub.pageSub:SetText("Clic droit sur un objet pour l'ajouter ou le retirer. Alerte quand tu le ramasses ; prix de l'HV après un scan.")
  clearToolbar()
  local list = {}
  for id in pairs(ns:Wishlist()) do
    local d = ns.DBItem(id)
    local diff, pct = ns:UpgradeGain("wfo:" .. id)
    local price = ns:AHPrice(id)
    list[#list + 1] = { id = id, sub = (d and ns:SourceText(d) or "") .. (price and (" · HV " .. ns.MoneyText(price)) or ""),
      right = diff and string.format("%+.1f", diff) or "", rightColor = diff and diff > 0 and { 0.12, 1, 0.2 } or { 1, 0.3, 0.3 },
      right2 = pct and string.format("%+.0f %%", pct) or "", pct = pct, _g = diff or -1e9 }
  end
  table.sort(list, function(a, b) return a._g > b._g end)
  showRows(list, "Ta liste est vide. Clic droit sur un objet (Améliorations, Recherche, Donjons) pour l'ajouter.")
end

PAGE_FUNCS.progress = function()
  hub.pageTitle:SetText("Progression")
  hub.pageSub:SetText("Score porté comparé au meilleur possible en jeu, prochains objectifs et historique jour après jour.")
  clearToolbar()
  local ok, str = pcall(ns.GuideText, ns, "progress")
  showText(ok and str or tostring(str))
end

PAGE_FUNCS.trainer = function()
  local now, soon, cost, petNow = ns:TrainerList(6)
  hub.pageTitle:SetText("Sorts à apprendre")
  hub.pageSub:SetText(#now > 0 and string.format("%d sort%s à apprendre pour %s (avant réduction de réputation).",
    #now, #now > 1 and "s" or "", ns.MoneyText(cost)) or (#soon > 0 and "Rien à apprendre pour l'instant. Les prochains sorts sont listés ci-dessous."
    or "Tu connais tous les sorts de ta classe disponibles chez le maître."))
  clearToolbar()
  local list = {}
  local function row(e, head)
    local name, rank = ns:SpellLabel(e.id)
    return { spellID = e.id, title = name .. (rank and (" (" .. rank .. ")") or ""), quality = 1, icon = ns:SpellIcon(e.id),
      sub = head .. "niveau " .. e.lvl .. (#e.req > 0 and " · rang précédent requis" or "") .. (e.talent and " · talent requis" or ""),
      right = ns.MoneyText(e.cost), noWish = true }
  end
  for _, e in ipairs(now) do list[#list + 1] = row(e, "|cff00ff00À apprendre|r · ") end
  for _, e in ipairs(soon) do list[#list + 1] = row(e, "|cffaaaaaaBientôt|r · ") end
  if petNow and #petNow > 0 then
    list[#list + 1] = { title = string.format("%d technique%s de familier chez le dresseur de familiers", #petNow, #petNow > 1 and "s" or ""), quality = 1,
      icon = "Interface\\Icons\\Ability_Hunter_BeastTraining", sub = "Détail dans la page Familier", noWish = true,
      onClick = function() ns:ShowHub("pet") end }
  end
  showRows(list, "Rien à apprendre chez ton maître de classe : tout est déjà appris.")
end

-- Métiers : recettes à apprendre chez le maître, rang suivant, bientôt, et ailleurs (vendeurs, quêtes, butin)
-- Qualité d'un objet (base de l'addon, sinon le jeu) : sert à colorer les noms comme dans le jeu
local function itemQuality(id)
  if not tonumber(id) then return 1 end
  local d = ns.DBItem and ns.DBItem(tonumber(id))
  if d and d.q then return d.q end
  local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local ok, _, _, q = pcall(GetInfo, tonumber(id))
  return (ok and ns.isNum(q)) and q or 1
end
-- Coûts de fabrication d'un métier : coût de revient de chaque recette, composant par composant
local function PAGE_CRAFT_COSTS(cur, btn)
  local M = ns.MoneyText
  local fold = ns.Fold or string.lower
  local open = ns:IsAHOpen()
  local scanning = ns.IsReagentScanning and ns:IsReagentScanning()
  local b = toolButton(btn, scanning and "Scan en cours…" or "Prix des composants (HV)", 150, function() ns:ScanReagentPrices() end)
  if b.SetUsable then b:SetUsable(open and not scanning) end
  local recipes = {}
  for key, r in pairs(ns:CraftDB()) do
    if r.p and fold(r.p) == fold(cur.name) then recipes[#recipes + 1] = { key = key, r = r, cost = ns:RecipeCost(key) } end
  end
  table.sort(recipes, function(a, b2)
    local ma, mb = a.cost.margin, b2.cost.margin
    if (ma ~= nil) ~= (mb ~= nil) then return ma ~= nil end
    if ma and mb and ma ~= mb then return ma > mb end
    return (a.r.n or "") < (b2.r.n or "")
  end)
  hub.pageSub:SetText(#recipes > 0
    and string.format("%s : %d recettes chiffrées. Composant : prix marchand, sinon hôtel des ventes ; fabrication par un de tes personnages si c'est moins cher.", cur.name, #recipes)
    or (cur.name .. " : ouvre la fenêtre du métier une fois pour lire les composants de tes recettes."))
  hub.costOpen = hub.costOpen or {}
  local list = {}
  local priced, unknown = 0, 0
  for _, x in ipairs(recipes) do if x.cost.missing == 0 then priced = priced + 1 else unknown = unknown + 1 end end
  if #recipes > 0 then
    list[#list + 1] = { title = "Comment lire ces chiffres", quality = 1, icon = "Interface\\Icons\\INV_Misc_Note_01", noWish = true,
      sub = string.format("%d recettes au prix complet, %d avec un composant sans prix. Clic sur une recette : détail de chaque composant.", priced, unknown),
      tipLines = { "Coût de revient : somme des composants au prix le plus bas connu (marchand, hôtel des ventes, ou fabrication par un de tes personnages qui connaît la recette du composant).",
        "Marge : prix le plus bas de l'objet à l'hôtel des ventes, moins la commission de 5 %, moins le coût de revient.",
        "Prix des marchands : notés à chaque visite. Prix de l'hôtel des ventes : scan de l'addon et « Prix des composants », gardés 7 jours (sinon Auctionator).",
        "Les composants que tu possèdes déjà sont signalés : les utiliser ne coûte rien de plus, mais ils ont une valeur de revente." } }
  end
  for _, x in ipairs(recipes) do
    local c, r = x.cost, x.r
    local isOpen = hub.costOpen[x.key]
    local sub
    if c.missing > 0 then
      sub = string.format("|cffff8000%d composant%s sans prix|r · connu : %s", c.missing, c.missing > 1 and "s" or "", M(math.floor(c.total + 0.5)))
    else
      sub = "Coût de revient " .. M(math.floor(c.unit + 0.5)) .. ((r.m or 1) > 1 and string.format(" l'unité (%g par fabrication)", r.m) or "")
        .. (c.sale and (" · HV " .. M(math.floor(c.sale + 0.5))) or " · pas vu à l'HV")
    end
    local e = { key = "craft:" .. tostring(x.key), title = (r.n or ns.CraftItemName(x.key)), quality = itemQuality(x.key), noWish = true,
      icon = type(x.key) == "number" and itemIcon(x.key) or "Interface\\Icons\\Trade_Engraving", sub = sub,
      onClick = function() hub.costOpen[x.key] = not hub.costOpen[x.key]; ns:ShowHub("profs") end }
    if type(x.key) == "number" then e.id = x.key end
    if c.margin then
      e.right = (c.margin >= 0 and "+" or "-") .. M(math.floor(math.abs(c.margin) + 0.5))
      e.rightColor = c.margin >= 0 and { 0.3, 1, 0.4 } or { 1, 0.4, 0.4 }
      e.right2 = isOpen and "marge" or "marge · détail"
    end
    list[#list + 1] = e
    if isOpen then
      for _, l in ipairs(c.lines) do
        local adv = ns:ComponentAdvice(l)
        list[#list + 1] = { key = "comp:" .. tostring(x.key) .. ":" .. l.id, id = l.id, quality = itemQuality(l.id), icon = itemIcon(l.id),
          title = "    " .. l.n .. " × " .. l.name, sub = adv, tipLines = { adv }, noWish = true,
          right = l.sub and M(math.floor(l.sub + 0.5)) or "?", right2 = l.cost.src and ns.CRAFT_SRC[l.cost.src] or "sans prix" }
      end
      if c.missing == 0 then
        local made = math.max(1, r.m or 1)
        local verdict
        if c.margin and c.margin > 0 then verdict = string.format("Rentable : environ %s de bénéfice par objet vendu à l'HV.", M(math.floor(c.margin + 0.5)))
        elseif c.margin then verdict = "Pas rentable à la revente : à fabriquer seulement pour ton usage ou celui de la guilde."
        else verdict = "Pas de prix de vente connu à l'HV pour comparer." end
        list[#list + 1] = { title = "    Total : " .. M(math.floor(c.total + 0.5)) .. (made > 1 and string.format(" pour %g objets", made) or ""), quality = 1, noWish = true,
          icon = "Interface\\Icons\\INV_Misc_Coin_01", sub = verdict, tipLines = { verdict } }
      end
    end
  end
  showRows(list, "Aucune recette lue pour ce métier : ouvre sa fenêtre une fois (ou attends la lecture automatique à la connexion).")
end

PAGE_FUNCS.profs = function()
  local profs = ns:MyProfessions()
  hub.pageTitle:SetText("Métiers")
  clearToolbar()
  if #profs == 0 then
    hub.pageSub:SetText("")
    showText("Aucun métier appris (ou le client ne donne pas encore tes métiers).")
    return
  end
  if not hub.profSel then hub.profSel = profs[1].skillLine end
  local cur
  for i, p in ipairs(profs) do
    if p.skillLine == hub.profSel then cur = p end
    toolButton(i, p.name .. " " .. p.rank .. "/" .. p.max, 90, function() hub.profSel = p.skillLine; resetScroll(); ns:ShowHub("profs") end, p.skillLine == hub.profSel)
  end
  cur = cur or profs[1]
  toolButton(#profs + 1, "Coûts de fabrication", 120, function() hub.profCost = not hub.profCost; hub.profCd = false; resetScroll(); ns:ShowHub("profs") end, hub.profCost and true or false)
  toolButton(#profs + 2, "Temps de recharge", 120, function() hub.profCd = not hub.profCd; hub.profCost = false; resetScroll(); ns:ShowHub("profs") end, hub.profCd and true or false)
  -- Filtre « D'où vient la recette » pour les recettes à trouver ailleurs
  local SRC_CHOICES = { { false, "Toutes les sources" }, { "v", "Vendeur" }, { "d", "Butin" }, { "r", "Réputation" }, { "q", "Quête" }, { "w", "Monde" } }
  local srcLabel = "toutes"
  for _, c in ipairs(SRC_CHOICES) do if c[1] and c[1] == hub.profSrc then srcLabel = c[2]:lower() end end
  if not hub.profCost and not hub.profCd then
    toolButton(#profs + 3, "Source : " .. srcLabel, 130, function(self)
      openChoiceMenu(self, SRC_CHOICES, function(v) hub.profSrc = v; resetScroll(); ns:ShowHub("profs") end)
    end, hub.profSrc and true or false)
  end
  if hub.profCost then return PAGE_CRAFT_COSTS(cur, #profs + 3) end
  if hub.profCd then
    if ns.ReadCooldowns then pcall(ns.ReadCooldowns, ns) end
    local rows = ns:AllCooldowns()
    hub.pageSub:SetText("Transmutations, étoffe lunaire, tamis à sel… : les tiens et ceux de la guilde (membres avec l'addon).")
    local list, ready = {}, 0
    for _, r in ipairs(rows) do
      local txt, ok = ns:CooldownText(r.e)
      if ok then ready = ready + 1 end
      list[#list + 1] = { title = r.label, quality = 1, noWish = true, icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
        sub = r.who .. (r.mine and " · ton personnage" or " · guilde"), right = txt }
    end
    if #list > 0 then table.insert(list, 1, { header = string.format("%d prêt%s sur %d", ready, ready > 1 and "s" or "", #list) }) end
    showRows(list, "Aucun temps de recharge connu. Fais une transmutation, de l'étoffe lunaire ou utilise ton tamis à sel une fois : l'addon le note ensuite.")
    return
  end
  local plan = ns:ProfessionPlan(cur, 25)
  local spec = plan.spec
  hub.pageSub:SetText(string.format("%s %d/%d%s · %d recettes connues sur %d. %s", cur.name, cur.rank, cur.max, spec and (" · |cffffd100" .. spec .. "|r") or "", plan.known, plan.total,
    #plan.now > 0 and string.format("À apprendre maintenant : %d pour %s.", #plan.now, ns.MoneyText(plan.costNow)) or "Rien de nouveau chez le maître pour l'instant."))
  local list = {}
  local function row(r, head)
    local gain, pct = ns:RecipeGain(r)
    local where = ns:RecipeWhere(r)
    local repText, repOk = ns:RecipeRep(r)
    local srcs = {}
    for c in r.src:gmatch(".") do srcs[#srcs + 1] = ns.PROF_SOURCE_FR[c] or c end
    local sub = head .. "compétence " .. r.skill .. (r.level and r.level > 0 and (" · niveau " .. r.level) or "")
      .. (#srcs > 0 and (" · " .. table.concat(srcs, ", ")) or "")
      .. (#where > 0 and (" · " .. table.concat(where, ", ", 1, math.min(3, #where)) .. (#where > 3 and "…" or "")) or "")
      .. (repText and (" · " .. (repOk and "" or "|cffff6060") .. repText .. (repOk and "" or "|r")) or "")
      .. (r.favor and (" · faveur " .. r.favor) or "")
      .. (r._why and (" · |cffff8040" .. r._why .. "|r") or "")
    -- Couleur du nom selon la qualité de l'objet fabriqué (comme dans le jeu)
    local q = 1
    if r.creates then
      local d = ns.DBItem and ns.DBItem(r.creates)
      if d and d.q then q = d.q
      else
        local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
        local ok, _, _, iq = pcall(GetInfo, r.creates)
        if ok and ns.isNum(iq) then q = iq end
      end
    end
    local e = { key = "rec:" .. (r.spell or 0), title = ns:RecipeName(r), quality = q, icon = r.creates and itemIcon(r.creates) or ns:SpellIcon(r.spell),
      sub = sub, noWish = true }
    if r.creates then e.id = r.creates end
    if gain then e.right, e.rightColor, e.right2, e.pct = string.format("+%.1f", gain), { 0.12, 1, 0.2 }, string.format("+%.0f %% pour toi", pct), pct
    elseif r.cost and r.cost > 0 then e.right = ns.MoneyText(r.cost) end
    return e
  end
  local function section(title, rows, head)
    if #rows == 0 then return end
    list[#list + 1] = { header = title, count = #rows }
    for i, r in ipairs(rows) do if i <= 80 then list[#list + 1] = row(r, head) end end
  end
  -- À apprendre maintenant, regroupé par maître (où et qui) ; clic sur la ligne du maître : repère sur la carte
  if #plan.now > 0 then
    local groups, order = {}, {}
    for _, r in ipairs(plan.now) do
      local t = r._teachers and r._teachers[1]
      local k = t and t.id or 0
      if not groups[k] then groups[k] = { t = t, rows = {}, sure = r._sure }; order[#order + 1] = k end
      table.insert(groups[k].rows, r)
    end
    for _, k in ipairs(order) do
      local g = groups[k]
      if g.t then
        list[#list + 1] = { header = "À apprendre chez " .. g.t.name, count = #g.rows }
        local alt = {}
        for _, r in ipairs(g.rows) do
          for i = 2, math.min(3, #(r._teachers or {})) do local o = r._teachers[i]; if not alt[o.name] then alt[o.name] = ns:TrainerPlace(o) end end
        end
        local alts = {}
        for n, pl in pairs(alt) do alts[#alts + 1] = n .. " · " .. pl end
        list[#list + 1] = { title = g.t.name .. "  |cff9d9d9d" .. (g.t.sub or "") .. "|r", quality = 1, noWish = true,
          icon = "Interface\\Icons\\INV_Misc_Map_01", titleColor = { 1, 0.82, 0 },
          sub = ns:TrainerPlace(g.t) .. (g.sure and " · |cff40ff40vu chez lui|r" or " · |cff9d9d9dd'après son rang|r") .. (#alts > 0 and (" · aussi : " .. table.concat(alts, ", ")) or ""),
          right2 = "clic : placer un repère", onClick = function() ns:TrainerWaypoint(g.t) end }
      else
        list[#list + 1] = { header = "À apprendre (maître introuvable pour ton camp)", count = #g.rows }
      end
      for i, r in ipairs(g.rows) do if i <= 80 then list[#list + 1] = row(r, "|cff00ff00À apprendre|r · ") end end
    end
  end
  section("Rang de métier suivant", plan.ranks, "")
  section("Bientôt chez le maître (25 prochains points)", plan.soon, "|cffaaaaaaBientôt|r · ")
  local elsewhere = plan.elsewhere
  if hub.profSrc then
    elsewhere = {}
    for _, r in ipairs(plan.elsewhere) do if (r.src or ""):find(hub.profSrc, 1, true) then elsewhere[#elsewhere + 1] = r end end
  end
  section(hub.profSrc and ("À trouver ailleurs · " .. (ns.PROF_SOURCE_FR[hub.profSrc] or "")) or "À trouver ailleurs (vendeurs, quêtes, butin, réputation)", elsewhere, "")
  section("Pas accessible pour toi (spécialisation ou réputation)", plan.locked, "|cff9d9d9dBloqué|r · ")
  showRows(list, "Tu connais déjà toutes les recettes accessibles à ce niveau de compétence.")
end

-- Talents : plan de points (clic +1, clic droit -1), prochain point à mettre
PAGE_FUNCS.talents = function()
  local trees = ns:TalentTrees()
  hub.pageTitle:SetText("Talents")
  clearToolbar()
  if #trees == 0 then hub.pageSub:SetText(""); showText("Arbres de talents pas encore reçus. Ouvre la fenêtre des talents du jeu une fois, puis reviens.") return end
  local builds = ns:ClassBuilds()
  if hub.talTab ~= "builds" and hub.talTab ~= "order" then hub.talTab = "trees" end
  local n = 0
  n = n + 1; toolButton(n, "Arbres", 80, function() hub.talTab = "trees"; resetScroll(); ns:ShowHub("talents") end, hub.talTab == "trees")
  if #builds > 0 then n = n + 1; toolButton(n, "Builds conseillés", 120, function() hub.talTab = "builds"; resetScroll(); ns:ShowHub("talents") end, hub.talTab == "builds" or hub.talTab == "order") end
  n = n + 1; toolButton(n, "Copier mes talents", 120, function() ns:CopyTalentsToPlan(); ns:ShowHub("talents") end)
  n = n + 1; toolButton(n, "Effacer le plan", 100, function() ns:ResetTalentPlan(); ns:ShowHub("talents") end)
  local budget, total = ns:TalentBudget(), ns:PlannedTotal(trees)
  local nxt = ns:TalentNext(trees)
  local list = {}

  -- Build conseillé dessiné dans les arbres, comparé à tes talents
  if hub.talTab == "builds" and #builds > 0 then
    clearToolbar()
    local chosenKey = hub.talBuild or ns:ChosenBuildKey()
    local cur
    for _, bd in ipairs(builds) do if bd.key == chosenKey then cur = bd end end
    cur = cur or builds[1]
    n = 0
    n = n + 1; toolButton(n, "Arbres", 80, function() hub.talTab = "trees"; resetScroll(); ns:ShowHub("talents") end, false)
    n = n + 1; toolButton(n, "Build : " .. cur.name, 220, function(self)
      local entries = {}
      for _, bd in ipairs(builds) do entries[#entries + 1] = { bd.key, bd.name .. "  " .. bd.split } end
      openChoiceMenu(self, entries, function(v) hub.talBuild = v; ns:ShowHub("talents") end)
    end, true)
    n = n + 1; toolButton(n, "Suivre ce build", 110, function() ns:ApplyBuild(cur); hub.talTab = "trees"; ns:Print("Plan de talents : " .. cur.name .. "."); ns:ShowHub("talents") end)
    n = n + 1; toolButton(n, "Ordre des points", 120, function() hub.talTab = "order"; resetScroll(); ns:ShowHub("talents") end)
    local seq = ns:BuildSequence(cur, trees)
    local want = {}
    for _, st in ipairs(seq) do if (want[st.e] or 0) < st.rank then want[st.e] = st.rank end end
    local toTake, extra = 0, 0
    for _, t in ipairs(trees) do for _, e in ipairs(t.talents) do
      local w = want[e] or 0
      if w > e.rank then toTake = toTake + (w - e.rank) elseif e.rank > w then extra = extra + (e.rank - w) end
    end end
    hub.pageSub:SetText(string.format("%s (%s) · %.0f %% déjà en place · |cff40ff40vert : %d à prendre|r · |cffff5959rouge : %d en trop|r · toi / build",
      cur.name, cur.split, ns:BuildMatch(cur, trees), toTake, extra))
    hub.scroll:Hide()
    for _, r in ipairs(hub.rows) do r:Hide() end
    hub.talGrid:Show()
    drawTalentGrid(hub.talGrid, trees, want)
    return
  end

  if hub.talTab == "order" then
    -- Build suivi : celui choisi, sinon le premier conseillé pour ta spécialisation
    local chosenKey = hub.talBuild or ns:ChosenBuildKey()
    local cur
    for _, bd in ipairs(builds) do if bd.key == chosenKey then cur = bd end end
    cur = cur or builds[1]
    hub.pageSub:SetText(string.format("%d points à placer (niv. %d). Clic : détail d'un build · « Suivre ce build » remplit ton plan.", budget, UnitLevel("player") or 0))
    list[#list + 1] = { header = "Builds pour ta classe (ta spécialisation en premier)", count = #builds }
    for _, bd in ipairs(builds) do
      local pct = ns:BuildMatch(bd, trees)
      local isCur = bd == cur
      list[#list + 1] = { key = "build:" .. bd.key, title = bd.name .. "  |cff999999" .. bd.split .. "|r", quality = 1,
        icon = trees[bd.spec] and trees[bd.spec].icon or "Interface\\Icons\\INV_Misc_Book_09",
        titleColor = isCur and { 1, 0.82, 0 } or nil,
        sub = string.format("%.0f %% déjà en place · %s", pct, ({ group = "dégâts en groupe", heal = "soins en groupe", tank = "tank", level = "montée de niveau", pvp = "JcJ" })[bd.role] or ""),
        right = isCur and "affiché" or "", pct = pct,
        tipLines = { ns.BuildText(bd.summary), "|cff999999Source : " .. bd.source .. "|r", bd.flex and ("|cff99ccffVariante :|r " .. ns.BuildText(bd.flex)) or nil },
        onClick = function() hub.talBuild = bd.key; ns:ShowHub("talents") end }
    end
    -- Détail du build affiché
    local seq, missing = ns:BuildSequence(cur, trees)
    list[#list + 1] = { header = cur.name .. " : point par point", count = #seq }
    list[#list + 1] = { title = "Suivre ce build", quality = 1, icon = "Interface\\Icons\\Ability_Hunter_BeastTraining", titleColor = { 0.3, 1, 0.4 },
      sub = "Remplit ton plan avec les " .. math.min(budget, #seq) .. " points de ton niveau (rien n'est appris : tu cliques toi-même dans le jeu).",
      onClick = function() ns:ApplyBuild(cur); hub.talTab = "trees"; ns:Print("Plan de talents : " .. cur.name .. "."); ns:ShowHub("talents") end }
    list[#list + 1] = { title = "En bref", quality = 1, icon = "Interface\\Icons\\INV_Misc_Note_01", sub = ns.BuildText(cur.summary), tip = cur.source }
    local m = {}
    for k in pairs(missing) do m[#m + 1] = k end
    if #m > 0 then
      list[#list + 1] = { title = "|cffff8000Talents introuvables dans ton arbre|r", quality = 1, icon = "Interface\\Icons\\INV_Misc_QuestionMark",
        sub = table.concat(m, ", ") .. " (le jeu a peut-être changé : le build est appliqué sans eux)." }
    end
    for i, st in ipairs(seq) do
      local lvl = i + 9
      local done = st.e.rank >= st.rank
      local note = st.rank == 1 and cur.notes and st.code and cur.notes[st.code]
      list[#list + 1] = { title = string.format("Niveau %d : %s %d/%d", lvl, st.e.name, st.rank, st.e.max), quality = 1, icon = st.e.icon,
        titleColor = done and { 0.3, 1, 0.4 } or (i <= budget and { 1, 0.82, 0 } or { 0.65, 0.65, 0.65 }),
        sub = (done and "appris" or (i <= budget and "|cffffd100à placer maintenant|r" or "plus tard")) .. " · " .. st.t.name .. (note and (" · " .. ns.BuildText(note)) or ""),
        right = done and "ok" or (i <= budget and "à faire" or ""), spellID = st.e.spell, noWish = true }
    end
    showRows(list)
    return
  end

  hub.pageSub:SetText(string.format("Plan : %d / %d points. Clic : +1 point prévu · clic droit : −1. %s", total, budget,
    nxt[1] and ("Prochain point à mettre : " .. nxt[1].e.name .. " (" .. nxt[1].tree.name .. ").") or "Ton personnage suit déjà le plan."))
  if hub.talTab == "trees" then
    hub.scroll:Hide()
    for _, r in ipairs(hub.rows) do r:Hide() end
    hub.talGrid:Show()
    drawTalentGrid(hub.talGrid, trees)
    return
  end
end

-- Familier du chasseur
PAGE_FUNCS.pet = function()
  hub.pageTitle:SetText("Familier")
  clearToolbar()
  if not ns:IsHunter() then hub.pageSub:SetText(""); showText("Réservé aux chasseurs.") return end
  local s = ns:PetStatus()
  local d = ns:PetData()
  local list = {}
  if s then
    hub.pageSub:SetText(string.format("%s · %s niveau %s", s.name or "?", s.family or "", s.level or "?"))
    list[#list + 1] = { header = "État" }
    local stateAt = #list
    local hp, hpMax = UnitHealth and UnitHealth("pet"), UnitHealthMax and UnitHealthMax("pet")
    if ns.isNum(hp) and ns.isNum(hpMax) and hpMax > 0 then
      list[#list + 1] = { title = string.format("Vie : %d / %d", hp, hpMax), quality = 1, icon = "Interface\\Icons\\Spell_Nature_Regenerate",
        pct = hp / hpMax * 100, sub = "Ton familier reprend 30 % de ton armure et 10 % de ta puissance d'attaque." }
    end
    -- Bonheur : seulement si le client le donne (Forever n'a plus de bonheur ni de régime)
    if s.happy then
      local foods = (s.foods and #s.foods > 0) and (" Régime : " .. table.concat(s.foods, ", ") .. ".") or ""
      list[#list + 1] = { title = "Bonheur : " .. (ns.PET_HAPPY[s.happy] or "?"), quality = 1,
        titleColor = s.happy == 3 and { 0.3, 1, 0.4 } or (s.happy == 2 and { 1, 0.82, 0 } or { 1, 0.4, 0.4 }),
        icon = "Interface\\Icons\\Ability_Hunter_BeastTraining", sub = "Il " .. (ns.PET_HAPPY_DMG[s.happy] or "") .. "." .. foods }
    end
    if s.loyalty then list[#list + 1] = { title = tostring(s.loyalty), quality = 1, icon = "Interface\\Icons\\Spell_Nature_Reincarnation",
      sub = (s.loyaltyRate and s.loyaltyRate > 0) and "La loyauté monte (familier content)" or ((s.loyaltyRate and s.loyaltyRate < 0) and "|cffff6060La loyauté baisse : nourris-le|r" or "Loyauté stable") } end
    if s.xpMax and s.xpMax > 0 then list[#list + 1] = { title = string.format("Expérience : %d / %d", s.xp or 0, s.xpMax), quality = 1,
      icon = "Interface\\Icons\\INV_Misc_Book_11", pct = (s.xp or 0) / s.xpMax * 100, sub = string.format("%.0f %% du niveau", (s.xp or 0) / s.xpMax * 100) } end
    if s.tpTotal then list[#list + 1] = { title = string.format("Points d'entraînement : %d libres", (s.tpTotal or 0) - (s.tpSpent or 0)), quality = 1,
      icon = "Interface\\Icons\\INV_Misc_Note_02", sub = string.format("%d au total, %d dépensés", s.tpTotal or 0, s.tpSpent or 0) } end
    if #list == stateAt then table.remove(list, stateAt) end
    if #s.spells > 0 then
      list[#list + 1] = { header = "Techniques connues", count = #s.spells }
      for _, sp in ipairs(s.spells) do list[#list + 1] = { spellID = sp.id, title = sp.name .. (sp.rank and (" (" .. sp.rank .. ")") or ""), quality = 1, icon = sp.icon or (sp.id and ns:SpellIcon(sp.id)) or "Interface\\Icons\\Ability_Hunter_Pet_Bear", noWish = true } end
    end
  else
    hub.pageSub:SetText("Aucun familier appelé : appelle-le pour voir son état.")
  end
  -- Techniques à apprendre chez le dresseur de familiers (données du maître de classe)
  local _, _, _, petNow, petCost = ns:TrainerList(0)
  if petNow and #petNow > 0 then
    local seen = ns:PetTrainerSeen()
    list[#list + 1] = { header = "À apprendre chez le dresseur de familiers" .. (seen and "" or " (ouvre-le une fois pour vérifier)"), count = #petNow }
    for _, e in ipairs(petNow) do
      local name, rank = ns:SpellLabel(e.id)
      list[#list + 1] = { spellID = e.id, title = name .. (rank and (" (" .. rank .. ")") or ""), quality = 1, icon = ns:SpellIcon(e.id),
        sub = "niveau " .. e.lvl, right = ns.MoneyText(e.cost), noWish = true }
    end
  end
  local avail, later = {}, {}
  for _, t in ipairs(d.training or {}) do
    if t.kind == "available" then avail[#avail + 1] = t elseif t.kind ~= "used" then later[#later + 1] = t end
  end
  if #avail + #later > 0 then
    list[#list + 1] = { header = "Dressage des bêtes" .. (d.trainingT and (" · lu le " .. date("%d/%m", d.trainingT)) or ""), count = #avail }
    for _, t in ipairs(avail) do list[#list + 1] = { title = t.name .. (t.rank and (" (" .. t.rank .. ")") or ""), quality = 1, titleColor = { 0.3, 1, 0.4 },
      icon = "Interface\\Icons\\Ability_Hunter_BeastTraining", sub = "À apprendre maintenant", right = t.tp .. " pts" } end
    for i, t in ipairs(later) do
      if i > 30 then break end
      list[#list + 1] = { title = t.name .. (t.rank and (" (" .. t.rank .. ")") or ""), quality = 1, titleColor = { 0.6, 0.6, 0.6 },
        icon = "Interface\\Icons\\Ability_Hunter_BeastTraining", sub = "Familier niveau " .. (t.level > 0 and t.level or "?") .. " · ou à apprendre d'une bête (Connaissance des bêtes)", right = t.tp .. " pts" }
    end
  else
    list[#list + 1] = { title = "Ouvre « Dressage des bêtes » une fois", quality = 1, icon = "Interface\\Icons\\Ability_Hunter_BeastTraining",
      sub = "L'addon y lit les techniques que ton familier peut apprendre, leur coût et leur niveau." }
  end
  if #(d.stable or {}) > 0 then
    list[#list + 1] = { header = "Écurie" .. (d.stableT and (" · vue le " .. date("%d/%m", d.stableT)) or ""), count = #d.stable }
    for _, p in ipairs(d.stable) do list[#list + 1] = { title = p.name, quality = 1, icon = p.icon, sub = (p.family or "") .. " niveau " .. (p.level or "?") .. (ns.isStr(p.loyalty) and (" · " .. p.loyalty) or "") } end
  end
  showRows(list)
end

-- Harmonisations et clés : chaque chaîne de quêtes étape par étape, dépliable (état lu sur le client : quêtes
-- terminées, quêtes du journal, objets possédés)
local ATT_ICONS = { mc = "Interface\\Icons\\Spell_Fire_Fire", bwl = "Interface\\Icons\\INV_Misc_Head_Dragon_Black",
  naxx = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01" }
local STEP_ICONS = { done = "Interface\\RaidFrame\\ReadyCheck-Ready", log = "Interface\\GossipFrame\\ActiveQuestIcon",
  todo = "Interface\\GossipFrame\\AvailableQuestIcon" }
local function attIcon(a) return ATT_ICONS[a.key] or (a.items and itemIcon(a.items[1])) or "Interface\\Icons\\INV_Misc_Key_03" end

PAGE_FUNCS.pvp = function()
  local p = ns:PvPInfo()
  hub.pageTitle:SetText("JcJ")
  local P = ns.PVP_RANK_POINTS
  local nextR = math.min(14, p.rank + 1)
  local function badge(r) return r > 0 and string.format("Interface\\PvPRankBadges\\PvPRank%02d", r) or "Interface\\Icons\\INV_BannerPVP_02" end
  local function int(n)
    if not ns.isNum(n) then return "—" end
    local t = tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1 "):reverse()
    return (t:gsub("^ ", ""))
  end
  hub.pageSub:SetText(p.rank > 0 and string.format("Rang %d%s. Les points de rang font monter le rang ; l'honneur sert à acheter.",
    p.rank, ns.isStr(p.rankName) and (" · " .. p.rankName) or "") or "Pas encore de rang. Chaque victoire honorable rapporte de l'honneur et des points de rang.")
  clearToolbar()
  local list = {}
  list[#list + 1] = { header = "Ton rang" }
  local have = p.rankPoints
  local need = P[nextR]
  local prevNeed = p.rank > 0 and P[p.rank] or 0
  local pct
  if p.rankCur and p.rankMax and p.rankMax > 0 then pct = math.min(100, p.rankCur / p.rankMax * 100)
  elseif ns.isNum(have) and p.rank < 14 then pct = math.max(0, math.min(100, (have - prevNeed) / (need - prevNeed) * 100))
  elseif ns.isNum(p.progress) then pct = p.progress * 100 end
  list[#list + 1] = { title = p.rank > 0 and ((ns.isStr(p.rankName) and p.rankName or "Rang") .. "  |cff9d9d9drang " .. p.rank .. "|r") or "Aucun rang",
    quality = 1, icon = badge(p.rank), noWish = true,
    sub = p.rank >= 14 and "Rang maximum atteint." or (p.rankCur and string.format("Points de rang : %s / %s · total %s / %s pour le rang %d",
      int(p.rankCur), int(p.rankMax), int(have), int(need), nextR) or string.format("Prochain : rang %d — %s points de rang au total%s",
      nextR, int(need), ns.isNum(have) and (" · il t'en manque " .. int(math.max(0, need - have))) or "")),
    right = ns.isNum(have) and int(have) or "", right2 = ns.isNum(have) and "points de rang" or "", pct = pct }
  if p.rank < 14 then
    list[#list + 1] = { title = "Rang " .. nextR .. " (" .. (ns:PvPRankTitle(nextR, p.horde) or "") .. ") : " .. ns.PVP_RANK_REWARDS[nextR], quality = 1, icon = badge(nextR), noWish = true,
      sub = "Le rang maximum possible augmente chaque semaine de la saison." }
  end
  if ns.isNum(p.highest) and p.highest > 0 then
    local hr = math.min(14, p.highest)
    list[#list + 1] = { title = "Meilleur rang atteint", quality = 1, icon = badge(hr), noWish = true,
      right = (ns:PvPRankTitle(hr, p.horde) or "") .. "  |cff9d9d9drang " .. hr .. "|r" }
  end

  list[#list + 1] = { header = "Monnaies" }
  if #p.currencies == 0 then
    list[#list + 1] = { title = "Honneur et marques : ouvre l'onglet Monnaies du personnage une fois", quality = 1, noWish = true,
      icon = "Interface\\Icons\\INV_Misc_Coin_01", sub = "Le jeu ne fournit la liste qu'après son premier affichage." }
  end
  for _, c in ipairs(p.currencies) do
    list[#list + 1] = { title = c.name, quality = 1, icon = c.icon or "Interface\\Icons\\INV_Misc_Coin_01", noWish = true,
      right = int(c.qty) .. ((ns.isNum(c.max) and c.max > 0) and (" / " .. int(c.max)) or ""),
      pct = (ns.isNum(c.max) and c.max > 0) and (c.qty / c.max * 100) or nil }
  end

  list[#list + 1] = { header = "Victoires honorables" }
  local function hkRow(label, hk, honor, extra)
    if not (ns.isNum(hk) or ns.isNum(honor)) then return end
    list[#list + 1] = { title = label, quality = 1, icon = "Interface\\Icons\\Ability_Warrior_Rampage", noWish = true,
      sub = (ns.isNum(honor) and honor > 0) and ("honneur gagné : " .. int(honor)) or (extra or ""), right = int(hk), right2 = "victoires" }
  end
  hkRow("À vie", p.hk)
  hkRow("Cette session", p.sessHK, p.sessHonor)
  hkRow("Hier", p.yHK, p.yHonor)
  hkRow("Cette semaine", p.wHK, p.wHonor)
  hkRow("Semaine dernière", p.lwHK, p.lwHonor)

  list[#list + 1] = { header = "Réputations des champs de bataille" }
  for _, r in ipairs(p.reps) do
    list[#list + 1] = { title = r.name, quality = 1, icon = "Interface\\Icons\\INV_BannerPVP_0" .. (p.horde and "1" or "2"), noWish = true,
      sub = (ns.FactionName and ns.FactionName(r.id)) or "", right = r.label or "inconnue" }
  end

  list[#list + 1] = { header = "Récompenses par rang", count = 14 }
  for r = 1, 14 do
    local ok = r <= p.rank
    list[#list + 1] = { title = "Rang " .. r .. " · " .. (ns:PvPRankTitle(r, p.horde) or "") .. " : " .. ns.PVP_RANK_REWARDS[r], quality = 1, icon = badge(r), noWish = true,
      titleColor = ok and { 0.3, 1, 0.4 } or nil, sub = int(P[r]) .. " points de rang au total",
      right = ok and "|cff00ff00débloqué|r" or "" }
  end

  local g = ns:GuildPvP()
  if #g > 0 then
    list[#list + 1] = { header = "Guilde (membres avec l'addon)", count = #g }
    for i, m in ipairs(g) do
      if i > 30 then break end
      list[#list + 1] = { title = (m.name:match("^[^-]+") or m.name), quality = 1, icon = badge(m.rank), noWish = true,
        sub = m.rank > 0 and ("rang " .. m.rank .. " · " .. (ns:PvPRankTitle(m.rank, p.horde) or "")) or "sans rang", right = int(m.hk), right2 = "victoires" }
    end
  end
  showRows(list, "Aucune donnée JcJ : ouvre l'onglet JcJ du personnage une fois.")
end

PAGE_FUNCS.attune = function()
  local s, acc = skin(), accent()
  hub.pageTitle:SetText("Harmonisations")
  clearToolbar()
  local kinds = { { "all", "Tout" }, { "raid", "Raids" }, { "key", "Clés de donjon" } }
  for i, k in ipairs(kinds) do
    toolButton(i, k[2], 80, function() hub.attKind = k[1]; resetScroll(); ns:ShowHub("attune") end, hub.attKind == k[1])
  end
  toolButton(#kinds + 1, "Tout déplier", 100, function() for _, a in ipairs(ns.ATTUNEMENTS) do hub.attOpen[a.key] = true end; ns:ShowHub("attune") end)
  toolButton(#kinds + 2, "Tout replier", 100, function() for _, a in ipairs(ns.ATTUNEMENTS) do hub.attOpen[a.key] = false end; ns:ShowHub("attune") end)
  local rec = ns:UpdateMyRecord()
  local list = {}
  local doneCount, shown = 0, 0
  for _, a in ipairs(ns.ATTUNEMENTS) do
    if hub.attKind == "all" or a.kind == hub.attKind then
      shown = shown + 1
      local p = ns:AttuneProgress(a)
      local manual = rec.attManual and rec.attManual[a.key]
      local done = ns.AttOf(rec, a.key)
      if done then doneCount = doneCount + 1 end
      local doneSteps = 0
      for _, x in ipairs(p.steps) do if x.state == "done" then doneSteps = doneSteps + 1 end end
      -- Déplié par défaut : les chaînes commencées et pas finies
      local open = hub.attOpen[a.key]
      if open == nil then open = not done and doneSteps > 0 end
      local nx = p.next and p.steps[p.next]
      local sub
      if done then sub = "|cff00ff00Terminé|r" .. (manual ~= nil and " (coché à la main)" or "")
      elseif p.total == 0 then sub = "Clé ramassée en jeu (pas de chaîne de quêtes)" .. (manual == false and " · décoché à la main" or "")
      elseif doneSteps == 0 then sub = "Pas commencé · 1re étape : " .. nx.step.t .. " (" .. nx.step.z .. ")"
      else
        sub = string.format("%d / %d étapes · suivante : %s (%s)%s", doneSteps, p.total, nx.step.t, nx.step.z,
          nx.state == "log" and " · |cffffd100dans ton journal|r" or "")
      end
      list[#list + 1] = { key = "att:" .. a.key, title = a.name, quality = 1, icon = attIcon(a), sub = sub,
        titleColor = done and { 0.3, 1, 0.4 } or nil,
        right = done and "|cff00ff00Fait|r" or (p.total > 0 and (doneSteps .. " / " .. p.total) or "—"),
        right2 = p.total > 0 and (open and "replier" or "détail") or "",
        pct = done and 100 or (p.total > 0 and doneSteps / p.total * 100 or nil),
        onClick = p.total > 0 and function() hub.attOpen[a.key] = not open; ns:ShowHub("attune") end or nil,
        onRightClick = function() ns:ToggleAttManual(a.key); ns:ShowHub("attune") end,
        tipLines = { "Clic : " .. (open and "replier" or "voir") .. " la chaîne · clic droit : corriger ton statut à la main",
          "(la détection lit tes quêtes terminées et tes objets)" } }
      if open then
        for i, x in ipairs(p.steps) do
          local st = x.step
          local isNext = i == p.next
          local state = x.state == "done" and "terminée" or (x.state == "log" and "|cffffd100dans ton journal|r" or (isNext and "à prendre" or "à faire"))
          list[#list + 1] = { key = "att:" .. a.key .. ":" .. i, title = i .. ". " .. st.t, quality = 1, icon = STEP_ICONS[x.state],
            titleColor = x.state == "done" and s.muted or (isNext and acc or s.text),
            sub = st.z .. " · " .. state .. (st.par and " · dans n'importe quel ordre" or ""),
            tip = "Quête n° " .. table.concat(st.q, " ou ") .. (st.alt and (" — " .. st.alt) or "") }
        end
      end
    end
  end
  hub.pageSub:SetText(string.format("%d sur %d terminées. Clic : étapes · clic droit : corriger le statut.", doneCount, shown))
  showRows(list, "Aucune harmonisation dans ce filtre. Choisis « Tout ».")
end

PAGE_FUNCS.chars = function()
  hub.pageTitle:SetText("Mes personnages")
  hub.pageSub:SetText("Tous tes personnages qui ont lancé l'addon (mis à jour à chaque connexion).")
  clearToolbar()
  local list = {}
  for key, c in pairs(ns.db.chars or {}) do
    local col = RAID_CLASS_COLORS and RAID_CLASS_COLORS[c.class]
    list[#list + 1] = { title = ns.ShortName(key), quality = 1, icon = "Interface\\Icons\\INV_Misc_Head_Human_01",
      sub = string.format("Niveau %s · %s · dernière connexion %s", c.level or "?", c.spec or "?", c.t and date("%d/%m", c.t) or "?"),
      right = string.format("%.0f %%", c.pct or 0), right2 = string.format("iLvl %.1f", c.ilvl or 0), pct = c.pct,
      rightColor = col and { col.r, col.g, col.b } or nil, _k = c.ilvl or 0 }
  end
  table.sort(list, function(a, b) return a._k > b._k end)
  showRows(list)
end

PAGE_FUNCS.settings = function()
  hub.pageTitle:SetText("Réglages")
  hub.pageSub:SetText("Clic sur une ligne pour activer ou couper. La recherche en haut filtre les réglages.")
  clearToolbar()
  for i, key in ipairs(SKIN_ORDER) do
    toolButton(i, SKINS[key].label, 90, function() ns.db.skin = key; ns:RebuildHub() end, (ns.db.skin or "polar") == key)
  end
  toolButton(#SKIN_ORDER + 1, "Couleur de classe", 120, function()
    -- (« x and nil or y » renvoie toujours y : le bouton ne se désactivait jamais)
    if ns.db.accent == "class" then ns.db.accent = nil else ns.db.accent = "class" end
    ns:RebuildHub()
  end, ns.db.accent == "class")
  local q = ns.Fold(hub.query)
  local usageRows = {}
  if q == "" then
    for _, m in ipairs(ns.USAGE_MODES or {}) do
      usageRows[#usageRows + 1] = { key = "usage:" .. m.key, title = m.label, quality = 1, icon = "Interface\\Icons\\INV_Misc_Gear_01",
        sub = m.desc, toggle = ns:UsageMode() == m.key,
        onClick = function() ns:SetUsageMode(m.key, ns.NavPageKeys()); ns:ShowHub("settings") end }
    end
  end

  local labels, descs, used = {}, {}, {}
  for _, def in ipairs(ns.OPTION_LABELS or {}) do labels[def[1]] = def[2]; descs[def[1]] = def[3] end
  local list = {}
  if #usageRows > 0 then
    list[#list + 1] = { header = "Utilisation de l'addon" }
    for _, r in ipairs(usageRows) do list[#list + 1] = r end
  end
  local function section(title, keys)
    local rows = {}
    for _, k in ipairs(keys) do
      local label = labels[k]
      if label then
        used[k] = true
        if q == "" or ns.Fold(label):find(q, 1, true) then
          rows[#rows + 1] = { key = "opt:" .. k, title = label, quality = 1, icon = OPTION_ICONS[k] or "Interface\\Icons\\INV_Misc_Gear_01",
            sub = descs[k], toggle = ns.opts[k] and true or false,
            onClick = function() ns.opts[k] = not ns.opts[k]; if ns.OptionsChanged then ns.OptionsChanged() end; ns:ShowHub("settings") end }
        end
      end
    end
    if #rows > 0 then
      list[#list + 1] = { header = title }
      for _, r in ipairs(rows) do list[#list + 1] = r end
    end
  end
  if guildOnly() then
    -- Guilde seulement : uniquement ce qui sert à la guilde
    section("Guilde", { "autoRecipes", "cdAlert", "minimap" })
    return showRows(list)
  end
  local gearOnly = ns:UsageMode() == "gear"
  for _, sec in ipairs(OPTION_SECTIONS) do
    local keys = {}
    for _, k in ipairs(sec[2]) do
      -- Équipement seulement : pas d'options de partage avec la guilde
      if not (gearOnly and (k == "autoRecipes" or k == "rareShare")) then keys[#keys + 1] = k end
      used[k] = true
    end
    section(sec[1], keys)
  end
  -- Options ajoutées plus tard dans Options.lua sans section : « Autres »
  local rest = {}
  for _, def in ipairs(ns.OPTION_LABELS or {}) do if not used[def[1]] then rest[#rest + 1] = def[1] end end
  section("Autres", rest)
  -- Pages du menu : chacun garde seulement celles qui lui servent
  local pageRows = {}
  for _, n in ipairs(NAV) do
    local key = n[1]
    if key and key ~= "home" and key ~= "settings" and not (gearOnly and key == "guild") and (q == "" or ns.Fold(n[2]):find(q, 1, true)) then
      local hiddenNow = ns.db.hiddenPages and ns.db.hiddenPages[key]
      pageRows[#pageRows + 1] = { key = "page:" .. key, title = n[2], quality = 1, icon = n[3], toggle = not hiddenNow,
        sub = "Afficher cette page dans le menu",
        onClick = function()
          ns.db.hiddenPages = ns.db.hiddenPages or {}
          ns.db.hiddenPages[key] = not ns.db.hiddenPages[key] or nil
          ns:RebuildHub(); ns:ShowHub("settings")
        end }
    end
  end
  if #pageRows > 0 then
    list[#list + 1] = { header = "Pages du menu" }
    for _, r in ipairs(pageRows) do list[#list + 1] = r end
  end
  local helpRows = {}
  local help = {
    { "Bouton de la minimap", "Clic : cette fenêtre · Maj + clic : améliorations dans le chat · Ctrl + clic : guide · clic droit : options" },
    { "Dans les listes", "Clic droit : liste de souhaits · Maj + clic : lien dans le chat · Ctrl + clic : essayer sur ton perso · Alt + clic : liens Wowhead et JudgeHype · survol : infobulle de l'objet" },
    { "Fiche du personnage", "Alt + clic droit sur un emplacement : verrouiller / libérer" },
    { "Commandes", "/wfo aide : toutes les commandes" },
    { "Sources des données", "Objets, ensembles, enchantements : fichiers du jeu WoW Forever (via WoWSims Forever) · poids : " .. (ns.WEIGHTS_SOURCE or "") },
  }
  for _, h in ipairs(help) do
    if q == "" or ns.Fold(h[1] .. " " .. h[2]):find(q, 1, true) then
      helpRows[#helpRows + 1] = { title = h[1], quality = 1, icon = "Interface\\Icons\\INV_Misc_QuestionMark", sub = h[2], tip = h[2] }
    end
  end
  if #helpRows > 0 then
    list[#list + 1] = { header = "Aide" }
    for _, r in ipairs(helpRows) do list[#list + 1] = r end
  end
  showRows(list, "Aucun réglage ne correspond.")
end

---------------------------------------------------------------------------
-- Recherche : tous les objets du jeu, d'où ils viennent et ce qu'ils te rapportent
---------------------------------------------------------------------------
PAGE_FUNCS.lookup = function()
  hub.pageTitle:SetText("Recherche")
  hub.pageSub:SetText("Tous les objets équipables : où les obtenir et ce qu'ils te rapportent.")
  clearToolbar()
  hub.lookMine = hub.lookMine == nil and true or hub.lookMine
  toolButton(1, "Seulement pour moi", 140, function() hub.lookMine = not hub.lookMine; resetScroll(); ns:ShowHub("lookup") end, hub.lookMine)
  local q = ns.Fold(hub.query)
  if #q < 3 then showRows({}, "Tape au moins 3 lettres dans la recherche en haut (ex. « dague »).") return end
  local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  -- Nom français : seulement s'il est déjà en cache (sinon GetItemInfo interroge le serveur pour chacun des
  -- milliers d'objets de la base, à chaque lettre tapée)
  local isCached = C_Item and C_Item.IsItemDataCachedByID
  local ids = {}
  for id, en in pairs(ns.ITEMS_NAME or {}) do
    local hit = ns.Fold(en):find(q, 1, true)
    if not hit and GetInfo and (not isCached or isCached(id)) then
      local ok, fr = pcall(GetInfo, id)
      hit = ok and ns.isStr(fr) and ns.Fold(fr):find(q, 1, true)
    end
    if hit then
      local d = ns.DBItem(id)
      if d and (not hub.lookMine or ns:CanWear(d)) then ids[#ids + 1] = { id = id, d = d } end
    end
  end
  -- Tous les résultats sont classés avant d'en garder 120 (avant : les 120 premiers trouvés, dans le désordre)
  local list = {}
  for _, x in ipairs(ids) do
    local id, d = x.id, x.d
    local diff, pct = ns:UpgradeGain("wfo:" .. id)
    local slots = ns.LOC_SLOTS[d.loc]
    local where = WEAPON_LOC_NAMES[d.loc] or (slots and ns.SLOT_NAMES[slots[1]])
    list[#list + 1] = { id = id,
      sub = (where and (where .. " · ") or "") .. "niv. " .. (d.req or 1) .. " · " .. ns:SourceText(d) .. (ns:IsOpen(d) and "" or " · |cffff8000bientôt|r"),
      right = diff and string.format("%+.1f", diff) or "", rightColor = diff and (diff > 0 and { 0.12, 1, 0.2 } or { 1, 0.35, 0.35 }) or nil,
      right2 = pct and string.format("%+.0f %%", pct) or (ns:CanWear(d) and "" or "pas pour toi"), pct = pct, _g = diff or -1e9 }
  end
  table.sort(list, function(a, b) if a._g ~= b._g then return a._g > b._g end return a.id < b.id end)
  for i = #list, 121, -1 do list[i] = nil end
  showRows(list, "Aucun objet ne correspond à « " .. (hub.query or "") .. " ».")
end

---------------------------------------------------------------------------
-- Guilde
---------------------------------------------------------------------------
-- Onglets de la guilde : l'essentiel d'abord ; « Raids » regroupe sorties et disponibilités, l'export est dans la vue d'ensemble
local GTABS = { { "overview", "Vue d'ensemble" }, { "members", "Membres" }, { "gear", "Équipement" }, { "crafts", "Artisans" },
  { "att", "Accès" }, { "events", "Raids" }, { "tasks", "Effort de guilde" }, { "bank", "Banque" }, { "me", "Ma fiche" } }
local STATUS = { Y = "|cff00ff00Présent|r", M = "|cffffd100Peut-être|r", N = "|cffff4040Absent|r" }
local NEXT_STATUS = { Y = "M", M = "N", N = "Y" }

local function classColor(class)
  local c = (C_ClassColor and C_ClassColor.GetClassColor and class and C_ClassColor.GetClassColor(class)) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class or ""])
  return c and { c.r, c.g, c.b } or { 1, 1, 1 }
end
local function classIcon(class)
  if not class or class == "" then return "Interface\\Icons\\INV_Misc_QuestionMark" end
  return "Interface\\Icons\\ClassIcon_" .. class:sub(1, 1) .. class:sub(2):lower()
end
local function className(class)
  return (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class or ""]) or class or "?"
end

-- Grille des disponibilités (7 jours × 3 créneaux) : nombre de joueurs et rôles ; clic = ta disponibilité
local function buildGrid()
  local g = CreateFrame("Frame", nil, hub.body)
  g:SetPoint("TOPLEFT", 0, LIST_TOP); g:SetPoint("RIGHT", hub.body, "RIGHT", 0, 0); g:SetHeight(168)
  g.cells, g.heads = {}, {}
  local colW = (BODY_W - 90) / 7
  for dIdx, day in ipairs(ns.DAYS) do
    local h = text(g, "GameFontNormal"); h:SetPoint("TOPLEFT", 90 + (dIdx - 1) * colW, 0); h:SetWidth(colW); h:SetJustifyH("CENTER"); h:SetText(day)
  end
  for sIdx, slot in ipairs(ns.SLOTS) do
    local l = text(g, "GameFontHighlightSmall"); l:SetPoint("TOPLEFT", 0, -22 - (sIdx - 1) * 48)
    l:SetText(slot .. "\n|cff999999" .. ns.SLOT_HOURS[sIdx] .. "|r")
    for dIdx = 1, 7 do
      local i = (dIdx - 1) * 3 + sIdx
      local c = flatButton(g, "", colW - 4, 44, function() ns:ToggleAvail(i) end)
      c:SetPoint("TOPLEFT", 90 + (dIdx - 1) * colW + 2, -18 - (sIdx - 1) * 48)
      c.sub = text(c, "GameFontHighlightSmall"); c.sub:SetPoint("BOTTOM", 0, 4)
      c.text:ClearAllPoints(); c.text:SetPoint("TOP", 0, -5)
      c:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(ns.DAYS[dIdx] .. " · " .. slot .. " (" .. ns.SLOT_HOURS[sIdx] .. ")")
        GameTooltip:AddLine(self.names or "Personne", 1, 1, 1, true)
        GameTooltip:AddLine("Clic : ajouter / retirer ta disponibilité", 0.5, 0.5, 0.5)
        GameTooltip:Show()
      end)
      c:SetScript("OnLeave", function() GameTooltip:Hide() end)
      g.cells[i] = c
    end
  end
  return g
end

local function showGrid()
  if not hub.grid then hub.grid = buildGrid() end
  local res = ns:GuildAvailability()
  local rec = ns:MyChars()[ns.GuildFullName(UnitName("player"))]
  local mine = rec and rec.avail or ""
  local max = 1
  for i = 1, 21 do max = math.max(max, res[i].n) end
  local a = accent()
  for i = 1, 21 do
    local r, c = res[i], hub.grid.cells[i]
    local k = r.n / max
    paint(c, { 0.1 + 0.05 * k, 0.12 + 0.45 * k, 0.12 + 0.15 * k, 1 }, mine:sub(i, i) == "1" and a or skin().border)
    c.text:SetText(r.n > 0 and tostring(r.n) or "–")
    c.sub:SetText(r.n > 0 and string.format("|cff6fa8ff%dT|r |cff66ff66%dH|r |cffff7766%dD|r", r.T, r.H, r.D) or "")
    c.names = #r.names > 0 and table.concat(r.names, ", ") or nil
  end
  hub.grid:Show()
end

local function editPopup(key, label, onAccept)
  StaticPopupDialogs[key] = {
    text = label, button1 = ACCEPT or "OK", button2 = CANCEL or "Annuler", hasEditBox = true, editBoxWidth = 260,
    OnAccept = function(self) local eb = self.editBox or self.EditBox; onAccept(eb and eb:GetText() or "") end,
    EditBoxOnEnterPressed = function(self) local p = self:GetParent(); onAccept(self:GetText()); p:Hide() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
  }
  StaticPopup_Show(key)
end

local GUILD_TABS = {}

-- Filtres, tri et vue d'ensemble des membres (toute la liste de guilde du jeu, addon ou pas)
local LEVEL_BANDS = { { 60, 999, "Niveau 60" }, { 50, 59, "Niveaux 50 à 59" }, { 40, 49, "Niveaux 40 à 49" },
  { 20, 39, "Niveaux 20 à 39" }, { 1, 19, "Niveaux 1 à 19" } }
local CLASS_ORDER = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local SORTS = { { "ilvl", "iLvl" }, { "level", "niveau" }, { "rank", "rang" }, { "name", "nom" } }
local RACE_NAMES = { Human = "Humain", Dwarf = "Nain", NightElf = "Elfe de la nuit", Gnome = "Gnome", Orc = "Orc",
  Scourge = "Mort-vivant", Tauren = "Tauren", Troll = "Troll" }
local function bandOf(level)
  level = level or 0
  for i, b in ipairs(LEVEL_BANDS) do if level >= b[1] and level <= b[2] then return i end end
  return #LEVEL_BANDS
end
local function filterLabel(f)
  if f.class then return className(f.class) end
  if f.band then return LEVEL_BANDS[f.band][3] end
  if f.rank then return f.rankName or ("rang " .. f.rank) end
  return ""
end
local function passFilter(class, level, rankIndex)
  local f = hub.gFilter
  if not f then return true end
  if f.class and class ~= f.class then return false end
  if f.band and bandOf(level) ~= f.band then return false end
  if f.rank and rankIndex ~= f.rank then return false end
  return true
end
local function memberSort(a, b)
  local k = hub.gSort
  if k == "name" then return a._name < b._name end
  if k == "rank" then if a._rank ~= b._rank then return a._rank < b._rank end return a._name < b._name end
  if k == "level" then if a._lvl ~= b._lvl then return a._lvl > b._lvl end return a._name < b._name end
  if a._ilvl ~= b._ilvl then return a._ilvl > b._ilvl end
  if a._lvl ~= b._lvl then return a._lvl > b._lvl end
  return a._name < b._name
end
-- 3074 → « 3 074 »
local function fmtInt(n)
  local s = tostring(math.floor(n or 0)):reverse():gsub("(%d%d%d)", "%1 "):reverse()
  return (s:gsub("^ ", ""))
end
local function showMembers(filter)
  hub.gFilter, hub.gMember, hub.gtab = filter, false, "members"
  resetScroll()
  ns:ShowHub("guild")
end

GUILD_TABS.overview = function()
  local roster = ns:GuildRoster()
  local members = ns:GuildMembers()
  local maxLvl = (GetMaxPlayerLevel and GetMaxPlayerLevel()) or 60
  local total, online, addon, atMax = 0, 0, 0, 0
  local byClass, byBand, byRank, rankNames, onlineList = {}, {}, {}, {}, {}
  for name, r in pairs(roster) do
    total = total + 1
    if r.online then online = online + 1; onlineList[#onlineList + 1] = { name = name, r = r } end
    if members[name] then addon = addon + 1 end
    if (r.level or 0) >= maxLvl then atMax = atMax + 1 end
    if hub.gAllLevels or (r.level or 0) >= maxLvl then byClass[r.class or "?"] = (byClass[r.class or "?"] or 0) + 1 end
    local b = bandOf(r.level)
    byBand[b] = (byBand[b] or 0) + 1
    local ri = r.rankIndex or 0
    byRank[ri] = (byRank[ri] or 0) + 1
    rankNames[ri] = rankNames[ri] or r.rank
  end
  hub.pageSub:SetText("La guilde en un coup d'œil. Clic sur une ligne pour voir les membres concernés.")
  local list = {}
  if total == 0 then return list, "La liste de la guilde n'est pas encore chargée : ouvre une fois la fenêtre de guilde du jeu (touche J)." end
  showTiles({
    { tostring(total), "Membres", "Interface\\Icons\\INV_Shirt_GuildTabard_01" },
    { tostring(online), "En ligne", "Interface\\Icons\\Spell_Holy_PrayerOfSpirit", total > 0 and online / total * 100 or 0, { 0.35, 1, 0.45 } },
    { tostring(atMax), "Au niveau " .. maxLvl, "Interface\\Icons\\Achievement_Level_60", total > 0 and atMax / total * 100 or 0 },
    { tostring(addon), "Avec l'addon", "Interface\\Icons\\INV_Misc_Book_09", total > 0 and addon / total * 100 or 0 },
  })
  placeList(LIST_TOP - 88)
  -- Prochaine sortie
  local d = ns:GuildDB()
  local now, nextEv = time(), nil
  for _, e in pairs(d.events or {}) do
    if not e.cancel and (e.date or 0) > now - 3 * 3600 and (not nextEv or e.date < nextEv.date) then nextEv = e end
  end
  list[#list + 1] = { header = "Prochaine sortie" }
  if nextEv then
    local yes = 0
    for _, s2 in pairs(nextEv.signups or {}) do if type(s2) == "table" and s2.st == "Y" then yes = yes + 1 end end
    local mine = nextEv.signups and nextEv.signups[ns.GuildFullName(UnitName("player"))]
    local day = ns.DAYS[(date("*t", nextEv.date).wday + 5) % 7 + 1]
    list[#list + 1] = { title = nextEv.raid .. " · " .. day .. " " .. date("%d/%m à %H:%M", nextEv.date), quality = 4, icon = "Interface\\Icons\\INV_Misc_Head_Dragon_01",
      sub = string.format("%d présent%s%s", yes, yes > 1 and "s" or "", (nextEv.note and nextEv.note ~= "") and (" · " .. nextEv.note) or ""),
      right = mine and STATUS[mine.st] or "|cffffd100Pas inscrit|r", right2 = "clic : ouvrir les raids",
      onClick = function() hub.gtab = "events"; resetScroll(); ns:ShowHub("guild") end }
  else
    list[#list + 1] = { title = "Aucune sortie prévue", quality = 1, icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
      sub = ns:IsOfficer() and "Crée la prochaine dans l'onglet Raids." or "Les officiers la créent dans l'onglet Raids ; indique tes disponibilités en attendant.",
      onClick = function() hub.gtab = "events"; resetScroll(); ns:ShowHub("guild") end }
  end
  -- En ligne maintenant
  table.sort(onlineList, function(a, b) if (a.r.level or 0) ~= (b.r.level or 0) then return (a.r.level or 0) > (b.r.level or 0) end return a.name < b.name end)
  list[#list + 1] = { header = "En ligne maintenant", count = #onlineList }
  for i, x in ipairs(onlineList) do
    if i > 12 then
      list[#list + 1] = { title = string.format("… et %d autres", #onlineList - 12), quality = 1, icon = "Interface\\Icons\\Spell_Holy_PrayerOfSpirit",
        onClick = function() showMembers(false) end }
      break
    end
    local m = members[x.name]
    list[#list + 1] = { title = ns.ShortName(x.name), titleColor = classColor(x.r.class), icon = classIcon(x.r.class), quality = 1,
      sub = "Niv " .. (x.r.level or "?") .. " · " .. ((m and m.spec) or className(x.r.class)) .. ((x.r.zone and x.r.zone ~= "") and (" · " .. x.r.zone) or ""),
      right = (m and m.ilvl) and string.format("iLvl %.1f", m.ilvl) or "", right2 = x.r.rank or "",
      onClick = function() openSheet(x.name) end, tip = "Clic : sa fiche" }
  end
  -- Composition
  local classTotal = 0
  for _, n in pairs(byClass) do classTotal = classTotal + n end
  list[#list + 1] = { header = hub.gAllLevels and "Composition · tous niveaux" or ("Composition · niveau " .. maxLvl), count = classTotal }
  local order, known = {}, {}
  for _, c in ipairs(CLASS_ORDER) do known[c] = true; if byClass[c] then order[#order + 1] = c end end
  for c in pairs(byClass) do if not known[c] then order[#order + 1] = c end end
  for _, c in ipairs(order) do
    local n = byClass[c]
    local share = n / math.max(1, classTotal) * 100
    list[#list + 1] = { key = "ov:class:" .. c, title = className(c), titleColor = classColor(c), icon = classIcon(c), quality = 1,
      sub = n .. " personnage" .. (n > 1 and "s" or ""), right = tostring(n), right2 = string.format("%.0f %%", share),
      pct = share, barColor = classColor(c),
      onClick = function() showMembers({ class = c }) end, tip = "Clic : voir ces membres" }
  end
  -- Niveaux
  list[#list + 1] = { header = "Niveaux", count = total }
  for i, b in ipairs(LEVEL_BANDS) do
    local n = byBand[i] or 0
    if n > 0 then
      list[#list + 1] = { key = "ov:band:" .. i, title = b[3], quality = 1, icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
        right = tostring(n), right2 = string.format("%.0f %%", n / total * 100), pct = n / total * 100,
        onClick = function() showMembers({ band = i }) end, tip = "Clic : voir ces membres" }
    end
  end
  -- Rangs
  local ranks = {}
  for ri in pairs(byRank) do ranks[#ranks + 1] = ri end
  table.sort(ranks)
  list[#list + 1] = { header = "Rangs", count = #ranks }
  for _, ri in ipairs(ranks) do
    local n = byRank[ri]
    list[#list + 1] = { key = "ov:rank:" .. ri, title = rankNames[ri] or ("Rang " .. ri), quality = 1, icon = "Interface\\Icons\\INV_Shirt_GuildTabard_01",
      sub = ri == 0 and "Maître de guilde" or ("Rang n° " .. ri), right = tostring(n), right2 = string.format("%.0f %%", n / total * 100),
      pct = n / total * 100, onClick = function() showMembers({ rank = ri, rankName = rankNames[ri] }) end, tip = "Clic : voir ces membres" }
  end
  return list
end

-- Fiche d'un membre, façon armurerie : équipement et enchantements, métiers, JcJ, harmonisations, autres personnages
local SHEET_SLOTS = { 1, 2, 3, 15, 5, 4, 19, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }
local PROF_ICONS = { ["Minage"] = "Interface\\Icons\\Trade_Mining", ["Forge"] = "Interface\\Icons\\Trade_BlackSmithing",
  ["Couture"] = "Interface\\Icons\\Trade_Tailoring", ["Alchimie"] = "Interface\\Icons\\Trade_Alchemy",
  ["Ingénierie"] = "Interface\\Icons\\Trade_Engineering", ["Enchantement"] = "Interface\\Icons\\Trade_Engraving",
  ["Travail du cuir"] = "Interface\\Icons\\INV_Misc_ArmorKit_17", ["Herboristerie"] = "Interface\\Icons\\Spell_Nature_NatureTouchGrow",
  ["Dépeçage"] = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01", ["Cuisine"] = "Interface\\Icons\\INV_Misc_Food_15",
  ["Secourisme"] = "Interface\\Icons\\Spell_Holy_SealOfSacrifice", ["Pêche"] = "Interface\\Icons\\Trade_Fishing" }
-- Accès fait : fiche reçue (att) ou fiche d'un de tes personnages (détection + correction à la main)
local function attDone(m, key)
  if m.att then return m.att[key] and true or false end
  return ns.AttOf(m, key)
end
local function openSheet(name) hub.gMember = name; resetScroll(); ns:ShowHub("guild") end

local function memberSheet(name)
  local roster = ns:GuildRoster()
  local r = roster[name] or {}
  local m = ns:MyChars()[name] or ns:GuildMembers()[name]
  local class = (m and m.class) or r.class
  local level = (m and m.level) or r.level
  local who = {}
  if level then who[#who + 1] = "Niveau " .. level end
  if m and m.race and m.race ~= "" then who[#who + 1] = RACE_NAMES[m.race] or m.race end
  who[#who + 1] = className(class)
  if m and m.spec and m.spec ~= "" then who[#who + 1] = m.spec end
  if r.rank then who[#who + 1] = r.rank end
  hub.pageSub:SetText("Fiche de " .. ns.ShortName(name) .. " : équipement, métiers, JcJ et harmonisations (partagés par l'addon).")
  local list = {}
  list[#list + 1] = { key = "sheet:" .. name, title = ns.ShortName(name), titleColor = classColor(class), icon = classIcon(class), quality = 1,
    sub = table.concat(who, " · "), right = (m and m.ilvl) and string.format("iLvl %.1f", m.ilvl) or "",
    right2 = r.online and ("|cff00ff00en ligne|r" .. ((r.zone and r.zone ~= "") and (" · " .. r.zone) or "")) or "", pct = m and m.pct }
  if not m then
    list[#list + 1] = { header = "Fiche" }
    list[#list + 1] = { title = "N'a pas encore l'addon", quality = 1, icon = "Interface\\Icons\\INV_Misc_QuestionMark",
      sub = "Seules les infos de la liste de guilde sont connues : rang, niveau, classe et zone." }
    return list
  end
  -- Équipement
  local gear = ns.ParseGear(m.gear)
  local count = 0
  for _ in pairs(gear or {}) do count = count + 1 end
  list[#list + 1] = { header = "Équipement", count = gear and count or nil }
  if not gear then
    list[#list + 1] = { title = "Pas encore partagé", quality = 1, icon = "Interface\\Icons\\INV_Misc_QuestionMark",
      sub = "Ce membre doit mettre l'addon à jour pour partager son équipement." }
  else
    for _, slot in ipairs(SHEET_SLOTS) do
      local g = gear[slot]
      if g then
        local ench
        if g.ench > 0 then
          local e = ns.EnchantByEffect and ns.EnchantByEffect(g.ench)
          ench = "|cff00ff00" .. (e and ns:EnchantName(e) or ("enchantement n° " .. g.ench)) .. "|r"
        elseif ns.SLOT_NAMES[slot] then
          local ok, can = pcall(ns.IsEnchantable, ns, slot, "item:" .. g.id)
          if ok and can then
            local okw, w = pcall(ns.EnchantSlotWord, ns, slot, "item:" .. g.id)
            ench = "|cffff4040sans " .. ((okw and w) or "enchantement") .. "|r"
          end
        end
        local okl, il = pcall(ns.GetItemLevel, "item:" .. g.id)
        list[#list + 1] = { id = g.id, hyper = "item:" .. g.id .. ":" .. g.ench, sub = slotLabel(slot) .. (ench and (" · " .. ench) or ""),
          right = (okl and il) and ("iLvl " .. il) or "" }
      end
    end
  end
  -- Métiers
  if m.profs and #m.profs > 0 then
    list[#list + 1] = { header = "Métiers", count = #m.profs }
    for _, p in ipairs(m.profs) do
      local n = 0
      local codes = m.recipes and m.recipes[p.n]
      if ns.isStr(codes) then for _ in codes:gmatch("[^,]+") do n = n + 1 end end
      list[#list + 1] = { title = p.n .. (ns.isStr(p.s) and ("  |cffffd100" .. p.s .. "|r") or ""), quality = 1, icon = PROF_ICONS[p.n] or "Interface\\Icons\\INV_Misc_Note_01",
        sub = n > 0 and (n .. (n > 1 and " recettes partagées" or " recette partagée")) or "",
        right = tostring(p.r or 0) .. ((p.m and p.m > 0) and (" / " .. p.m) or ""),
        pct = (p.m and p.m > 0) and ((p.r or 0) / p.m * 100) or nil }
    end
  end
  -- JcJ
  local hk, rank = (m.pvp or ""):match("^(%d+)%.(%d+)$")
  if hk then
    list[#list + 1] = { header = "JcJ" }
    list[#list + 1] = { title = "Victoires honorables", quality = 1, icon = "Interface\\Icons\\INV_BannerPVP_02", right = fmtInt(tonumber(hk)) }
    local rk, rname, rnum = tonumber(rank), nil, nil
    if rk > 0 then
      rnum = math.min(14, rk)
      rname = ns:PvPRankTitle(rnum, (UnitFactionGroup and UnitFactionGroup("player")) == "Horde")
    end
    list[#list + 1] = { title = "Rang", quality = 1,
      icon = rnum and rnum > 0 and string.format("Interface\\PvPRankBadges\\PvPRank%02d", rnum) or "Interface\\Icons\\INV_BannerPVP_02",
      right = rk > 0 and (rname or "?") or "aucun", right2 = (rnum and rnum > 0) and ("rang " .. rnum) or "" }
  end
  -- Harmonisations
  list[#list + 1] = { header = "Harmonisations" }
  for _, a in ipairs(ns.ATTUNEMENTS) do
    local steps = ns:AttuneSteps(a)
    local total = steps and #steps or 0
    local st = (m.attStep and m.attStep[a.key]) or 0
    local done = attDone(m, a.key)
    list[#list + 1] = { title = a.name, quality = 1, icon = attIcon(a), titleColor = done and { 0.3, 1, 0.4 } or nil,
      right = done and "|cff00ff00Fait|r" or ((st > 0 and total > 0) and (st .. " / " .. total) or "—"),
      pct = done and 100 or ((total > 0 and st > 0) and (st / total * 100) or nil) }
  end
  -- Autres personnages du même joueur
  local main = m.main or name
  local alts = {}
  for n, x in pairs(ns:GuildMembers()) do
    if n ~= name and (n == main or (x.main or n) == main) then alts[#alts + 1] = n end
  end
  table.sort(alts)
  if #alts > 0 then
    list[#list + 1] = { header = "Autres personnages", count = #alts }
    for _, n in ipairs(alts) do
      local x = ns:GuildMembers()[n]
      list[#list + 1] = { title = ns.ShortName(n) .. (n == main and "  |cffffd100(principal)|r" or ""), titleColor = classColor(x.class),
        icon = classIcon(x.class), quality = 1, sub = "Niveau " .. (x.level or "?") .. " · " .. className(x.class),
        right = x.ilvl and string.format("iLvl %.1f", x.ilvl) or "", onClick = function() openSheet(n) end }
    end
  end
  if m.note and m.note ~= "" then
    list[#list + 1] = { header = "Note" }
    list[#list + 1] = { title = m.note, quality = 1, icon = "Interface\\Icons\\INV_Misc_Note_02" }
  end
  return list
end

GUILD_TABS.members = function()
  if hub.gMember then return memberSheet(hub.gMember) end
  local list = {}
  local roster = ns:GuildRoster()
  local seen = {}
  for _, p in ipairs(ns:GuildPlayers()) do
    local r = p.rec
    local rr = roster[p.main] or {}
    local alts = {}
    for _, n in ipairs(p.chars) do
      local m = ns:GuildMembers()[n] or {}
      alts[#alts + 1] = ns.ShortName(n) .. " (" .. className(m.class) .. " " .. (m.level or "?") .. ")"
      seen[n] = true
    end
    seen[p.main] = true
    local q = hub.query and ns.Fold(hub.query) or ""
    local nameOk = q == "" or ns.Fold(p.main):find(q, 1, true)
    for _, n in ipairs(p.chars) do if q ~= "" and ns.Fold(n):find(q, 1, true) then nameOk = true end end
    if nameOk and passFilter(r.class, r.level, rr.rankIndex) then
      local online = rr.online
      for _, n in ipairs(p.chars) do if roster[n] and roster[n].online then online = n end end
      local profs = {}
      for _, pr in ipairs(r.profs or {}) do if pr.n ~= "Cuisine" and pr.n ~= "Secourisme" and pr.n ~= "Pêche" then profs[#profs + 1] = pr.n .. " " .. pr.r .. (ns.isStr(pr.s) and (" (" .. pr.s .. ")") or "") end end
      local row = {
        title = ns.ShortName(p.main), titleColor = classColor(r.class), icon = classIcon(r.class),
        sub = string.format("Niv %s · %s · %s%s%s", r.level or "?", r.spec or className(r.class), ns.ROLES[r.role or "D"] or "",
          #profs > 0 and ("  ·  " .. table.concat(profs, ", ")) or "", #alts > 0 and string.format("  ·  |cff9a9a9a+%d reroll%s|r", #alts, #alts > 1 and "s" or "") or ""),
        right = string.format("iLvl %.1f", r.ilvl or 0), right2 = online and ("|cff00ff00en ligne" .. (online ~= true and (" (" .. ns.ShortName(online) .. ")") or "") .. "|r") or (rr.rank or ""),
        pct = r.pct, onClick = function() openSheet(p.main) end,
        _name = ns.ShortName(p.main), _ilvl = r.ilvl or 0, _lvl = r.level or 0, _rank = rr.rankIndex or 99,
      }
      -- (un « nil » au milieu de la liste coupait ipairs : la version ne s'affichait pas sans note)
      local tip = { "Rôle : " .. (ns.ROLES[r.role or "D"] or ""), "Avancement de l'équipement : " .. string.format("%.0f %%", r.pct or 0) }
      if r.note and r.note ~= "" then tip[#tip + 1] = "Note : " .. r.note end
      if #alts > 0 then tip[#tip + 1] = "Rerolls : " .. table.concat(alts, ", ") end
      tip[#tip + 1] = "Version de l'addon : " .. (r.ver or "?")
      tip[#tip + 1] = "Clic : sa fiche (équipement, métiers, JcJ, harmonisations)"
      row.tipLines = tip
      list[#list + 1] = row
    end
  end
  table.sort(list, memberSort)
  local without = {}
  local gameProfs = (ns:GuildDB() or {}).gameProfs or {}
  for name, r in pairs(roster) do
    local q = hub.query and ns.Fold(hub.query) or ""
    if not seen[name] and (q == "" or ns.Fold(name):find(q, 1, true)) and passFilter(r.class, r.level, r.rankIndex) then
      local gp = {}
      local gs = ((ns:GuildDB() or {}).gameSpecs or {})[name] or {}
      for _, p in ipairs(gameProfs[name] or {}) do gp[#gp + 1] = p.n .. " " .. p.r .. (gs[p.n] and (" (" .. gs[p.n] .. ")") or "") end
      without[#without + 1] = { title = ns.ShortName(name), titleColor = classColor(r.class), icon = classIcon(r.class),
        sub = "Niv " .. (r.level or "?") .. " · " .. (r.rank or "") .. (#gp > 0 and (" · " .. table.concat(gp, ", ")) or "") .. " · |cff888888n'a pas encore l'addon|r",
        right = r.online and "|cff00ff00en ligne|r" or "", onClick = function() openSheet(name) end,
        _name = ns.ShortName(name), _ilvl = -1, _lvl = r.level or 0, _rank = r.rankIndex or 99 }
    end
  end
  table.sort(without, memberSort)
  for _, x in ipairs(without) do list[#list + 1] = x end
  if hub.gFilter then
    hub.pageSub:SetText(string.format("Filtre : %s · %d personnage%s. Clic sur un membre : sa fiche.", filterLabel(hub.gFilter), #list, #list > 1 and "s" or ""))
  end
  return list, hub.gFilter and "Aucun membre ne correspond à ce filtre." or "Aucun membre trouvé. Les membres apparaissent quand ils lancent le jeu avec l'addon."
end

GUILD_TABS.avail = function()
  showGrid()
  placeList(LIST_TOP - 176)
  local res = ns:GuildAvailability()
  local best = {}
  for i = 1, 21 do best[#best + 1] = { i = i, r = res[i] } end
  table.sort(best, function(a, b) return a.r.n > b.r.n end)
  local list = {}
  for k = 1, 3 do
    local b = best[k]
    if b and b.r.n > 0 then
      local day, slot = math.floor((b.i - 1) / 3) + 1, (b.i - 1) % 3 + 1
      list[#list + 1] = { title = "Meilleur créneau n°" .. k .. " : " .. ns.DAYS[day] .. " " .. ns.SLOTS[slot]:lower() .. " (" .. ns.SLOT_HOURS[slot] .. ")",
        quality = 1, icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
        sub = string.format("%d joueur%s : %d tank(s), %d soigneur(s), %d DPS", b.r.n, b.r.n > 1 and "s" or "", b.r.T, b.r.H, b.r.D),
        right = tostring(b.r.n), tipLines = { table.concat(b.r.names, ", ") } }
    end
  end
  return list, "Personne n'a encore indiqué ses disponibilités : clique sur les cases de la grille pour indiquer les tiennes."
end

GUILD_TABS.events = function()
  local d = ns:GuildDB()
  local list = {}
  local now = time()
  local myName = ns.GuildFullName(UnitName("player"))
  local evs = {}
  for _, e in pairs(d.events) do if not e.cancel and (e.date or 0) > now - 6 * 3600 then evs[#evs + 1] = e end end
  table.sort(evs, function(a, b) return a.date < b.date end)
  for _, e in ipairs(evs) do
    local c = { Y = 0, M = 0, N = 0 }
    local roles = { T = 0, H = 0, D = 0 }
    local names = { Y = {}, M = {}, N = {} }
    for who, s in pairs(e.signups or {}) do
      -- (une inscription abîmée, enregistrée par une ancienne version, est ignorée)
      if type(s) == "table" and c[s.st] then
        c[s.st] = c[s.st] + 1
        local role = roles[s.role or "D"] and (s.role or "D") or "D"
        if s.st == "Y" then roles[role] = roles[role] + 1 end
        names[s.st][#names[s.st] + 1] = ns.ShortName(s.char or who) .. " (" .. role .. ")"
      end
    end
    local mine = e.signups and e.signups[myName]
    local canCancel = ns:IsOfficer() or e.by == myName
    -- Jour en français (date("%a") donne « Sat ») : wday 1 = dimanche → ns.DAYS commence au lundi
    local day = ns.DAYS[(date("*t", e.date).wday + 5) % 7 + 1]
    list[#list + 1] = {
      title = e.raid .. " — " .. day .. " " .. date("%d/%m à %H:%M", e.date), quality = 4, icon = "Interface\\Icons\\INV_Misc_Head_Dragon_01",
      sub = string.format("par %s%s · |cff00ff00%d présent%s|r (%dT %dH %dD) · %d peut-être · %d absent%s", ns.ShortName(e.by),
        (e.note and e.note ~= "") and (" · " .. e.note) or "", c.Y, c.Y > 1 and "s" or "", roles.T, roles.H, roles.D, c.M, c.N, c.N > 1 and "s" or ""),
      right = mine and STATUS[mine.st] or "|cff999999Pas inscrit|r", right2 = "clic : changer",
      onClick = function() ns:GuildSignup(e.id, mine and NEXT_STATUS[mine.st] or "Y") end,
      -- Annulation envoyée à toute la guilde et sans retour possible : confirmation d'abord
      onRightClick = canCancel and function()
        StaticPopupDialogs.WFO_CANCEL_EVENT = { text = "Annuler la sortie « %s » pour toute la guilde ?", button1 = YES or "Oui", button2 = NO or "Non",
          OnAccept = function() ns:GuildCancelEvent(e.id) end, timeout = 0, whileDead = true, hideOnEscape = true }
        StaticPopup_Show("WFO_CANCEL_EVENT", e.raid)
      end or nil,
      tipLines = { "Présents : " .. (table.concat(names.Y, ", ") ~= "" and table.concat(names.Y, ", ") or "—"),
        "Peut-être : " .. (table.concat(names.M, ", ") ~= "" and table.concat(names.M, ", ") or "—"),
        "Absents : " .. (table.concat(names.N, ", ") ~= "" and table.concat(names.N, ", ") or "—"),
        canCancel and "|cffff8080Clic droit : annuler la sortie|r" or nil },
    }
  end
  return list, "Aucune sortie prévue." .. (ns:IsOfficer() and " Crée-en une avec le bouton « Nouvelle sortie »." or " Les officiers peuvent en créer.")
end

-- Effort de guilde : tâches publiées par les officiers, avancement et part de chacun
local function bar(pct, w)
  w = w or 20
  local n = math.floor(math.max(0, math.min(1, pct)) * w + 0.5)
  return "|cff4dff66" .. string.rep("|", n) .. "|r|cff3a3a3a" .. string.rep("|", w - n) .. "|r"
end
local function taskPopup(t)
  local myName = ns.GuildFullName(UnitName("player"))
  local cur = ((t.contrib or {})[myName] or {}).n or 0
  local have = 0
  if t.item and GetItemCount then local ok, c = pcall(GetItemCount, t.item, true); have = ok and tonumber(c) or 0 end
  StaticPopupDialogs.WFO_TASK_PART = {
    text = "« " .. t.title .. " »\n\nCombien en as-tu apporté en tout ?" .. (t.item and ("\n|cff9a9a9a(tu en as " .. have .. " sur toi et en banque)|r") or ""),
    button1 = "Valider", button2 = CANCEL or "Annuler", hasEditBox = true, editBoxWidth = 120,
    OnShow = function(self) local eb = self.editBox or self.EditBox; if eb then eb:SetText(tostring(cur > 0 and cur or (have > 0 and have or ""))); eb:HighlightText() end end,
    OnAccept = function(self) local eb = self.editBox or self.EditBox; ns:GuildSetContribution(t.id, eb and eb:GetText()) end,
    EditBoxOnEnterPressed = function(self) ns:GuildSetContribution(t.id, self:GetText()); self:GetParent():Hide() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
  }
  StaticPopup_Show("WFO_TASK_PART")
end
GUILD_TABS.tasks = function()
  local list = {}
  local myName = ns.GuildFullName(UnitName("player"))
  local open, done = {}, {}
  for _, t in pairs(ns:GuildTasks()) do
    if (t.state or 0) == 0 then open[#open + 1] = t elseif t.state == 1 and (t.t or 0) > time() - 14 * 86400 then done[#done + 1] = t end
  end
  table.sort(open, function(a, b) return (a.t or 0) > (b.t or 0) end)
  table.sort(done, function(a, b) return (a.t or 0) > (b.t or 0) end)
  local officer = ns:IsOfficer()
  local function row(t, closed)
    local sum, who = ns:TaskProgress(t)
    local goal = math.max(1, t.goal or 1)
    local pct = sum / goal
    local top = {}
    for i = 1, math.min(3, #who) do top[i] = ns.ShortName(who[i].who) .. " " .. who[i].n end
    local mine = ((t.contrib or {})[myName] or {}).n or 0
    local tip = {}
    for _, w in ipairs(who) do tip[#tip + 1] = ns.ShortName(w.who) .. " : " .. w.n end
    if #tip == 0 then tip[1] = "Personne n'a encore participé." end
    if not closed then tip[#tip + 1] = "|cff9a9a9aClic : indiquer ta part|r" end
    if officer and not closed then tip[#tip + 1] = "|cffffd100Clic droit : terminer ou supprimer la tâche|r" end
    local icon = "Interface\\Icons\\INV_Misc_Note_06"
    if t.item then local ok, ic = pcall(function() return (C_Item and C_Item.GetItemIconByID or GetItemIcon)(t.item) end); if ok and ic then icon = ic end end
    list[#list + 1] = {
      key = "task:" .. t.id, title = t.title, quality = closed and 0 or (pct >= 1 and 2 or 1), icon = icon,
      sub = bar(pct) .. string.format("  %d / %d  (%.0f %%)", sum, goal, math.min(999, pct * 100))
        .. (#top > 0 and ("  ·  " .. table.concat(top, ", ")) or "") .. "  ·  par " .. ns.ShortName(t.by or "?"),
      right = closed and "|cff4dff66Terminée|r" or (mine > 0 and ("|cff4dff66Ta part : " .. mine .. "|r") or "|cff9a9a9aPas encore participé|r"),
      right2 = (not closed) and "clic : ta part" or nil,
      onClick = (not closed) and function() taskPopup(t) end or nil,
      onRightClick = (officer and not closed) and function()
        StaticPopupDialogs.WFO_TASK_ADMIN = { text = "Tâche « %s »", button1 = "Terminée", button2 = CANCEL or "Annuler", button3 = "Supprimer",
          OnAccept = function() ns:GuildSetTaskState(t.id, 1) end, OnAlt = function() ns:GuildSetTaskState(t.id, 2) end,
          timeout = 0, whileDead = true, hideOnEscape = true }
        StaticPopup_Show("WFO_TASK_ADMIN", t.title)
      end or nil,
      tipLines = tip,
    }
  end
  if #open > 0 then list[#list + 1] = { header = "En cours" } end
  for _, t in ipairs(open) do row(t, false) end
  if #done > 0 then list[#list + 1] = { header = "Terminées ces 14 derniers jours" } end
  for _, t in ipairs(done) do row(t, true) end
  return list, "Aucune tâche en cours." .. (officer and " Crée-en une avec « + Nouvelle tâche » : par exemple farmer des plantes, trouver un patron rare, réunir des composants."
    or " Les officiers peuvent en publier (plantes à farmer, patrons rares à trouver…).")
end

-- Classe d'un membre (fiche de l'addon ou liste de guilde)
local function memberClass(name)
  local m = ns:GuildMembers()[name] or ns:MyChars()[name]
  if m and m.class then return m.class end
  local r = ns:GuildRoster()[name]
  return r and r.class
end
local MINOR_PROFS = { ["Cuisine"] = true, ["Secourisme"] = true, ["Pêche"] = true }
local GATHER_PROFS = { ["Dépeçage"] = true, ["Herboristerie"] = true, ["Minage"] = true }

GUILD_TABS.crafts = function()
  local q = hub.query or ""
  local list = {}
  if q == "" then
    local byProf = {}
    for _, p in ipairs(ns:GuildProfessions()) do
      byProf[p.n] = byProf[p.n] or {}
      table.insert(byProf[p.n], p)
    end
    local profs = {}
    for prof in pairs(byProf) do profs[#profs + 1] = prof end
    table.sort(profs, function(a, b)
      if (MINOR_PROFS[a] and true or false) ~= (MINOR_PROFS[b] and true or false) then return not MINOR_PROFS[a] end
      return a < b
    end)
    for _, prof in ipairs(profs) do
      local ws = byProf[prof]
      table.sort(ws, function(a, b) if (a.r or 0) ~= (b.r or 0) then return (a.r or 0) > (b.r or 0) end return a.name < b.name end)
      list[#list + 1] = { header = prof, count = #ws }
      for _, w in ipairs(ws) do
        local n = 0
        if ns.isStr(w.recipes) then for _ in w.recipes:gmatch("[^,]+") do n = n + 1 end end
        local cls = memberClass(w.name)
        list[#list + 1] = { title = ns.ShortName(w.name), titleColor = classColor(cls), icon = PROF_ICONS[prof] or "Interface\\Icons\\INV_Misc_Note_01", quality = 1,
          sub = (ns.isStr(w.s) and w.s ~= "" and ("|cffffd100" .. w.s .. "|r  ·  ") or "")
            .. ((GATHER_PROFS[prof] or MINOR_PROFS[prof]) and (w.addon and "" or "|cff888888sans l'addon|r")
              or (w.addon and (n > 0 and (n .. " recette" .. (n > 1 and "s" or "") .. " partagée" .. (n > 1 and "s" or ""))
                or "recettes pas encore lues : ouvrir la fenêtre du métier une fois")
              or "|cff888888sans l'addon : recettes inconnues|r")),
          right = ((w.r or 0) > 1) and tostring(w.r) or "?", pct = ((w.r or 0) > 1) and math.min(100, w.r / 3) or nil,
          tip = "Clic : sa fiche", onClick = function() openSheet(w.name) end }
      end
    end
    return list, "Aucun métier connu pour l'instant. Les recettes sont lues automatiquement à la connexion des membres qui ont l'addon ; ouvre la fenêtre de guilde du jeu pour les autres."
  end
  for i, c in ipairs(ns:GuildCrafters(q)) do
    if i > 200 then break end
    local who = {}
    for _, n in ipairs(c.who) do who[#who + 1] = ns.ShortName(n) end
    list[#list + 1] = { id = c.kind == "i" and c.id or nil, noWish = true, title = c.kind ~= "i" and c.name or nil, quality = 1,
      icon = c.kind ~= "i" and ((C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(c.id)) or "Interface\\Icons\\Trade_Engraving") or nil,
      sub = c.prof .. " · " .. table.concat(who, ", "), right = #c.who .. " artisan" .. (#c.who > 1 and "s" or "") }
  end
  return list, "Personne dans la guilde ne connaît une recette qui correspond à « " .. q .. " »."
end

-- Spécialisations de métier : métier → spécialisation → artisans
GUILD_TABS.specs = function()
  local by, profs = {}, {}
  for _, p in ipairs(ns:GuildProfessions()) do
    if ns.isStr(p.s) and p.s ~= "" then
      if not by[p.n] then by[p.n] = {}; profs[#profs + 1] = p.n end
      by[p.n][p.s] = by[p.n][p.s] or {}
      table.insert(by[p.n][p.s], p)
    end
  end
  table.sort(profs)
  local list = {}
  for _, prof in ipairs(profs) do
    local specs = {}
    for sp in pairs(by[prof]) do specs[#specs + 1] = sp end
    table.sort(specs)
    local n = 0
    for _, sp in ipairs(specs) do n = n + #by[prof][sp] end
    list[#list + 1] = { header = prof, count = n }
    for _, sp in ipairs(specs) do
      local ws = by[prof][sp]
      table.sort(ws, function(a, b) return (a.r or 0) > (b.r or 0) end)
      local names = {}
      for _, w in ipairs(ws) do names[#names + 1] = ns.ShortName(w.name) .. " " .. (w.r or 0) end
      list[#list + 1] = { title = sp, quality = 1, titleColor = { 1, 0.82, 0 }, icon = PROF_ICONS[prof] or "Interface\\Icons\\INV_Misc_Note_01",
        sub = table.concat(names, ", "), right = #ws .. " artisan" .. (#ws > 1 and "s" or "") }
    end
  end
  return list, "Aucune spécialisation connue. Elles sont lues à la connexion des membres qui ont l'addon, et dans l'annuaire des recettes du jeu."
end

-- Temps de recharge : les tiens et ceux de la guilde, prêts d'abord
GUILD_TABS.cds = function()
  if ns.ReadCooldowns then pcall(ns.ReadCooldowns, ns) end
  local list, ready = {}, 0
  for _, r in ipairs(ns:AllCooldowns()) do
    local txt, ok = ns:CooldownText(r.e)
    if ok then ready = ready + 1 end
    list[#list + 1] = { title = r.label, quality = 1, noWish = true, icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
      sub = r.who .. (r.mine and " · ton personnage" or ""), right = ok and ("|cff59ff70" .. txt .. "|r") or txt }
  end
  if #list > 0 then table.insert(list, 1, { header = string.format("%d prêt%s sur %d", ready, ready > 1 and "s" or "", #list) }) end
  return list, "Aucun temps de recharge connu. Ils apparaissent quand un artisan avec l'addon fait une transmutation, de l'étoffe lunaire ou utilise un tamis à sel."
end

-- Équipement des membres : niveau d'objet, avancement, pièces sans enchantement
GUILD_TABS.gear = function()
  local list = {}
  local q = hub.query and ns.Fold(hub.query) or ""
  local maxLvl = (GetMaxPlayerLevel and GetMaxPlayerLevel()) or 60
  for name, m in pairs(ns:GuildMembers()) do
    if (hub.gGearAll or (m.level or 0) >= maxLvl) and (q == "" or ns.Fold(name):find(q, 1, true)) then
      local gear = ns.ParseGear(m.gear)
      local missing = 0
      for slot, g in pairs(gear or {}) do
        if g.ench == 0 and ns.SLOT_NAMES[slot] then
          local link = "item:" .. g.id
          local ok, can = pcall(ns.IsEnchantable, ns, slot, link)
          if ok and can then
            -- Comme pour toi : seulement s'il existe un bonus utile (pas les épaules à résistances)
            local okB, best, score = pcall(ns.BestEnchant, ns, slot, link)
            if slot == 18 or not okB or (best and (score or 0) > 0) then missing = missing + 1 end
          end
        end
      end
      list[#list + 1] = { title = ns.ShortName(name), titleColor = classColor(m.class), icon = classIcon(m.class), quality = 1,
        sub = string.format("Niv %s · %s%s", m.level or "?", m.spec or className(m.class),
          gear and (missing > 0 and string.format("  ·  |cffff6060%d pièce%s sans enchantement ni renfort|r", missing, missing > 1 and "s" or "") or "  ·  |cff59ff70tout est enchanté|r")
            or "  ·  |cff888888équipement pas encore partagé|r"),
        right = m.ilvl and string.format("iLvl %.1f", m.ilvl) or "", right2 = m.pct and string.format("%.0f %% du meilleur", m.pct) or "",
        pct = m.pct, onClick = function() openSheet(name) end, tip = "Clic : son équipement pièce par pièce",
        _ilvl = m.ilvl or 0 }
    end
  end
  table.sort(list, function(a, b) if a._ilvl ~= b._ilvl then return a._ilvl > b._ilvl end return a.title < b.title end)
  if #list > 0 then
    local sum = 0
    for _, x in ipairs(list) do sum = sum + x._ilvl end
    table.insert(list, 1, { header = string.format("%d personnage%s · iLvl moyen %.1f", #list, #list > 1 and "s" or "", sum / #list) })
  end
  return list, hub.gGearAll and "Aucun membre avec l'addon pour l'instant." or ("Aucun membre niveau " .. maxLvl .. " avec l'addon. « Niveau 60 seulement » : voir tous les niveaux.")
end

GUILD_TABS.att = function()
  local list = {}
  local myRec = ns:UpdateMyRecord()
  for _, a in ipairs(ns.ATTUNEMENTS) do
    local steps = ns:AttuneSteps(a)
    local total = steps and #steps or 0
    -- Ont l'accès / en cours (étape publiée par les versions 3.5 et plus) / rien
    local done, going, missing = {}, {}, {}
    for name, m in pairs(ns:GuildMembers()) do
      if (m.level or 0) >= 55 then
        local st = (m.attStep and m.attStep[a.key]) or 0
        if m.att and m.att[a.key] then done[#done + 1] = ns.ShortName(name)
        elseif st > 0 and total > 0 then going[#going + 1] = ns.ShortName(name) .. " (" .. st .. "/" .. total .. ")"
        else missing[#missing + 1] = ns.ShortName(name) end
      end
    end
    local mine = ns.AttOf(myRec, a.key)
    local myStep = (myRec.attStep and myRec.attStep[a.key]) or 0
    local me = mine and "|cff00ff00fait|r" or ((myStep > 0 and total > 0) and ("|cffffd100" .. myStep .. "/" .. total .. " étapes|r") or "|cffff4040à faire|r")
    list[#list + 1] = { title = a.name, quality = 1, icon = attIcon(a),
      sub = "Toi : " .. me .. ((myRec.attManual[a.key] ~= nil) and " (corrigé à la main)" or "") ..
        " · " .. #done .. " l'ont" .. (#going > 0 and (" · " .. #going .. " en cours") or ""),
      right = #done .. " / " .. (#done + #going + #missing), right2 = #going > 0 and (#going .. " en cours") or "",
      pct = (#done + #going + #missing) > 0 and (#done / (#done + #going + #missing) * 100) or nil,
      onClick = function() hub.attOpen[a.key] = true; ns:ShowHub("attune") end,
      onRightClick = function() ns:ToggleAttManual(a.key) end,
      tipLines = { "|cff00ff00Ont :|r " .. (#done > 0 and table.concat(done, ", ") or "—"),
        "|cffffd100En cours :|r " .. (#going > 0 and table.concat(going, ", ") or "—"),
        "|cffff4040Pas commencé :|r " .. (#missing > 0 and table.concat(missing, ", ") or "—"),
        "Clic : ta chaîne de quêtes étape par étape · clic droit : corriger ton statut à la main." } }
  end
  return list
end

GUILD_TABS.me = function()
  local rec = ns:UpdateMyRecord()
  local g = ns.GuildKey()
  local main = ns.db.mains and ns.db.mains[g]
  local list = {}
  for name, r in pairs(ns:MyChars()) do
    if r.guild == g then
      list[#list + 1] = { title = ns.ShortName(name) .. (name == main and "  |cffffd100(principal)|r" or "  |cff999999(reroll)|r"), titleColor = classColor(r.class),
        icon = classIcon(r.class), sub = string.format("Niv %s · %s · %s · métiers : %d", r.level or "?", r.spec or "", ns.ROLES[r.role or "D"] or "", #(r.profs or {})),
        right = string.format("iLvl %.1f", r.ilvl or 0), right2 = r.t and ("vu le " .. date("%d/%m", r.t)) or "" }
    end
  end
  list[#list + 1] = { title = "Note pour la guilde", quality = 1, icon = "Interface\\Icons\\INV_Misc_Note_02", sub = rec.note and rec.note ~= "" and rec.note or "Aucune (clic pour écrire)",
    onClick = function() editPopup("WFO_GUILD_NOTE", "Ta note pour la guilde (60 caractères) :", function(t) ns:SetMyNote(t); ns:ShowHub("guild") end) end }
  list[#list + 1] = { title = "Rang minimum des officiers", quality = 1, icon = "Interface\\Icons\\INV_Misc_Key_03",
    -- Réglé par le maître de guilde seul, et diffusé à toute la guilde
    sub = "Rangs 0 à " .. (ns:GuildDB().officerRank or 1) .. " : créent et annulent les sorties (0 = maître)."
      .. (ns:CanSetOfficerRank() and " Clic pour changer." or " Réglé par le maître de guilde."),
    right = tostring(ns:GuildDB().officerRank or 1),
    onClick = ns:CanSetOfficerRank() and function() ns:SetOfficerRank(((ns:GuildDB().officerRank or 1) + 1) % 4); ns:ShowHub("guild") end or nil }
  return list
end

---------------------------------------------------------------------------
-- Donjons et raids : niveaux, ouverture, butin boss par boss, quêtes
---------------------------------------------------------------------------
local INST_ICON = { d = "Interface\\Icons\\INV_Misc_Key_10", r = "Interface\\Icons\\INV_Misc_Head_Dragon_01",
  boss = "Interface\\Icons\\INV_Misc_Bone_Skull_02", quest = "Interface\\GossipFrame\\AvailableQuestIcon",
  questDone = "Interface\\RaidFrame\\ReadyCheck-Ready", soon = "Interface\\Icons\\INV_Misc_PocketWatch_02" }

local function instanceEntry(x)
  local sub, right2, color
  if x.open then
    sub = string.format("%s · niv. %s · %d joueurs · %d objets", x.raid and "Raid" or "Donjon",
      x.min == x.max and tostring(x.min) or (x.min .. "-" .. x.max), x.size, x.count)
  else
    sub = string.format("%s · %s · %d objets", x.raid and "Raid" or "Donjon", ns.OpenDateText(x.date), x.count)
    color = { 1, 0.55, 0.2 }
  end
  local lvl = UnitLevel("player") or 60
  local forMe = x.open and lvl >= x.min - 2 and lvl <= x.max + 2
  return { key = "inst:" .. x.zid, title = x.name, quality = 1, titleColor = color or (forMe and { 0.3, 1, 0.4 } or nil),
    icon = x.open and (x.raid and INST_ICON.r or INST_ICON.d) or INST_ICON.soon, sub = sub,
    right = x.ups > 0 and (x.ups .. " amélio.") or "", rightColor = { 0.12, 1, 0.2 },
    right2 = x.ups > 0 and string.format("max +%.1f", x.best) or "",
    tip = "Clic : butin boss par boss et quêtes de l'instance",
    onClick = function() hub.instSel = x.zid; hub.instTab = "boss"; hub.instBoss = false; resetScroll(); ns:ShowHub("instances") end }
end

local function itemEntries(list, items, limit, prefix)
  for i, x in ipairs(items) do
    if i > (limit or 99) then break end
    local d = x.d
    -- Niveau requis seulement s'il compte (les récompenses de quête sont souvent « niveau 1 »)
    local sub = (prefix or "") .. (((d.req or 0) > 1) and ("niv. " .. d.req .. " · ") or "") .. "iLvl " .. (d.ilvl or 0)
    if not x.wear then sub = sub .. " · |cff999999autre classe|r"
    elseif not ns:IsOpen(d) then sub = sub .. " · |cffff8000" .. ns.OpenDateText(d) .. "|r" end
    local e = { id = d.id, sub = sub }
    if x.wear and x.gain > 0.05 then
      e.right, e.rightColor, e.right2, e.pct = string.format("+%.1f", x.gain), { 0.12, 1, 0.2 }, string.format("+%.0f %%", x.pct), x.pct
    end
    list[#list + 1] = e
  end
end


---------------------------------------------------------------------------
-- Donjons et raids, façon journal : cartes illustrées, puis boss à gauche et butin en grille à droite.
-- Illustrations : écrans de chargement du client (identifiants de fichiers du jeu), sinon un fond uni.
---------------------------------------------------------------------------
local INST_ART = {
  [2437] = 131862, [718] = 131882, [1581] = 131833, [209] = 131869, [719] = 131823, [717] = 131870, [721] = 131841,
  [491] = 131865, [796] = 131852, [722] = 131864, [1337] = 131876, [1176] = 131885, [2100] = 131850, [1477] = 131872,
  [1584] = 131824, [1583] = 131825, [2557] = 131835, [2017] = 131871, [2057] = 131868, [2717] = 131851, [2677] = 131827,
  [1977] = 131886, [3429] = 131818, [3428] = 131819, [3456] = 131854,
  [2159] = "Interface\\EncounterJournal\\UI-EJ-DungeonButton-Onyxia",
}
-- Écran de chargement (image 4:3 en haut d'une texture carrée) recadré au format du cadre
local function setInstArt(tex, zid, w, h)
  local art = INST_ART[zid]
  if not art then
    tex:SetTexture(nil)
    local a = accent()
    pcall(tex.SetColorTexture, tex, a[1] * 0.25, a[2] * 0.25, a[3] * 0.3, 1)
    pcall(tex.SetTexCoord, tex, 0, 1, 0, 1)
    return false
  end
  tex:SetTexture(art)
  pcall(tex.SetVertexColor, tex, 1, 1, 1, 1)
  if type(art) == "string" then pcall(tex.SetTexCoord, tex, 0, 0.68, 0, 0.73) return true end
  -- Image 4:3 : on garde toute la largeur (moins 2 % de bord) et la hauteur qui donne le format du cadre
  local ratio = (ns.isNum(w) and ns.isNum(h) and h > 0) and (w / h) or 3.4
  local vh = math.min(0.9, 1.28 / ratio)
  local cy = 0.52
  pcall(tex.SetTexCoord, tex, 0.02, 0.98, math.max(0, cy - vh / 2), math.min(1, cy + vh / 2))
  return true
end

local function shade(parent, layer, fromA, toA)
  local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, 2)
  t:SetTexture("Interface\\Buttons\\WHITE8X8")
  local ok = CreateColor and pcall(t.SetGradient, t, "VERTICAL", CreateColor(0, 0, 0, toA), CreateColor(0, 0, 0, fromA))
  if not ok then pcall(t.SetColorTexture, t, 0, 0, 0, (fromA + toA) / 2) end
  return t
end

local EDGES = setmetatable({}, { __mode = "k" })
local function edge(f, c, a)
  local list = EDGES[f]
  if not list then list = {}; EDGES[f] = list end
  for i, pt in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 1 }, { "TOPLEFT", "BOTTOMLEFT", 1, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 1, nil } }) do
    local t = list[i]
    if not t then
      t = f:CreateTexture(nil, "OVERLAY", nil, 6)
      t:SetPoint(pt[1]); t:SetPoint(pt[2])
      if pt[3] then t:SetWidth(pt[3]) else t:SetHeight(pt[4]) end
      list[i] = t
    end
    pcall(t.SetColorTexture, t, c[1], c[2], c[3], a or 1)
  end
end

-- Portraits des boss : le jeu donne l'apparence d'un PNJ par son numéro (modèle invisible), puis on en fait un
-- portrait rond. Les apparences trouvées sont gardées d'une session à l'autre.
local portraitQueue, portraitBusy, portraitModel, portraitTicker = {}, false, nil, nil
local function displayCache()
  if not ns.db then return {} end
  ns.db.displayIDs = ns.db.displayIDs or {}
  return ns.db.displayIDs
end
local function resolveNextPortrait()
  if portraitBusy or #portraitQueue == 0 or not CreateFrame then return end
  if InCombatLockdown and InCombatLockdown() then return end
  local npc = table.remove(portraitQueue, 1)
  if not portraitModel then
    portraitModel = CreateFrame("PlayerModel", nil, UIParent)
    portraitModel:SetSize(1, 1); portraitModel:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", -10, -10); portraitModel:SetAlpha(0)
  end
  portraitBusy = { npc = npc, t = 0 }
  pcall(portraitModel.ClearModel, portraitModel)
  portraitModel:Show()
  if not pcall(portraitModel.SetCreature, portraitModel, npc) then portraitBusy = false; return end
  if not portraitTicker then
    portraitTicker = CreateFrame("Frame")
    portraitTicker:SetScript("OnUpdate", function(self, el)
      local b = portraitBusy
      if not b then
        if #portraitQueue == 0 then self:Hide() else resolveNextPortrait() end
        return
      end
      b.t = b.t + (el or 0)
      local ok, id = pcall(portraitModel.GetDisplayInfo, portraitModel)
      if ok and ns.isNum(id) and id > 0 then
        displayCache()[b.npc] = id
        portraitBusy = false
        portraitModel:Hide()
        if hub.page == "instances" and hub:IsShown() and not hub._portraitRedraw then
          hub._portraitRedraw = true
          C_Timer.After(0.3, function() hub._portraitRedraw = false; if hub.page == "instances" and hub:IsShown() then ns:ShowHub("instances") end end)
        end
      elseif b.t > 2.5 then
        displayCache()[b.npc] = 0
        portraitBusy = false
      end
    end)
  end
  portraitTicker:Show()
end
-- Pose le portrait d'un boss (ou l'icône de repli en attendant)
local function setBossPortrait(tex, npc, fallback)
  local id = npc and displayCache()[npc]
  if ns.isNum(id) and id > 0 and SetPortraitTextureFromCreatureDisplayID then
    local ok = pcall(SetPortraitTextureFromCreatureDisplayID, tex, id)
    if ok then pcall(tex.SetTexCoord, tex, 0, 1, 0, 1); return true end
  end
  tex:SetTexture(fallback or "Interface\\Icons\\INV_Misc_Bone_Skull_02")
  pcall(tex.SetTexCoord, tex, 0.07, 0.93, 0.07, 0.93)
  if npc and id == nil then
    local queued = false
    for _, x in ipairs(portraitQueue) do if x == npc then queued = true end end
    if not queued and not (portraitBusy and portraitBusy.npc == npc) then portraitQueue[#portraitQueue + 1] = npc end
    resolveNextPortrait()
  end
  return false
end

-- Indication « il y en a d'autres : molette » en bas d'une colonne
local HINTS = setmetatable({}, { __mode = "k" })
local function moreHint(v, key, x, w, shown, total, first)
  HINTS[v] = HINTS[v] or {}
  local h = HINTS[v][key]
  if not h then
    h = text(v, "GameFontHighlightSmall", 11, "medium"); h:SetJustifyH("CENTER")
    HINTS[v][key] = h
  end
  h:ClearAllPoints(); h:SetPoint("BOTTOMLEFT", v, "BOTTOMLEFT", x, 2); h:SetWidth(w)
  local before, after = first - 1, total - (first - 1) - shown
  if before <= 0 and after <= 0 then h:Hide() return end
  h:SetText(string.format("%s%d–%d sur %d  ·  molette pour %s", "", first, first + shown - 1, total,
    (after > 0 and before > 0) and "défiler" or (after > 0 and "voir la suite" or "remonter")))
  h:SetTextColor(rgb(accent())); h:Show()
end
local function hideHints(v) for _, h in pairs(HINTS[v] or {}) do h:Hide() end end

local function buildInstView(f)
  local v = CreateFrame("Frame", nil, f.body)
  v:SetPoint("TOPLEFT", f.body, "TOPLEFT", 0, LIST_TOP)
  v:SetPoint("BOTTOMRIGHT", f.body, "BOTTOMRIGHT", 0, 0)
  v:EnableMouseWheel(true)
  v.cards, v.bossRows, v.loot = {}, {}, {}
  v:SetScript("OnMouseWheel", function(self, delta)
    local x = GetCursorPosition and GetCursorPosition() or 0
    local sc = self:GetEffectiveScale() or 1
    local left = self:GetLeft() or 0
    local key = "instOff"
    if hub.instSel then key = (x / sc - left) < 262 and "bossOff" or "lootOff" end
    hub[key] = math.max(0, (hub[key] or 0) - delta)
    ns:ShowHub("instances")
  end)
  -- Bandeau de la fiche : illustration, portrait, nom du boss
  v.banner = CreateFrame("Frame", nil, v)
  v.banner.art = v.banner:CreateTexture(nil, "BACKGROUND"); v.banner.art:SetAllPoints()
  v.banner.shade = shade(v.banner, "ARTWORK", 0.85, 0.35); v.banner.shade:SetAllPoints()
  v.banner.ring = v.banner:CreateTexture(nil, "OVERLAY", nil, 1); v.banner.ring:SetSize(62, 62); v.banner.ring:SetPoint("LEFT", 12, 0)
  v.banner.ring:SetTexture(MEDIA .. "circle")
  v.banner.portrait = v.banner:CreateTexture(nil, "OVERLAY", nil, 2); v.banner.portrait:SetSize(56, 56); v.banner.portrait:SetPoint("CENTER", v.banner.ring, "CENTER")
  pcall(v.banner.portrait.SetMask, v.banner.portrait, "Interface\\CharacterFrame\\TempPortraitAlphaMask")
  v.banner.name = text(v.banner, "GameFontNormalLarge", 18, "bold"); v.banner.name:SetPoint("TOPLEFT", v.banner.ring, "TOPRIGHT", 12, -10)
  v.banner.sub = text(v.banner, "GameFontHighlightSmall", 12); v.banner.sub:SetPoint("TOPLEFT", v.banner.name, "BOTTOMLEFT", 0, -6)
  edge(v.banner, skin().border)
  v.bossHead = text(v, "GameFontNormal", 14, "bold"); v.bossHead:SetPoint("TOPLEFT", 4, -2)
  v.questRows = {}
  v.qinfo = text(v, "GameFontHighlight", 12); v.qinfo:SetJustifyV("TOP"); pcall(v.qinfo.SetSpacing, v.qinfo, 3)
  v.empty = text(v, "GameFontHighlight", 13); v.empty:SetPoint("TOPLEFT", 274, -110)
  v:Hide()
  return v
end

local function instCard(v, i)
  local c = v.cards[i]
  if c then return c end
  c = CreateFrame("Button", nil, v)
  c.art = c:CreateTexture(nil, "BACKGROUND"); c.art:SetAllPoints()
  c.shade = shade(c, "ARTWORK", 0.15, 0.75); c.shade:SetAllPoints()
  c.band = c:CreateTexture(nil, "ARTWORK", nil, 3); c.band:SetPoint("TOPLEFT"); c.band:SetPoint("TOPRIGHT"); c.band:SetHeight(34)
  pcall(c.band.SetColorTexture, c.band, 0, 0, 0, 0.35)
  c.name = text(c, "GameFontNormalLarge", 16, "bold"); c.name:SetPoint("TOPLEFT", 12, -9); c.name:SetPoint("RIGHT", c, "RIGHT", -170, 0)
  pcall(c.name.SetShadowOffset, c.name, 1, -1)
  c.tag = text(c, "GameFontHighlightSmall", 11, "medium"); c.tag:SetPoint("TOPRIGHT", -12, -12); c.tag:SetJustifyH("RIGHT")
  c.lvl = text(c, "GameFontHighlightSmall", 12, "medium"); c.lvl:SetPoint("BOTTOMLEFT", 12, 9)
  c.ups = text(c, "GameFontHighlightSmall", 12, "medium"); c.ups:SetPoint("BOTTOMRIGHT", -12, 9); c.ups:SetJustifyH("RIGHT")
  for _, t in ipairs({ c.name, c.tag, c.lvl, c.ups }) do pcall(t.SetShadowOffset, t, 1, -1) end
  c:SetScript("OnEnter", function(self)
    edge(self, accent(), 1)
    if not self.info then return end
    local x = self.info
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(x.name, 1, 0.86, 0.45)
    GameTooltip:AddLine(string.format("%s · niveau %s · %d joueurs", x.raid and "Raid" or "Donjon", x.min == x.max and tostring(x.min) or (x.min .. "-" .. x.max), x.size), 0.85, 0.88, 0.92)
    GameTooltip:AddLine(string.format("%d objets · %d améliorations pour toi", x.count, x.ups), 0.85, 0.88, 0.92)
    local qn, qd = ns:InstanceQuestCount(x.zid)
    if qn > 0 then GameTooltip:AddLine(string.format("%d quêtes pour ton camp · %d rendues", qn, qd), 0.85, 0.88, 0.92) end
    if not x.open then GameTooltip:AddLine("Ouverture : " .. ns.OpenDateText(x.date), 1, 0.6, 0.25) end
    GameTooltip:AddLine("Clic : boss, butin et quêtes", 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  c:SetScript("OnLeave", function(self) edge(self, skin().border, 1); GameTooltip:Hide() end)
  c:SetScript("OnClick", function(self)
    if not self.zid then return end
    hub.instSel = self.zid; hub.instTab = "boss"; hub.instBoss = false; hub.instQuest = false; hub.bossOff, hub.lootOff = 0, 0
    resetScroll(); ns:ShowHub("instances")
  end)
  v.cards[i] = c
  return c
end

local function bossRow(v, i)
  local r = v.bossRows[i]
  if r then return r end
  r = CreateFrame("Button", nil, v)
  r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetAllPoints()
  r.bar = r:CreateTexture(nil, "ARTWORK"); r.bar:SetPoint("TOPLEFT"); r.bar:SetPoint("BOTTOMLEFT"); r.bar:SetWidth(3)
  r.ring = r:CreateTexture(nil, "ARTWORK", nil, 1); r.ring:SetTexture(MEDIA .. "circle"); r.ring:SetSize(40, 40); r.ring:SetPoint("LEFT", 10, 0)
  r.icon = r:CreateTexture(nil, "ARTWORK", nil, 2); r.icon:SetSize(36, 36); r.icon:SetPoint("CENTER", r.ring, "CENTER")
  pcall(r.icon.SetMask, r.icon, "Interface\\CharacterFrame\\TempPortraitAlphaMask")
  r.name = text(r, "GameFontHighlight", 13, "medium"); r.name:SetPoint("TOPLEFT", r.ring, "TOPRIGHT", 10, -3); r.name:SetPoint("RIGHT", r, "RIGHT", -8, 0)
  r.sub = text(r, "GameFontHighlightSmall", 11); r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -3)
  r:SetScript("OnEnter", function(self) if not self.sel then pcall(self.bg.SetColorTexture, self.bg, rgb(skin().hover)) end end)
  r:SetScript("OnLeave", function(self) if not self.sel then pcall(self.bg.SetColorTexture, self.bg, rgb(skin().row)) end end)
  r:SetScript("OnClick", function(self) hub.instBoss = self.npc; hub.lootOff = 0; ns:ShowHub("instances") end)
  v.bossRows[i] = r
  return r
end

local function lootCell(v, i)
  local c = v.loot[i]
  if c then return c end
  c = CreateFrame("Button", nil, v)
  c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  c.bg = c:CreateTexture(nil, "BACKGROUND"); c.bg:SetAllPoints()
  c.qb = c:CreateTexture(nil, "ARTWORK"); c.qb:SetSize(38, 38); c.qb:SetPoint("LEFT", 6, 0)
  c.icon = c:CreateTexture(nil, "ARTWORK", nil, 1); c.icon:SetSize(34, 34); c.icon:SetPoint("CENTER", c.qb, "CENTER")
  pcall(c.icon.SetTexCoord, c.icon, 0.07, 0.93, 0.07, 0.93)
  c.name = text(c, "GameFontHighlight", 13, "medium"); c.name:SetPoint("TOPLEFT", c.qb, "TOPRIGHT", 10, -3); c.name:SetPoint("RIGHT", c, "RIGHT", -62, 0)
  pcall(c.name.SetWordWrap, c.name, false)
  c.sub = text(c, "GameFontHighlightSmall", 11); c.sub:SetPoint("TOPLEFT", c.name, "BOTTOMLEFT", 0, -3); c.sub:SetPoint("RIGHT", c, "RIGHT", -62, 0)
  pcall(c.sub.SetWordWrap, c.sub, false)
  c.gain = text(c, "GameFontHighlight", 13, "bold"); c.gain:SetPoint("RIGHT", -10, 0); c.gain:SetJustifyH("RIGHT")
  c:SetScript("OnEnter", function(self)
    pcall(self.bg.SetColorTexture, self.bg, rgb(skin().hover))
    if not self.data then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. self.data.id)
    GameTooltip:AddLine("Ctrl + clic : essayer · Maj + clic : lien · clic droit : liste de souhaits", 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
  end)
  c:SetScript("OnLeave", function(self) pcall(self.bg.SetColorTexture, self.bg, rgb(skin().row)); GameTooltip:Hide() end)
  c:SetScript("OnClick", function(self, button) rowOnClick(self, button) end)
  v.loot[i] = c
  return c
end

-- Vue « cartes » : une carte illustrée par instance
local function drawInstCards(v, list)
  hideHints(v)
  for _, r in ipairs(v.questRows) do r:Hide() end
  v.qinfo:Hide()
  for _, c in ipairs(v.cards) do c:Hide() end
  for _, r in ipairs(v.bossRows) do r:Hide() end
  for _, c in ipairs(v.loot) do c:Hide() end
  v.banner:Hide(); v.bossHead:Hide(); v.empty:Hide()
  local W = v:GetWidth(); if not (ns.isNum(W) and W > 100) then W = BODY_W end
  local H = v:GetHeight(); if not (ns.isNum(H) and H > 100) then H = 440 end
  H = H - 20 -- place pour l'indication de défilement
  local gap, ch = 12, 96
  local cw = math.floor((W - gap - 8) / 2)
  local perPage = math.max(2, math.floor((H + gap) / (ch + gap)) * 2)
  local maxOff = math.max(0, math.ceil((#list - perPage) / 2))
  hub.instOff = math.min(hub.instOff or 0, maxOff)
  local first = (hub.instOff or 0) * 2 + 1
  local lvl = UnitLevel("player") or 60
  local n = 0
  for i = first, math.min(#list, first + perPage - 1) do
    local x = list[i]
    n = n + 1
    local c = instCard(v, n)
    local col, row = (n - 1) % 2, math.floor((n - 1) / 2)
    c:ClearAllPoints(); c:SetSize(cw, ch); c:SetPoint("TOPLEFT", v, "TOPLEFT", col * (cw + gap), -row * (ch + gap))
    c.zid, c.info = x.zid, x
    setInstArt(c.art, x.zid, cw, ch)
    c.name:SetText(x.name); c.name:SetTextColor(1, 0.86, 0.45)
    local qn, qd = ns:InstanceQuestCount(x.zid)
    c.tag:SetText((x.raid and ("Raid · " .. x.size) or "Donjon") .. (qn > 0 and string.format("  ·  %s%d/%d quêtes|r", qd == qn and "|cff59ff70" or "|cffffd100", qd, qn) or ""))
    c.tag:SetTextColor(0.85, 0.88, 0.92)
    local forMe = x.open and lvl >= x.min - 2 and lvl <= x.max + 2
    c.lvl:SetText("niv. " .. (x.min == x.max and tostring(x.min) or (x.min .. "-" .. x.max))); c.lvl:SetTextColor(forMe and 0.55 or 0.9, forMe and 1 or 0.9, forMe and 0.6 or 0.9)
    if not x.open then c.ups:SetText(ns.OpenDateText(x.date)); c.ups:SetTextColor(1, 0.6, 0.25)
    elseif x.ups > 0 then c.ups:SetText(string.format("%d amélioration%s · max +%.0f", x.ups, x.ups > 1 and "s" or "", x.best)); c.ups:SetTextColor(0.35, 1, 0.45)
    else c.ups:SetText(x.count .. " objets"); c.ups:SetTextColor(0.8, 0.82, 0.86) end
    edge(c, skin().border)
    c:Show()
  end
  moreHint(v, "cards", 0, W, n, #list, first)
  if #list == 0 then v.empty:ClearAllPoints(); v.empty:SetPoint("TOPLEFT", 4, -8); v.empty:SetText("Aucune instance."); v.empty:Show() end
  v:Show()
end

-- Vue « boss » : liste des boss à gauche, bandeau et butin en deux colonnes à droite
local function drawInstBosses(v, zid, bosses, keep)
  hideHints(v)
  for _, r in ipairs(v.questRows) do r:Hide() end
  v.qinfo:Hide()
  for _, c in ipairs(v.cards) do c:Hide() end
  for _, r in ipairs(v.bossRows) do r:Hide() end
  for _, c in ipairs(v.loot) do c:Hide() end
  v.empty:Hide()
  local W = v:GetWidth(); if not (ns.isNum(W) and W > 100) then W = BODY_W end
  local H = v:GetHeight(); if not (ns.isNum(H) and H > 100) then H = 440 end
  H = H - 20 -- place pour l'indication de défilement
  local LW, RX = 250, 262
  local s = skin()
  v.bossHead:SetText("Boss"); v.bossHead:SetTextColor(rgb(s.text)); v.bossHead:Show()
  local sel
  for _, g in ipairs(bosses) do if g.npc == hub.instBoss then sel = g end end
  sel = sel or bosses[1]
  local rh = 54
  local perPage = math.max(1, math.floor((H - 26) / (rh + 4)))
  hub.bossOff = math.min(hub.bossOff or 0, math.max(0, #bosses - perPage))
  local n = 0
  for i = (hub.bossOff or 0) + 1, math.min(#bosses, (hub.bossOff or 0) + perPage) do
    local g = bosses[i]
    n = n + 1
    local r = bossRow(v, n)
    r:ClearAllPoints(); r:SetSize(LW, rh); r:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -26 - (n - 1) * (rh + 4))
    r.npc, r.sel = g.npc, g == sel
    local ups, bestX = 0, nil
    for _, x in ipairs(g.items) do
      if x.wear and x.gain > 0.05 then ups = ups + 1 end
      if not bestX or (x.wear and x.gain > (bestX.gain or 0)) or (bestX.d.ilvl or 0) < (x.d.ilvl or 0) and not (bestX.wear and bestX.gain > 0.05) then bestX = x end
    end
    setBossPortrait(r.icon, g.npc, bestX and itemIcon(bestX.d.id) or nil)
    pcall(r.ring.SetVertexColor, r.ring, rgb(r.sel and accent() or s.border))
    r.name:SetText(g.name); r.name:SetTextColor(rgb(r.sel and accent() or s.text))
    r.sub:SetText(string.format("%d objet%s%s", #g.items, #g.items > 1 and "s" or "", ups > 0 and string.format(" · |cff59ff70%d pour toi|r", ups) or ""))
    r.sub:SetTextColor(rgb(s.muted))
    pcall(r.bg.SetColorTexture, r.bg, rgb(r.sel and s.hover or s.row))
    pcall(r.bar.SetColorTexture, r.bar, rgb(accent())); r.bar:SetShown(r.sel)
    r:Show()
  end
  moreHint(v, "left", 0, LW, n, #bosses, (hub.bossOff or 0) + 1)
  -- Bandeau
  local b = v.banner
  b:ClearAllPoints(); b:SetPoint("TOPLEFT", v, "TOPLEFT", RX, 0); b:SetSize(W - RX, 82)
  setInstArt(b.art, zid, W - RX, 82)
  edge(b, s.border)
  if not sel then
    b:Hide(); v.empty:SetText("Aucun boss connu ici."); v.empty:Show(); v:Show(); return
  end
  local items = keep(sel.items)
  table.sort(items, function(a, c)
    local ga, gc = a.wear and a.gain > 0.05, c.wear and c.gain > 0.05
    if ga ~= gc then return ga end
    if ga and a.gain ~= c.gain then return a.gain > c.gain end
    if (a.wear and true or false) ~= (c.wear and true or false) then return a.wear and true or false end
    return (a.d.ilvl or 0) > (c.d.ilvl or 0)
  end)
  local top = items[1] or sel.items[1]
  setBossPortrait(b.portrait, sel.npc, top and itemIcon(top.d.id) or nil)
  pcall(b.ring.SetVertexColor, b.ring, rgb(accent()))
  b.name:SetText(sel.name); b.name:SetTextColor(1, 0.86, 0.45)
  local ups = 0
  for _, x in ipairs(sel.items) do if x.wear and x.gain > 0.05 then ups = ups + 1 end end
  b.sub:SetText(string.format("%d objet%s%s", #sel.items, #sel.items > 1 and "s" or "", ups > 0 and string.format("  ·  |cff59ff70%d amélioration%s pour toi|r", ups, ups > 1 and "s" or "") or "  ·  rien pour ta spé"))
  b.sub:SetTextColor(0.85, 0.88, 0.92)
  b:Show()
  -- Butin en deux colonnes
  local gap, chh = 8, 50
  local cw = math.floor((W - RX - gap) / 2)
  local rowsVis = math.max(1, math.floor((H - 94 + gap) / (chh + gap)))
  local perPage = rowsVis * 2
  hub.lootOff = math.min(hub.lootOff or 0, math.max(0, math.ceil((#items - perPage) / 2)))
  local first = (hub.lootOff or 0) * 2 + 1
  n = 0
  for i = first, math.min(#items, first + perPage - 1) do
    local x = items[i]
    n = n + 1
    local c = lootCell(v, n)
    local col, row = (n - 1) % 2, math.floor((n - 1) / 2)
    c:ClearAllPoints(); c:SetSize(cw, chh); c:SetPoint("TOPLEFT", v, "TOPLEFT", RX + col * (cw + gap), -94 - row * (chh + gap))
    c.data = { id = x.d.id }
    local name, q = itemName(x.d.id)
    local qc = QCOLOR[q or x.d.q or 1] or QCOLOR[1]
    c.icon:SetTexture(itemIcon(x.d.id))
    pcall(c.qb.SetColorTexture, c.qb, qc[1], qc[2], qc[3], 0.9)
    c.name:SetText(name); c.name:SetTextColor(qc[1], qc[2], qc[3])
    local slotTxt = x.d.loc and _G[x.d.loc] or nil
    local sub
    if C_Item and C_Item.GetItemInfoInstant then
      local ok, _, _, subType = pcall(C_Item.GetItemInfoInstant, x.d.id)
      if ok and ns.isStr(subType) and subType ~= "" and subType ~= slotTxt then sub = subType end
    end
    local parts = {}
    if ns.isStr(slotTxt) then parts[#parts + 1] = slotTxt end
    if sub then parts[#parts + 1] = sub end
    parts[#parts + 1] = "iLvl " .. (x.d.ilvl or 0)
    local subLine = table.concat(parts, ", ")
    if not x.wear then subLine = subLine .. " · |cff999999autre classe|r"
    elseif not ns:IsOpen(x.d) then subLine = subLine .. " · |cffff8000" .. ns.OpenDateText(x.d) .. "|r" end
    c.sub:SetText(subLine); c.sub:SetTextColor(rgb(s.muted))
    if x.wear and x.gain > 0.05 then c.gain:SetText(string.format("+%.0f %%", x.pct)); c.gain:SetTextColor(0.35, 1, 0.45); c.gain:Show() else c.gain:Hide() end
    pcall(c.bg.SetColorTexture, c.bg, rgb(s.row))
    c:Show()
  end
  moreHint(v, "right", RX, W - RX, n, #items, first)
  if #items == 0 then v.empty:ClearAllPoints(); v.empty:SetPoint("TOPLEFT", v, "TOPLEFT", RX + 4, -100); v.empty:SetText(hub.instMine and "Rien chez ce boss n'améliore ta spé." or "Aucun objet connu."); v.empty:Show() end
  v:Show()
end


-- Vue « quêtes » : liste à gauche (état, niveau, qui la donne), détail et récompenses à droite
local QSTATE = {
  log = { "Dans ton journal", { 1, 0.82, 0 }, "Interface\\GossipFrame\\ActiveQuestIcon" },
  ok = { "À prendre", { 0.35, 1, 0.45 }, "Interface\\GossipFrame\\AvailableQuestIcon" },
  pre = { "Quête préalable à faire", { 1, 0.6, 0.25 }, "Interface\\GossipFrame\\AvailableQuestIcon" },
  low = { "Niveau trop bas", { 1, 0.4, 0.4 }, "Interface\\GossipFrame\\AvailableQuestIcon" },
  done = { "Rendue", { 0.55, 0.58, 0.62 }, "Interface\\RaidFrame\\ReadyCheck-Ready" },
}
local function questRow(v, i)
  local r = v.questRows[i]
  if r then return r end
  r = CreateFrame("Button", nil, v)
  r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetAllPoints()
  r.bar = r:CreateTexture(nil, "ARTWORK"); r.bar:SetPoint("TOPLEFT"); r.bar:SetPoint("BOTTOMLEFT"); r.bar:SetWidth(3)
  r.icon = r:CreateTexture(nil, "ARTWORK", nil, 1); r.icon:SetSize(18, 18); r.icon:SetPoint("LEFT", 10, 0)
  r.name = text(r, "GameFontHighlight", 12, "medium"); r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, 4); r.name:SetPoint("RIGHT", r, "RIGHT", -8, 0)
  pcall(r.name.SetWordWrap, r.name, false)
  r.sub = text(r, "GameFontHighlightSmall", 11); r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2); r.sub:SetPoint("RIGHT", r, "RIGHT", -8, 0)
  pcall(r.sub.SetWordWrap, r.sub, false)
  r:SetScript("OnEnter", function(self) if not self.sel then pcall(self.bg.SetColorTexture, self.bg, rgb(skin().hover)) end end)
  r:SetScript("OnLeave", function(self) if not self.sel then pcall(self.bg.SetColorTexture, self.bg, rgb(skin().row)) end end)
  r:SetScript("OnClick", function(self) hub.instQuest = self.qid; hub.lootOff = 0; ns:ShowHub("instances") end)
  v.questRows[i] = r
  return r
end

local function drawInstQuests(v, zid, quests, keep)
  hideHints(v)
  for _, c in ipairs(v.cards) do c:Hide() end
  for _, r in ipairs(v.bossRows) do r:Hide() end
  for _, r in ipairs(v.questRows) do r:Hide() end
  for _, c in ipairs(v.loot) do c:Hide() end
  v.empty:Hide(); v.qinfo:Hide()
  local W = v:GetWidth(); if not (ns.isNum(W) and W > 100) then W = BODY_W end
  local H = v:GetHeight(); if not (ns.isNum(H) and H > 100) then H = 440 end
  H = H - 20 -- place pour l'indication de défilement
  local LW, RX = 250, 262
  local s = skin()
  local done = 0
  for _, q in ipairs(quests) do if q.done then done = done + 1 end end
  v.bossHead:SetText(string.format("Quêtes  |cff9a9a9a%d/%d rendues|r", done, #quests)); v.bossHead:SetTextColor(rgb(s.text)); v.bossHead:Show()
  local sel
  for _, q in ipairs(quests) do if q.qid == hub.instQuest then sel = q end end
  sel = sel or quests[1]
  local rh = 40
  local perPage = math.max(1, math.floor((H - 26) / (rh + 3)))
  hub.bossOff = math.min(hub.bossOff or 0, math.max(0, #quests - perPage))
  local n = 0
  for i = (hub.bossOff or 0) + 1, math.min(#quests, (hub.bossOff or 0) + perPage) do
    local q = quests[i]
    n = n + 1
    local r = questRow(v, n)
    r:ClearAllPoints(); r:SetSize(LW, rh); r:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -26 - (n - 1) * (rh + 3))
    r.qid, r.sel = q.qid, q == sel
    local st = QSTATE[q.state] or QSTATE.ok
    r.icon:SetTexture(st[3]); pcall(r.icon.SetDesaturated, r.icon, q.state == "low" or q.state == "pre")
    r.name:SetText(q.name); r.name:SetTextColor(rgb(r.sel and accent() or (q.done and s.muted or s.text)))
    local ups = 0
    for _, x in ipairs(q.items or {}) do if x.wear and x.gain > 0.05 then ups = ups + 1 end end
    r.sub:SetText(string.format("%sniv. %d|r%s%s%s", q.state == "low" and "|cffff6666" or "", q.level or 0,
      (q.chain and q.step) and string.format("  ·  étape %d/%d", q.step, #q.chain) or "",
      q.npcName and ("  ·  " .. q.npcName) or "", ups > 0 and "  ·  |cff59ff70récompense pour toi|r" or ""))
    r.sub:SetTextColor(rgb(s.muted))
    pcall(r.bg.SetColorTexture, r.bg, rgb(r.sel and s.hover or s.row))
    pcall(r.bar.SetColorTexture, r.bar, rgb(accent())); r.bar:SetShown(r.sel)
    r:Show()
  end
  moreHint(v, "left", 0, LW, n, #quests, (hub.bossOff or 0) + 1)
  local b = v.banner
  b:ClearAllPoints(); b:SetPoint("TOPLEFT", v, "TOPLEFT", RX, 0); b:SetSize(W - RX, 82)
  setInstArt(b.art, zid, W - RX, 82)
  edge(b, s.border)
  if not sel then
    b:Hide(); v.empty:ClearAllPoints(); v.empty:SetPoint("TOPLEFT", v, "TOPLEFT", 4, -30)
    v.empty:SetText("Aucune quête connue pour cette instance."); v.empty:Show(); v:Show(); return
  end
  local st = QSTATE[sel.state] or QSTATE.ok
  b.portrait:SetTexture(st[3]); pcall(b.portrait.SetTexCoord, b.portrait, 0, 1, 0, 1)
  pcall(b.ring.SetVertexColor, b.ring, rgb(st[2]))
  b.name:SetText(sel.name); b.name:SetTextColor(1, 0.86, 0.45)
  b.sub:SetText(string.format("|cff%02x%02x%02x%s|r  ·  niveau %d%s", math.floor(st[2][1] * 255), math.floor(st[2][2] * 255), math.floor(st[2][3] * 255), st[1], sel.level or 0,
    (sel.req or 0) > 0 and ("  ·  requis " .. sel.req) or ""))
  b.sub:SetTextColor(0.85, 0.88, 0.92)
  b:Show()
  -- Détail : qui la donne, préalables, objectif
  local lines = {}
  if sel.npcName then
    local z = sel.npcZone and ns.ZoneName and ns.ZoneName(sel.npcZone)
    lines[#lines + 1] = "|cff9a9a9aDonnée par|r  " .. sel.npcName .. (z and ("  (" .. z .. ")") or "")
  end
  if sel.preNames and #sel.preNames > 0 then
    local t = {}
    for _, p in ipairs(sel.preNames) do t[#t + 1] = (p.done and "|cff59ff70" or "|cffff9a40") .. p.name .. "|r" end
    lines[#lines + 1] = "|cff9a9a9aAvant|r  " .. table.concat(t, ", ")
  end
  if sel.chain and sel.step then
    local done = 0
    for _, c in ipairs(sel.chain) do if c.done then done = done + 1 end end
    local t = {}
    for _, c in ipairs(sel.chain) do
      t[#t + 1] = (c.cur and "|cffffd100► " or (c.done and "|cff59ff70✓ " or "|cff8a8f98")) .. c.name .. "|r"
    end
    lines[#lines + 1] = string.format("|cff9a9a9aSuite de quêtes|r  étape %d sur %d  ·  %d faite%s", sel.step, #sel.chain, done, done > 1 and "s" or "")
    lines[#lines + 1] = table.concat(t, "  ›  ")
  end
  if ns.isStr(sel.obj) and sel.obj ~= "" then lines[#lines + 1] = "|cff9a9a9aObjectif|r  " .. sel.obj end
  v.qinfo:ClearAllPoints(); v.qinfo:SetPoint("TOPLEFT", v, "TOPLEFT", RX + 4, -94); v.qinfo:SetWidth(W - RX - 8)
  v.qinfo:SetText(table.concat(lines, "\n")); v.qinfo:SetTextColor(rgb(s.text)); v.qinfo:Show()
  local th = v.qinfo:GetStringHeight(); th = (ns.isNum(th) and th > 0) and th or (#lines * 16)
  -- Récompenses
  local items = keep(sel.items or {})
  local y0 = 94 + th + 14
  local gap, chh = 8, 50
  local cw = math.floor((W - RX - gap) / 2)
  local rowsVis = math.max(1, math.floor((H - y0 + gap) / (chh + gap)))
  n = 0
  for i = 1, math.min(#items, rowsVis * 2) do
    local x = items[i]
    n = n + 1
    local c = lootCell(v, n)
    local col, row = (n - 1) % 2, math.floor((n - 1) / 2)
    c:ClearAllPoints(); c:SetSize(cw, chh); c:SetPoint("TOPLEFT", v, "TOPLEFT", RX + col * (cw + gap), -y0 - row * (chh + gap))
    c.data = { id = x.d.id }
    local name, q = itemName(x.d.id)
    local qc = QCOLOR[q or x.d.q or 1] or QCOLOR[1]
    c.icon:SetTexture(itemIcon(x.d.id)); pcall(c.qb.SetColorTexture, c.qb, qc[1], qc[2], qc[3], 0.9)
    c.name:SetText(name); c.name:SetTextColor(qc[1], qc[2], qc[3])
    local slotTxt = x.d.loc and _G[x.d.loc] or nil
    c.sub:SetText((ns.isStr(slotTxt) and (slotTxt .. ", ") or "") .. "iLvl " .. (x.d.ilvl or 0) .. (x.wear and "" or " · |cff999999autre classe|r"))
    c.sub:SetTextColor(rgb(s.muted))
    if x.wear and x.gain > 0.05 then c.gain:SetText(string.format("+%.0f %%", x.pct)); c.gain:SetTextColor(0.35, 1, 0.45); c.gain:Show() else c.gain:Hide() end
    pcall(c.bg.SetColorTexture, c.bg, rgb(s.row))
    c:Show()
  end
  if #items == 0 then
    v.empty:ClearAllPoints(); v.empty:SetPoint("TOPLEFT", v, "TOPLEFT", RX + 4, -y0)
    v.empty:SetText("|cff9a9a9aPas de récompense d'équipement connue.|r"); v.empty:Show()
  end
  v:Show()
end

PAGE_FUNCS.instances = function()
  clearToolbar()
  if hub.instSel then
    -- Fiche d'une instance, façon journal des donjons : onglets Boss / Quêtes / Butin, boss choisi à gauche de son butin
    local zid = hub.instSel
    local info = ns.INSTANCE_INFO[zid]
    local groups = ns:InstanceContent(zid)
    local bosses, quests = {}, {}
    for _, g in ipairs(groups) do if g.kind == "boss" then bosses[#bosses + 1] = g else quests[#quests + 1] = g end end
    -- Boss d'abord (plus gros butin en tête), monstres sans nom à la fin
    local function upCount(items) local n = 0 for _, x in ipairs(items) do if x.wear and x.gain > 0.05 then n = n + 1 end end return n end
    hub.pageTitle:SetText(ns.InstanceName(zid))
    local lvl = info and (info[1] == info[2] and tostring(info[1]) or (info[1] .. "-" .. info[2])) or "?"
    local open = true
    for _, x in ipairs(ns:InstanceList()) do if x.zid == zid then open = x.open; if not x.open then lvl = lvl .. " · " .. ns.OpenDateText(x.date) end end end
    hub.pageSub:SetText(string.format("%s · niveau %s · %d joueurs · %d boss · %d quêtes. En vert : ce qui t'améliore pour ta spé.",
      (ns.INSTANCES[zid] == 2 or (info and info[3] > 5)) and "Raid" or "Donjon", lvl, info and info[3] or 5, #bosses, math.max(#quests, (ns:InstanceQuestCount(zid)))))
    toolButton(1, "← Instances", 90, function() hub.instSel = false; hub.instBoss = false; resetScroll(); ns:ShowHub("instances") end)
    local tabs = { { "boss", "Boss (" .. #bosses .. ")" }, { "quests", "Quêtes (" .. math.max(#quests, (ns:InstanceQuestCount(zid))) .. ")" }, { "loot", "Tout le butin" } }
    for i, t in ipairs(tabs) do
      toolButton(i + 1, t[2], 80, function() hub.instTab = t[1]; hub.instBoss = false; hub.instQuest = false; hub.bossOff, hub.lootOff = 0, 0; resetScroll(); ns:ShowHub("instances") end, hub.instTab == t[1])
    end
    toolButton(#tabs + 2, "Pour moi", 70, function() hub.instMine = not hub.instMine; ns:ShowHub("instances") end, hub.instMine)
    local function keep(items)
      if not hub.instMine then return items end
      local f = {}
      for _, x in ipairs(items) do if x.wear and x.gain > 0.05 then f[#f + 1] = x end end
      return f
    end
    local list = {}
    if hub.instTab == "quests" then
      hub.scroll:Hide()
      for _, r in ipairs(hub.rows) do r:Hide() end
      hub.instView = hub.instView or buildInstView(hub)
      drawInstQuests(hub.instView, zid, ns:InstanceQuests(zid), keep)
      do return end
      for _, q in ipairs(quests) do
        local items = keep(q.items)
        if #items > 0 or not hub.instMine then
          local inLog = C_QuestLog and C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(q.qid)
          list[#list + 1] = { header = q.name .. (q.done and "  ·  faite" or (inLog and "  ·  dans ton journal" or "")), count = #items }
          itemEntries(list, items, 12, "Récompense · ")
        end
      end
    elseif hub.instTab == "loot" then
      local all = {}
      for _, g in ipairs(groups) do for _, x in ipairs(keep(g.items)) do x.from = g.name; all[#all + 1] = x end end
      table.sort(all, function(a, b)
        if a.wear ~= b.wear then return a.wear end
        if a.gain ~= b.gain then return a.gain > b.gain end
        return a.d.ilvl > b.d.ilvl
      end)
      for i, x in ipairs(all) do
        if i > 200 then break end
        itemEntries(list, { x }, 1, x.from .. " · ")
      end
    elseif (hub.instTab or "boss") == "boss" then
      hub.scroll:Hide()
      for _, r in ipairs(hub.rows) do r:Hide() end
      hub.instView = hub.instView or buildInstView(hub)
      drawInstBosses(hub.instView, zid, bosses, keep)
      return
    elseif hub.instBoss then
      -- Butin d'un boss
      for _, g in ipairs(bosses) do
        if g.npc == hub.instBoss then
          list[#list + 1] = { title = "← Tous les boss", quality = 1, icon = "Interface\\Icons\\INV_Misc_Bone_Skull_02", sub = g.name,
            onClick = function() hub.instBoss = false; resetScroll(); ns:ShowHub("instances") end }
          list[#list + 1] = { header = g.name, count = #keep(g.items) }
          itemEntries(list, keep(g.items), 60)
        end
      end
    else
      -- Liste des boss : nombre d'objets, améliorations, meilleur gain
      for _, g in ipairs(bosses) do
        local ups, best = upCount(g.items), 0
        for _, x in ipairs(g.items) do if x.wear and x.gain > best then best = x.gain end end
        if ups > 0 or not hub.instMine then
          list[#list + 1] = { key = "boss:" .. g.npc, title = g.name, quality = 1, icon = "Interface\\Icons\\INV_Misc_Bone_Skull_02",
            titleColor = ups > 0 and { 0.3, 1, 0.4 } or nil,
            sub = string.format("%d objet%s · %d pour toi", #g.items, #g.items > 1 and "s" or "", ups),
            right = ups > 0 and string.format("+%.1f", best) or "", rightColor = { 0.12, 1, 0.2 },
            right2 = ups > 0 and "meilleur gain" or "",
            tip = "Clic : butin de ce boss",
            onClick = function() hub.instBoss = g.npc; resetScroll(); ns:ShowHub("instances") end }
        end
      end
    end
    showRows(list, hub.instMine and "Rien ici n'améliore ta spé." or "Aucun objet connu ici.")
    return
  end
  hub.pageTitle:SetText("Donjons et raids")
  hub.pageSub:SetText("Niveaux, ouverture et objets qui t'améliorent. Clic : butin par boss et quêtes.")
  local filters = { { "level", "À mon niveau" }, { "d", "Donjons" }, { "r", "Raids" }, { "soon", "À venir" } }
  for i, f in ipairs(filters) do
    toolButton(i, f[2], 80, function() hub.instFilter = f[1]; hub.instOff = 0; resetScroll(); ns:ShowHub("instances") end, hub.instFilter == f[1])
  end
  local lvl = UnitLevel("player") or 60
  local list, cards = {}, {}
  local q = hub.query and ns.Fold(hub.query) or ""
  for _, x in ipairs(ns:InstanceList()) do
    local keep
    if hub.instFilter == "level" then keep = x.open and lvl >= x.min - 3 and lvl <= x.max + 3
    elseif hub.instFilter == "d" then keep = not x.raid
    elseif hub.instFilter == "r" then keep = x.raid
    else keep = not x.open end
    if keep and (q == "" or ns.Fold(x.name):find(q, 1, true)) then list[#list + 1] = instanceEntry(x); cards[#cards + 1] = x end
  end
  if hub.instFilter == "r" or hub.instFilter == "soon" then
    for _, a in ipairs(ns.ANNOUNCED_RAIDS or {}) do
      list[#list + 1] = { key = "ann:" .. a.name, title = a.name, quality = 1, titleColor = { 1, 0.55, 0.2 }, icon = INST_ICON.soon,
        sub = string.format("Raid · %d joueurs · %s · %s", a.size, a.where, ns.OpenDateText(a.date)),
        right2 = "butin pas encore dans les fichiers du jeu" }
    end
  end
  -- Raids annoncés sans butin : liste classique ; sinon les cartes illustrées
  if #list == #cards and #cards > 0 then
    hub.scroll:Hide()
    for _, r in ipairs(hub.rows) do r:Hide() end
    hub.instView = hub.instView or buildInstView(hub)
    drawInstCards(hub.instView, cards)
    return
  end
  showRows(list, hub.instFilter == "level" and "Aucune instance à ton niveau." or "Aucune instance.")
end

---------------------------------------------------------------------------
-- Objets des prochaines mises à jour
---------------------------------------------------------------------------
PAGE_FUNCS.upcoming = function()
  clearToolbar()
  hub.pageTitle:SetText("Prochaines mises à jour")
  hub.pageSub:SetText("Objets des prochaines mises à jour que ta classe pourra porter, avec leur gain.")
  toolButton(1, "Seulement mes améliorations", 180, function() hub.upMine = not hub.upMine; resetScroll(); ns:ShowHub("upcoming") end, hub.upMine)
  local list = {}
  local cur, n = nil, 0
  for _, x in ipairs(ns:UpcomingItems()) do
    if not hub.upMine or x.gain > 0.05 then
      if x.d.date ~= cur then
        cur = x.d.date
        list[#list + 1] = { header = (cur == ns.LATER_DATE) and "Prochaine mise à jour (date non annoncée)" or ("Ouverture " .. ns.OpenDateText(cur)) }
        n = 0
      end
      n = n + 1
      if n <= 120 then
        local e = { id = x.d.id, sub = "niv. " .. (x.d.req or 1) .. " · " .. ns:SourceText(x.d) }
        if x.gain > 0.05 then
          e.right, e.rightColor, e.right2, e.pct = string.format("+%.1f", x.gain), { 0.12, 1, 0.2 }, string.format("+%.0f %%", x.pct), x.pct
        end
        list[#list + 1] = e
      end
    end
  end
  showRows(list, "Rien d'annoncé qui t'améliore pour l'instant.")
end

---------------------------------------------------------------------------
-- Monstres rares vus (toi et ta guilde)
---------------------------------------------------------------------------
PAGE_FUNCS.rares = function()
  clearToolbar()
  hub.pageTitle:SetText("Monstres rares et trésors")
  hub.rareTab = hub.rareTab or "zone"
  hub.rareOpen = hub.rareOpen or {}
  local function tab(i, key, label)
    toolButton(i, label, 90, function() hub.rareTab = key; ns:ShowHub("rares") end, hub.rareTab == key)
  end
  local seenN = 0
  for _ in pairs(ns:RareLog()) do seenN = seenN + 1 end
  tab(1, "zone", "Ma zone"); tab(2, "level", "Mon niveau"); tab(3, "all", "Tous"); tab(4, "seen", "Vus (" .. seenN .. ")")
  toolButton(5, ns:Opt("rareAlert") and "Alertes activées" or "Alertes coupées", 120, function()
    ns.opts.rareAlert = not ns.opts.rareAlert; ns:ShowHub("rares") end, nil)
  toolButton(6, ns:Opt("rareShare") and "Partage guilde activé" or "Partage guilde coupé", 120, function()
    ns.opts.rareShare = not ns.opts.rareShare; ns:ShowHub("rares") end, nil)
  fitToolbar()
  if hub.rareTab ~= "seen" then
    local rares = ns:RareList(hub.rareTab)
    local total = 0
    for _ in pairs(ns.RARES_DB or {}) do total = total + 1 end
    hub.pageSub:SetText(string.format("%d rares sur %d. Clic : butin, positions et repère sur la carte. En vert : ce qui t'améliore.", #rares, total))
    local log = ns:RareLog()
    local list, lastZone = {}, nil
    for _, r in ipairs(rares) do
      local zn = ns:RareZoneName(r)
      if hub.rareTab ~= "zone" and zn ~= lastZone then
        local n = 0
        for _, o in ipairs(rares) do if ns:RareZoneName(o) == zn then n = n + 1 end end
        list[#list + 1] = { header = zn, count = n }
        lastZone = zn
      end
      local ups = ns:UpgradesAmong(table.concat(r.drops, ","), 3)
      local seen = log[r.id] or log[tostring(r.id)]
      local isOpen = hub.rareOpen[r.id]
      local lvl = r.lo == r.hi and tostring(r.lo) or (r.lo .. "-" .. r.hi)
      local e = { key = "rdb:" .. r.id, title = r.name, quality = 1, noWish = true,
        titleColor = r.rank == 2 and { 1, 0.5, 0.15 } or { 0.85, 0.85, 0.85 },
        icon = r.rank == 2 and "Interface\\Icons\\INV_Misc_Head_Dragon_Bronze" or "Interface\\Icons\\Ability_Hunter_SniperShot",
        sub = string.format("%s · niv. %s · %s · %d position%s%s", r.rank == 2 and "Rare élite" or "Rare", lvl, zn, #r.pts, #r.pts > 1 and "s" or "",
          seen and (" · |cff40ff40vu " .. (seen.n or 1) .. " fois|r") or ""),
        right = ups[1] and string.format("+%.1f", ups[1].gain) or (#r.drops > 0 and (#r.drops .. " objets") or ""),
        rightColor = ups[1] and { 0.3, 1, 0.4 } or nil,
        right2 = ups[1] and string.format("+%.0f %% · %d pour toi", ups[1].pct, #ups) or (isOpen and "" or "détail"),
        tipLines = r.en ~= r.name and { "Nom anglais : " .. r.en, "Clic : butin, positions et repère sur la carte." } or { "Clic : butin, positions et repère sur la carte." },
        onClick = function()
          hub.rareOpen[r.id] = not hub.rareOpen[r.id]
          if hub.rareOpen[r.id] then ns:RareWaypoint(r, 1) end
          ns:ShowHub("rares")
        end }
      list[#list + 1] = e
      if isOpen then
        local pts = {}
        for i, p in ipairs(r.pts) do if i <= 6 then pts[#pts + 1] = string.format("%.1f, %.1f", p[1], p[2]) end end
        list[#list + 1] = { title = "    Positions connues", quality = 1, noWish = true, icon = "Interface\\Icons\\INV_Misc_Map_01",
          sub = table.concat(pts, "  ·  ") .. (#r.pts > 6 and "  …" or ""), right2 = "repère : 1re position",
          onClick = function() ns:RareWaypoint(r, 1) end }
        local gains = {}
        for _, x in ipairs(ns:UpgradesAmong(table.concat(r.drops, ","), 99)) do gains[x.d.id] = x end
        for _, d in ipairs(r.drops) do
          local g = gains[d]
          list[#list + 1] = { id = d, key = "rdrop:" .. r.id .. ":" .. d, quality = 1, icon = itemIcon(d),
            titleItem = d, titlePrefix = "    ", title = "    " .. ns:ItemLinkOrName(d), sub = g and string.format("|cff40ff40amélioration pour ta spé : %+.1f (%+.0f %%)|r", g.gain, g.pct) or "butin",
            right = g and string.format("+%.1f", g.gain) or "", rightColor = g and { 0.3, 1, 0.4 } or nil }
        end
        if #r.drops == 0 then list[#list + 1] = { title = "    Butin : rien de notable connu (objets communs).", quality = 1, noWish = true } end
      end
    end
    showRows(list, hub.rareTab == "zone" and "Aucun rare connu sur cette carte. Essaie « Mon niveau » ou « Tous »." or "Aucun rare.")
    return
  end
  hub.pageSub:SetText("Rares vus, du plus récent au plus ancien. Ta guilde reçoit tes alertes avec la position.")
  local rows = {}
  for key, r in pairs(ns:RareLog()) do rows[#rows + 1] = { key = key, r = r } end
  table.sort(rows, function(a, b) return (a.r.t or 0) > (b.r.t or 0) end)
  local list = {}
  for _, x in ipairs(rows) do
    local r = x.r
    local npc = tonumber(x.key)
    local loot = npc and ns.NPC_LOOT and ns.NPC_LOOT[npc]
    local ups = loot and ns:UpgradesAmong(loot, 1) or {}
    local pos = (r.x and r.y) and string.format(" (%.1f, %.1f)", r.x, r.y) or ""
    list[#list + 1] = { key = "rare:" .. tostring(x.key), title = r.name or "?", quality = 1, titleColor = { 1, 0.55, 0.2 },
      icon = "Interface\\Icons\\INV_Misc_Head_Dragon_Bronze",
      sub = (r.zone or "?") .. pos .. (r.by and (" · signalé par " .. r.by) or "") .. " · vu " .. (r.n or 1) .. " fois",
      right = r.t and date("%d/%m %H:%M", r.t) or "", right2 = ups[1] and string.format("butin : +%.0f %%", ups[1].pct) or "",
      id = nil, tip = ups[1] and ("Butin utile : " .. ns:ItemLinkOrName(ups[1].d.id)) or nil }
  end
  local tr = {}
  for _, r in pairs(ns.db.treasures or {}) do tr[#tr + 1] = r end
  table.sort(tr, function(a, b) return (a.t or 0) > (b.t or 0) end)
  if #tr > 0 then
    list[#list + 1] = { header = "Trésors et coffres vus", count = #tr }
    for i, r in ipairs(tr) do
      if i > 60 then break end
      list[#list + 1] = { title = r.name, quality = 1, titleColor = { 1, 0.82, 0 }, icon = "Interface\\Icons\\INV_Box_02",
        sub = (r.zone or "?") .. ((r.x and r.y) and string.format(" (%.1f, %.1f)", r.x, r.y) or "") .. " · vu " .. (r.n or 1) .. " fois",
        right = r.t and date("%d/%m %H:%M", r.t) or "" }
    end
  end
  showRows(list, "Aucun rare vu pour l'instant. L'alerte se déclenche toute seule.")
end

---------------------------------------------------------------------------
-- Sacs et banques de tous tes personnages
---------------------------------------------------------------------------
PAGE_FUNCS.bags = function()
  clearToolbar()
  hub.pageTitle:SetText("Sacs et banque")
  hub.pageSub:SetText("Or, place libre et objets de tes personnages (sacs et banque). Les infobulles disent qui possède quoi.")
  toolButton(1, "Trier les sacs", 100, function() ns:SortBags() end)
  toolButton(2, "Trier la banque", 110, function() ns:SortBank() end)
  if ns.HasGuildBank and IsInGuild and IsInGuild() then
    toolButton(3, ns:IsBankAlt() and "Ce perso est la banque de guilde (oui)" or "Ce perso est la banque de guilde", 200,
      function() ns:ToggleBankAlt(); ns:ShowHub("bags") end, ns:IsBankAlt())
  end
  pcall(ns.ScanInventory, ns)
  local list = {}
  local chars = {}
  for who, r in pairs(ns:Inventories()) do chars[#chars + 1] = { who = who, r = r } end
  table.sort(chars, function(a, b) return (a.r.money or 0) > (b.r.money or 0) end)
  local totalMoney = 0
  for _, c in ipairs(chars) do totalMoney = totalMoney + (c.r.money or 0) end
  list[#list + 1] = { header = "Personnages", count = ns.MoneyText(totalMoney) }
  for _, c in ipairs(chars) do
    local r = c.r
    list[#list + 1] = { key = "char:" .. c.who, title = ns.ShortName(c.who), titleColor = classColor(r.class), icon = classIcon(r.class), quality = 1,
      sub = string.format("Sacs : %d / %d libres%s", r.free or 0, r.size or 0,
        r.bankSize and string.format(" · banque : %d / %d libres (vue le %s)", r.bankFree or 0, r.bankSize, date("%d/%m", r.bankT or 0)) or " · banque : pas encore vue"),
      right = ns.MoneyText(r.money or 0), right2 = r.t and ("vu le " .. date("%d/%m %H:%M", r.t)) or "" }
  end
  local q = hub.query or ""
  if q ~= "" then
    local found = ns:SearchInventories(q)
    list[#list + 1] = { header = "Objets trouvés", count = #found }
    for i, x in ipairs(found) do
      if i > 150 then break end
      local parts = {}
      for _, c in ipairs(ns:ItemCounts(x.id)) do
        parts[#parts + 1] = ns.ShortName(c.who) .. " " .. (c.bags + c.bank + c.worn)
      end
      local gb = ns:GuildBankCount(x.id)
      if gb > 0 then parts[#parts + 1] = "guilde " .. gb end
      list[#list + 1] = { id = x.id, sub = table.concat(parts, " · ") }
    end
  else
    list[#list + 1] = { header = "Tape un nom d'objet dans la recherche pour le retrouver sur tous tes personnages" }
  end
  showRows(list)
end

-- Banque de guilde : contenu, historique des dépôts et retraits, bilan par membre
GUILD_TABS.bank = function()
  local b = ns:GBank()
  local list = {}
  local q = hub.query and ns.Fold(hub.query) or ""
  if hub.gbView == "content" then
    local merged = {}
    for src, c in pairs(b.contents) do
      for id, n in pairs(c.items or {}) do
        local m = merged[id] or { n = 0, where = {} }
        m.n = m.n + n; m.where[#m.where + 1] = src
        merged[id] = m
      end
      list[#list + 1] = { title = src, quality = 1, icon = "Interface\\Icons\\INV_Misc_Bag_10_Blue",
        sub = "Vu le " .. date("%d/%m %H:%M", c.t or 0), right = ns.MoneyText(c.money or 0) }
    end
    local ids = {}
    for id, m in pairs(merged) do
      local name = itemName(id) or ""
      if q == "" or ns.Fold(name):find(q, 1, true) then ids[#ids + 1] = { id = id, m = m, name = name } end
    end
    table.sort(ids, function(a, c) return a.name < c.name end)
    list[#list + 1] = { header = "Objets", count = #ids }
    for _, x in ipairs(ids) do list[#list + 1] = { id = x.id, sub = table.concat(x.m.where, ", "), right = "×" .. x.m.n } end
    return list, "La banque est vide ou pas encore vue : ouvre-la une fois (ou connecte le personnage banque)."
  elseif hub.gbView == "members" then
    for _, r in ipairs(ns:GuildBankTotals()) do
      if q == "" or ns.Fold(r.who):find(q, 1, true) then
        list[#list + 1] = { title = ns.ShortName(r.who), quality = 1, icon = "Interface\\Icons\\INV_Misc_Coin_02",
          sub = string.format("Dépôts : %d objets, %s · Retraits : %d objets, %s", r.depItems, ns.MoneyText(r.depMoney), r.wdItems, ns.MoneyText(r.wdMoney)),
          right = r.last > 0 and date("%d/%m", r.last) or "" }
      end
    end
    return list, "Aucune opération notée."
  end
  for i = #b.log, 1, -1 do
    local e = b.log[i]
    local what = e.money and ns.MoneyText(e.money) or ((e.item and (itemName(e.item) or ("objet " .. e.item)) or "?") .. " ×" .. (e.qty or 1))
    if q == "" or ns.Fold((e.who or "") .. " " .. what):find(q, 1, true) then
      local dep = e.kind == "deposit" or e.kind == "depositSummary"
      list[#list + 1] = { id = e.item, title = e.item and nil or what, quality = 1,
        icon = e.money and "Interface\\Icons\\INV_Misc_Coin_01" or nil,
        sub = string.format("%s · %s · %s%s", ns.ShortName(e.who or "?"), ns.GBANK_KINDS[e.kind] or e.kind or "?", e.via or "",
          e.tab and (" · onglet " .. e.tab) or ""),
        right = (dep and "+" or "-") .. (e.money and ns.MoneyText(e.money) or ("×" .. (e.qty or 1))),
        rightColor = dep and { 0.3, 1, 0.4 } or { 1, 0.45, 0.45 }, right2 = date("%d/%m %H:%M", e.t or 0) }
      if #list >= 300 then break end
    end
  end
  return list, "Aucun dépôt ni retrait noté. Ouvre la banque de guilde, ou connecte le personnage banque (note de guilde « banque »)."
end

PAGE_FUNCS.guild = function()
  hub.gtab = hub.gtab or "overview"
  if hub.gtab == "avail" then hub.gtab, hub.gEvView = "events", "avail" end
  local g = ns.GuildKey()
  hub.pageTitle:SetText("Guilde" .. (g and (" · " .. (GetGuildInfo("player") or "")) or ""))
  clearToolbar()
  if not g then
    hub.pageSub:SetText("")
    showText("Tu n'es pas dans une guilde.\n\nL'espace guilde partage automatiquement, entre les membres qui ont l'addon : personnages et rerolls, classes, spés, rôles, iLvl, métiers et recettes, accès (clés, harmonisations), disponibilités et inscriptions aux sorties.")
    return
  end
  local x = 0
  for i, t in ipairs(guildOnly() and {} or GTABS) do
    toolButton(i, t[2], #t[2] * 6 + 18, function()
      -- « Export » ouvre seulement la fenêtre de copie : l'onglet affiché ne change pas
      hub.gtab = t[1]; hub.query = nil; hub.gMember = false; resetScroll(); ns:ShowHub("guild")
    end, hub.gtab == t[1])
    x = i
  end
  local tab = hub.gtab
  if tab == "overview" then
    toolButton(x + 1, "Tous niveaux", 100, function() hub.gAllLevels = not hub.gAllLevels; ns:ShowHub("guild") end, hub.gAllLevels)
    toolButton(x + 2, "Exporter", 80, function() ns:ShowText("Export de la guilde", "Ctrl+C pour copier, puis colle dans le site ou un tableur", ns:GuildExport()) end)
  elseif tab == "members" and hub.gMember then
    toolButton(x + 1, "← Retour à la liste", 130, function() hub.gMember = false; resetScroll(); ns:ShowHub("guild") end)
  elseif tab == "members" then
    local label = "iLvl"
    for _, s in ipairs(SORTS) do if s[1] == hub.gSort then label = s[2] end end
    toolButton(x + 1, "Tri : " .. label, 80, function()
      local idx = 1
      for i, s in ipairs(SORTS) do if s[1] == hub.gSort then idx = i end end
      hub.gSort = SORTS[idx % #SORTS + 1][1]
      ns:ShowHub("guild")
    end)
    if hub.gFilter then
      toolButton(x + 2, "× " .. filterLabel(hub.gFilter), 90, function() hub.gFilter = false; resetScroll(); ns:ShowHub("guild") end)
    end
  elseif tab == "crafts" and not guildOnly() then
    for i, v in ipairs({ { "list", "Par métier" }, { "spec", "Spécialités" }, { "cd", "Recharges" } }) do
      toolButton(x + i, v[2], 90, function() hub.gCraftView = v[1]; hub.query = nil; resetScroll(); ns:ShowHub("guild") end, (hub.gCraftView or "list") == v[1])
    end
  elseif tab == "gear" then
    toolButton(x + 1, "Niveau 60 seulement", 130, function() hub.gGearAll = not hub.gGearAll; ns:ShowHub("guild") end, not hub.gGearAll)
  elseif tab == "events" then
    toolButton(x + 1, "Sorties", 70, function() hub.gEvView = "list"; resetScroll(); ns:ShowHub("guild") end, (hub.gEvView or "list") == "list")
    toolButton(x + 2, "Disponibilités", 100, function() hub.gEvView = "avail"; resetScroll(); ns:ShowHub("guild") end, hub.gEvView == "avail")
    if ns:IsOfficer() then toolButton(x + 3, "+ Nouvelle sortie", 120, function()
      editPopup("WFO_GUILD_EVENT", "Nouvelle sortie : raid, jour, heure, note\nEx. : MC samedi 21h Sur Discord · BWL 19/12 20h30", function(t) ns:GuildCreateEvent(t) end)
    end) end
  elseif tab == "tasks" then
    if ns:IsOfficer() then toolButton(x + 1, "+ Nouvelle tâche", 120, function()
      editPopup("WFO_GUILD_TASK", "Nouvelle tâche : ce qu'il faut faire et l'objectif\nEx. : Farmer [Lotus noir] 40  (maj-clic sur un objet pour le lier)", function(t) ns:GuildCreateTask(t) end)
    end) end
  elseif tab == "bank" then
    for i, v in ipairs({ { "log", "Historique" }, { "content", "Contenu" }, { "members", "Par membre" } }) do
      toolButton(x + i, v[2], 80, function() hub.gbView = v[1]; resetScroll(); ns:ShowHub("guild") end, (hub.gbView or "log") == v[1])
    end
  elseif tab == "me" then
    local rec = ns:UpdateMyRecord()
    toolButton(x + 1, "Tank", 46, function() ns:SetMyRole("T") end, rec.role == "T")
    toolButton(x + 2, "Soin", 46, function() ns:SetMyRole("H") end, rec.role == "H")
    toolButton(x + 3, "DPS", 42, function() ns:SetMyRole("D") end, rec.role == "D")
  end
  if tab == "me" then
    hub.pageSub:SetText("Ta fiche partagée avec la guilde. « Principal » : clic sur le bouton ci-dessous depuis ton personnage principal.")
    toolButton(x + 4, "Principal", 70, function() ns:SetMain(); ns:ShowHub("guild") end)
  else
    hub.pageSub:SetText(({ members = "Un joueur par ligne (principal, rerolls au survol). Clic : sa fiche. Recherche en haut pour trouver un nom. Sans l'addon : en bas.",
      events = hub.gEvView == "avail" and "Clique sur les cases pour indiquer quand tu es disponible. Les chiffres : joueurs disponibles et rôles."
        or "Clic sur une sortie pour t'inscrire : Présent → Peut-être → Absent. Survol : qui vient.",
      crafts = ({ spec = "Spécialisations de métier de la guilde : qui fait les objets réservés à une spécialisation.",
        cd = "Temps de recharge des artisans (transmutations, étoffe lunaire, tamis à sel…) : prêts d'abord." })[hub.gCraftView or "list"]
        or "Artisans par métier, du plus haut niveau au plus bas. Tape un objet dans la recherche en haut pour savoir qui le fabrique.",
      gear = "Équipement des membres avec l'addon : niveau d'objet, avancement vers le meilleur possible, pièces sans enchantement ou renfort. Clic : sa fiche.",
      att = "Clés et harmonisations des personnages niveau 55+, avec l'étape atteinte. Clic : ta chaîne · clic droit : corriger ton statut.",
      tasks = "Tâches publiées par les officiers. Clic : indiquer combien tu as apporté. La barre montre l'avancement de la guilde.",
      bank = "Dépôts et retraits : banque de guilde et personnage banque (courrier, échanges). Envoyé au site." })[tab] or "")
  end
  if not GUILD_TABS[tab] then hub.gtab, tab = "overview", "overview" end
  local fn = (tab == "events" and hub.gEvView == "avail") and GUILD_TABS.avail
    or (tab == "crafts" and hub.gCraftView == "spec" and GUILD_TABS.specs)
    or (tab == "crafts" and hub.gCraftView == "cd" and GUILD_TABS.cds) or GUILD_TABS[tab]
  local list, empty = fn()
  showRows(list or {}, empty)
end

-- Auto-inspection de l'affichage : après chaque page affichée, les textes coupés, débordant de la fenêtre
-- ou posés sans largeur sont notés dans WFO_DB.uiAudit (lu hors du jeu pour corriger la mise en page)
local function pageKey()
  local k = hub.page or "?"
  if hub.page == "guild" then k = k .. ":" .. tostring(hub.gtab) .. (hub.gtab == "bank" and (":" .. tostring(hub.gbView)) or "")
  elseif hub.page == "instances" then k = k .. (hub.instSel and (":" .. tostring(hub.instSel) .. ":" .. tostring(hub.instTab)) or ":liste")
  elseif hub.page == "talents" then k = k .. ":" .. tostring(hub.talTab)
  elseif hub.page == "profs" then k = k .. ":" .. tostring(hub.profSel) end
  return k
end
local function auditLayout(err)
  if not (ns.db and hub and hub:IsShown()) then return end
  local L, R, T, B = hub:GetLeft(), hub:GetRight(), hub:GetTop(), hub:GetBottom()
  if not (L and R) then return end
  local issues, n = {}, 0
  for fs in pairs(allTexts) do
    if fs.IsVisible and fs:IsVisible() then
      local t = fs:GetText()
      if type(t) == "string" and t ~= "" and t ~= " " then
        n = n + 1
        local plain = t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "¤")
        local need, w = fs:GetStringWidth() or 0, fs:GetWidth() or 0
        local okT, trunc = pcall(function() return fs:IsTruncated() end)
        local kind
        if okT and trunc then kind = "coupé"
        elseif w > 0 and need > w + 2 and (fs.GetNumLines and fs:GetNumLines() or 1) <= 1 then kind = "coupé" end
        local fl, fr, ft, fb = fs:GetLeft(), fs:GetRight(), fs:GetTop(), fs:GetBottom()
        -- Lignes de liste défilées hors de vue : rognées par le défilement, pas un défaut
        local offscreen = ft and (fb > T or ft < B)
        if offscreen then kind = nil
        elseif not kind and fl and (fl < L - 1 or fr > R + 1) then kind = "hors fenêtre" end
        if kind and #issues < 60 then
          issues[#issues + 1] = string.format("%s | %s | besoin %.0f / place %.0f | x=%.0f y=%.0f",
            kind, plain:sub(1, 90), need, w, (fl or 0) - L, T - (ft or 0))
        end
      end
    end
  end
  local db = ns.db
  db.uiAudit = db.uiAudit or {}
  db.uiAudit[pageKey()] = { t = time(), texts = n, issues = issues, err = err and tostring(err) or nil,
    size = string.format("%.0fx%.0f", R - L, T - B) }
end
-- Toute erreur de l'inspection est gardée aussi (sinon un rapport absent ne dit rien)
local function safeAudit(e)
  local ok, why = pcall(auditLayout, e)
  if ns.db then ns.db.uiAuditErr = (not ok) and tostring(why) or nil; ns.db.uiAuditRun = (ns.db.uiAuditRun or 0) + 1 end
end
ns.HubAudit = function() safeAudit() end
ns._auditLayout = auditLayout

---------------------------------------------------------------------------
-- Ouverture
---------------------------------------------------------------------------
function ns:ShowHub(page)
  if not hub then
    hub = build()
    -- Première ouverture : polices personnalisées pas encore prêtes, textes reposés ensuite
    if C_Timer then for _, d in ipairs({ 0.2, 1, 3 }) do C_Timer.After(d, function() pcall(refreshFonts) end) end end
    -- TEMPORAIRE (diagnostic d'affichage) : état des textes 4 s après la première ouverture
  end
  if page and page ~= hub.page then hub.query = nil; hub.selKey = false; resetScroll() end
  if type(page) == "string" and page:sub(1, 2) == "g:" then
    local t = page:sub(3)
    local sub = ({ crafts = "list", specs = "spec", cds = "cd" })[t]
    if sub then hub.gCraftView = sub; t = "crafts" end
    hub.gtab, hub.query, hub.gMember = t, nil, false
    page = "guild"
  end
  -- Guilde seulement : seules la guilde et les réglages existent
  if guildOnly() and page ~= nil and page ~= "guild" and page ~= "settings" then page = "guild" end
  hub.page = page or hub.page or (guildOnly() and "guild" or "home")
  if guildOnly() and hub.page ~= "guild" and hub.page ~= "settings" then hub.page = "guild" end
  hub.detailOn = DETAIL_PAGES[hub.page] ~= nil
  -- Liste des instances : pas de panneau de détail (il sert au butin d'une instance)
  if hub.page == "instances" and (not hub.instSel or (hub.instTab or "boss") ~= "loot") then hub.detailOn = false end
  hub.detailEmpty = DETAIL_PAGES[hub.page] or false
  for _, c in ipairs(hub.cards) do c:Hide() end
  if hub.grid then hub.grid:Hide() end
  hub.armory:Hide()
  if hub.talGrid then hub.talGrid:Hide() end
  if hub.instView then hub.instView:Hide() end
  if slotMenu then slotMenu:Hide() end
  if ns._CloseChoiceMenu then ns._CloseChoiceMenu() end
  hub.scroll:Show()
  hub.detailShown = hub.detailOn and (hub.page == "gear" or hub.selKey) and true or false
  if hub.detailShown then hub.detail:Show() else hub.detail:Hide() end
  placeList(LIST_TOP)
  local profile = self:GetProfile()
  if guildOnly() then
    hub.subtitle:SetText((UnitName("player") or "") .. "  ·  " .. ((GetGuildInfo and GetGuildInfo("player")) or "sans guilde"))
    hub.profileText:SetText("")
    for k, fb in ipairs(hub.footerButtons) do if k < #hub.footerButtons then fb:Hide() else fb:Show() end end
    local last = hub.footerButtons[#hub.footerButtons]
    if last then last:ClearAllPoints(); last:SetPoint("LEFT", PAD - 10, 0) end
  else
    hub.subtitle:SetText((UnitName("player") or "") .. "  ·  " .. profile.name)
    hub.profileText:SetText("Profil : " .. profile.name)
    for k, fb in ipairs(hub.footerButtons) do
      fb:Show()
      if k > 1 then fb:ClearAllPoints(); fb:SetPoint("LEFT", hub.footerButtons[k - 1], "RIGHT", 2, 0) end
    end
  end
  -- Recherche de l'en-tête : texte de la page et invite adaptée
  local sb = hub.searchBox
  if sb:GetText() ~= (hub.query or "") then sb:SetText(hub.query or "") end
  sb.hint:SetText(((hub.page == "guild" and hub.gtab == "bank") and SEARCH_HINTS.guildBank) or SEARCH_HINTS[searchTarget()] or SEARCH_HINTS.lookup)
  applySkin()
  updateBadges()
  if not hub:IsShown() then hub:Show(); if hub.Raise then hub:Raise() end end
  local ok, err = pcall(PAGE_FUNCS[hub.page])
  -- Ligne choisie disparue de la liste : panneau refermé, liste reposée en pleine largeur
  if ok and hub.detailShown and hub.page ~= "gear" and not hub.selData then
    hub.selKey, hub.detailShown = false, false
    hub.detail:Hide(); placeList(LIST_TOP)
    ok, err = pcall(PAGE_FUNCS[hub.page])
  end
  if not ok then
    if ns.LogError then pcall(ns.LogError, ns, err) end
    showText("Cette page n'a pas pu s'afficher. Tape /reload ; si ça recommence, tape /wfo erreurs et envoie le message.\n\n|cff808080" .. tostring(err) .. "|r")
  end
  pcall(fitToolbar)
  -- Auto-inspection après pose des polices (la largeur des textes n'est juste qu'une fois affichés)
  if C_Timer then
    hub.auditToken = (hub.auditToken or 0) + 1
    local tok, e = hub.auditToken, (not ok) and err or nil
    C_Timer.After(0.5, function() if hub.auditToken == tok then safeAudit(e) end end)
    -- Captures de mise au point (/wfo captures) : une image 1 s après chaque changement de page ou d'onglet
    -- (fonction Screenshot() du jeu, comme la touche Impr. écran ; plafonnée par session)
    local opts = ns.db and ns.db.opts
    if opts and opts.devShots and Screenshot then
      local key = pageKey()
      C_Timer.After(1, function()
        if hub.auditToken ~= tok or not hub:IsShown() then return end
        if key == hub.lastShot and (GetTime() - (hub.lastShotT or 0)) < 2 then return end
        if (hub.shots or 0) >= 80 then return end
        hub.lastShot, hub.lastShotT, hub.shots = key, GetTime(), (hub.shots or 0) + 1
        pcall(Screenshot)
      end)
    end
  end
  -- Textes reposés juste après l'affichage (chiffres invisibles si la police n'était pas prête)
  if C_Timer and not hub.fontPending then
    hub.fontPending = true
    C_Timer.After(0.15, function() hub.fontPending = false; pcall(refreshFonts) end)
  end
  -- Détail : la ligne choisie si elle est toujours dans la liste (la page Équipement gère le sien)
  if hub.detailShown and hub.page ~= "gear" then
    if hub.selData then showDetail(hub.selData) else setDetail(nil) end
  end
end

-- Diagnostic d'affichage (/wfo diag) : état des textes de l'accueil et du menu
function ns:HubDiag()
  if not hub then ns.Print("Ouvre d'abord /wfo.") return end
  local function d(label, fs)
    if not fs then ns.Print(label .. " : absent") return end
    local f, sz = fs:GetFont()
    local r, g, b, a = fs:GetTextColor()
    local p1, _, p2, x, y = fs:GetPoint(1)
    ns.Print(string.format("%s : [%s] visible=%s largeur=%.0f police=%s %s alpha=%.2f couleur=%.1f,%.1f,%.1f,%.1f point=%s %s %.0f,%.0f",
      label, tostring(fs:GetText()), tostring(fs:IsVisible()), fs:GetStringWidth() or -1, tostring(f):match("[^\\]+$") or "?", tostring(sz),
      fs:GetEffectiveAlpha() or -1, r or -1, g or -1, b or -1, a or -1, tostring(p1), tostring(p2), x or 0, y or 0))
  end
  for i = 1, 4 do d("case " .. i, hub.cards[i] and hub.cards[i].value) end
  for i, t in ipairs(hub.navSections) do d("section " .. i, t) end
  local b = hub.navButtons.upgrades
  if b then d("pastille", b.badge.text); ns.Print("pastille cadre : visible=" .. tostring(b.badge:IsVisible()) .. " largeur=" .. tostring(b.badge:GetWidth())) end
end

function ns:ToggleHub()
  if hub and hub:IsShown() then hub:Hide() else self:ShowHub() end
end

function ns:IsHubShown() return hub and hub:IsShown() end

-- Mise à jour de la page affichée (seulement si la fenêtre est ouverte ; « only » = cette page seulement)
function ns:RefreshHub(only)
  if not (hub and hub:IsShown()) then return end
  if only and hub.page ~= only then return end
  self:ShowHub(hub.page)
end

-- Changement de thème : la fenêtre existante est repeinte (la recréer laissait l'ancienne en mémoire, WoW ne
-- détruisant jamais un cadre) ; page, filtres et onglets sont gardés
function ns:RebuildHub()
  self:ShowHub(hub and hub.page)
end

-- Noms d'objets reçus du serveur : on remplit à nouveau ce qui est affiché, sans recalculer la page
function ns:RefreshHubItems()
  if not (hub and hub:IsShown()) then return end
  for _, r in ipairs(hub.rows) do
    if r:IsShown() and r.data then fillRow(r, r.data) end
  end
  if hub.page == "gear" then updateArmory()
  elseif hub.detailShown and hub.selData then showDetail(hub.selData) end
end
