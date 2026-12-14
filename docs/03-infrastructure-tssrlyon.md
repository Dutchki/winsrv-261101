# 3. L'infrastructure tssrlyon.lan

29 octobre 2026, la validation des acquis. Un domaine complet, seul et de bout en bout, pour une société fictive, TSSRLYON : l'annuaire, le DNS, le DHCP, les dossiers par service et les GPO, puis les tests avec un compte de chaque service.

[← 2. L'annuaire nextinfo.local](02-annuaire-nextinfo.md) · [Retour au README](../README.md)

## Le plan d'adressage

| Élément | Valeur |
| --- | --- |
| Réseau | 192.168.1.0/24 |
| Domaine | `tssrlyon.lan`, NetBIOS `TSSRLYON` |
| Serveur | `SRVDC-01`, Windows Server 2025, 192.168.1.10 (fixe) : AD DS, DNS, DHCP |
| Poste | `PC-CLIENT01`, Windows 11 Pro, adresse reçue du DHCP |
| Passerelle | 192.168.1.254 |
| Étendue DHCP | 192.168.1.100 à 192.168.1.200, dont .100 à .109 exclues (imprimantes) |

Le sujet nommait le serveur SRV-DC01. Dans mon labo, il s'appelle **SRVDC-01** : c'est ce nom qu'on lit sur les captures, et dans les chemins comme `\\SRVDC-01\Comptabilite`.

![Schéma de l'annuaire : les OU, les GPO et la méthode AGDLP](annuaire-tssrlyon.svg)

## Le contrôleur de domaine

### Préparer le serveur

Le nom, puis l'adresse fixe dans `ncpa.cpl` : 192.168.1.10/24, passerelle 192.168.1.254, DNS préféré 192.168.1.10 (lui-même), DNS auxiliaire 127.0.0.1. Vérification avec `ipconfig /all`.

![Les propriétés TCP/IPv4 du serveur : 192.168.1.10, passerelle .254, DNS 192.168.1.10 et 127.0.0.1](captures/infra-tssrlyon/01-ip-fixe-serveur.png)

Un contrôleur de domaine garde toujours une adresse fixe : les postes le cherchent à cette adresse, par le DNS.

### Installer AD DS et créer la forêt

Le rôle **Services AD DS**, puis **Promouvoir ce serveur en contrôleur de domaine** : nouvelle forêt `tssrlyon.lan`.

![Ajouter une nouvelle forêt, nom de domaine racine tssrlyon.lan](captures/infra-tssrlyon/02-nouvelle-foret.png)

![Niveaux fonctionnels Windows Server 2025 pour la forêt et le domaine, DNS et catalogue global cochés](captures/infra-tssrlyon/03-niveaux-fonctionnels.png)

NetBIOS `TSSRLYON`, base de données et journaux dans `C:\Windows\NTDS`, SYSVOL dans `C:\Windows\SYSVOL`. La vérification de la configuration requise passe, avec l'avertissement habituel sur la délégation DNS (expliqué dans la [partie 2](02-annuaire-nextinfo.md#créer-la-forêt-sur-dc-01)).

![Toutes les vérifications de la configuration requise ont donné satisfaction](captures/infra-tssrlyon/04-verification-prerequis.png)

Le serveur redémarre ; la session s'ouvre avec `TSSRLYON\Administrateur`.

## Le DNS intégré à Active Directory

Le rôle DNS s'installe avec la promotion. Active Directory ne fonctionne pas sans lui : c'est par le DNS que les postes trouvent le contrôleur de domaine.

Dans `dnsmgmt.msc`, deux zones de recherche directe :

- `_msdcs.tssrlyon.lan`, réservée à Active Directory, pour localiser les contrôleurs de la forêt ;
- `tssrlyon.lan`, la zone du domaine.

![La console DNS : les zones _msdcs.tssrlyon.lan et tssrlyon.lan, avec les dossiers _sites, _tcp, _udp et les enregistrements de srvdc-01](captures/infra-tssrlyon/05-zones-dns.png)

La zone est **intégrée à Active Directory** (elle est répliquée avec l'annuaire) et n'accepte que les **mises à jour dynamiques sécurisées** : seule une machine du domaine peut y inscrire ou modifier son nom.

![Propriétés de tssrlyon.lan : type intégré à Active Directory, mises à jour dynamiques sécurisées uniquement](captures/infra-tssrlyon/06-zone-integree.png)

Dans la zone : l'enregistrement **SOA** (le serveur qui fait autorité), le **NS** (le serveur de noms), le **A** de srvdc-01 vers 192.168.1.10, et le dossier `_tcp` avec ses enregistrements **SRV** : `_ldap` (389), `_kerberos` (88), `_gc` (3268), `_kpasswd` (464).

![L'enregistrement SRV _ldap : service LDAP sur le port 389, offert par srvdc-01.tssrlyon.lan](captures/infra-tssrlyon/07-srv-ldap.png)

À l'ouverture de session, c'est par ces SRV que le poste trouve un contrôleur (LDAP) et un serveur d'authentification (Kerberos).

### La zone de recherche inversée

Une zone directe donne l'adresse d'un nom ; une zone **inversée** donne le nom d'une adresse. **Zones de recherche inversée**, **Nouvelle zone** :

- zone principale, enregistrée dans Active Directory ;
- répliquée vers tous les serveurs DNS des contrôleurs du domaine ;
- IPv4, ID réseau `192.168.1` ;
- mises à jour dynamiques sécurisées uniquement.

![Fin de l'assistant : zone 1.168.192.in-addr.arpa, principale, intégrée à Active Directory, inversée](captures/infra-tssrlyon/08-zone-inversee.png)

Puis, dans l'enregistrement A de srvdc-01, la case **Mettre à jour l'enregistrement de pointeur (PTR) associé** : le PTR apparaît dans la zone inversée.

![L'enregistrement A de srvdc-01, 192.168.1.10, avec la mise à jour du PTR cochée](captures/infra-tssrlyon/09-enregistrement-ptr.png)

```bat
nslookup 192.168.1.10
```

![nslookup 192.168.1.10 : le serveur s'appelle SRVDC-01.tssrlyon.lan, l'adresse aussi](captures/infra-tssrlyon/10-nslookup-inverse.png)

La recherche inversée répond `SRVDC-01.tssrlyon.lan`. Et la ligne « Serveur » affiche désormais un nom, là où le poste de la [partie 1](01-poste-windows-11.md#les-tests-du-réseau) affichait « UnKnown » : `nslookup` trouve le nom de son serveur DNS grâce au PTR.

## Le DHCP

### Installer et autoriser

Le rôle **Serveur DHCP**, puis **Terminer la configuration DHCP** : l'assistant crée les groupes de sécurité locaux (Administrateurs DHCP, Utilisateurs DHCP) et **autorise** le serveur dans Active Directory, avec le compte `TSSRLYON\Administrateur`.

![L'autorisation du serveur DHCP avec les identifiants de TSSRLYON\Administrateur](captures/infra-tssrlyon/11-autorisation-dhcp.png)

Dans un domaine, un serveur DHCP non autorisé ne distribue aucune adresse : c'est une protection contre les serveurs DHCP sauvages.

### L'étendue

Dans la console DHCP, **IPv4**, **Nouvelle étendue** :

| Réglage | Valeur |
| --- | --- |
| Nom | LAN-TSSR-LYON, description « Postes clients » |
| Plage | 192.168.1.100 à 192.168.1.200, longueur 24 |
| Exclusion | 192.168.1.100 à 192.168.1.109, pour les imprimantes |
| Bail | 8 jours |
| 003 Routeur | 192.168.1.254 |
| 006 Serveurs DNS | 192.168.1.10 |
| 015 Nom de domaine DNS | tssrlyon.lan |

![La plage de l'étendue : de 192.168.1.100 à 192.168.1.200, masque 255.255.255.0](captures/infra-tssrlyon/12-plage-dhcp.png)

![La plage exclue : 192.168.1.100 à 192.168.1.109](captures/infra-tssrlyon/13-exclusion.png)

![Les options d'étendue : 003 Routeur, 006 Serveurs DNS, 015 Nom de domaine DNS](captures/infra-tssrlyon/14-options-d-etendue.png)

L'option 006 est la plus importante pour la suite : c'est elle qui donne au poste le contrôleur comme serveur DNS, donc le moyen de trouver le domaine.

## Le poste client

### L'adresse automatique

Sur PC-CLIENT01, la carte en **Obtenir une adresse IP automatiquement** et **Obtenir les adresses des serveurs DNS automatiquement**, puis :

```bat
ipconfig /release   & rem rend le bail actuel
ipconfig /renew     & rem en demande un nouveau
ipconfig /all       & rem affiche le résultat complet
```

![ipconfig /all sur le client : 192.168.1.110, passerelle .254, DNS et DHCP 192.168.1.10, suffixe tssrlyon.lan](captures/infra-tssrlyon/15-client-ipconfig.png)

Tout vient de l'étendue : la première adresse libre après l'exclusion (192.168.1.110), la passerelle, le DNS, le suffixe. Côté serveur, le bail apparaît dans **Baux d'adresses**.

![Le bail de 192.168.1.110 dans la console DHCP, encore sous le nom d'origine du poste](captures/infra-tssrlyon/16-bail.png)

### Joindre le domaine

`sysdm.cpl`, **Modifier** : le nom PC-CLIENT01 et le domaine tssrlyon.lan, puis les identifiants de l'administrateur du domaine.

![Le poste renommé PC-CLIENT01, membre du domaine tssrlyon.lan](captures/infra-tssrlyon/17-jonction.png)

![Bienvenue dans le domaine tssrlyon.lan](captures/infra-tssrlyon/18-bienvenue.png)

Après le redémarrage, l'ordinateur apparaît dans le conteneur Computers, et le poste a inscrit tout seul son enregistrement A dans le DNS : c'est la mise à jour dynamique sécurisée.

![L'enregistrement A de PC-CLIENT01, 192.168.1.110, créé automatiquement dans la zone tssrlyon.lan](captures/infra-tssrlyon/19-enregistrement-client.png)

## Les comptes et les groupes, selon AGDLP

**AGDLP** est la méthode recommandée par Microsoft pour donner des droits :

- **A**, les comptes (*Accounts*), vont dans des groupes **G**lobaux : un par service, qui dit *qui* sont les gens ;
- les groupes globaux vont dans des groupes de **D**omaine **L**ocal : un par ressource et par droit, qui dit *quel accès* est donné ;
- les **P**ermissions sur la ressource sont données au groupe de domaine local, jamais à un compte ni à un groupe global.

Quand quelqu'un change de service, on change un seul groupe ; quand un dossier change de droits, on change un seul groupe.

### Les OU et les groupes

```text
tssrlyon.lan
└── TSSR-LYON
    ├── Utilisateurs
    │   ├── Comptabilite
    │   ├── Secretariat
    │   └── Informatique
    ├── Groupes
    └── Ordinateurs
```

| Groupe global | Groupe de domaine local | Droit |
| --- | --- | --- |
| GG_Comptabilite | DL_Compta_RW | Modification sur Comptabilite |
| GG_Secretariat | DL_Secretariat_RW | Modification sur Secretariat |
| GG_Informatique | DL_Info_RW | Modification sur Informatique |
| GG_Comptabilite, GG_Secretariat | DL_Commun_R | Lecture sur Commun |
| GG_Informatique | DL_Commun_RW | Modification sur Commun |

![L'OU Groupes : les cinq groupes de domaine local et les trois groupes globaux](captures/infra-tssrlyon/20-ou-et-groupes.png)

### Les comptes

Six comptes de test, deux par service. Ils portent les noms des stagiaires de la formation : ces noms sont masqués sur les captures. Options : le mot de passe n'expire jamais et l'utilisateur ne peut pas le changer, comme le demandait le sujet. Pour le second compte d'un service, **Copier** sur le premier : les options et les groupes suivent.

Puis les groupes, de l'intérieur vers l'extérieur : les comptes dans les groupes globaux, les groupes globaux dans les groupes de domaine local. L'onglet **Membre de** d'un compte de la comptabilité le confirme :

![Membre de : GG_Comptabilite et Utilisateurs du domaine](captures/infra-tssrlyon/21-membre-de.png)

## Les dossiers partagés

Sur le serveur, `C:\Partages` et quatre sous-dossiers : Comptabilite, Secretariat, Informatique, Commun.

![C:\Partages et ses quatre dossiers](captures/infra-tssrlyon/22-dossiers.png)

Pour chaque dossier, deux niveaux de droits :

1. **Le partage** (onglet Partage, Partage avancé) : `Tout le monde` retiré, **Utilisateurs authentifiés** en contrôle total.
2. **NTFS** (onglet Sécurité, Avancé) : héritage désactivé et converti en autorisations explicites, la ligne `Utilisateurs` supprimée, `Administrateurs`, `Système` et `CREATEUR PROPRIETAIRE` conservés, puis le groupe de domaine local du dossier.

![Les autorisations du partage Secretariat : Utilisateurs authentifiés en contrôle total](captures/infra-tssrlyon/23-partage.png)

![Les autorisations NTFS du dossier Commun : DL_Commun_R en lecture et exécution, DL_Commun_RW en contrôle total](captures/infra-tssrlyon/24-ntfs-commun.png)

Le partage ouvre large, NTFS filtre : quand les deux s'appliquent, c'est le plus restrictif qui gagne. On règle donc les droits à un seul endroit, NTFS.

Sur la capture, DL_Commun_RW a le **contrôle total**, et non la modification prévue : c'est plus que nécessaire. Le contrôle total permet aussi de changer les autorisations du dossier et d'en prendre possession ; la modification suffit pour lire, écrire et supprimer. À corriger : décocher **Contrôle total** pour ce groupe, en gardant **Modification**.

Le test, depuis PC-CLIENT01 avec un compte de la comptabilité : `\\SRVDC-01\Comptabilite` s'ouvre, `\\SRVDC-01\Informatique` est refusé.

![Le dossier Comptabilite, à gauche sur le serveur, à droite ouvert depuis le poste par \\SRVDC-01\Comptabilite](captures/infra-tssrlyon/25-acces-comptabilite.png)

## Les horaires de connexion

Les deux comptes du secrétariat sélectionnés ensemble, **Propriétés**, onglet **Compte**, **Horaires d'accès** : tout refusé, puis du lundi au vendredi, de 8 h à 18 h, autorisé.

![Horaires d'accès : connexion autorisée du lundi au vendredi, de 8 h à 18 h](captures/infra-tssrlyon/26-horaires.png)

## Les manipulations courantes

**Ranger le poste.** PC-CLIENT01, clic droit, **Déplacer**, vers TSSR-LYON > Ordinateurs : c'est là que les GPO de poste pourront l'atteindre.

![PC-CLIENT01 dans l'OU Ordinateurs](captures/infra-tssrlyon/27-poste-deplace.png)

**Réinitialiser un mot de passe.** Clic droit sur le compte, **Réinitialiser le mot de passe**.

**Désactiver un compte**, puis essayer de se connecter avec : le poste refuse. Puis le réactiver.

![Le compte a été désactivé (nom masqué)](captures/infra-tssrlyon/28-compte-desactive.png)

![L'écran de connexion du poste : votre compte a été désactivé (nom masqué)](captures/infra-tssrlyon/29-connexion-refusee.png)

**Changer quelqu'un de service.** Le compte glissé de l'OU Secretariat vers l'OU Comptabilite, puis retiré de GG_Secretariat et ajouté à GG_Comptabilite : déplacer un compte ne change **pas** ses groupes, il faut les modifier à la main.

**Renommer un compte.** Le nom affiché change, le nom d'ouverture de session reste le même.

**Chercher un compte.** Clic droit sur le domaine, **Rechercher**, quelques lettres du nom.

### Une OU protégée

Une OU `Test`, créée puis supprimée : la suppression est refusée.

![Suppression refusée : l'OU TEST est protégée contre les suppressions accidentelles](captures/infra-tssrlyon/30-ou-protegee.png)

**Affichage**, **Fonctionnalités avancées**, propriétés de l'OU, onglet **Objet** : la case **Protéger l'objet des suppressions accidentelles** décochée. La suppression passe.

![L'onglet Objet de l'OU TEST, la protection décochée](captures/infra-tssrlyon/31-protection-retiree.png)

## Les stratégies de groupe

Une GPO se met en place en trois temps : on la **crée**, on la **lie** à une OU, elle s'**applique** aux objets de cette OU et de celles du dessous. Les trois GPO du TP sont des réglages de **Configuration utilisateur** : elles sont donc liées aux OU qui contiennent les comptes.

| GPO | Liée à | S'applique à |
| --- | --- | --- |
| fond ecran | TSSR-LYON > Utilisateurs | tout le monde |
| GPO_Pan_Config | Comptabilite et Secretariat | tout le monde sauf l'informatique, **par la liaison** |
| GPO_INTERDIRE_CMD | TSSR-LYON > Utilisateurs | tout le monde sauf GG_Informatique, **par le filtrage** |

Les noms sont ceux de mon labo ; le sujet proposait GPO_Fond_Ecran et GPO_Panneau_Config.

### Le fond d'écran

L'image `fond.jpg` copiée dans le dossier NETLOGON du serveur, `C:\Windows\SYSVOL\sysvol\tssrlyon.lan\scripts` : tous les utilisateurs du domaine peuvent la lire.

![fond.jpg dans le dossier scripts de SYSVOL, partagé sous le nom NETLOGON](captures/infra-tssrlyon/32-netlogon.png)

Le test depuis le poste, avant de créer la GPO : le chemin UNC doit ouvrir l'image.

![Exécuter : \\tssrlyon.lan\NETLOGON\fond.jpg](captures/infra-tssrlyon/33-chemin-unc.png)

Dans `gpmc.msc`, une GPO créée et liée à l'OU Utilisateurs, puis **Configuration utilisateur > Stratégies > Modèles d'administration > Bureau > Bureau** :

- **Papier peint du Bureau** : activé, `\\tssrlyon.lan\NETLOGON\fond.jpg`, style **Remplir** ;
- et dans **Panneau de configuration > Personnalisation** : **Empêcher de modifier l'arrière-plan du Bureau**, activé.

![Papier peint du Bureau : activé, chemin \\tssrlyon.lan\NETLOGON\fond.jpg, style Remplir](captures/infra-tssrlyon/34-papier-peint.png)

Le chemin est un chemin UNC, par le nom du domaine, et pas `C:\…` : l'image doit être lisible depuis chaque poste.

![Le bureau de PC-CLIENT01 avec le fond d'écran imposé](captures/infra-tssrlyon/35-fond-applique.png)

![Paramètres de Windows : « Certains de ces paramètres sont gérés par votre organisation », l'arrière-plan grisé](captures/infra-tssrlyon/36-fond-verrouille.png)

### Le panneau de configuration, sauf pour l'informatique

**Configuration utilisateur > Stratégies > Modèles d'administration > Panneau de configuration** : **Interdire l'accès au Panneau de configuration et à l'application Paramètres du PC**, activé.

![Interdire l'accès au Panneau de configuration et à l'application Paramètres du PC : activé](captures/infra-tssrlyon/37-panneau-interdit.png)

La GPO est liée à Comptabilite, puis à Secretariat avec **Lier un objet de stratégie de groupe existant**. Pas à Informatique : les informaticiens gardent l'accès, simplement parce que la GPO ne les atteint pas.

![Les liaisons de GPO_Pan_Config : Comptabilite et Secretariat](captures/infra-tssrlyon/38-liaisons.png)

![Sur le poste, le panneau de configuration refuse de s'ouvrir : restrictions](captures/infra-tssrlyon/39-panneau-bloque.png)

### L'invite de commandes, sauf pour l'informatique

**Configuration utilisateur > Stratégies > Modèles d'administration > Système** : **Désactiver l'accès à l'invite de commandes**, activé, en laissant les scripts autorisés.

![Désactiver l'accès à l'invite de commandes : activé](captures/infra-tssrlyon/40-invite-interdite.png)

Cette GPO est liée à l'OU Utilisateurs, au-dessus des trois services : elle atteint aussi les informaticiens. Pour les exclure, le **filtrage** : onglet **Délégation**, **Avancé**, le groupe GG_Informatique ajouté, et **Refuser** sur la ligne **Appliquer la stratégie de groupe**.

![Les paramètres de sécurité de GPO_INTERDIRE_CMD : Refuser coché pour GG_Informatique sur Appliquer la stratégie de groupe](captures/infra-tssrlyon/41-filtrage-refuser.png)

Un refus l'emporte toujours sur une autorisation : les informaticiens sont bien dans l'OU, mais la GPO les ignore.

![Pour un compte hors informatique : l'invite de commandes a été désactivée par votre administrateur](captures/infra-tssrlyon/42-invite-bloquee.png)

### Appliquer et vérifier

```bat
gpupdate /force   & rem applique tout de suite les GPO, sans attendre le rafraîchissement
gpresult /r       & rem liste les GPO appliquées, et celles qui sont filtrées
```

![gpupdate /force : mise à jour des stratégies d'ordinateur et d'utilisateur terminée sans erreur](captures/infra-tssrlyon/43-gpupdate.png)

Avec un compte de l'informatique, `gpresult /r` montre les deux mécanismes : la GPO du fond d'écran est appliquée, GPO_INTERDIRE_CMD est **refusée** (le filtrage), et GPO_Pan_Config n'apparaît même pas (elle n'est pas liée à son OU).

![gpresult /r : fond ecran appliquée, GPO_INTERDIRE_CMD refusée](captures/infra-tssrlyon/44-gpresult.png)

Le fond d'écran s'applique à l'ouverture de session : après un `gpupdate /force`, il faut fermer et rouvrir la session pour le voir.

## Les tests

Un compte de chaque service, sur PC-CLIENT01 :

| Service | Fond d'écran | Panneau de configuration | Invite de commandes |
| --- | --- | --- | --- |
| Comptabilité | imposé ✅ | bloqué ✅ | bloquée ✅ |
| Secrétariat | imposé ✅ | bloqué ✅ | bloquée ✅ |
| Informatique | imposé ✅ | accessible ✅ | accessible ✅ |

Les neuf résultats attendus sont obtenus. Le domaine tssrlyon.lan est opérationnel : DNS, DHCP, comptes rangés selon AGDLP, GPO appliquées selon le service.

[← 2. L'annuaire nextinfo.local](02-annuaire-nextinfo.md) · [Retour au README](../README.md)
