<!--
  Projet présenté sur le portfolio. Le site reprend : le titre, le résumé (le premier paragraphe sous le titre),
  le schéma, et les sections Le besoin, Les étapes, Les pannes, Le résultat, Ce que j'en retiens.
  La documentation technique reste sur GitHub.

  Version de base, à relire (décembre 2026) : brouillon dans .portfolio.yml, donc visible seulement dans les aperçus du site.
-->

![Bannière : du poste isolé au domaine Windows Server](docs/banniere.png)

# Du poste isolé au domaine Windows Server

Un poste Windows 11 réglé à la main, puis deux domaines montés sous Windows Server 2025 : deux contrôleurs dont un en Server Core, le DNS, le DHCP, un dossier par service et des GPO, testés avec un compte de chaque service.

![Schéma : les deux labos, nextinfo.local avec deux contrôleurs, et tssrlyon.lan avec son serveur, son poste client et l'étendue DHCP](docs/schema.svg)

## Le besoin

Sur un poste seul, tout se règle à la main : les comptes, l'adresse IP, les partages. Une petite entreprise veut centraliser ses comptes et ses postes : un annuaire tenu par deux serveurs, des adresses IP distribuées automatiquement, un dossier réservé à chaque service et des règles appliquées aux postes sans repasser sur chacun.

## Les étapes

1. Un poste Windows 11 en groupe de travail : deux comptes locaux, l'adresse IP fixée puis rendue au DHCP, le réseau testé avec ping, tracert et nslookup, et un dossier partagé ouvert depuis un second poste.
   Pourquoi : c'est le point de départ. Sans domaine, chaque poste garde ses propres comptes, et ouvrir un partage demande un compte sur le poste qui partage.
2. Deux serveurs Windows Server 2025 : le premier avec l'interface graphique, le second en Server Core, configuré avec sconfig et PowerShell.
   Pourquoi : Server Core consomme moins de ressources et installe moins de composants : moins de failles possibles et moins de mises à jour.
3. Le premier serveur promu contrôleur d'une nouvelle forêt, nextinfo.local, et vérifié avec Get-ADDomain et dcdiag.
4. Avant sa promotion, le DNS du serveur Core pointé sur le premier contrôleur. Puis sa promotion en PowerShell (Install-ADDSDomainController) et sa réplication contrôlée avec repadmin.
   Pourquoi : pour rejoindre le domaine, il doit d'abord le trouver, et seul le premier contrôleur le connaît. Ensuite, chacun garde une copie complète de l'annuaire et du DNS : si l'un tombe, l'autre prend le relais.
5. Les cinq rôles FSMO repérés avec netdom query fsmo, puis l'émulateur PDC transféré sur le serveur Core et ramené.
6. Les unités d'organisation, les comptes et les groupes créés de quatre façons : console, Centre d'administration, dsadd et PowerShell.
7. La réinitialisation des mots de passe déléguée au groupe informatique, et la corbeille Active Directory activée, puis testée sur un compte supprimé et restauré.
   Pourquoi : la délégation suit le moindre privilège : le groupe peut réinitialiser un mot de passe, mais pas modifier le reste du compte. Je l'ai vérifié.
8. Pour la validation des acquis, un second domaine, tssrlyon.lan : le DNS intégré à l'annuaire, complété par une zone de recherche inversée.
   Pourquoi : les enregistrements SRV permettent aux postes de trouver le contrôleur ; la zone inversée donne un nom à chaque adresse.
9. Un serveur DHCP autorisé dans le domaine : une étendue, une plage exclue pour les imprimantes, les options passerelle, DNS et nom de domaine.
   Pourquoi : dans un domaine, un serveur DHCP non autorisé ne distribue aucune adresse.
10. Le poste client en DHCP, joint au domaine : son enregistrement DNS s'est créé tout seul.
11. Un dossier partagé par service, avec les droits donnés selon la méthode AGDLP : les comptes dans des groupes globaux, les droits sur des groupes de domaine local.
    Pourquoi : quand quelqu'un change de service, on change un seul groupe, sans toucher aux droits des dossiers.
12. Des horaires de connexion pour le secrétariat, et des GPO : le fond d'écran de l'entreprise pour tous, le panneau de configuration masqué selon le service, l'invite de commandes interdite sauf aux informaticiens grâce à un filtrage Refuser.

## Les pannes

- Panne : la GPO du fond d'écran ne s'appliquait à personne : gpresult /r ne la listait même pas.
  Réparation : elle n'était liée à aucune unité d'organisation. Une fois liée à celle qui contient tous les utilisateurs et les postes, un gpupdate /force puis une reconnexion : l'image est copiée sur le poste et le fond d'écran s'affiche.
<!-- À vérifier : la panne suivante est tirée des captures (nslookup « UnKnown » le 21/10, le nom du serveur affiché le 29/10). L'explication est ajoutée. -->
- Panne : sur le poste Windows 11, nslookup commençait chaque réponse par « Serveur : UnKnown ».
  Réparation : la commande cherche d'abord le nom de son serveur DNS, et ce serveur n'avait pas d'enregistrement PTR. Sur tssrlyon.lan, la zone de recherche inversée et le PTR du contrôleur ont réglé la question : nslookup affiche SRVDC-01.tssrlyon.lan.

## Le résultat

Les tests de la validation des acquis du 29 octobre réussis avec un compte de chaque service : fond d'écran imposé partout, panneau de configuration et invite de commandes bloqués ou accessibles selon le service. Sur nextinfo.local, dcdiag et repadmin sans erreur, et un compte supprimé restauré avec ses groupes.

## Ce que j'en retiens

Une GPO ne s'applique qu'aux objets des unités d'organisation où elle est liée. Et sans DNS, pas de domaine : c'est par lui que les postes et le second contrôleur trouvent l'annuaire.

## La documentation technique

Tout le détail, étape par étape, avec les captures d'écran du TP.

| Partie | Date | Contenu |
| --- | --- | --- |
| [1. Le poste Windows 11, seul](docs/01-poste-windows-11.md) | 21 octobre 2026 | comptes locaux, IP fixe et DHCP, ping, tracert, nslookup, dossier partagé |
| [2. L'annuaire nextinfo.local](docs/02-annuaire-nextinfo.md) | 26 octobre 2026 | deux contrôleurs dont un Server Core, FSMO, OU, comptes, groupes, délégation, corbeille |
| [3. L'infrastructure tssrlyon.lan](docs/03-infrastructure-tssrlyon.md) | 29 octobre 2026 | DNS et zone inversée, DHCP, jonction, AGDLP, partages, horaires, GPO, tests |
| [Les scripts](scripts/README.md) | | tssrlyon.lan reconstruit en PowerShell, sans aucun mot de passe écrit |

### Les machines

| Machine | Système | Adresse | Rôle |
| --- | --- | --- | --- |
| DC-01 | Windows Server 2025 | 192.168.0.100 | premier contrôleur de nextinfo.local, DNS, catalogue global |
| DC-CORE | Windows Server 2025, Server Core | 192.168.0.102 | second contrôleur de nextinfo.local, DNS, catalogue global |
| SRVDC-01 | Windows Server 2025 | 192.168.1.10 | contrôleur de tssrlyon.lan : AD DS, DNS, DHCP, fichiers |
| PC-CLIENT01 | Windows 11 Pro | 192.168.1.110 (DHCP) | poste client de tssrlyon.lan |

Toutes en machines virtuelles, sous VMware Workstation.

### Les captures

Les captures viennent des comptes rendus des TP. Les noms des personnes sont masqués, les mots de passe n'apparaissent jamais, et le `tracert` du 21 octobre n'est pas publié : il montre les routeurs du fournisseur d'accès.
