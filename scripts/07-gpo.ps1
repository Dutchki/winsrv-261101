<#
.SYNOPSIS
    Crée et lie les trois GPO du TP : le fond d'écran, le panneau de configuration, l'invite de commandes.

.DESCRIPTION
    Étape 7 sur 8. À lancer sur le contrôleur, avec un compte administrateur du domaine, après 05-annuaire.ps1.
    Avant : copier l'image fond.jpg dans C:\Windows\SYSVOL\sysvol\<domaine>\scripts (le partage NETLOGON).

      fond ecran         liée à Utilisateurs                   tout le monde
      GPO_Pan_Config     liée à Comptabilite et Secretariat    tout le monde sauf l'informatique (par la liaison)
      GPO_INTERDIRE_CMD  liée à Utilisateurs                   tout le monde sauf GG_Informatique (par le filtrage)

    Ce sont des réglages de Configuration utilisateur : ils écrivent dans HKCU, comme les modèles d'administration de la console.

.EXAMPLE
    .\07-gpo.ps1
#>
param(
    [string]$Image = ''
)

Import-Module GroupPolicy, ActiveDirectory
$domaine = Get-ADDomain
if (-not $Image) { $Image = "\\$($domaine.DNSRoot)\NETLOGON\fond.jpg" }
$ouUtilisateurs = "OU=Utilisateurs,OU=TSSR-LYON,$($domaine.DistinguishedName)"

if (-not (Test-Path $Image)) { Write-Warning "Image introuvable : $Image. La GPO sera créée, mais le fond restera vide." }

function Assurer-GPO([string]$Nom) {
    try { Get-GPO -Name $Nom -ErrorAction Stop } catch { New-GPO -Name $Nom }
}
function Lier([string]$Nom, [string]$Cible) {
    $liens = (Get-GPInheritance -Target $Cible).GpoLinks | ForEach-Object DisplayName
    if ($liens -notcontains $Nom) { New-GPLink -Name $Nom -Target $Cible | Out-Null }
}

# 1. Le fond d'écran, pour tout le monde.
$null = Assurer-GPO 'fond ecran'
# « Papier peint du Bureau » : le chemin UNC de l'image (lisible depuis chaque poste), et le style 4 = Remplir.
Set-GPRegistryValue -Name 'fond ecran' -Key 'HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\System' -ValueName 'Wallpaper' -Type String -Value $Image | Out-Null
Set-GPRegistryValue -Name 'fond ecran' -Key 'HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\System' -ValueName 'WallpaperStyle' -Type String -Value '4' | Out-Null
# « Empêcher de modifier l'arrière-plan du Bureau ».
Set-GPRegistryValue -Name 'fond ecran' -Key 'HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\ActiveDesktop' -ValueName 'NoChangingWallPaper' -Type DWord -Value 1 | Out-Null
Lier 'fond ecran' $ouUtilisateurs

# 2. Le panneau de configuration et les Paramètres interdits, sauf à l'informatique : la GPO n'est pas liée à son OU.
$null = Assurer-GPO 'GPO_Pan_Config'
Set-GPRegistryValue -Name 'GPO_Pan_Config' -Key 'HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer' -ValueName 'NoControlPanel' -Type DWord -Value 1 | Out-Null
Lier 'GPO_Pan_Config' "OU=Comptabilite,$ouUtilisateurs"
Lier 'GPO_Pan_Config' "OU=Secretariat,$ouUtilisateurs"

# 3. L'invite de commandes interdite. 2 = l'invite est bloquée mais les scripts restent permis (1 bloquerait aussi les scripts).
$null = Assurer-GPO 'GPO_INTERDIRE_CMD'
Set-GPRegistryValue -Name 'GPO_INTERDIRE_CMD' -Key 'HKCU\Software\Policies\Microsoft\Windows\System' -ValueName 'DisableCMD' -Type DWord -Value 2 | Out-Null
Lier 'GPO_INTERDIRE_CMD' $ouUtilisateurs

# Le filtrage : « Refuser » à GG_Informatique sur le droit « Appliquer la stratégie de groupe ».
# Dans la console : onglet Délégation, Avancé. Ici, on ajoute la même règle d'accès sur l'objet GPO, dans l'annuaire.
$gpo = Get-GPO -Name 'GPO_INTERDIRE_CMD'
$groupe = Get-ADGroup 'GG_Informatique'
$objet = [ADSI]"LDAP://CN={$($gpo.Id)},CN=Policies,CN=System,$($domaine.DistinguishedName)"
$appliquer = [Guid]'edacfd8f-ffb3-11d1-b41d-00a0c968f939'   # le droit étendu « Appliquer la stratégie de groupe »
$regle = New-Object System.DirectoryServices.ActiveDirectoryAccessRule(
    $groupe.SID,
    [System.DirectoryServices.ActiveDirectoryRights]::ExtendedRight,
    [System.Security.AccessControl.AccessControlType]::Deny,
    $appliquer)
$objet.psbase.ObjectSecurity.AddAccessRule($regle)
$objet.psbase.CommitChanges()

foreach ($cible in $ouUtilisateurs, "OU=Comptabilite,$ouUtilisateurs", "OU=Secretariat,$ouUtilisateurs") {
    Get-GPInheritance -Target $cible | Select-Object Path, @{ n = 'GPO liées'; e = { ($_.GpoLinks | ForEach-Object DisplayName) -join ', ' } }
}
Get-GPPermission -Name 'GPO_INTERDIRE_CMD' -TargetName 'GG_Informatique' -TargetType Group
