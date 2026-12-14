<#
.SYNOPSIS
    Prépare le futur contrôleur de domaine : adresse IP fixe, DNS, nom. Puis redémarre.

.DESCRIPTION
    Étape 1 sur 8. À lancer en administrateur, sur le serveur.
    Reprend les réglages faits à la main pendant le TP du 29 octobre 2026 (tssrlyon.lan).

.EXAMPLE
    .\01-preparer-serveur.ps1
    .\01-preparer-serveur.ps1 -Nom SRVDC-02 -Adresse 192.168.1.11
#>
param(
    [string]$Nom = 'SRVDC-01',
    [string]$Adresse = '192.168.1.10',
    [int]$Longueur = 24,
    [string]$Passerelle = '192.168.1.254'
)

# La carte réseau active : la première dont l'état est « Up ».
$carte = Get-NetAdapter | Where-Object Status -eq 'Up' | Select-Object -First 1
if (-not $carte) { throw 'Aucune carte réseau active.' }

# Le DHCP coupé sur cette carte, l'ancienne adresse IPv4 et l'ancienne route par défaut retirées.
Set-NetIPInterface -InterfaceIndex $carte.ifIndex -Dhcp Disabled
Get-NetIPAddress -InterfaceIndex $carte.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue |
    Remove-NetIPAddress -Confirm:$false
Remove-NetRoute -InterfaceIndex $carte.ifIndex -DestinationPrefix '0.0.0.0/0' -Confirm:$false -ErrorAction SilentlyContinue

# L'adresse fixe et la passerelle.
New-NetIPAddress -InterfaceIndex $carte.ifIndex -IPAddress $Adresse -PrefixLength $Longueur -DefaultGateway $Passerelle | Out-Null

# Le DNS : le serveur lui-même, puis la boucle locale, comme dans le TP.
Set-DnsClientServerAddress -InterfaceIndex $carte.ifIndex -ServerAddresses $Adresse, '127.0.0.1'

Get-NetIPConfiguration -InterfaceIndex $carte.ifIndex

# Le nouveau nom n'est pris en compte qu'au redémarrage.
if ($env:COMPUTERNAME -ne $Nom) {
    Rename-Computer -NewName $Nom -Force
    Write-Host "Le serveur s'appellera $Nom. Redémarrage dans 10 secondes (Ctrl+C pour annuler)."
    Start-Sleep -Seconds 10
    Restart-Computer -Force
}
