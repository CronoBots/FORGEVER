-- Discussion (ConfortBase.lua) : « Cacher la discussion » ne cache ni ne remontre jamais les fenêtres du jeu (Hide/Show
-- depuis l'addon : sa zone de saisie passait au nom de FORGEVER, et une commande tapée ensuite, /cast ou /use, pouvait
-- être bloquée) ; elles deviennent transparentes, souris coupée, et retrouvent leur état. Taille du texte : sans la
-- fonction du jeu (FCF_SetChatWindowFontSize).
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
NOW = 1000
function GetTime() return NOW end
InCombatLockdown = function() return false end
IsShiftKeyDown = function() return false end
hooksecurefunc = function(a, b, c)
  if type(a) == "string" then local old = _G[a]; _G[a] = function(...) local r = old(...); b(...); return r end
  else local old = a[b]; a[b] = function(...) local r = old(...); c(...); return r end end
end
ChatFrameUtil = { ActivateChat = function() end }
NUM_CHAT_WINDOWS = 2
-- Fenêtres du jeu : toute fenêtre cachée ou montrée par l'addon est notée
local TOUCHED = {}
local function gameFrame(name, parent)
  local f = MockFrame.new(name)
  f._shown, f._alpha, f._mouse, f._wheel, f._kids = true, 1, true, false, {}
  if parent then rawset(f, "_parent", parent); table.insert(parent._kids, f) end
  f.Show = function() TOUCHED[#TOUCHED + 1] = "Show " .. name end
  f.Hide = function() TOUCHED[#TOUCHED + 1] = "Hide " .. name end
  f.IsShown = function(s) return s._shown end
  f.SetAlpha = function(s, a) s._alpha = a end
  f.GetAlpha = function(s) return s._alpha end
  f.IsMouseEnabled = function(s) return s._mouse end
  f.EnableMouse = function(s, v) s._mouse = v and true or false end
  f.IsMouseWheelEnabled = function(s) return s._wheel end
  f.EnableMouseWheel = function(s, v) s._wheel = v and true or false end
  f.GetChildren = function(s) return table.unpack(s._kids) end
  f.IsProtected = function() return false end
  return f
end
ChatFrame1 = gameFrame("ChatFrame1"); ChatFrame1._wheel = true; ChatFrame1._id = 1
ChatFrame1Tab = gameFrame("ChatFrame1Tab")
ChatFrame1ButtonFrame = gameFrame("ChatFrame1ButtonFrame", ChatFrame1)
local channel = gameFrame("ChatFrameChannelButton", ChatFrame1ButtonFrame)
local guarded = gameFrame("ProtegeDuJeu", ChatFrame1ButtonFrame); guarded.IsProtected = function() return true end
ChatFrame1EditBox = gameFrame("ChatFrame1EditBox", ChatFrame1)
ChatFrame2 = gameFrame("ChatFrame2"); ChatFrame2._shown = false; ChatFrame2._id = 2
GeneralDockManager = gameFrame("GeneralDockManager")
QuickJoinToastButton = gameFrame("QuickJoinToastButton")

ns = LoadAddon("FORGEVER")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()

-- Cacher
ns:SetConfort("chatHide", true); RunTimers()
ns:ToggleChat()
check("cachée : fenêtre, onglet, barre d'onglets et bouton du groupe transparents", ns.ChatHidden() and ChatFrame1._alpha == 0
  and ChatFrame1Tab._alpha == 0 and GeneralDockManager._alpha == 0 and QuickJoinToastButton._alpha == 0)
check("… ce qui est dans la fenêtre suit sa transparence (zone de saisie, boutons) sans être touché", ChatFrame1EditBox._alpha == 1 and ChatFrame1ButtonFrame._alpha == 1)
check("… souris coupée partout (fenêtre, molette, boutons, zone de saisie)", not ChatFrame1._mouse and not ChatFrame1._wheel and not channel._mouse
  and not ChatFrame1EditBox._mouse and not ChatFrame1Tab._mouse)
check("… jamais sur un cadre protégé du jeu", guarded._mouse)
check("… une fenêtre déjà fermée n'est pas touchée", ChatFrame2._alpha == 1 and ChatFrame2._mouse)
check("… aucune fenêtre du jeu cachée par l'addon", #TOUCHED == 0, table.concat(TOUCHED, ", "))
-- Le jeu change l'onglet pendant ce temps : il garde ce que le jeu a choisi
ChatFrame1Tab:SetAlpha(0.4)
ns:ToggleChat()
check("remontrée : tout revient comme avant", not ns.ChatHidden() and ChatFrame1._alpha == 1 and GeneralDockManager._alpha == 1
  and QuickJoinToastButton._alpha == 1 and ChatFrame1._mouse and ChatFrame1._wheel and channel._mouse and ChatFrame1EditBox._mouse)
check("… l'onglet garde l'état que le jeu lui a donné entre-temps", ChatFrame1Tab._alpha == 0.4)
check("… aucune fenêtre du jeu montrée par l'addon", #TOUCHED == 0, table.concat(TOUCHED, ", "))
-- Touche Entrée (le jeu ouvre la zone de saisie) : la discussion revient
ns:ToggleChat(); ChatFrameUtil.ActivateChat()
check("touche Entrée : la discussion revient", not ns.ChatHidden() and ChatFrame1._alpha == 1 and ChatFrame1._mouse and #TOUCHED == 0)

-- Taille du texte : comme le jeu, sans sa fonction
FCF_SetChatWindowFontSize = function() error("fonction du jeu appelée par l'addon") end
local FONT, SIZES = {}, {}
for _, cf in ipairs({ ChatFrame1, ChatFrame2 }) do
  cf._font = { "Fonts\\ARIALN.TTF", 14, "" }
  cf.GetFont = function(s) return s._font[1], s._font[2], s._font[3] end
  cf.SetFont = function(s, file, size, flags) s._font = { file, size, flags }; FONT[#FONT + 1] = size end
end
SetChatWindowSize = function(id, size) SIZES[id] = size end
ns:SetConfort("chatFont", 18); RunTimers()
check("taille 18 : chaque fenêtre, et la taille gardée par le jeu", ChatFrame1._font[2] == 18 and ChatFrame2._font[2] == 18 and SIZES[1] == 18 and SIZES[2] == 18,
  tostring(ChatFrame1._font[2]) .. " " .. tostring(SIZES[1]))
ns:SetConfort("chatFont", 0); RunTimers()
check("« Du jeu » : la taille d'avant revient", ChatFrame1._font[2] == 14 and SIZES[1] == 14, tostring(ChatFrame1._font[2]))

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("=== DISCUSSION OK ===") end
