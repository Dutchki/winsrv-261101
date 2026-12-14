<#
.SYNOPSIS
    Installe AD DS et crée la forêt : le serveur devient le premier contrôleur du domaine.

.DESCRIPTION
    Étape 2 sur 8. À lancer en administrateur, après 01-preparer-serveur.ps1 et le redémarrage.
    Le mot de passe DSRM est demandé à la saisie : il n'est écrit nulle part.
    Le serveur redémarre tout seul à la fin. Ouvrir ensuite la session avec TSSRLYON\Administrateur.

.EXAMPLE
    .\02-creer-foret.ps1
#>
param(
    [string]$Domaine = 'tssrlyon.lan',
    [string]$NetBios = 'TSSRLYON'
)

# Le rôle AD DS et ses outils d'administration (consoles et module PowerShell).
Install-WindowsFeature AD-Domain-Services -IncludeManagementTools

# Le mot de passe du mode de restauration des services d'annuaire (DSRM).
$dsrm = Read-Host -AsSecureString "Mot de passe DSRM (mode de restauration des services d'annuaire)"

# La nouvelle forêt : niveaux fonctionnels Windows Server 2025, le DNS installé avec,
# la base et SYSVOL aux emplacements par défaut. C'est la commande que montre « Afficher le script » dans l'assistant.
Install-ADDSForest `
    -DomainName $Domaine `
    -DomainNetbiosName $NetBios `
    -ForestMode 'Win2025' `
    -DomainMode 'Win2025' `
    -InstallDns `
    -CreateDnsDelegation:$false `
    -DatabasePath 'C:\Windows\NTDS' `
    -LogPath 'C:\Windows\NTDS' `
    -SysvolPath 'C:\Windows\SYSVOL' `
    -SafeModeAdministratorPassword $dsrm `
    -Force
