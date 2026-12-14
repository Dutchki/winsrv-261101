<#
.SYNOPSIS
    Vérifie l'infrastructure, sans rien modifier : domaine, DNS, DHCP, annuaire, partages, GPO.

.DESCRIPTION
    Étape 8 sur 8. À lancer sur le contrôleur. Ne fait que lire : on peut le relancer à tout moment.
    Sur un poste client, les commandes à taper sont à la fin, en commentaire.

.EXAMPLE
    .\08-verifier.ps1
#>
param(
    [string]$Adresse = '192.168.1.10',
    [string]$Etendue = '192.168.1.0'
)

$domaine = Get-ADDomain
$ouSociete = "OU=TSSR-LYON,$($domaine.DistinguishedName)"
function Titre([string]$Texte) { Write-Host "`n== $Texte ==" -ForegroundColor Cyan }

Titre 'Le domaine'
$domaine | Select-Object DNSRoot, NetBIOSName, DomainMode, PDCEmulator, RIDMaster | Format-List
dcdiag /q          # n'affiche que les erreurs : rien, c'est bon signe

Titre 'Le DNS'
Resolve-DnsName "_ldap._tcp.$($domaine.DNSRoot)" -Type SRV | Format-Table Name, NameTarget, Port
Resolve-DnsName $Adresse -Type PTR | Format-Table Name, NameHost

Titre 'Le DHCP'
Get-DhcpServerInDC | Format-Table DnsName, IPAddress
Get-DhcpServerv4Scope | Format-Table ScopeId, Name, StartRange, EndRange, LeaseDuration, State
Get-DhcpServerv4ExclusionRange -ScopeId $Etendue | Format-Table StartRange, EndRange
Get-DhcpServerv4OptionValue -ScopeId $Etendue | Format-Table OptionId, Name, Value
Get-DhcpServerv4Lease -ScopeId $Etendue | Format-Table IPAddress, HostName, LeaseExpiryTime

Titre "L'annuaire"
Get-ADOrganizationalUnit -Filter * -SearchBase $ouSociete | Format-Table Name, DistinguishedName
foreach ($dl in Get-ADGroup -Filter "Name -like 'DL_*'" | Sort-Object Name) {
    $membres = (Get-ADGroupMember -Identity $dl | ForEach-Object Name) -join ', '
    '{0,-20} <- {1}' -f $dl.Name, $membres
}
Get-ADComputer -Filter * -SearchBase "OU=Ordinateurs,$ouSociete" | Format-Table Name, DistinguishedName

Titre 'Les partages'
Get-SmbShare -Special $false | Where-Object Path -like 'C:\Partages*' | Format-Table Name, Path

Titre 'Les GPO'
Get-GPO -All | Sort-Object DisplayName | Format-Table DisplayName, GpoStatus, ModificationTime
foreach ($ou in "OU=Utilisateurs,$ouSociete", "OU=Comptabilite,OU=Utilisateurs,$ouSociete", "OU=Secretariat,OU=Utilisateurs,$ouSociete", "OU=Informatique,OU=Utilisateurs,$ouSociete") {
    $h = Get-GPInheritance -Target $ou
    '{0,-14} liées : {1} | héritées : {2}' -f ($ou -split ',')[0].Substring(3), (($h.GpoLinks | ForEach-Object DisplayName) -join ', '), (($h.InheritedGpoLinks | ForEach-Object DisplayName) -join ', ')
}

# Sur PC-CLIENT01, avec un compte de chaque service :
#   ipconfig /all        l'adresse, la passerelle, le DNS et le suffixe reçus du DHCP
#   gpupdate /force      applique les GPO tout de suite (fermer et rouvrir la session pour le fond d'écran)
#   gpresult /r          les GPO appliquées, et celles qui sont refusées par le filtrage
