-- Taper dans une zone de texte de la fenêtre ne doit jamais réveiller les raccourcis du jeu (signalé le 10/12/2026 :
-- « quand je suis dans guilde/recette, si je tape quelque chose ça active les raccourcis du jeu »). En jeu, une zone de
-- texte cachée, ou dans un cadre caché, perd le clavier ; la page se redessine 0,18 s après une lettre.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end

-- Clavier du jeu : parents retenus, cacher un cadre retire le clavier à la zone de texte qu'il contient
local FOCUS = false
local make = CreateFrame
function CreateFrame(kind, name, parent, ...)
  local f = make(kind, name, parent, ...)
  rawset(f, "_parent", parent)
  return f
end
local function holds(f)
  local x = FOCUS
  while x do if x == f then return true end x = rawget(x, "_parent") end
  return false
end
local hide = MockFrame.Hide
function MockFrame:ClearFocus() if FOCUS == self then FOCUS = false; local h = self._scripts.OnEditFocusLost; if h then h(self) end end end
function MockFrame:SetFocus() FOCUS = self; local h = self._scripts.OnEditFocusGained; if h then h(self) end end
function MockFrame:HasFocus() return FOCUS == self end
function MockFrame:Hide() hide(self); if FOCUS and holds(self) then FOCUS:ClearFocus() end end

ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()

-- Tape un texte lettre par lettre, en laissant la page se redessiner après chacune ; rend le nombre de lettres perdues
local function typeIn(box, word)
  local lost = 0
  for i = 1, #word do
    if FOCUS ~= box then lost = lost + 1
    else
      box:SetText(box:GetText() .. word:sub(i, i))
      box:GetScript("OnTextChanged")(box, true)
    end
    RunTimers()
  end
  return lost
end

for _, p in ipairs({ { "g:crafts", "Guilde › Recettes" }, { "profs", "Mon personnage › Métiers" } }) do
  ns:ShowHub(p[1]); RunTimers()
  local hub = WFOHubFrame
  local v = hub.craftView
  check(p[2] .. " : la recherche est affichée", v and v:IsShown() and v.mid:IsShown())
  v.search:SetFocus()
  local lost = typeIn(v.search, "agi")
  check(p[2] .. " : le clavier reste dans la recherche", lost == 0 and FOCUS == v.search, lost)
  check(p[2] .. " : tout le texte est là", v.search:GetText() == "agi", v.search:GetText())
  -- Données de la guilde reçues entre deux lettres : la page se redessine, la lettre tapée reste
  v.search:SetText("agil"); v.search:GetScript("OnTextChanged")(v.search, true)
  ns:ShowHub(hub.page)
  check(p[2] .. " : page redessinée pendant la frappe, rien de perdu", FOCUS == v.search and v.search:GetText() == "agil", v.search:GetText())
  RunTimers()
  check(p[2] .. " : puis la recherche part", (hub.side == "guild" and hub.query or hub.cbQuery) == "agil")
  -- En quittant la page, le cadre et le clavier s'en vont
  ns:ShowHub(hub.side == "guild" and "g:overview" or "home"); RunTimers()
  check(p[2] .. " : cadre caché et clavier rendu en changeant de page", not v:IsShown() and FOCUS == false)
end

-- Barre de recherche de la bannière, et réglages
ns:ShowHub("lookup"); RunTimers()
local hub = WFOHubFrame
local sb = hub.searchBox
sb:SetFocus()
check("recherche de la bannière : le clavier reste", typeIn(sb, "casque") == 0 and FOCUS == sb and sb:GetText() == "casque", sb:GetText())
ns:ShowHub("settings:perso"); RunTimers()
check("réglages affichés, métiers cachés", hub.settingsView:IsShown() and not hub.craftView:IsShown())
sb:SetFocus(); sb:SetText("")
check("réglages : le clavier reste dans la recherche", typeIn(sb, "minimap") == 0 and FOCUS == sb)
-- Une option à texte : un redessin de la page (par un événement du jeu) ne la ferme pas
do
  ns:ShowHub("settings:perso"); RunTimers()
  local e = make("EditBox"); rawset(e, "_parent", hub.settingsView)
  e:SetFocus()
  ns:ShowHub("settings"); RunTimers()
  check("réglages : zone de texte ouverte gardée pendant un redessin", FOCUS == e)
  ns:ShowHub("home"); RunTimers()
  check("réglages quittés : cadre caché", not hub.settingsView:IsShown() and FOCUS == false)
end
print(fails == 0 and "TOUT EST BON" or (fails .. " ÉCHEC(S)"))
if fails > 0 then os.exit(1) end
