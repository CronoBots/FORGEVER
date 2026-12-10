-- Menu de « Mon personnage » : 14 entrées au lieu de 19. Pages proches regroupées sous une entrée, en onglets à
-- droite du titre (Améliorations · Progression · Objets à venir ; Talents · Sorts à apprendre ; Tous les objets ·
-- Liste de souhaits ; Donjons et raids · Harmonisations). Section « Compte » fixée en bas. Lignes plus hautes.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local function clean(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

ns:ShowHub("home")
local hub = WFOHubFrame
local function entries()
  local n = 0
  for _ in pairs(hub.navButtons) do n = n + 1 end
  return n
end
-- Onglets affichés : « Nom » ou « Nom* » pour celui ouvert
local function tabs()
  if not hub.groupTabs:IsShown() then return "" end
  local t = {}
  for _, b in ipairs(hub.groupTabs.buttons) do
    if b:IsShown() then t[#t + 1] = clean(b.text._text) .. (b.active and "*" or "") end
  end
  return table.concat(t, " | ")
end
local function sections()
  local t = {}
  for _, s in ipairs(hub.navSections) do t[#t + 1] = clean(s._text) end
  return table.concat(t, " / ")
end

-- 1) Le menu
-- (page Familier retirée le 09/12/2026 : 13 entrées)
check("14 entrées pour un chasseur (19 avant, Confort ajouté depuis)", entries() == 14)
check("plus d'entrée Progression, Objets à venir, Sorts à apprendre, Liste de souhaits, Harmonisations",
  not hub.navButtons.progress and not hub.navButtons.upcoming and not hub.navButtons.trainer and not hub.navButtons.wish
  and not hub.navButtons.attune)
check("entrées regroupées : Améliorations, Talents, Tous les objets, Donjons et raids", hub.navButtons.upgrades
  and hub.navButtons.talents and clean(hub.navButtons.lookup.label._text) == "Tous les objets" and hub.navButtons.instances)
check("sections : Mon personnage / Objets / Activités (« Monde » ne contenait que les donjons)", sections() == "Mon personnage / Objets / Activités")
check("lignes du menu de 30 px et plus (23 avant)", hub.navButtons.home.navRowH >= 30 and hub.navButtons.profs.navRowH >= 30)
check("Mes personnages et Réglages fixés en bas, sous un filet", hub.navButtons.chars.pinned and hub.navButtons.settings.pinned
  and not hub.navButtons.home.pinned and #hub.navSeps == 1)
check("pas d'onglets sur une page seule (tableau de bord)", tabs() == "")

-- 2) Onglets des pages regroupées
ns:ShowHub("upcoming")
check("Objets à venir (/wfo avenir) : onglets d'Améliorations", tabs() == "BiS | Progression | Objets à venir*")
check("entrée « Améliorations » allumée sur ses onglets", hub.navButtons.upgrades.bar:IsShown() and not hub.navButtons.home.bar:IsShown())
local b2 = hub.groupTabs.buttons[2]
b2._scripts.OnClick(b2)
check("clic sur l'onglet Progression", hub.page == "progress" and tabs() == "BiS | Progression* | Objets à venir")
hub.navButtons.upgrades._scripts.OnClick(hub.navButtons.upgrades)
check("clic sur l'entrée : la page BiS", hub.page == "upgrades" and tabs():find("^BiS%*") ~= nil)
ns:ShowHub("wish")
check("Liste de souhaits : onglet de Tous les objets", tabs() == "Tous les objets | Liste de souhaits*" and hub.navButtons.lookup.bar:IsShown())
check("page Tous les objets renommée (plus « Recherche »)", (function() ns:ShowHub("lookup"); return clean(hub.pageTitle._text) == "Tous les objets" end)())
ns:ShowHub("attune")
check("Harmonisations : onglet de Donjons et raids", tabs() == "Donjons et raids | Harmonisations*")
ns:ShowHub("instances")
check("liste des donjons : onglets", tabs() == "Donjons et raids* | Harmonisations")

-- 3) Compteurs : les sorts à apprendre sur « Talents » et sur leur onglet
ns:ShowHub("trainer")
local n = hub.pageCounts and hub.pageCounts.trainer
print("  sorts à apprendre :", n, "·", tabs())
check("sorts à apprendre comptés", type(n) == "number" and n > 0)
check("pastille de « Talents » = sorts à apprendre", hub.navButtons.talents.badge:IsShown()
  and clean(hub.navButtons.talents.badge.text._text) == (n > 99 and "99+" or tostring(n)))
check("onglet « Sorts à apprendre (n) »", tabs() == "Talents | Sorts à apprendre (" .. (n > 99 and "99+" or tostring(n)) .. ")*")
ns:ToggleWish(19019)
ns:ShowHub("lookup")
check("liste de souhaits : total sur son onglet, pas sur l'entrée", tabs() == "Tous les objets* | Liste de souhaits (1)"
  and not hub.navButtons.lookup.badge:IsShown())

-- 4) Réglages › Pages du menu : les onglets se masquent aussi
local function shown()
  local keys = {}
  for _, r in ipairs(hub.rows) do
    if r._shown and not r.isHead and r.data and r.data.key then keys[r.data.key] = r.data end
  end
  return keys
end
ns:ShowHub("settings:perso")
local keys = shown()
check("onglets dans Pages du menu", keys["page:progress"] and keys["page:upcoming"] and keys["page:trainer"] and keys["page:wish"]
  and keys["page:attune"] and clean(keys["page:upcoming"].sub) == "Onglet de la page « Améliorations »")
keys["page:upcoming"].onClick()
ns:ShowHub("upgrades")
check("onglet masqué : retiré de la barre", tabs() == "BiS* | Progression")
ns:ShowHub("upcoming")
check("ouvert quand même par commande : son onglet revient le temps de la visite", tabs() == "BiS | Progression | Objets à venir*")
ns:ShowHub("settings:perso"); keys = shown()
keys["page:upcoming"].onClick()
-- Page de l'entrée masquée : ses onglets reviennent en entrées du menu
ns:ShowHub("settings:perso"); keys = shown()
keys["page:lookup"].onClick()
check("Tous les objets masquée : la liste de souhaits revient dans le menu", hub.navButtons.wish ~= nil and hub.navButtons.lookup == nil)
ns:ShowHub("wish")
check("… sans barre d'onglets, entrée allumée", tabs() == "" and hub.navButtons.wish.bar:IsShown())
ns:ShowHub("settings:perso"); keys = shown()
keys["page:lookup"].onClick()
check("réaffichée", hub.navButtons.lookup ~= nil and hub.navButtons.wish == nil and entries() == 14)

-- 5) Menu de la guilde : horizontal, sous la bannière (détail : test_guild_menu.lua) ; retour : le menu de gauche
ns:ShowHub("g:members")
check("guilde : menu horizontal, celui de gauche caché", hub.navGuild and hub.topNav._shown and not hub.nav._shown)
ns:ShowHub("wish")
check("retour côté personnage : menu de gauche, onglets", not hub.navGuild and hub.nav._shown and not hub.topNav._shown
  and entries() == 14 and tabs():find("^Tous les objets | ") ~= nil)

print(fails == 0 and "MENU OK" or (fails .. " ÉCHEC(S)"))
if fails > 0 then os.exit(1) end
