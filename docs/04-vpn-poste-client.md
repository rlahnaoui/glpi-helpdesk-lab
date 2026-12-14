# 04 - VPN Tailscale et intégration du poste client au domaine

[Retour au README](../README.md)

## Objectif

Relier la VM **Windows 11** (sur mon Mac, via UTM) au contrôleur de domaine **SRV-AD01** (sur Azure), puis l'intégrer au domaine `lab.local` sous le nom **PC-VELKOR-01** et ouvrir une session avec une salariée fictive de VELKOR VENDING.

Le problème de départ : les deux machines sont sur des réseaux différents (mon réseau local d'un côté, le réseau privé Azure de l'autre). Sans VPN, le poste ne peut pas joindre le contrôleur de domaine.

```
 Mac (UTM)                                  Azure (Sweden Central)
 PC-VELKOR-01  ---- VPN Tailscale ---->     SRV-AD01 (AD DS + DNS)
 100.67.83.40                               100.91.251.124 / 172.16.0.4
```

---

## 1. Installation de Tailscale

Tailscale est un VPN maillé (basé sur WireGuard) : chaque machine reçoit une adresse privée en `100.x.x.x` et peut joindre les autres sans ouvrir de port sur Internet.

1. Installation du client sur **SRV-AD01** puis sur **Windows 11** (version ARM64)
2. Connexion des deux machines au même compte
3. Récupération de l'adresse du serveur : `tailscale ip -4`

![Machines du réseau Tailscale](../captures/21-tailscale-machines.png)

## 2. DNS : Split DNS vers le contrôleur de domaine

Pour rejoindre un domaine, le poste doit pouvoir résoudre `lab.local`. Dans la console Tailscale (DNS > Nameservers), j'ai ajouté un serveur DNS personnalisé **limité au domaine `lab.local`** :

| Domaine | Serveur DNS |
|---|---|
| `lab.local` | 100.91.251.124 (SRV-AD01) |
| Le reste d'Internet | DNS habituel du poste |

![Split DNS lab.local](../captures/21b-split-dns-lab-local.png)

## 3. Tests de connectivité

```powershell
ping 100.91.251.124
Resolve-DnsName lab.local
Test-NetConnection 100.91.251.124 -Port 389
```

Ping OK, résolution DNS OK, port LDAP (389) ouvert.

![Tests ping, DNS et LDAP](../captures/22-tests-ping-dns-ldap.png)

## 4. Renommage et jonction au domaine

```powershell
Rename-Computer -NewName PC-VELKOR-01 -Restart
Add-Computer -DomainName lab.local -Credential LAB\<admin> -Restart
```

Puis, sur SRV-AD01, déplacement du poste dans l'OU prévue :

```powershell
Get-ADComputer PC-VELKOR-01 | Move-ADObject -TargetPath "OU=Ordinateurs,OU=VELKOR VENDING,DC=lab,DC=local"
```

![Déplacement dans l'OU Ordinateurs](../captures/28-deplacement-ou-ordinateurs.png)

![PC-VELKOR-01 dans l'Active Directory](../captures/29-pc-velkor-01-dans-ad.png)

## 5. Connexion avec un compte du domaine

Connexion sur PC-VELKOR-01 avec `LAB\npetit` (Nadia Petit, Support IT) :

![Compte npetit@lab.local](../captures/27-compte-npetit-lab-local.png)

![whoami : lab\npetit](../captures/26-session-npetit-whoami.png)

![Fiche de Nadia Petit dans l'AD](../captures/30-fiche-nadia-petit.png)

---

## Problèmes rencontrés et solutions

C'est l'étape qui m'a demandé le plus de diagnostic.

| # | Symptôme | Cause | Solution |
|---|---|---|---|
| 1 | srv-ad01 grisé dans la console Tailscale | VM Azure arrêtée (arrêt automatique) | Démarrage de la VM depuis le portail |
| 2 | `lab.local` résout vers **172.16.0.4** | Le serveur publie aussi son IP privée Azure, injoignable depuis le Mac | Entrée `100.91.251.124 srv-ad01.lab.local lab.local` dans le fichier `hosts` du poste |
| 3 | `nltest /dsgetdc:lab.local` : **ERROR_NO_SUCH_DOMAIN** | Localisation du contrôleur impossible (mauvaise IP + pare-feu du serveur) | Règle de pare-feu sur SRV-AD01 autorisant uniquement le réseau Tailscale (100.64.0.0/10) |
| 4 | `Test-ComputerSecureChannel` : **False** | Relation de confiance poste / domaine cassée après la jonction | `Test-ComputerSecureChannel -Repair -Credential LAB\<admin>` : **True** |
| 5 | Écran de connexion : **« Contexte de sécurité non valide »** | Tailscale se coupe quand aucun utilisateur n'est connecté : pas de VPN à l'écran de connexion | Mode **Run unattended** de Tailscale + réinitialisation du mot de passe de npetit |

Commandes de diagnostic utilisées :

```powershell
(Get-CimInstance Win32_ComputerSystem).Domain     # le PC est-il dans le domaine ?
tailscale status                                   # le VPN est-il actif ?
Resolve-DnsName -Type SRV _ldap._tcp.dc._msdcs.lab.local   # le DC est-il annoncé ?
nltest /dsgetdc:lab.local /force                  # le DC est-il joignable ?
Test-ComputerSecureChannel -Server srv-ad01.lab.local      # la confiance est-elle valide ?
```

![Diagnostic : nltest en échec](../captures/23-diagnostic-nltest-echec.png)

![Réparation du canal sécurisé](../captures/24-reparation-canal-securise.png)

![Erreur Contexte de sécurité non valide](../captures/25-erreur-contexte-securite.png)

Règle de pare-feu ajoutée sur SRV-AD01 :

```powershell
New-NetFirewallRule -DisplayName "Tailscale - Lab" -Direction Inbound -RemoteAddress 100.64.0.0/10 -Action Allow
```

---

## Ce que j'en retiens

- Une jonction au domaine dépend d'abord du **DNS** : le poste doit trouver le bon contrôleur, à la bonne adresse
- Diagnostiquer couche par couche : réseau (ping), DNS, ports, localisation du DC, relation de confiance
- Un VPN qui ne tourne qu'après l'ouverture de session empêche l'authentification sur le domaine
- Ouvrir le pare-feu uniquement pour le réseau nécessaire, jamais pour tout Internet

## Bilan

- VPN Tailscale entre le Mac et Azure, avec Split DNS pour `lab.local`
- PC-VELKOR-01 membre du domaine, rangé dans l'OU Ordinateurs
- Connexion réussie avec un compte du domaine (`lab\npetit`)

Étape suivante : [05 - GPO et partages réseau](05-utilisateurs-gpo.md)
