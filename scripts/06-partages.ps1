<#
.SYNOPSIS
    Crée C:\Partages et ses quatre dossiers, les partage, et règle leurs droits NTFS selon AGDLP.

.DESCRIPTION
    Étape 6 sur 8. À lancer sur le contrôleur, avec un compte administrateur du domaine, après 05-annuaire.ps1.
    Partage : Utilisateurs authentifiés en contrôle total. NTFS : héritage coupé, Utilisateurs retiré,
    puis le groupe de domaine local de chaque dossier. Le partage ouvre, NTFS filtre.

.EXAMPLE
    .\06-partages.ps1
#>
param(
    [string]$Racine = 'C:\Partages'
)

$netbios = (Get-ADDomain).NetBIOSName      # TSSRLYON

# Les noms des comptes intégrés changent avec la langue de Windows : on passe par leur SID.
# S-1-5-11 = Utilisateurs authentifiés.
$authentifies = (New-Object System.Security.Principal.SecurityIdentifier 'S-1-5-11').Translate([System.Security.Principal.NTAccount]).Value

# Chaque dossier, et le droit de chaque groupe de domaine local : M = modification, RX = lecture et exécution.
$dossiers = [ordered]@{
    'Comptabilite' = @('DL_Compta_RW:M')
    'Secretariat'  = @('DL_Secretariat_RW:M')
    'Informatique' = @('DL_Info_RW:M')
    'Commun'       = @('DL_Commun_R:RX', 'DL_Commun_RW:M')
}

foreach ($nom in $dossiers.Keys) {
    $chemin = Join-Path $Racine $nom
    New-Item -ItemType Directory -Path $chemin -Force | Out-Null

    # Le partage, sans « Tout le monde ».
    if (-not (Get-SmbShare -Name $nom -ErrorAction SilentlyContinue)) {
        New-SmbShare -Name $nom -Path $chemin -FullAccess $authentifies | Out-Null
    }

    # NTFS : l'héritage coupé, en gardant une copie des droits hérités (Administrateurs, Système, CREATEUR PROPRIETAIRE)…
    icacls $chemin /inheritance:d | Out-Null
    # … sauf la ligne Utilisateurs (S-1-5-32-545), retirée.
    icacls $chemin /remove:g '*S-1-5-32-545' | Out-Null

    # Le groupe de domaine local du dossier ; (OI)(CI) : le droit vaut aussi pour les fichiers et sous-dossiers.
    foreach ($droit in $dossiers[$nom]) {
        $groupe, $niveau = $droit.Split(':')
        icacls $chemin /grant "${netbios}\${groupe}:(OI)(CI)$niveau" | Out-Null
    }
}

Get-SmbShare -Name @($dossiers.Keys) | Format-Table Name, Path
foreach ($nom in $dossiers.Keys) { icacls (Join-Path $Racine $nom) }
