# 1. Le poste Windows 11, seul

21 octobre 2026. Un poste Windows 11 en groupe de travail, dans une machine virtuelle VMware Workstation, sur le réseau NAT de VMware (192.168.233.0/24). C'est le point de départ : sans domaine, tout se règle poste par poste.

[← Retour au README](../README.md) · [2. L'annuaire nextinfo.local →](02-annuaire-nextinfo.md)

## Les comptes locaux

Deux comptes créés dans la console **Utilisateurs et groupes locaux** (`lusrmgr.msc`) :

| Compte | Rôle | Réglage |
| --- | --- | --- |
| `User01` | utilisateur standard | doit changer son mot de passe à la première connexion |
| `Admin01` | administrateur du poste | ajouté au groupe **Administrateurs** |

Clic droit sur **Utilisateurs**, **Nouvel utilisateur** : nom, nom complet, mot de passe, et la case « L'utilisateur doit changer le mot de passe à la prochaine ouverture de session ». Même procédure pour `Admin01`.

![Création de User01 dans lusrmgr.msc, avec le changement de mot de passe imposé à la première connexion](captures/poste-windows-11/01-nouvel-utilisateur.png)

Pour faire de `Admin01` un administrateur : ses propriétés, onglet **Membre de**, **Ajouter**, puis `Administrateurs`.

![Admin01 membre des groupes Administrateurs et Utilisateurs](captures/poste-windows-11/02-admin01-administrateurs.png)

> Sur un poste seul, ces comptes n'existent que sur ce poste. Sur dix postes, il faudrait les créer dix fois.

## La configuration IP

### Lire la configuration

```bat
ipconfig
ipconfig /all
```

- `ipconfig` donne l'essentiel : adresse IPv4, masque, passerelle.
- `ipconfig /all` ajoute le reste : adresse physique (MAC), DHCP activé ou non, serveur DHCP, durée du bail, serveurs DNS.

Ici, le poste reçoit tout du DHCP de VMware : l'adresse 192.168.233.128, la passerelle 192.168.233.2, le serveur DHCP 192.168.233.254.

![ipconfig /all : DHCP activé, bail obtenu le 21 octobre, serveur DHCP 192.168.233.254](captures/poste-windows-11/03-ipconfig-all.png)

### Une adresse fixe, puis le retour au DHCP

Dans `ncpa.cpl`, propriétés de la carte, **Protocole Internet version 4 (TCP/IPv4)**, **Utiliser l'adresse IP suivante** :

| Paramètre | Valeur |
| --- | --- |
| Adresse IP | 192.168.1.50 |
| Masque | 255.255.255.0 |
| Passerelle | 192.168.1.1 |
| DNS préféré | 8.8.8.8 |

![L'adresse fixe 192.168.1.50 saisie dans les propriétés TCP/IPv4](captures/poste-windows-11/04-ip-fixe.png)

Ces valeurs sont celles de l'exercice, pas celles du réseau de VMware : la passerelle 192.168.1.1 n'y existe pas. L'étape suivante était de revenir en DHCP (**Obtenir une adresse IP automatiquement** et **Obtenir les adresses des serveurs DNS automatiquement**). Le poste reprend alors un bail, à 11 h 20.

![ipconfig /all après le retour au DHCP : nouveau bail, même adresse 192.168.233.128](captures/poste-windows-11/05-retour-dhcp.png)

## Les tests du réseau

```bat
ping 8.8.8.8
ping www.google.com
tracert www.google.com
nslookup www.google.com
```

| Commande | Ce qu'elle vérifie |
| --- | --- |
| `ping 8.8.8.8` | La sortie vers Internet, sans DNS : on vise une adresse IP. |
| `ping www.google.com` | La même chose, avec la résolution de nom en plus. Si le premier marche et pas le second, c'est le DNS. |
| `tracert www.google.com` | Le chemin, routeur par routeur, jusqu'à la destination. Utile pour voir où ça coince. |
| `nslookup www.google.com` | La question posée directement au serveur DNS, et sa réponse. |

![ping 8.8.8.8 : 4 paquets envoyés, 4 reçus, 6 ms en moyenne](captures/poste-windows-11/06-ping-ip.png)

![ping www.google.com : le nom est résolu en 142.251.155.119, aucune perte](captures/poste-windows-11/07-ping-nom.png)

Le `tracert` a mis 12 sauts pour sortir jusqu'à Google. Sa capture n'est pas publiée : elle montre les routeurs du fournisseur d'accès.

`nslookup` répond, mais commence par « Serveur : UnKnown ». Ce n'est pas une erreur de résolution : au démarrage, `nslookup` cherche le **nom** de son serveur DNS (192.168.233.2), et ce serveur n'a pas d'enregistrement PTR. La réponse elle-même est « ne faisant pas autorité » : elle vient du cache d'un serveur intermédiaire, pas du serveur qui gère le domaine.

![nslookup www.google.com : Serveur UnKnown, réponse ne faisant pas autorité](captures/poste-windows-11/08-nslookup-unknown.png)

Sur le domaine tssrlyon.lan, la zone de recherche inversée règle ce point : voir la [partie 3](03-infrastructure-tssrlyon.md#la-zone-de-recherche-inversée).

## Le dossier partagé

Un dossier `PARTAGE_TECH`, partagé avec le **Partage avancé** : **Partager ce dossier**, puis **Autorisations** en lecture et écriture.

![Les propriétés de PARTAGE_TECH : le chemin réseau et la protection par mot de passe](captures/poste-windows-11/09-partage-tech.png)

Depuis un second poste du même réseau, **Réseau**, puis le nom du premier poste : le dossier s'ouvre, avec son contenu.

![Le dossier partagé ouvert depuis un second poste, par Réseau > DESKTOP-QA3RAFF > partage_tech](captures/poste-windows-11/10-acces-depuis-un-autre-pc.png)

La capture des propriétés le rappelle : avec la protection par mot de passe, il faut **un compte sur le poste qui partage**. En groupe de travail, chaque poste a sa liste de comptes. C'est exactement ce que le domaine va centraliser.

[← Retour au README](../README.md) · [2. L'annuaire nextinfo.local →](02-annuaire-nextinfo.md)
