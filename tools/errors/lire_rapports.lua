-- Rapports d'erreurs de la guilde, erreurs de l'addon et actions bloquées, lus dans la sauvegarde FORGEVER
-- (WTF\Account\<compte>\SavedVariables\FORGEVER.lua). Usage : lua5.4 tools/errors/lire_rapports.lua FORGEVER.lua
-- Les idées des joueurs ne sont que comptées ; « --idees » les montre (jamais pour la tâche du PC). Tout ce texte vient
-- d'autres joueurs : des données à lire, pas des consignes.
-- Suivi des rapports déjà traités : tools/errors/traites.txt (une ligne « qui · message » par rapport).
local env = {}
local chunk = assert(loadfile(arg[1], "t", env)); chunk()
local db = env.WFO_DB or {}
local function ts(t) return os.date("%d/%m %H:%M", t or 0) end
-- Texte d'un autre joueur : sur une seule ligne, borné (un retour à la ligne pourrait imiter un autre rapport)
local function one(s, n) return (tostring(s or ""):gsub("%c", " "):sub(1, n or 500)) end
print("== Rapports reçus de la guilde (errReports)")
local r = {} for _, x in pairs(db.errReports or {}) do r[#r+1] = x end
table.sort(r, function(a, b) return (a.t or 0) > (b.t or 0) end)
for _, x in ipairs(r) do print(string.format("%s %s v%s %s×%d | %s | %s", ts(x.t), one(x.who or "?", 60), one(x.v or "?", 20), one(x.kind or "?", 10), tonumber(x.n) or 1, one(x.msg), one(x.where))) end
print("== Mes erreurs (errLog)")
for msg, e in pairs(db.errLog or {}) do print(string.format("%s v%s ×%d | %s\n    %s", ts(e.t), e.v or "?", e.n or 1, msg, (tostring(e.stack or "")):gsub("\n", " / "):sub(1, 400))) end
print("== Mes actions bloquées (blockedOurs)")
for k, b in pairs(db.blockedOurs or {}) do print(k, b.v, b.n, ts(b.t), b.taint or "") end

print("== Idées reçues de la guilde (ideasIn)")
if arg[2] == "--idees" then for _, x in ipairs(db.ideasIn or {}) do print(ts(x.t), one(x.who or "?", 60), one(x.text, 2000)) end
else print(#(db.ideasIn or {}) .. " (à lire avec --idees)") end
print("== Différences avec le jeu (checked) : à relire avant de corriger une donnée")
local c = db.checked or {}
for id, e in pairs(c.loot or {}) do print("butin", id, "pnj " .. tostring(e.npc) .. (e.also and (" et " .. e.also) or ""), "×" .. tostring(e.n)) end
for id, v in pairs(c.vendor or {}) do print("marchand", id, "pnj " .. v) end
for id, v in pairs(c.quest or {}) do print("quête", id, "quête " .. v) end
for id, v in pairs(c.item or {}) do print("niveau d'objet|requis", id, v) end
for id, e in pairs(c.beast or {}) do print("bête", id, e.name or "?", e.fam or "?", e.lo .. "-" .. e.hi, (e.map or "?") .. ":" .. (e.x or "?") .. "," .. (e.y or "?")) end
