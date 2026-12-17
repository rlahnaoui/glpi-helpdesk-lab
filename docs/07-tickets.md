# 07 - Scénarios de tickets ITIL

[Retour au README](../README.md)

## Objectif

Traiter de bout en bout trois demandes réalistes dans GLPI, avec un diagnostic et une résolution effectués sur la vraie infrastructure du lab (Active Directory, GPO, partages).

Chaque ticket suit le cycle ITIL : **déclaration > attribution > diagnostic > suivi > solution > validation par l'utilisateur > clôture**.

| # | Type | Source | Demandeur | Sujet | Résolution |
|---|---|---|---|---|---|
| 1 | Incident | Téléphone | Karim Benali (Exploitation) | Session Windows impossible | Compte AD déverrouillé |
| 2 | Incident | Self-Service | Julie Durand (Commercial) | Lecteur P: disparu | Réintégration dans GRP_Commercial |
| 3 | Demande | Self-Service | Sophie Martin (Direction) | Arrivée d'un nouveau salarié | Création du compte et des accès |

Technicienne : **Nadia Petit** (Support IT, profil Technician).

![Liste des tickets clos](../captures/77-liste-tickets-clos.png)

---

## Préparation

### Catégories ITIL

Configuration > Intitulés > Catégories ITIL. Nadia Petit est technicienne responsable de chaque catégorie.

| Catégorie | Exemples |
|---|---|
| Comptes et accès | Verrouillage, mot de passe, arrivée/départ |
| Partages et lecteurs réseau | Lecteur manquant, droits sur un dossier |
| Poste de travail | Matériel, logiciel, lenteur |

![Catégories ITIL](../captures/61-categories-itil.png)

### Politique de verrouillage des comptes (changement)

Constat : `LockoutThreshold = 0`. Le verrouillage était désactivé, ce qui permet de tester des mots de passe sans limite sur les comptes du domaine.

```powershell
Set-ADDefaultDomainPasswordPolicy -Identity lab.local -LockoutThreshold 5 `
  -LockoutDuration 00:15:00 -LockoutObservationWindow 00:15:00
```

Un compte est désormais bloqué 15 minutes après 5 échecs en 15 minutes.

---

## Ticket 1 - Incident : compte verrouillé

**Contexte** : Karim Benali ne peut plus ouvrir sa session. Bloqué, il ne peut pas non plus se connecter à GLPI : il appelle le support et Nadia crée le ticket pour lui (source *Téléphone*).

Simulation : 6 tentatives de connexion LDAP avec un mauvais mot de passe depuis Ubuntu.

![Compte bloqué](../captures/62-verrouillage-active-kbenali-bloque.png)

| Champ | Valeur |
|---|---|
| Type / Catégorie | Incident / Comptes et accès |
| Urgence / Impact | Haute / Moyen |
| Priorité (calculée) | Haute |

![Ticket 1 créé](../captures/63-ticket1-cree-par-telephone.png)

### Diagnostic

```powershell
Get-ADUser kbenali -Properties LockedOut, BadLogonCount, LastBadPasswordAttempt |
  Select Name, LockedOut, BadLogonCount, LastBadPasswordAttempt
Get-WinEvent -FilterHashtable @{LogName='Security';Id=4740} -MaxEvents 3 |
  Format-List TimeCreated, Message
```

![État du compte](../captures/64-ticket1-diagnostic-compte.png)

L'événement **4740** confirme le verrouillage et indique la machine d'origine. Ici *Caller Computer Name* vaut `SRV-AD01`, car les tentatives sont passées par une connexion LDAP réseau. Pour un verrouillage depuis un poste, on y lirait le nom du poste. Pour remonter à une adresse IP, on consulte les événements 4625 / 4771.

![Événement 4740](../captures/65-ticket1-evenement-4740.png)

Vérifier la source fait partie du traitement : un verrouillage répété peut venir d'un ancien mot de passe enregistré sur un téléphone, ou d'une tentative d'intrusion.

### Résolution

```powershell
Unlock-ADAccount -Identity kbenali
```

![Déverrouillage](../captures/66-ticket1-deverrouillage.png)

Solution rédigée dans le ticket, approuvée par Karim, ticket clos :

![Ticket 1 clos](../captures/67-ticket1-clos.png)

---

## Ticket 2 - Incident : lecteur réseau P: disparu

**Contexte** : Julie Durand déclare elle-même l'incident depuis l'interface Self-Service. Panne simulée : retrait de l'utilisatrice du groupe GRP_Commercial, une erreur d'administration courante.

![Ticket 2 créé](../captures/68-ticket2-cree-self-service.png)

### Diagnostic

Raisonnement :
- le lecteur **S:** est présent, donc la GPO `GPO_Lecteurs_Reseau` s'applique bien ;
- **P:** n'est mappé que pour les membres de **GRP_Commercial** (ciblage au niveau de l'élément) ;
- on vérifie donc l'appartenance au groupe.

```powershell
Get-ADPrincipalGroupMembership jdurand | Select Name
Get-ADGroupMember GRP_Commercial | Select Name
```

Résultat : Julie n'est membre que de *Domain Users*, et le groupe est vide.

![Diagnostic groupes](../captures/69-ticket2-diagnostic-groupes.png)

### Résolution

```powershell
Add-ADGroupMember -Identity GRP_Commercial -Members jdurand
```

![Réintégration](../captures/70-ticket2-reintegration-groupe.png)

L'appartenance aux groupes est lue **à l'ouverture de session** (jeton Kerberos). Il faut donc fermer puis rouvrir la session Windows : un simple `gpupdate` ne suffit pas.

Vérification sur PC-VELKOR-01, session jdurand : les lecteurs **Commercial (P:)** et **Commun (S:)** sont présents.

![Lecteur P: rétabli](../captures/72-ticket2-lecteur-p-retabli.png)

![Ticket 2 clos](../captures/71-ticket2-clos.png)

---

## Ticket 3 - Demande : arrivée d'un nouveau salarié

**Contexte** : Sophie Martin (Direction) demande la création des accès de Thomas Girard, nouveau commercial. Ce n'est pas un incident (rien n'est en panne) : le ticket est de type **Demande**.

![Demande créée](../captures/73-ticket3-demande-creee.png)

### Réalisation

```powershell
$mdp = Read-Host "Mot de passe provisoire tgirard" -AsSecureString
New-ADUser -Name "Thomas Girard" -GivenName "Thomas" -Surname "Girard" `
  -DisplayName "Thomas Girard" -SamAccountName "tgirard" -UserPrincipalName "tgirard@lab.local" `
  -Path "OU=Commercial,OU=Utilisateurs,OU=VELKOR VENDING,DC=lab,DC=local" `
  -AccountPassword $mdp -Enabled $true -ChangePasswordAtLogon $true
Add-ADGroupMember -Identity GRP_Commercial -Members tgirard
```

![Compte tgirard](../captures/74-ticket3-compte-tgirard.png)

- Placement dans l'OU **Commercial** et ajout à **GRP_Commercial** : les lecteurs P: et S: arrivent automatiquement par la GPO, sans action supplémentaire.
- Mot de passe **provisoire** avec changement obligatoire à la première connexion : le technicien ne connaît jamais le mot de passe définitif.
- Le mot de passe n'est **jamais écrit dans le ticket**. Il est remis en main propre le jour de l'arrivée.

Import du compte dans GLPI pour l'accès au helpdesk :

![Import GLPI](../captures/75-ticket3-import-glpi.png)

![Ticket 3 clos](../captures/76-ticket3-clos.png)

---

## Points retenus

| Thème | Bonne pratique appliquée |
|---|---|
| ITIL | Distinction incident / demande, priorité calculée à partir de l'urgence et de l'impact, validation de la solution par l'utilisateur |
| Traçabilité | Diagnostic et commandes consignés dans les suivis du ticket |
| Sécurité | Politique de verrouillage activée, vérification de l'origine d'un verrouillage, aucun mot de passe dans les tickets |
| Active Directory | Droits portés par les groupes : réintégrer un groupe suffit à rendre les accès |
| Windows | Appartenance aux groupes prise en compte à l'ouverture de session |

## Problème rencontré

**Heure des tickets décalée d'une heure** : PHP utilisait UTC. Correction du fuseau horaire :

```bash
sudo sed -i 's/^;*date.timezone.*/date.timezone = Europe\/Paris/' /etc/php/8.5/apache2/php.ini
sudo systemctl restart apache2
```

Les tickets créés avant la correction conservent l'heure UTC.
