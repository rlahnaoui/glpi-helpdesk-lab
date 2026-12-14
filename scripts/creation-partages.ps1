# ============================================================
# Lab VELKOR VENDING - Création des partages réseau par service
# A exécuter sur SRV-AD01 (PowerShell en administrateur)
# Relançable sans risque
# ============================================================

$racine   = "C:\Partages"
$services = "Direction","Exploitation","Commercial","Administratif","Support IT"

# SID universels (indépendants de la langue de Windows)
$admins = "*S-1-5-32-544"   # BUILTIN\Administrators
$system = "*S-1-5-18"       # NT AUTHORITY\SYSTEM
$authU  = "*S-1-5-11"       # Authenticated Users
$users  = "*S-1-5-32-545"   # BUILTIN\Users

# Dossier commun : ouvert à tous les utilisateurs du domaine
New-Item -Path "$racine\Commun" -ItemType Directory -Force | Out-Null
icacls "$racine\Commun" /grant "LAB\Domain Users:(OI)(CI)M" | Out-Null
if (-not (Get-SmbShare -Name "Commun" -ErrorAction SilentlyContinue)) {
    New-SmbShare -Name "Commun" -Path "$racine\Commun" -ChangeAccess "LAB\Domain Users" -FullAccess "LAB\Domain Admins" | Out-Null
}

# Un dossier par service, accessible uniquement par le groupe du service
foreach ($s in $services) {
    $dossier = "$racine\$s"
    $grp     = "LAB\GRP_" + ($s -replace ' ','_')
    $nom     = $s -replace ' ',''

    New-Item -Path $dossier -ItemType Directory -Force | Out-Null

    # Droits NTFS : suppression de l'héritage, puis droits explicites
    icacls $dossier /inheritance:r /grant "${admins}:(OI)(CI)F" "${system}:(OI)(CI)F" "${grp}:(OI)(CI)M" | Out-Null
    icacls $dossier /remove:g $authU $users | Out-Null

    if (-not (Get-SmbShare -Name $nom -ErrorAction SilentlyContinue)) {
        New-SmbShare -Name $nom -Path $dossier -FullAccess "LAB\Domain Admins" -ChangeAccess $grp | Out-Null
    }
    Write-Host "Partage prêt : \\srv-ad01.lab.local\$nom ($grp)" -ForegroundColor Cyan
}

Get-SmbShare | Where-Object Path -like "$racine*" | Format-Table Name, Path
