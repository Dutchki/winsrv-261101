# Les scripts

Le domaine tssrlyon.lan de la [partie 3](../docs/03-infrastructure-tssrlyon.md), reconstruit en PowerShell : ce que j'ai fait aux consoles pendant le TP, en commandes.

> **À rejouer d'abord sur une machine virtuelle de test.** Ces scripts ont été écrits après le TP, à partir des réglages faits à la main. Ils n'ont pas encore été lancés tels quels.

## Dans l'ordre

| Script | Ce qu'il fait | Où |
| --- | --- | --- |
| [`01-preparer-serveur.ps1`](01-preparer-serveur.ps1) | Adresse IP fixe, DNS, nom du serveur, redémarrage | serveur, administrateur local |
| [`02-creer-foret.ps1`](02-creer-foret.ps1) | Rôle AD DS, nouvelle forêt tssrlyon.lan, redémarrage | serveur, administrateur local |
| [`03-dns-zone-inversee.ps1`](03-dns-zone-inversee.ps1) | Zone inversée, PTR du contrôleur, tests du DNS | contrôleur, administrateur du domaine |
| [`04-dhcp.ps1`](04-dhcp.ps1) | Rôle DHCP, autorisation, étendue, exclusion, options | contrôleur, administrateur du domaine |
| [`05-annuaire.ps1`](05-annuaire.ps1) | OU, groupes globaux et de domaine local, comptes, horaires du secrétariat | contrôleur, administrateur du domaine |
| [`06-partages.ps1`](06-partages.ps1) | `C:\Partages`, les quatre partages, les droits NTFS | contrôleur, administrateur du domaine |
| [`07-gpo.ps1`](07-gpo.ps1) | Les trois GPO, leurs liaisons et le filtrage de GG_Informatique | contrôleur, administrateur du domaine |
| [`08-verifier.ps1`](08-verifier.ps1) | Relit tout, sans rien modifier | contrôleur |

Entre la 4 et la 7 : joindre le poste client au domaine (`sysdm.cpl`, ou `Add-Computer -DomainName tssrlyon.lan -Restart`), puis le ranger dans l'OU Ordinateurs. Avant la 7 : copier `fond.jpg` dans `C:\Windows\SYSVOL\sysvol\tssrlyon.lan\scripts`.

## Avant de lancer

- Ouvrir PowerShell **en administrateur**.
- Si Windows refuse d'exécuter un script téléchargé, pour la session en cours seulement :
  ```powershell
  Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
  ```
- Les valeurs du labo (adresses, noms) sont des paramètres, avec les valeurs du TP par défaut : `.\04-dhcp.ps1 -Routeur 192.168.1.1`, par exemple.
- Les fichiers sont en UTF-8 avec BOM, pour que Windows PowerShell 5.1 lise bien les accents.

## Les mots de passe

Aucun mot de passe n'est écrit dans ces scripts. Le mot de passe DSRM (`02`) et celui des comptes (`05`) sont demandés à la saisie, avec `Read-Host -AsSecureString` : ils ne restent ni dans le script, ni dans l'historique de PowerShell.

Les six comptes de [`comptes.csv`](comptes.csv) sont fictifs (ceux du TP du 26 octobre). Pendant la validation, les comptes portaient les noms des stagiaires : ils ne sont pas repris ici.

## Ce qui diffère du TP

- Les comptes du fichier CSV, au lieu des comptes de la promotion.
- Le contrôle total de `DL_Commun_RW` sur le dossier Commun, vu sur une capture du TP, est remplacé par la **modification** prévue.
