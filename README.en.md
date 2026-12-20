<!--
  English version of the README, read by the portfolio for its English pages.
  Same plan as the README: title, summary (the first paragraph under the title), diagram, then
  The need, Steps, What went wrong, The result, What I learned. The technical documentation is in French.
-->

![Banner: from a standalone computer to a Windows Server domain](docs/banniere.png)

# From a standalone computer to a Windows Server domain

A Windows 11 computer set up by hand, then two domains built on Windows Server 2025: two controllers, one of them Server Core, DNS, DHCP, a folder per department and GPOs, tested with an account from each department.

![Diagram: the two labs, nextinfo.local with two controllers, and tssrlyon.lan with its server, its client computer and the DHCP scope](docs/schema.svg)

## The need

On a standalone computer, everything is set by hand: accounts, the IP address, shares. A small company wants to centralise its accounts and computers: a directory held by two servers, IP addresses handed out automatically, a folder reserved for each department, and rules applied to the computers without visiting each one.

## Steps

1. A Windows 11 computer in a workgroup: two local accounts, the IP address set by hand then given back to DHCP, the network tested with ping, tracert and nslookup, and a shared folder opened from a second computer.
   Why: this is the starting point. Without a domain, each computer keeps its own accounts, and opening a share requires an account on the computer that shares it.
2. Two Windows Server 2025 servers: the first with the graphical interface, the second as Server Core, configured with sconfig and PowerShell.
   Why: Server Core uses fewer resources and installs fewer components: fewer possible vulnerabilities and fewer updates.
3. The first server promoted to controller of a new forest, nextinfo.local, and checked with Get-ADDomain and dcdiag.
4. Before its promotion, the Core server's DNS pointed at the first controller. Then its promotion in PowerShell (Install-ADDSDomainController) and its replication checked with repadmin.
   Why: to join the domain, it must first find it, and only the first controller knows it. Afterwards, each keeps a full copy of the directory and DNS: if one goes down, the other takes over.
5. The five FSMO roles located with netdom query fsmo, then the PDC emulator moved to the Core server and back.
6. Organisational units, accounts and groups created in four ways: console, Administrative Center, dsadd and PowerShell.
7. Password resets delegated to the IT group, and the Active Directory Recycle Bin enabled, then tested on an account deleted and restored.
   Why: the delegation follows least privilege: the group can reset a password, but not change the rest of the account. I checked it.
8. For the skills assessment, a second domain, tssrlyon.lan: the directory-integrated DNS, completed with a reverse lookup zone.
   Why: SRV records let computers find the controller; the reverse zone gives a name to each address.
9. A DHCP server authorised in the domain: a scope, a range excluded for the printers, the gateway, DNS and domain name options.
   Why: in a domain, an unauthorised DHCP server hands out no addresses.
10. The client computer on DHCP, joined to the domain: its DNS record was created by itself.
11. A shared folder per department, with rights given following the AGDLP method: accounts in global groups, rights on domain local groups.
    Why: when someone changes department, only one group changes, without touching the folders' rights.
12. Logon hours for the secretariat, and GPOs: the company wallpaper for everyone, the Control Panel hidden depending on the department, the command prompt forbidden except for the IT staff thanks to a Deny filter.

## What went wrong

- Problem: the wallpaper GPO applied to nobody: gpresult /r did not even list it.
  Fix: it was not linked to any organisational unit. Once linked to the one containing all the users and computers, a gpupdate /force then signing in again: the image is copied to the computer and the wallpaper appears.
- Problem: on the Windows 11 computer, nslookup started every answer with "Server: UnKnown".
  Fix: the command first looks up the name of its DNS server, and that server had no PTR record. On tssrlyon.lan, the reverse lookup zone and the controller's PTR record settled it: nslookup shows SRVDC-01.tssrlyon.lan.

## The result

The tests of the skills assessment on 29 October passed with an account from each department: wallpaper enforced everywhere, Control Panel and command prompt blocked or available depending on the department. On nextinfo.local, dcdiag and repadmin without errors, and a deleted account restored with its groups.

## What I learned

A GPO only applies to the objects in the organisational units where it is linked. And without DNS, there is no domain: it is through DNS that the computers and the second controller find the directory.

## Technical documentation

All the details, step by step, with the lab screenshots. The documentation is in French.

| Part | Date | Content |
| --- | --- | --- |
| [1. The Windows 11 computer, on its own](docs/01-poste-windows-11.md) | 21 October 2026 | local accounts, static IP and DHCP, ping, tracert, nslookup, shared folder |
| [2. The nextinfo.local directory](docs/02-annuaire-nextinfo.md) | 26 October 2026 | two controllers, one of them Server Core, FSMO, OUs, accounts, groups, delegation, Recycle Bin |
| [3. The tssrlyon.lan infrastructure](docs/03-infrastructure-tssrlyon.md) | 29 October 2026 | DNS and reverse zone, DHCP, domain join, AGDLP, shares, logon hours, GPOs, tests |
| [The scripts](scripts/README.md) | | tssrlyon.lan rebuilt in PowerShell, without any password written down |

### The machines

| Machine | System | Address | Role |
| --- | --- | --- | --- |
| DC-01 | Windows Server 2025 | 192.168.0.100 | first controller of nextinfo.local, DNS, global catalog |
| DC-CORE | Windows Server 2025, Server Core | 192.168.0.102 | second controller of nextinfo.local, DNS, global catalog |
| SRVDC-01 | Windows Server 2025 | 192.168.1.10 | controller of tssrlyon.lan: AD DS, DNS, DHCP, files |
| PC-CLIENT01 | Windows 11 Pro | 192.168.1.110 (DHCP) | client computer of tssrlyon.lan |

All of them virtual machines, on VMware Workstation.

### The screenshots

The screenshots come from the lab reports. People's names are hidden, passwords never appear, and the `tracert` of 21 October is not published: it shows the internet provider's routers.
