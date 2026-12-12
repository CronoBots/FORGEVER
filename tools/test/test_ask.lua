-- Questions à l'écran : notre fenêtre, jamais celles du jeu (StaticPopup), dont la trace bloquait ensuite des actions
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local shown = 0
StaticPopupDialogs = setmetatable({}, { __newindex = function(t, k, v) shown = shown + 1; rawset(t, k, v) end })
StaticPopup_Show = function() shown = shown + 1 end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(c, m) print((c and "OK     " or "ÉCHEC  ") .. m); if not c then fails = fails + 1 end end
local got
ns.Ask({ text = "Supprimer ?", onAccept = function(t) got = "oui" end, onCancel = function() got = "non" end })
local f = _G.FORGEVERQuestion
check(f and f:IsShown(), "fenêtre affichée")
f.ok:GetScript("OnClick")(f.ok)
check(got == "oui" and not f:IsShown(), "Oui : action faite, fenêtre fermée")
ns.Ask({ text = "Nom :", edit = "  Liste  ", onAccept = function(t) got = t end })
f.edit:GetScript("OnEnterPressed")(f.edit)
check(got == "Liste", "case à remplir : texte rendu sans espaces (" .. tostring(got) .. ")")
got = nil
ns.Ask({ text = "Tâche", alt = "Supprimer", onAccept = function() got = "fini" end, onAlt = function() got = "suppr" end })
check(f.alt:IsShown(), "troisième bouton")
f.alt:GetScript("OnClick")(f.alt)
check(got == "suppr", "troisième bouton : son action")
ns.Ask({ text = "?", onCancel = function() got = "annulé" end })
f:Hide(); local oh = f:GetScript("OnHide"); if type(oh) == "function" and got ~= "annulé" then oh(f) end -- (le faux jeu ne lance pas OnHide)
check(got == "annulé", "fermée par Échap : comme Non")
check(shown == 0, "aucune fenêtre du jeu utilisée")
-- Fenêtre du jeu fermée seulement si elle est ouverte
local hid = 0
StaticPopup_Hide = function() hid = hid + 1 end
StaticPopup_Visible = function(w) return w == "DUEL_REQUESTED" end
ns.HidePopup("PARTY_INVITE"); ns.HidePopup("DUEL_REQUESTED")
check(hid == 1, "fenêtre du jeu fermée seulement quand elle est ouverte")
if fails > 0 then print("ÉCHEC : " .. fails) end
