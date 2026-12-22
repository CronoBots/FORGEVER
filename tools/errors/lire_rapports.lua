-- Rapports d'erreurs de la guilde, erreurs de l'addon et actions bloquées, lus dans la sauvegarde FORGEVER
-- (WTF\Account\<compte>\SavedVariables\FORGEVER.lua). Usage : lua5.4 tools/errors/lire_rapports.lua FORGEVER.lua
-- Suivi des rapports déjà traités : tools/errors/traites.txt (une ligne « qui · message » par rapport).
local env = {}
local chunk = assert(loadfile(arg[1], "t", env)); chunk()
local db = env.WFO_DB or {}
local function ts(t) return os.date("%d/%m %H:%M", t or 0) end
print("== Rapports reçus de la guilde (errReports)")
local r = {} for _, x in pairs(db.errReports or {}) do r[#r+1] = x end
table.sort(r, function(a, b) return (a.t or 0) > (b.t or 0) end)
for _, x in ipairs(r) do print(string.format("%s %s v%s %s×%d | %s | %s", ts(x.t), x.who or "?", x.v or "?", x.kind or "?", x.n or 1, x.msg or "", x.where or "")) end
print("== Mes erreurs (errLog)")
for msg, e in pairs(db.errLog or {}) do print(string.format("%s v%s ×%d | %s\n    %s", ts(e.t), e.v or "?", e.n or 1, msg, (tostring(e.stack or "")):gsub("\n", " / "):sub(1, 400))) end
print("== Mes actions bloquées (blockedOurs)")
for k, b in pairs(db.blockedOurs or {}) do print(k, b.v, b.n, ts(b.t), b.taint or "") end

print("== Idées reçues de la guilde (ideasIn)")
for _, x in ipairs(db.ideasIn or {}) do print(ts(x.t), x.who or "?", x.text or "") end
print("== Différences avec le jeu (checked) : à relire avant de corriger une donnée")
local c = db.checked or {}
for id, e in pairs(c.loot or {}) do print("butin", id, "pnj " .. tostring(e.npc) .. (e.also and (" et " .. e.also) or ""), "×" .. tostring(e.n)) end
for id, v in pairs(c.vendor or {}) do print("marchand", id, "pnj " .. v) end
for id, v in pairs(c.quest or {}) do print("quête", id, "quête " .. v) end
for id, v in pairs(c.item or {}) do print("niveau d'objet|requis", id, v) end
for id, e in pairs(c.beast or {}) do print("bête", id, e.name or "?", e.fam or "?", e.lo .. "-" .. e.hi, (e.map or "?") .. ":" .. (e.x or "?") .. "," .. (e.y or "?")) end
