# 03 - Installation d'Active Directory et structure de VELKOR VENDING

[Retour au README](../README.md)

## Objectif

Transformer SRV-AD01 en **contrôleur de domaine** pour le domaine `lab.local`, configurer le DNS du réseau Azure, puis créer la structure Active Directory de **VELKOR VENDING** (mon entreprise de distributeurs automatiques) avec des salariés fictifs.

---

## 1. Préparation côté Azure : IP privée statique

Un contrôleur de domaine doit toujours garder la même adresse IP, car toutes les machines du domaine s'appuient sur lui pour le DNS.

Sur Azure, cette adresse se fixe **dans le portail** et jamais dans les paramètres réseau de Windows (sinon la VM perd sa connectivité) :

Interface réseau `srv-ad01709` > Configurations IP > `ipconfig1` > Allocation **Statique** (172.16.0.4).

---

## 2. Installation du rôle AD DS

Server Manager > **Manage** > **Add Roles and Features** > **Active Directory Domain Services**.

![Rôle AD DS installé](../captures/13-role-ad-ds-installe.png)

## 3. Promotion en contrôleur de domaine

Lien « Promote this server to a domain controller » :

| Paramètre | Valeur |
|---|---|
| Opération | Add a new forest |
| Domaine racine | `lab.local` |
| Nom NetBIOS | `LAB` |
| Options | Serveur DNS + Catalogue global |
| Mot de passe DSRM | Défini et conservé (restauration d'urgence de l'AD) |

![Promotion du contrôleur de domaine](../captures/14-promotion-controleur-domaine.png)

Après le redémarrage automatique, connexion avec le compte du domaine : `LAB\<admin>`.

## 4. Vérification

```powershell
Get-ADDomain | Select-Object DNSRoot, NetBIOSName
```

![Domaine lab.local opérationnel](../captures/15-domaine-lab-local-powershell.png)

Les rôles **AD DS** et **DNS** apparaissent en vert dans le Server Manager :

![Rôles AD DS et DNS](../captures/16-roles-ad-ds-dns.png)

> Juste après le redémarrage, le Server Manager affichait « Roles: 0 » et des services en rouge : les services d'Active Directory étaient encore en cours de démarrage. Après 2 à 3 minutes et une actualisation, tout était au vert.

---

## 5. DNS du réseau virtuel Azure

Par défaut, les machines d'un réseau Azure utilisent le DNS d'Azure, qui ne connaît pas `lab.local`. Pour que les futures machines puissent trouver et rejoindre le domaine, le réseau virtuel utilise désormais SRV-AD01 comme serveur DNS :

Réseau virtuel `vnet-swedencentral-1` > **Serveurs DNS** > **Personnalisé** > `172.16.0.4`.

![DNS personnalisé du réseau virtuel](../captures/17-vnet-dns-personnalise.png)

---

## 6. Structure Active Directory de VELKOR VENDING

Plutôt qu'une entreprise imaginaire, j'ai modélisé ma propre activité. Les **salariés sont fictifs** : aucune donnée personnelle réelle n'est publiée.

```
lab.local
└── VELKOR VENDING
    ├── Utilisateurs
    │   ├── Direction
    │   ├── Exploitation      (maintenance et réassort des distributeurs)
    │   ├── Commercial        (recherche d'emplacements)
    │   ├── Administratif
    │   └── Support IT
    ├── Ordinateurs
    └── Groupes               (GRP_Direction, GRP_Exploitation, ...)
```

| Nom | Login | Service | Poste |
|---|---|---|---|
| Sophie Martin | smartin | Direction | Gérante |
| Karim Benali | kbenali | Exploitation | Technicien de maintenance distributeurs |
| Lucas Moreau | lmoreau | Exploitation | Agent de réassort |
| Julie Durand | jdurand | Commercial | Chargée de développement emplacements |
| Emma Leroy | eleroy | Administratif | Assistante comptable |
| Nadia Petit | npetit | Support IT | Technicienne support N1 |

Chaque utilisateur est rangé dans l'OU de son service, ajouté au groupe correspondant et doit changer son mot de passe à la première connexion.

Tout est créé par script PowerShell : [scripts/creation-structure-ad.ps1](../scripts/creation-structure-ad.ps1)

![Utilisateurs créés (1/2)](../captures/18-utilisateurs-velkor-1.png)

![Utilisateurs créés (2/2)](../captures/19-utilisateurs-velkor-2.png)

---

## Problèmes rencontrés et solutions

| # | Problème | Cause | Solution |
|---|---|---|---|
| 1 | Connexion RDP impossible, erreur **0x704** | La VM était arrêtée dans Azure | Vérifier d'abord la cause la plus simple (état de la VM), puis la démarrer depuis le portail |
| 2 | `New-ADUser` : *password does not meet the length, complexity...* | Mot de passe de 6 caractères, refusé par la politique par défaut du domaine (7 caractères minimum, 3 types de caractères sur 4) | Nouveau mot de passe conforme |
| 3 | Relance du script : *The specified account already exists* | Au premier essai, les comptes avaient été créés **désactivés et sans mot de passe** | Réparation au lieu de recréation : `Set-ADAccountPassword`, `Enable-ADAccount` ; script final rendu relançable (vérifie l'existence avant de créer) |
| 4 | Lignes PowerShell fusionnées au collage | Deux commandes collées sur la même ligne | Coller les commandes une par une, en commençant sur une ligne vide |
| 5 | Clavier QWERTY dans la session RDP | Image Azure en anglais (en-US) | Ajout de la disposition AZERTY avec `Set-WinUserLanguageList`, puis reconnexion |

![Erreur RDP 0x704](../captures/20-erreur-rdp-0x704.png)

Commande utilisée pour le clavier (Windows reste en anglais, clavier en AZERTY) :

```powershell
$l = New-WinUserLanguageList en-US
$l[0].InputMethodTips.Clear()
$l[0].InputMethodTips.Add('0409:0000040C')
Set-WinUserLanguageList $l -Force
```

---

## Ce que j'en retiens

- Un contrôleur de domaine dépend d'une IP fixe et d'un DNS correctement configuré
- La politique de mots de passe du domaine s'applique dès la création des comptes
- Un script d'administration doit pouvoir être relancé sans casser l'existant
- En support, on commence toujours par vérifier la cause la plus simple

## Bilan

- Domaine `lab.local` opérationnel (AD DS + DNS)
- DNS du réseau Azure pointant vers le contrôleur de domaine
- Structure de VELKOR VENDING : 5 services, 5 groupes, 6 utilisateurs
- Script PowerShell de création documenté et relançable

Étape suivante : [04 - VPN et intégration du poste client au domaine](04-vpn-poste-client.md)
