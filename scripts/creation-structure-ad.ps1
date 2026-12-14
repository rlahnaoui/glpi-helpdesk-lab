<#
.SYNOPSIS
    Crée la structure Active Directory de VELKOR VENDING dans le domaine lab.local.

.DESCRIPTION
    - OU racine "VELKOR VENDING" avec les sous-OU Utilisateurs, Ordinateurs, Groupes
    - Une OU et un groupe global (GRP_<Service>) par service
    - Des utilisateurs FICTIFS rangés dans leur service, ajoutés à leur groupe,
      avec poste, service et société renseignés
    - Mot de passe initial saisi au lancement, à changer à la première connexion

.NOTES
    Auteur  : Rayane Lahnaoui
    Lab     : https://github.com/rlahnaoui/glpi-helpdesk-lab
    Prérequis : à exécuter en administrateur sur le contrôleur de domaine (module ActiveDirectory)
    Les salariés sont fictifs : aucune donnée personnelle réelle.
#>

Import-Module ActiveDirectory

$base = "DC=lab,DC=local"
$ent  = "OU=VELKOR VENDING,$base"
$services = "Direction","Exploitation","Commercial","Administratif","Support IT"

# Prénom, Nom, Service, Poste
$users = @(
    @("Sophie","Martin","Direction","Gérante"),
    @("Karim","Benali","Exploitation","Technicien de maintenance distributeurs"),
    @("Lucas","Moreau","Exploitation","Agent de réassort"),
    @("Julie","Durand","Commercial","Chargée de développement emplacements"),
    @("Emma","Leroy","Administratif","Assistante comptable"),
    @("Nadia","Petit","Support IT","Technicienne support N1")
)

# Crée une OU seulement si elle n'existe pas déjà (script relançable sans erreur)
function New-OUIfMissing($Name, $Path) {
    if (-not (Get-ADOrganizationalUnit -Filter "Name -eq '$Name'" -SearchBase $Path -SearchScope OneLevel -ErrorAction SilentlyContinue)) {
        New-ADOrganizationalUnit -Name $Name -Path $Path
        Write-Host "OU créée : $Name" -ForegroundColor Cyan
    }
}

# 1. Unités d'organisation
New-OUIfMissing "VELKOR VENDING" $base
"Utilisateurs","Ordinateurs","Groupes" | ForEach-Object { New-OUIfMissing $_ $ent }
$services | ForEach-Object { New-OUIfMissing $_ "OU=Utilisateurs,$ent" }

# 2. Groupes par service
foreach ($s in $services) {
    $grp = "GRP_" + ($s -replace ' ','_')
    if (-not (Get-ADGroup -Filter "Name -eq '$grp'" -ErrorAction SilentlyContinue)) {
        New-ADGroup -Name $grp -GroupScope Global -Path "OU=Groupes,$ent"
        Write-Host "Groupe créé : $grp" -ForegroundColor Cyan
    }
}

# 3. Utilisateurs
# Politique de mots de passe par défaut : 7 caractères minimum et 3 types sur 4
$mdp = Read-Host "Mot de passe initial des utilisateurs" -AsSecureString

foreach ($u in $users) {
    $login = ($u[0].Substring(0,1) + $u[1]).ToLower()
    $grp   = "GRP_" + ($u[2] -replace ' ','_')

    if (-not (Get-ADUser -Filter "SamAccountName -eq '$login'" -ErrorAction SilentlyContinue)) {
        New-ADUser -Name "$($u[0]) $($u[1])" -DisplayName "$($u[0]) $($u[1])" -GivenName $u[0] -Surname $u[1] `
            -SamAccountName $login -UserPrincipalName "$login@lab.local" `
            -Title $u[3] -Department $u[2] -Company "VELKOR VENDING" `
            -Path "OU=$($u[2]),OU=Utilisateurs,$ent" -AccountPassword $mdp `
            -Enabled $true -ChangePasswordAtLogon $true
        Write-Host "Utilisateur créé : $login" -ForegroundColor Cyan
    }
    Add-ADGroupMember -Identity $grp -Members $login -ErrorAction SilentlyContinue
}

# 4. Vérification
Get-ADUser -Filter * -SearchBase $ent -Properties Title, Department |
    Select-Object Name, SamAccountName, Enabled, Department, Title |
    Format-Table -AutoSize

Write-Host "Structure VELKOR VENDING prête." -ForegroundColor Green
