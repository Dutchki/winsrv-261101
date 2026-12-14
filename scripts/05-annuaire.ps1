<#
.SYNOPSIS
    Crée les OU, les groupes (AGDLP), les comptes de comptes.csv et les horaires du secrétariat.

.DESCRIPTION
    Étape 5 sur 8. À lancer sur le contrôleur, avec un compte administrateur du domaine.
    Peut être relancé : ce qui existe déjà est laissé tel quel.
    Les comptes de comptes.csv sont fictifs. Leur mot de passe initial est demandé à la saisie.

.EXAMPLE
    .\05-annuaire.ps1
#>
param(
    [string]$Csv = (Join-Path $PSScriptRoot 'comptes.csv')
)

Import-Module ActiveDirectory
$domaine = Get-ADDomain
$racine = $domaine.DistinguishedName      # DC=tssrlyon,DC=lan

# Une OU, protégée contre la suppression accidentelle, seulement si elle n'existe pas encore.
function Assurer-OU([string]$Nom, [string]$Parent) {
    $dn = "OU=$Nom,$Parent"
    if (-not (Get-ADOrganizationalUnit -Filter "DistinguishedName -eq '$dn'")) {
        New-ADOrganizationalUnit -Name $Nom -Path $Parent -ProtectedFromAccidentalDeletion $true
    }
    return $dn
}

# L'arborescence : TSSR-LYON > Utilisateurs (un sous-OU par service), Groupes, Ordinateurs.
$ouSociete = Assurer-OU 'TSSR-LYON' $racine
$ouUtilisateurs = Assurer-OU 'Utilisateurs' $ouSociete
$ouGroupes = Assurer-OU 'Groupes' $ouSociete
$null = Assurer-OU 'Ordinateurs' $ouSociete
foreach ($service in 'Comptabilite', 'Secretariat', 'Informatique') {
    $null = Assurer-OU $service $ouUtilisateurs
}

# Les groupes de sécurité : globaux (qui sont les gens), de domaine local (quel accès est donné).
function Assurer-Groupe([string]$Nom, [string]$Etendue) {
    if (-not (Get-ADGroup -Filter "Name -eq '$Nom'")) {
        New-ADGroup -Name $Nom -GroupScope $Etendue -GroupCategory Security -Path $ouGroupes
    }
}
foreach ($g in 'GG_Comptabilite', 'GG_Secretariat', 'GG_Informatique') { Assurer-Groupe $g 'Global' }
foreach ($g in 'DL_Compta_RW', 'DL_Secretariat_RW', 'DL_Info_RW', 'DL_Commun_R', 'DL_Commun_RW') { Assurer-Groupe $g 'DomainLocal' }

# Les comptes : chacun dans l'OU de son service et dans le groupe global de son service.
# Comme dans le TP : le mot de passe n'expire jamais et l'utilisateur ne peut pas le changer.
$comptes = Import-Csv -Path $Csv -Delimiter ';'
$motDePasse = Read-Host -AsSecureString 'Mot de passe initial des comptes'
foreach ($c in $comptes) {
    if (-not (Get-ADUser -Filter "SamAccountName -eq '$($c.Login)'")) {
        New-ADUser -Name "$($c.Prenom) $($c.Nom)" -GivenName $c.Prenom -Surname $c.Nom `
            -DisplayName "$($c.Prenom) $($c.Nom)" `
            -SamAccountName $c.Login -UserPrincipalName "$($c.Login)@$($domaine.DNSRoot)" `
            -Path "OU=$($c.Service),$ouUtilisateurs" `
            -AccountPassword $motDePasse -Enabled $true `
            -CannotChangePassword $true -PasswordNeverExpires $true
    }
    Add-ADGroupMember -Identity "GG_$($c.Service)" -Members $c.Login
}

# AGDLP : les groupes globaux dans les groupes de domaine local. Les droits NTFS iront aux DL_ (06-partages.ps1).
$imbrications = [ordered]@{
    'DL_Compta_RW'      = @('GG_Comptabilite')
    'DL_Secretariat_RW' = @('GG_Secretariat')
    'DL_Info_RW'        = @('GG_Informatique')
    'DL_Commun_R'       = @('GG_Comptabilite', 'GG_Secretariat')
    'DL_Commun_RW'      = @('GG_Informatique')
}
foreach ($dl in $imbrications.Keys) {
    Add-ADGroupMember -Identity $dl -Members $imbrications[$dl]
}

# Les horaires d'accès du secrétariat : du lundi au vendredi, de 8 h à 18 h.
# Active Directory les range sur 21 octets, 168 bits : un par heure de la semaine, en heure UTC, à partir du dimanche 0 h.
function Horaires-Bureau([int]$Debut = 8, [int]$Fin = 18) {
    $octets = New-Object byte[] 21
    $decalage = [int][System.TimeZoneInfo]::Local.BaseUtcOffset.TotalHours   # +1 à Paris (heure d'hiver)
    foreach ($jour in 1..5) {                                               # 0 = dimanche, 1 = lundi… 5 = vendredi
        foreach ($heure in $Debut..($Fin - 1)) {
            $bit = (($jour * 24 + $heure - $decalage) % 168 + 168) % 168
            $i = [int][math]::Floor($bit / 8)
            $octets[$i] = $octets[$i] -bor (1 -shl ($bit % 8))
        }
    }
    return , $octets
}
$horaires = Horaires-Bureau
foreach ($c in $comptes | Where-Object Service -eq 'Secretariat') {
    Set-ADUser -Identity $c.Login -Replace @{ logonHours = $horaires }
}

Get-ADUser -Filter * -SearchBase $ouUtilisateurs -Properties MemberOf |
    Format-Table Name, SamAccountName, Enabled, @{ n = 'Groupes'; e = { ($_.MemberOf | ForEach-Object { ($_ -split ',')[0] -replace 'CN=' }) -join ', ' } }
