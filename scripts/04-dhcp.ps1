<#
.SYNOPSIS
    Installe le serveur DHCP, l'autorise dans Active Directory et crée l'étendue LAN-TSSR-LYON.

.DESCRIPTION
    Étape 4 sur 8. À lancer sur le contrôleur, avec un compte administrateur du domaine.
    Étendue 192.168.1.100 à .200, .100 à .109 exclues (imprimantes), bail de 8 jours,
    options 003 (routeur), 006 (DNS) et 015 (nom de domaine).

.EXAMPLE
    .\04-dhcp.ps1
#>
param(
    [string]$AdresseServeur = '192.168.1.10',
    [string]$Etendue = '192.168.1.0',
    [string]$Debut = '192.168.1.100',
    [string]$Fin = '192.168.1.200',
    [string]$Masque = '255.255.255.0',
    [string]$ExclusionDebut = '192.168.1.100',
    [string]$ExclusionFin = '192.168.1.109',
    [string]$Routeur = '192.168.1.254'
)

$domaine = (Get-ADDomain).DNSRoot
$nom = "$($env:COMPUTERNAME.ToLower()).$domaine"

# Le rôle DHCP et sa console.
Install-WindowsFeature DHCP -IncludeManagementTools

# Ce que fait l'assistant « Terminer la configuration DHCP » :
# les groupes locaux Administrateurs DHCP et Utilisateurs DHCP, puis l'autorisation dans Active Directory.
# Sans autorisation, un serveur DHCP du domaine ne distribue aucune adresse.
Add-DhcpServerSecurityGroup
Restart-Service DHCPServer
Add-DhcpServerInDC -DnsName $nom -IPAddress $AdresseServeur

# Le Gestionnaire de serveur garde sinon son drapeau jaune « configuration requise ».
Set-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\ServerManager\Roles\12' -Name ConfigurationState -Value 2

# L'étendue, active tout de suite, avec un bail de 8 jours.
if (-not (Get-DhcpServerv4Scope -ScopeId $Etendue -ErrorAction SilentlyContinue)) {
    Add-DhcpServerv4Scope -Name 'LAN-TSSR-LYON' -Description 'Postes clients' `
        -StartRange $Debut -EndRange $Fin -SubnetMask $Masque `
        -LeaseDuration (New-TimeSpan -Days 8) -State Active
}

# La plage exclue : ces adresses ne seront jamais distribuées (réservées aux imprimantes).
if (-not (Get-DhcpServerv4ExclusionRange -ScopeId $Etendue -ErrorAction SilentlyContinue)) {
    Add-DhcpServerv4ExclusionRange -ScopeId $Etendue -StartRange $ExclusionDebut -EndRange $ExclusionFin
}

# Les options d'étendue : 003 Routeur, 006 Serveurs DNS, 015 Nom de domaine DNS.
Set-DhcpServerv4OptionValue -ScopeId $Etendue -Router $Routeur -DnsServer $AdresseServeur -DnsDomain $domaine

Get-DhcpServerInDC
Get-DhcpServerv4Scope | Format-Table ScopeId, Name, StartRange, EndRange, LeaseDuration, State
Get-DhcpServerv4OptionValue -ScopeId $Etendue | Format-Table OptionId, Name, Value
