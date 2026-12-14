# 05 - Partages réseau et GPO de lecteurs

[Retour au README](../README.md)

## Objectif

Donner à chaque service de VELKOR VENDING un espace de fichiers réservé, et connecter automatiquement les bons lecteurs à l'ouverture de session grâce à une GPO.

| Lecteur | Partage | Accessible par |
|---|---|---|
| S: | `\\srv-ad01.lab.local\Commun` | Tous les utilisateurs du domaine |
| P: | `\\srv-ad01.lab.local\Direction` | GRP_Direction |
| P: | `\\srv-ad01.lab.local\Exploitation` | GRP_Exploitation |
| P: | `\\srv-ad01.lab.local\Commercial` | GRP_Commercial |
| P: | `\\srv-ad01.lab.local\Administratif` | GRP_Administratif |
| P: | `\\srv-ad01.lab.local\SupportIT` | GRP_Support_IT |

Principe appliqué : **les droits sont donnés aux groupes, jamais aux personnes**. Quand un salarié change de service, on le change de groupe, sans toucher aux dossiers.

---

## 1. Création des partages et des droits NTFS

Script : [scripts/creation-partages.ps1](../scripts/creation-partages.ps1)

Pour chaque service :
- création du dossier `C:\Partages\<Service>`
- suppression de l'héritage des droits
- droits explicites : Administrators et SYSTEM (contrôle total), groupe du service (modification)
- partage SMB

Résultat attendu sur chaque dossier :

![Droits cloisonnés](../captures/33-droits-cloisonnes.png)

## 2. GPO de connexion des lecteurs

GPO **GPO_Lecteurs_Reseau**, liée à l'OU `VELKOR VENDING\Utilisateurs` :

```powershell
New-GPO -Name "GPO_Lecteurs_Reseau" | New-GPLink -Target "OU=Utilisateurs,OU=VELKOR VENDING,DC=lab,DC=local"
```

Configuration : User Configuration > Preferences > Windows Settings > Drive Maps.

- S: pour tout le monde
- cinq lecteurs P:, chacun avec un **ciblage au niveau de l'élément** (Item-level targeting) sur le groupe de sécurité du service

![Ciblage par groupe](../captures/34-drive-maps-ciblage-groupe.png)

![Lecteurs configurés](../captures/35-drive-maps-final.png)

## 3. Tests avec Nadia Petit (Support IT) sur PC-VELKOR-01

Elle reçoit uniquement **Support IT (P:)** et **Commun (S:)** :

![Lecteurs de npetit](../captures/37-lecteurs-npetit.png)

Le dossier de la Direction lui est refusé :

![Accès refusé à Direction](../captures/38-acces-refuse-direction.png)

`gpresult /r /scope user` confirme l'application de la GPO et l'appartenance à GRP_Support_IT :

![gpresult](../captures/39-gpresult-npetit.png)

---

## Problèmes rencontrés et solutions

| # | Symptôme | Cause | Solution |
|---|---|---|---|
| 1 | `icacls` : *No mapping between account names and security IDs* | Nom de groupe « Administrateurs » inexistant sur un serveur en anglais, toute la commande échoue | Utilisation des **SID universels** (`*S-1-5-32-544`, `*S-1-5-18`) |
| 2 | Authenticated Users (M) et Users (RX) encore présents | Droits trop larges : tous les salariés pouvaient lire et modifier tous les dossiers | `icacls /remove:g *S-1-5-11 *S-1-5-32-545` |
| 3 | Lecteurs créés en A:, C:, D: | Lettre de lecteur mal choisie (C: est le disque système) | Tous les lecteurs de service fixés sur **P:** avec ciblage par groupe |
| 4 | `gpupdate /force` : échec de la liaison LDAP | Horloge de la VM décalée de 13 h après une mise en veille : Kerberos refuse au-delà de 5 min d'écart | Remise à l'heure et synchronisation sur le domaine (`w32tm /config /syncfromflags:domhier`) |

![Erreur icacls](../captures/31-partages-erreur-administrateurs.png)

![Droits trop larges](../captures/32-droits-trop-larges.png)

![gpupdate en échec à cause de l'heure](../captures/36-gpupdate-erreur-heure.png)

Correction de l'heure (en administrateur sur le poste) :

```powershell
Set-Date "JJ/MM/AAAA HH:MM"
w32tm /config /syncfromflags:domhier /update
Restart-Service w32time
w32tm /resync /force
```

---

## Ce que j'en retiens

- Toujours **vérifier** les droits après les avoir posés : un partage créé n'est pas forcément un partage protégé
- Les SID évitent les erreurs liées à la langue du système
- Face à une erreur d'authentification au domaine, vérifier l'heure du poste en premier
- Le ciblage par groupe permet une seule GPO pour tous les services

## Bilan

- 6 partages (1 commun, 5 par service), cloisonnés par groupe
- Une GPO qui connecte automatiquement S: et le P: du service
- Tests validés : bons lecteurs, accès refusé aux autres services

Étape suivante : [06 - Installation de GLPI et liaison avec l'AD](06-glpi.md)
