-- Allègements du 29/12/2026 : ce qui travaillait encore pour rien pendant le jeu. Bête déjà regardée relue à chaque
-- survol ; marques de la minicarte relues à chaque rafale du jeu ; hauts faits revérifiés par la minuterie juste après un
-- événement ; position lue vingt fois par seconde dans une zone sans rien à montrer ; tables créées à chaque pas des
-- trajets ; fonction créée à chaque sort lancé (désenchantement) ; jauge de menace interrogée seul et sans familier ;
-- coup de grâce surveillé chez une classe qui n'en a pas ; fenêtre des jets redessinée quatre fois par seconde sans jet.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "MAGE", level = 60, faction = "Horde", name = "Test" }
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local now = 1000
GetTime = function() return now end
local tickers = {}
local realTicker = C_Timer.NewTicker
C_Timer.NewTicker = function(d, fn) local tk = { d = d, fn = fn, live = true }; function tk:Cancel() self.live = false end; tickers[#tickers + 1] = tk; return tk end
IsInInstance = function() return false end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()

-- 1) Bête déjà regardée ---------------------------------------------------------------------------------------------
do
  local U, fams, guid = {}, 0, ns.SafeGUID
  ns.SafeGUID = function(u) if u == "target" and U.npc then return "Creature-0-1-2-3-" .. U.npc .. "-0001" end return guid(u) end
  UnitPlayerControlled = function() return U.pet or false end
  UnitCreatureFamily = function() fams = fams + 1; return U.fam end
  local ul = UnitLevel
  UnitLevel = function(u) if u == "target" then return U.lvl end return ul(u) end
  ns.db.checked = ns.db.checked or {}
  U = { npc = 30, fam = "Araignée", lvl = 5 }; ns._CheckBeast("target")
  check("bête connue à son niveau : regardée une fois", fams == 1, fams)
  for _ = 1, 5 do ns._CheckBeast("target") end
  check("… survolée cinq fois de plus : plus rien demandé au jeu", fams == 1, fams)
  U = { npc = 30, fam = "Araignée", lvl = 9 }; ns._CheckBeast("target")
  check("… vue à un autre niveau : relue et notée", fams == 2 and ((ns.db.checked.beast or {})[30] or {}).hi == 9, fams)
  ns._CheckBeast("target")
  check("… puis plus relue à ce niveau", fams == 2, fams)
  fams = 0
  U = { npc = 999200, fam = nil, lvl = 20 }; ns._CheckBeast("target"); ns._CheckBeast("target"); ns._CheckBeast("target")
  check("créature sans famille (humanoïde…) : demandée une fois, jamais notée", fams == 1 and (ns.db.checked.beast or {})[999200] == nil, fams)
  fams = 0
  U = { npc = 999201, fam = "Loup", lvl = 33 }; ns._CheckBeast("target")
  check("bête inconnue : toujours notée", ((ns.db.checked.beast or {})[999201] or {}).lo == 33)
  ns._CheckBeast("target")
  check("… et plus relue ensuite", fams == 1, fams)
  -- (réponse cachée par le jeu : pas retenue comme « pas une bête », on redemandera)
  issecretvalue = function(v) return v == "caché" end
  fams = 0
  U = { npc = 999202, fam = "caché", lvl = 12 }; ns._CheckBeast("target"); ns._CheckBeast("target")
  check("famille cachée par le jeu : redemandée la fois suivante", fams == 2, fams)
  issecretvalue = nil
  UnitLevel, ns.SafeGUID = ul, guid
end

-- 2) Marques de la minicarte : une rafale du jeu, deux lectures -------------------------------------------------------
do
  local reads = 0
  C_VignetteInfo = { GetVignettes = function() reads = reads + 1; return {} end, GetVignetteInfo = function() return nil end }
  ns:SetConfort("rareAlert", true); RunTimers()
  reads = 0
  for _ = 1, 6 do FireEvent("VIGNETTES_UPDATED") end
  for _ = 1, 6 do FireEvent("VIGNETTE_MINIMAP_UPDATED", "x") end
  check("douze annonces d'affilée : lues tout de suite, une seule fois", reads == 1, reads)
  RunTimers()
  check("… puis une fois de plus pour ce qui est arrivé entre-temps", reads == 2, reads)
  RunTimers()
  check("… et plus rien ensuite", reads == 2, reads)
  local st = GetServerTime
  GetServerTime = function() return (st and st() or time()) + 2 end -- (la seconde suivante)
  FireEvent("VIGNETTES_UPDATED")
  check("annonce suivante : lue tout de suite", reads == 3, reads)
  RunTimers()
  check("… seule : pas de relecture derrière", reads == 3, reads)
  -- (un rare annoncé par sa marque est toujours signalé)
  local id = next(ns.RARES or {})
  if id then
    local seen = 0
    local real = ns.RareOf
    ns.RareOf = function(i) if i == id then seen = seen + 1 end return real(i) end
    C_VignetteInfo.GetVignettes = function() return { "g1" } end
    C_VignetteInfo.GetVignetteInfo = function() return { objectGUID = "Creature-0-1-2-3-" .. id .. "-0001", isDead = false } end
    FireEvent("VIGNETTES_UPDATED"); RunTimers()
    check("marque d'un rare : toujours reconnue", seen >= 1, seen)
    ns.RareOf = real
  end
  C_VignetteInfo.GetVignettes = function() return {} end
end

-- 3) Hauts faits : la minuterie ne refait pas ce qu'un événement vient de faire -----------------------------------------
do
  local tk
  for _, t in ipairs(tickers) do if t.d == 30 then tk = t end end
  check("hauts faits : une minuterie de 30 s", tk ~= nil)
  if tk and ns.ConfortRow and ns.ConfortRow("achievements") then
    ns:SetConfort("achievements", true); RunTimers()
    local runs, real = 0, ns.AchievementCheck
    ns.AchievementCheck = function(...) runs = runs + 1; return real(...) end
    now = now + 100; real()
    now = now + 5; tk.fn(tk)
    check("vérifiés il y a 5 s : la minuterie passe son tour", runs == 0, runs)
    now = now + 30; tk.fn(tk)
    check("… 30 s plus tard : elle vérifie", runs == 1, runs)
    now = now + 30; tk.fn(tk)
    check("… et la fois d'après aussi", runs == 2, runs)
    local combat = true
    InCombatLockdown = function() return combat end
    now = now + 30; tk.fn(tk)
    check("en combat : jamais", runs == 2, runs)
    InCombatLockdown = function() return false end
    ns.AchievementCheck = real
  end
end

-- 4) Désenchantement : rien à faire tant qu'aucun n'est en cours --------------------------------------------------------
do
  local parsed, real = 0, ns.LootMessage
  ns.LootMessage = function(...) parsed = parsed + 1; return real(...) end
  FireEvent("CHAT_MSG_LOOT", "Vous recevez le butin : [Truc]."); FireEvent("BAG_UPDATE_DELAYED")
  check("butin reçu sans désenchantement en cours : message non lu", parsed == 0, parsed)
  ns.LootMessage = real
end

-- 5) Jauge de menace : seul et sans familier, rien n'est demandé au jeu -------------------------------------------------
do
  local asked = 0
  IsInGroup = function() return false end
  local ue = UnitExists
  UnitExists = function(u) if u == "pet" then return false end return ue and ue(u) end
  UnitDetailedThreatSituation = function() asked = asked + 1; return false, 1, 40 end
  UnitIsPlayer = function() asked = asked + 1; return false end
  ns:SetConfort("threatBar", true); RunTimers()
  asked = 0
  for _ = 1, 10 do FireEvent("UNIT_THREAT_LIST_UPDATE", "nameplate1") end
  check("seul et sans familier : dix variations de menace, aucune question", asked == 0 and ns._ThreatBars.nameplate1 == nil, asked)
  ns:SetConfort("threatBar", false); RunTimers()
  UnitExists = ue
end

-- 6) Coup de grâce : une classe qui n'en a pas ne surveille rien --------------------------------------------------------
do
  local before = #tickers
  UnitExists = function() return true end
  UnitCanAttack = function() return true end
  UnitIsDeadOrGhost = function() return false end
  ns:SetConfort("executeKill", true); RunTimers()
  FireEvent("PLAYER_TARGET_CHANGED"); RunTimers()
  local fast = 0
  for i = before + 1, #tickers do if tickers[i].d == 0.2 and tickers[i].live then fast = fast + 1 end end
  check("mage avec une cible : aucune surveillance cinq fois par seconde", ns._Executes.MAGE == nil and fast == 0, fast)
  ns:SetConfort("executeKill", false); RunTimers()
end

-- 7) Fenêtre des jets ouverte à la demande, sans jet en cours : relue toutes les 2 s -------------------------------------
do
  local R = ns._Rolls
  if R and SlashCmdList and ns.ConfortRow("lootRolls") then
    ns:SetConfort("lootRolls", true); RunTimers()
  end
  if R and ns.ShowRolls then ns:ShowRolls() end
  local _, win = R.drops()
  if win then
    local draws, realPaint = 0, win.Paint
    rawset(win, "Paint", function(...) draws = draws + 1; return realPaint(...) end)
    local up = win:GetScript("OnUpdate")
    rawset(win, "wait", 0)
    for _ = 1, 7 do up(win, 0.25) end
    check("à la demande, sans jet : 1,75 s passées, pas redessinée", rawget(win, "still") == true and draws == 0, draws)
    up(win, 0.3)
    check("… redessinée au bout de 2 s", draws == 1, draws)
  else
    print("OK     fenêtre des jets : pas d'ouverture à la demande dans ce test")
  end
end

-- 8) Prix lus un par un : deux colonnes au lieu d'une petite table par objet ---------------------------------------------
do
  local d = ns:AHData()
  local t = time()
  -- (sauvegarde d'avant : l'ancienne forme est reprise telle quelle, puis disparaît)
  d.rp, d.rt = nil, nil
  d.reagents = { [2589] = { p = 120, t = t - 60 }, [2592] = { p = 300, t = t - 20 * 86400 }, [4306] = { p = 75 }, [1] = "abîmé" }
  local p, at = ns.AHReagent(d, 2589)
  check("ancienne sauvegarde : le prix et son heure sont repris", p == 120 and at == t - 60, tostring(p) .. " / " .. tostring(at))
  check("… l'ancienne forme a disparu, rangée en deux colonnes", d.reagents == nil and type(d.rp) == "table" and type(d.rt) == "table")
  check("… une entrée sans heure garde son prix, à l'heure zéro", select(2, ns.AHReagent(d, 4306)) == 0 and ns.AHReagent(d, 4306) == 75)
  check("… une entrée abîmée est laissée de côté, un objet inconnu ne renvoie rien", ns.AHReagent(d, 1) == nil and ns.AHReagent(d, 999999) == nil)
  local tables = 0
  for _, v in pairs(d.rp) do if type(v) == "table" then tables = tables + 1 end end
  for _, v in pairs(d.rt) do if type(v) == "table" then tables = tables + 1 end end
  check("… plus aucune petite table par objet", tables == 0, tables)
  -- (écriture, puis lecture par les prix affichés)
  ns.AHSetReagent(d, 3371, 444, t - 10)
  check("prix écrit : relu avec son heure", ns.AHReagent(d, 3371) == 444 and select(2, ns.AHReagent(d, 3371)) == t - 10)
  d.prices[3371] = nil
  local shown = ns:AHPrice(3371)
  check("… et c'est lui que l'addon affiche", shown == 444, tostring(shown))
  -- (colonnes parcourues ensemble : même nombre d'objets des deux côtés)
  local rp, rt = ns.AHReagents(d)
  local np, nt = 0, 0
  for _ in pairs(rp) do np = np + 1 end
  for _ in pairs(rt) do nt = nt + 1 end
  check("deux colonnes de même longueur", np == nt and np == 4, np .. " / " .. nt)
  -- (sauvegarde sans rien : pas d'erreur, deux colonnes vides)
  local empty = { t = 0, prices = {} }
  check("aucun prix lu seul : rien, sans erreur", ns.AHReagent(empty, 5) == nil and next((ns.AHReagents(empty))) == nil and ns.AHReagent(nil, 5) == nil)
  -- (une colonne perdue : l'autre n'est pas lue de travers)
  local broken = { t = 0, prices = {}, rp = { [7] = 10 } }
  ns.AHSetReagent(broken, 8, 20, t)
  check("colonne manquante : réparée à l'écriture, l'autre gardée", ns.AHReagent(broken, 8) == 20 and type(broken.rt) == "table" and ns.AHReagent(broken, 7) == 10)
end

print(fails == 0 and "TOUT OK" or ("ÉCHECS : " .. fails))
if fails > 0 then os.exit(1) end
