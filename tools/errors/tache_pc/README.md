# Correction des erreurs sur le PC, à l'ouverture de la session Windows

Modèles à installer **hors du dépôt**, dans `%LOCALAPPDATA%\FORGEVER-correction\` :
- `regles.md` : les règles de la tâche quotidienne d'origine (12/12/2026), adaptées au PC, et depuis le 25/12/2026 à la branche
  `correction-pc` ;
- `lancer.ps1` : un seul passage à la fois ; s'arrête si FORGEVER.lua n'a pas changé depuis le dernier passage réussi ;
  dépôt sur main et propre, sinon rien ; Claude avec une liste d'autorisations limitée ; résumé dans `resumes\`, journal
  dans `resumes.log`, notification Windows s'il y a du nouveau ou un échec ;
- `tache.xml` : Planificateur de tâches, à l'ouverture de session + 3 min et à la sortie de veille + 3 min (événement
  Power-Troubleshooter n° 1 du journal Système), sans répétition, **créée désactivée**.

Depuis le 25/12/2026, rien ne part plus directement sur main : le travail va sur la branche `correction-pc`, envoyée par le
script (Claude n'en a plus le droit) et refusée si un fichier du banc de test, un script, un `.toc` ou `.github` a changé.
Vincent relit, puis fusionne : `git fetch origin`, `git diff origin/main origin/correction-pc`, `git merge origin/correction-pc`.
Reste un risque : les tests lancés sur le PC exécutent le code que Claude vient d'écrire.

Installer ou mettre à jour les deux fichiers (PowerShell, dans le dépôt) :
`Copy-Item tools\errors\tache_pc\lancer.ps1, tools\errors\tache_pc\regles.md "$env:LOCALAPPDATA\FORGEVER-correction\" -Force`

À faire avant d'activer : montrer la liste des autorisations à Vincent et attendre son accord ; vérifier la sortie de
veille (le déclencheur d'ouverture de session ne la voit pas : proposer un déclencheur sur l'événement
Power-Troubleshooter n° 1 du journal Système) ; puis désactiver la tâche quotidienne du cloud (12 h 37).

État au 23/12/2026 : tâche du cloud désactivée, tâche du PC **activée** avec ses deux déclencheurs (accord de Vincent).
La commande claude de l'application de bureau doit être connectée une fois (`claude auth login`, à faire par Vincent) ;
tant qu'elle ne l'est pas, le script s'arrête avec la notification « connexion à faire ».
