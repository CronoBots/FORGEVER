#!/usr/bin/env python3
"""Méthodes appelées sur les objets du jeu (« objet:Méthode(») : connues de l'API de Forever (forever_api.txt), définies
par l'addon, ou dans la liste ci-dessous (méthodes du jeu absentes du relevé mais vérifiées). Un nom inconnu fait
échouer : 19/12/2026, « GetWordWrap » (qui n'existe pas, le jeu a CanWordWrap) a fait 1 043 erreurs en champ de bataille."""
import re, glob, os, sys
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
# Méthodes du jeu (cadres, infobulles, boutons d'objet de Blizzard) et de Lua (chaînes) absentes du relevé
# (menu du clic droit d'une quête, QuestMapFrame.lua et Blizzard_Menu de Forever, lus le 01/01/2027 : CreateButton, CreateTitle)
# (caméra et personnage d'une scène : OrbitCameraMixin.lua et ModelSceneActorMixin.lua de Forever, lus le 23/12/2026)
KNOWN = set("""AddDoubleLine AddLine CheckUpdateTooltip ClearLines CreateButton CreateTitle CreateFromBagAndSlot CreateRadio EnumerateActive EnumerateValidItems GenerateMenu GetBagID
GetBankTabID GetCanvasScale GetContainerSlotID GetNumMessages GetOwner GetPlayerActor GetRGB GetTooltipData GetXY
IsOwned NumLines SetBackdrop SetBackdropBorderColor SetBackdropColor SetHasItem
SetHyperlink SetItemButtonTexture SetMatchesSearch SetOwner SetPortraitToAsset SetPortraitToUnit SetReadable SetSpellByID
SetCustomOnMouseUpHandler SetFillToInterior SetTitle SetupMenu SyncAppearanceWithHasItem UpdateCooldown UpdateJunkItem UpdateNewItem UpdateQuestItem
SetMaxZoomDistance SetMinZoomDistance SetZoomDistance SnapAllInterpolatedValues SynchronizeCamera SetNormalizedScaleAggressiveness SetRequestedScale
byte find format gmatch gsub lower match reverse upper rep sub len""".split())
DATA = re.compile(r"Data\.lua$")
api = set()
for l in open(os.path.join(ROOT, "tools/forever_api/forever_api.txt"), encoding="utf-8"):
    p = l.split()
    if len(p) >= 2 and not l.startswith("#"): api.add(re.split(r"[.:]", p[1])[-1])
files = [f for f in glob.glob(os.path.join(ROOT, "FORGEVER*", "*.lua")) if not DATA.search(f)]
ours, calls = set(), {}
for f in files:
    s = open(f, encoding="utf-8").read()
    for m in re.finditer(r"function\s+[\w.]+[:.](\w+)\s*\(", s): ours.add(m.group(1))
    for m in re.finditer(r"\b(\w+)\"?\]?\s*=\s*function", s): ours.add(m.group(1))
    for i, l in enumerate(s.split("\n"), 1):
        code = l.split("--")[0]
        for m in re.finditer(r":(\w+)\s*\(", code): calls.setdefault(m.group(1), f"{os.path.relpath(f, ROOT)}:{i}")
bad = {k: w for k, w in calls.items() if k not in api and k not in ours and k not in KNOWN}
for k, w in sorted(bad.items()): print(f"ÉCHEC  méthode inconnue du jeu : {k} ({w})")
print("OK     Méthodes du jeu : toutes connues" if not bad else f"{len(bad)} méthode(s) inconnue(s)")
sys.exit(1 if bad else 0)
