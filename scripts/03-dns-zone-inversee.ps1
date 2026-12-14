<#
.SYNOPSIS
    Crée la zone de recherche inversée et le PTR du contrôleur, puis teste le DNS dans les deux sens.

.DESCRIPTION
    Étape 3 sur 8. À lancer sur le contrôleur, avec un compte administrateur du domaine.
    Prévu pour un réseau en /24 (ici 192.168.1.0/24).

.EXAMPLE
    .\03-dns-zone-inversee.ps1
#>
param(
    [string]$Reseau = '192.168.1.0/24',
    [string]$Adresse = '192.168.1.10'
)

$domaine = (Get-ADDomain).DNSRoot                        # tssrlyon.lan
$nom = "$($env:COMPUTERNAME.ToLower()).$domaine"         # srvdc-01.tssrlyon.lan

# La zone inversée : principale, intégrée à Active Directory, répliquée vers les DNS
# des contrôleurs du domaine, mises à jour dynamiques sécurisées seulement.
$octets = $Adresse.Split('.')
$zone = '{2}.{1}.{0}.in-addr.arpa' -f $octets[0], $octets[1], $octets[2]   # 1.168.192.in-addr.arpa
if (-not (Get-DnsServerZone -Name $zone -ErrorAction SilentlyContinue)) {
    Add-DnsServerPrimaryZone -NetworkId $Reseau -ReplicationScope Domain -DynamicUpdate Secure
}

# Le PTR du contrôleur : « 10 » dans la zone 1.168.192.in-addr.arpa pointe vers son nom complet.
# Dans la console, c'est la case « Mettre à jour l'enregistrement de pointeur (PTR) associé ».
if (-not (Get-DnsServerResourceRecord -ZoneName $zone -Name $octets[3] -RRType Ptr -ErrorAction SilentlyContinue)) {
    Add-DnsServerResourceRecordPtr -ZoneName $zone -Name $octets[3] -PtrDomainName "$nom."
}

# Les tests : le nom vers l'adresse (A), l'adresse vers le nom (PTR), et les SRV qui annoncent le contrôleur.
Resolve-DnsName $nom -Type A
Resolve-DnsName $Adresse -Type PTR
Resolve-DnsName "_ldap._tcp.$domaine" -Type SRV
