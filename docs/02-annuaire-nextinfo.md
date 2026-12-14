# 2. L'annuaire nextinfo.local

26 octobre 2026. Un domaine Active Directory pour une société fictive, NEXTINFO : deux contrôleurs de domaine, dont un en Server Core, puis l'organisation de l'annuaire.

[← 1. Le poste Windows 11](01-poste-windows-11.md) · [Retour au README](../README.md) · [3. L'infrastructure tssrlyon.lan →](03-infrastructure-tssrlyon.md)

## Les deux serveurs

| Paramètre | DC-01 | DC-CORE |
| --- | --- | --- |
| Installation | Windows Server 2025, expérience utilisateur | Windows Server 2025, Server Core |
| Rôle | premier contrôleur : crée la forêt | second contrôleur |
| Adresse IP | 192.168.0.100/24 | 192.168.0.102/24 |
| Passerelle | 192.168.0.254 | 192.168.0.254 |
| DNS préféré | 192.168.0.100 | 192.168.0.100 |
| DNS auxiliaire | 127.0.0.1 | 127.0.0.1 |

Les deux serveurs avaient été installés, renommés et adressés lors du TP précédent. Server Core n'a pas d'interface graphique : il se configure avec `sconfig` (un menu en mode texte) et PowerShell.

## Créer la forêt sur DC-01

1. **Gestionnaire de serveur**, **Gérer**, **Ajouter des rôles et fonctionnalités**, cocher **Services AD DS**.
2. À la fin de l'installation, le drapeau jaune : **Promouvoir ce serveur en contrôleur de domaine**.
3. **Ajouter une nouvelle forêt**, nom de domaine racine `nextinfo.local`.

![L'assistant de promotion : ajouter une nouvelle forêt nommée nextinfo.local](captures/annuaire-nextinfo/01-nouvelle-foret.png)

4. Les niveaux fonctionnels sur Windows Server 2025, **Serveur DNS** et **Catalogue global** cochés, et le mot de passe DSRM.

![Niveaux fonctionnels Windows Server 2025, DNS et catalogue global cochés, mot de passe DSRM masqué](captures/annuaire-nextinfo/02-options-du-controleur.png)

5. L'avertissement sur la délégation DNS : ignoré. Nom NetBIOS : `NEXTINFO`. Chemins par défaut.

Avant de lancer l'installation, le bouton **Afficher le script** montre la commande que l'assistant va exécuter : `Install-ADDSForest`, avec `-DomainName "nextinfo.local"`, `-DomainNetbiosName "NEXTINFO"` et `-InstallDns:$true`. L'assistant n'est qu'une interface pour PowerShell.

Après le redémarrage, la session s'ouvre avec le compte du domaine :

```bat
whoami
hostname
```

![whoami répond nextinfo\administrateur, hostname répond DC-01](captures/annuaire-nextinfo/03-session-domaine.png)

Puis les vérifications :

```powershell
Get-ADDomain   # le domaine, son nom NetBIOS, son niveau fonctionnel, ses maîtres d'opérations
dcdiag         # une batterie de tests du contrôleur : réplication, services, SYSVOL, NETLOGON…
```

`Get-ADDomain` confirme nextinfo.local, NetBIOS `NEXTINFO`, niveau Windows Server 2025. `dcdiag` réussit ses tests principaux : connectivité, services, partages SYSVOL et NETLOGON, annonce du contrôleur.

**Le mot de passe DSRM** (*Directory Services Restore Mode*) est celui d'un administrateur local, pour démarrer le contrôleur en mode de restauration : Active Directory y est arrêté, ce qui permet de réparer ou de restaurer sa base.

**L'avertissement de délégation DNS** n'est pas grave : l'assistant voudrait créer une délégation dans la zone parente, `.local`, qui n'existe sur aucun serveur. DC-01 héberge lui-même la zone nextinfo.local, et les machines du domaine l'interrogent directement.

## Ajouter DC-CORE comme second contrôleur

Sur DC-CORE, l'option 15 de `sconfig` ouvre PowerShell. Son DNS préféré pointe déjà sur DC-01 (192.168.0.100) : c'est indispensable, car DC-CORE doit trouver le domaine pour le rejoindre, et seul DC-01 le connaît.

```powershell
# Le rôle AD DS et ses outils d'administration
Install-WindowsFeature AD-Domain-Services -IncludeManagementTools

# La promotion : un contrôleur de plus dans le domaine existant, avec le DNS.
# Get-Credential demande le mot de passe de l'administrateur du domaine ; la commande demande ensuite le mot de passe DSRM.
Install-ADDSDomainController -DomainName nextinfo.local -InstallDns -Credential (Get-Credential NEXTINFO\Administrateur)
```

![Install-ADDSDomainController sur DC-CORE : validation de l'environnement, tests réussis, installation du DNS](captures/annuaire-nextinfo/04-promotion-dc-core.png)

Après le redémarrage, la réplication entre les deux contrôleurs :

```bat
repadmin /replsummary
```

![repadmin /replsummary : 0 échec sur 5, dans les deux sens, entre DC-01 et DC-CORE](captures/annuaire-nextinfo/05-replication.png)

Zéro échec sur cinq, dans les deux sens. Chaque contrôleur a maintenant une copie complète de l'annuaire et du DNS : si l'un tombe, l'autre répond.

## Les rôles FSMO et le catalogue global

```bat
netdom query fsmo
```

![netdom query fsmo : les cinq rôles sur DC-01](captures/annuaire-nextinfo/06-roles-fsmo.png)

Les cinq rôles sont sur DC-01 : le premier contrôleur de la forêt les reçoit tous à sa création. Deux existent une seule fois dans toute la forêt (maître de schéma, maître d'attribution de noms de domaine), les trois autres une fois par domaine (émulateur PDC, maître RID, maître d'infrastructure).

Dans **Sites et services Active Directory**, les propriétés de **NTDS Settings** de chaque serveur : les deux sont catalogues globaux.

![NTDS Settings de DC-CORE et de DC-01 : type de contrôleur, catalogue global](captures/annuaire-nextinfo/07-catalogues-globaux.png)

Le transfert de l'émulateur PDC vers DC-CORE, puis la vérification :

```powershell
Move-ADDirectoryServerOperationMasterRole -Identity DC-CORE -OperationMasterRole PDCEmulator
netdom query fsmo
```

![Le rôle PDC transféré : netdom query fsmo affiche DC-CORE comme contrôleur de domaine principal](captures/annuaire-nextinfo/08-transfert-pdc.png)

Puis le rôle rendu à DC-01, avec la même commande et `-Identity DC-01`.

## Les unités d'organisation

L'arborescence voulue :

```text
nextinfo.local
└── NEXTINFO
    ├── Utilisateurs
    │   ├── Comptabilité
    │   ├── Commercial
    │   └── Informatique
    ├── Groupes
    ├── Ordinateurs
    └── Serveurs
```

Créée de quatre façons, pour les connaître toutes :

| OU | Méthode |
| --- | --- |
| NEXTINFO | la console **Utilisateurs et ordinateurs Active Directory** (`dsa.msc`) |
| Utilisateurs | le **Centre d'administration Active Directory** |
| Groupes | la commande `dsadd` |
| Ordinateurs, Serveurs | PowerShell, `New-ADOrganizationalUnit` |

Le Centre d'administration garde un **Historique de Windows PowerShell** : on y voit la commande qu'il a lancée, `New-ADOrganizationalUnit` avec `-ProtectedFromAccidentalDeletion:$true`.

```bat
dsadd ou "OU=Groupes,OU=NEXTINFO,DC=nextinfo,DC=local"
```

![dsadd ou : la commande réussit et crée l'OU Groupes](captures/annuaire-nextinfo/09-ou-dsadd.png)

```powershell
New-ADOrganizationalUnit -Name "Servers" -Path "OU=NEXTINFO,DC=nextinfo,DC=local"
```

![New-ADOrganizationalUnit en PowerShell](captures/annuaire-nextinfo/10-ou-powershell.png)

![L'arborescence sous NEXTINFO : Groupes, Ordinateurs, Servers, Utilisateurs](captures/annuaire-nextinfo/11-arborescence.png)

L'OU des serveurs s'appelle « Servers » dans mon labo, et non « Serveurs » : une faute de frappe, sans effet sur la suite.

Supprimer cette OU échoue :

![Suppression refusée : l'objet est protégé contre les suppressions accidentelles](captures/annuaire-nextinfo/12-suppression-protegee.png)

La protection contre la suppression accidentelle est cochée par défaut : elle ajoute une autorisation qui **refuse** la suppression à tout le monde, administrateur compris. Pour supprimer, il faut d'abord la décocher (voir la [partie 3](03-infrastructure-tssrlyon.md#une-ou-protégée)).

## Les utilisateurs

Six comptes fictifs, deux par service, créés avec trois méthodes :

| Service | Compte | Méthode |
| --- | --- | --- |
| Comptabilité | Marie Durand (`mdurand`), Paul Martin (`pmartin`) | console ADUC |
| Commercial | Sophie Bernard (`sbernard`), Lucas Petit (`lpetit`) | `dsadd user` |
| Informatique | Thomas Moreau (`tmoreau`), Julie Lefevre (`jlefevre`) | `New-ADUser` |

Règles communes : le login est l'initiale du prénom suivie du nom, en minuscules ; l'UPN est `login@nextinfo.local` ; changement du mot de passe imposé à la première connexion.

![Création de Paul Martin dans l'OU Comptabilité, avec changement de mot de passe à la prochaine ouverture de session](captures/annuaire-nextinfo/13-utilisateur-console.png)

```powershell
# Un compte en PowerShell : le mot de passe est demandé, jamais écrit dans la commande
New-ADUser -Name "Thomas Moreau" -GivenName Thomas -Surname Moreau `
  -SamAccountName tmoreau -UserPrincipalName tmoreau@nextinfo.local `
  -Path "OU=Informatique,OU=Utilisateurs,OU=NEXTINFO,DC=nextinfo,DC=local" `
  -AccountPassword (Read-Host -AsSecureString "Mot de passe initial") `
  -ChangePasswordAtLogon $true -Enabled $true

# La vérification : les six comptes, et leur état
Get-ADUser -Filter * -SearchBase "OU=Utilisateurs,OU=NEXTINFO,DC=nextinfo,DC=local" |
  Format-Table Name, SamAccountName, Enabled
```

Le jour du TP, le mot de passe était écrit en clair dans la commande, avec `ConvertTo-SecureString … -AsPlainText`. La version ci-dessus le demande à la saisie : il ne reste ni dans l'historique, ni dans un script.

![Get-ADUser : les six comptes existent et sont activés](captures/annuaire-nextinfo/14-six-comptes.png)

`Search-ADAccount -AccountDisabled` ne renvoie que `krbtgt` et `Invité`, désactivés par défaut : aucun des six comptes.

**sAMAccountName ou UPN ?** Le sAMAccountName est le nom d'ouverture de session historique, 20 caractères au plus, utilisé sous la forme `NEXTINFO\mdurand`. L'UPN a la forme d'une adresse, `mdurand@nextinfo.local`, et il est unique dans toute la forêt. Les deux ouvrent le même compte.

## Les groupes

Trois groupes globaux de sécurité dans l'OU Groupes : `GG-Comptabilite` à la console, les deux autres en PowerShell.

```powershell
New-ADGroup -Name "GG-Commercial" -GroupScope Global -GroupCategory Security -Path "OU=Groupes,OU=NEXTINFO,DC=nextinfo,DC=local"

Add-ADGroupMember -Identity "GG-Comptabilite" -Members mdurand, pmartin
Add-ADGroupMember -Identity "GG-Commercial"   -Members sbernard, lpetit
Add-ADGroupMember -Identity "GG-Informatique" -Members tmoreau, jlefevre

Get-ADGroupMember -Identity "GG-Commercial" | Select-Object Name, SamAccountName
```

![Les trois groupes globaux de sécurité dans l'OU Groupes](captures/annuaire-nextinfo/15-groupes-globaux.png)

![Get-ADGroupMember : Sophie Bernard et Lucas Petit dans GG-Commercial](captures/annuaire-nextinfo/16-membres-du-groupe.png)

Un groupe de **sécurité** sert à donner des droits ; un groupe de **distribution** n'est qu'une liste de diffusion pour la messagerie. Pour lister les groupes d'un compte : `Get-ADPrincipalGroupMembership -Identity sbernard`, ou `net user sbernard /domain` en invite de commandes.

## Joindre un poste au domaine

Pas de capture pour cette partie. La méthode : le DNS du poste sur 192.168.0.100, puis `sysdm.cpl` ou PowerShell :

```powershell
Add-Computer -DomainName nextinfo.local -Credential NEXTINFO\Administrateur -Restart
```

L'objet ordinateur est créé dans **Computers**, qui n'est pas une OU mais un conteneur système : on ne peut pas y lier de GPO. D'où son déplacement dans l'OU Ordinateurs. Pour un poste sans accès au réseau, `djoin /provision` prépare la jonction sur un ordinateur du domaine, et `djoin /requestODJ` l'applique sur le poste, hors connexion.

## Déléguer la réinitialisation des mots de passe

Clic droit sur l'OU Utilisateurs, **Délégation de contrôle**, le groupe `GG-Informatique`, la tâche **Réinitialiser les mots de passe utilisateur et forcer le changement de mot de passe lors de la prochaine ouverture de session**.

![Les autorisations ajoutées : GG-Informatique peut réinitialiser le mot de passe des objets utilisateur descendants](captures/annuaire-nextinfo/17-delegation.png)

Le test, avec le compte de Thomas Moreau : il réinitialise le mot de passe de Sophie Bernard…

![Le mot de passe de Sophie Bernard a été changé, par Thomas Moreau](captures/annuaire-nextinfo/18-delegation-testee.png)

… mais ne peut pas modifier son numéro de téléphone. C'est le **moindre privilège** : le groupe informatique peut réinitialiser un mot de passe, et rien d'autre, et seulement dans l'OU Utilisateurs. Dans le groupe Admins du domaine, il aurait tous les droits sur tout le domaine, et un compte piraté ferait bien plus de dégâts.

## La corbeille Active Directory

Dans le **Centre d'administration Active Directory**, clic droit sur nextinfo.local, **Activer la Corbeille**.

![Le menu du domaine dans le Centre d'administration : Activer la Corbeille](captures/annuaire-nextinfo/19-activer-la-corbeille.png)

Le test : Lucas Petit supprimé, puis retrouvé dans **Deleted Objects** et restauré.

![Lucas Petit dans le conteneur Deleted Objects, prêt à être restauré](captures/annuaire-nextinfo/20-restaurer.png)

```powershell
Get-ADUser lpetit -Properties MemberOf
```

![Lucas Petit restauré : de retour dans l'OU Commercial, toujours membre de GG-Commercial](captures/annuaire-nextinfo/21-compte-restaure.png)

Il retrouve son OU **et ses groupes**, ce qu'une simple recréation du compte n'aurait pas fait. L'activation est irréversible, pour toute la forêt, et demande au moins le niveau fonctionnel Windows Server 2008 R2.

[← 1. Le poste Windows 11](01-poste-windows-11.md) · [Retour au README](../README.md) · [3. L'infrastructure tssrlyon.lan →](03-infrastructure-tssrlyon.md)
