# 02 – Serveur Windows Server 2025 sur Azure et sécurisation du RDP

⬅️ [Retour au README](../README.md)

## Objectif

Déployer le futur contrôleur de domaine **SRV-AD01** sous **Windows Server 2025**, puis le rendre accessible en bureau à distance depuis mon Mac, de façon sécurisée et sans faire exploser les coûts.

## Pourquoi Azure ?

Mon poste de travail est un **MacBook à puce Apple (architecture ARM)**. Windows Server n'est publié officiellement qu'en **x64** : impossible de le virtualiser correctement en local avec UTM, et l'émulation serait 5 à 10 fois plus lente.

Le serveur est donc hébergé dans **Microsoft Azure**. Ce choix me fait aussi pratiquer le cloud, une compétence demandée dans le support (et utile pour les certifications AZ-900 et AZ-104).

---

## 1. Création de la machine virtuelle

Portail Azure → **Machines virtuelles** → **Créer** → **Machine virtuelle Azure**.

![Liste des machines virtuelles vide](../captures/02-machines-virtuelles-vide.png)

| Paramètre | Valeur choisie | Pourquoi |
|---|---|---|
| Groupe de ressources | `RG-LAB` | Regrouper toutes les ressources du lab pour les gérer (et les supprimer) facilement |
| Nom | `SRV-AD01` | Convention de nommage claire : rôle + numéro |
| Région | Sweden Central | Seule région ouverte à mon abonnement (voir problèmes ci-dessous) |
| Options de disponibilité | Aucune redondance d'infrastructure | Inutile pour un lab, et nécessaire pour débloquer les petites tailles |
| Image | Windows Server 2025 Datacenter: Azure Edition – x64 Gen2 | Version la plus récente de Windows Server |
| Taille | **B2ls_v2** (2 vCPU, 4 Go) | Le minimum confortable pour Windows Server, au meilleur prix |
| Ports d'entrée | RDP (3389) | Nécessaire pour le bureau à distance, restreint ensuite |
| Disque | SSD Standard | Bon compromis performance/prix |
| Arrêt automatique | Activé, 23h00 (Paris) | Filet de sécurité contre les oublis |

### Choix de la taille

Les tailles proposées par défaut (D2s_v5, 8 Go) sont surdimensionnées pour un lab. J'ai filtré sur la série **B** (« burstable »), pensée pour les machines peu sollicitées.

En lisant la liste, j'ai écarté :

- **B2pls_v2 / B2pts_v2** : le « p » signifie processeur **ARM**, incompatible avec l'image x64 ;
- **B2ats_v2 / B2ts_v2** : 1 Go de RAM, insuffisant pour Windows Server ;
- **B2s / B2ms** : marquées « mise hors service imminente ».

![Tailles disponibles](../captures/04-tailles-disponibles.png)

### Résultat

![Vue d'ensemble de la VM](../captures/05-vm-vue-ensemble.png)

![Propriétés de la VM](../captures/06-vm-proprietes.png)

La VM est déployée avec le **lancement fiable** (démarrage sécurisé + vTPM) et l'**arrêt automatique** à 23h00 :

![Sécurité et arrêt automatique](../captures/07-vm-securite-arret-auto.png)

---

## 2. Connexion en bureau à distance (RDP)

Depuis macOS, avec l'application gratuite **Windows App** (Microsoft) :

1. Portail → `SRV-AD01` → **Se connecter** → **RDP** → copie de l'adresse IP publique ;
2. Windows App → **+** → **Ajouter un PC** → adresse IP ;
3. Connexion avec le compte administrateur défini à la création.

![Premier accès au Server Manager](../captures/08-server-manager-premier-acces.png)

![Server Manager](../captures/12-server-manager.png)

---

## 3. Sécurisation de l'accès RDP

### Le problème

Par défaut, Azure crée une règle dans le **groupe de sécurité réseau (NSG)** qui autorise le port **3389 depuis n'importe quelle adresse** (Source = Tous). Azure l'indique lui-même par un ⚠️ : des robots scannent Internet en permanence à la recherche de ports RDP ouverts et tentent des milliers de mots de passe.

![Règle RDP ouverte à tous](../captures/09-nsg-rdp-ouvert.png)

### La solution : le principe du moindre privilège

J'ai modifié la règle **RDP** (priorité 300) pour n'autoriser **que mon adresse IP publique** :

- **Source** : Adresses IP → mon adresse IP uniquement
- **Port de destination** : 3389 / TCP
- **Action** : Autoriser

![Modification de la règle RDP](../captures/11-regle-rdp-ip-source.png)

Toutes les autres connexions entrantes sont désormais bloquées par la règle par défaut **DenyAllInBound** (priorité 65500).

![Règle RDP restreinte](../captures/10-nsg-rdp-restreint.png)

> 💡 Si l'adresse IP de ma box change, la connexion échoue : il suffit de remettre « Mon adresse IP » dans la règle.

---

## Problèmes rencontrés et solutions

| # | Problème | Cause | Solution |
|---|---|---|---|
| 1 | Toutes les tailles B grisées en **France Central** (« Rechercher des options déployables ») | Message `NotAvailableForSubscription` : tailles non disponibles pour un abonnement d'essai dans cette région | Changement de région |
| 2 | Tailles disponibles en **West Europe**, mais échec à la création : `RequestDisallowedByAzure` | Région « not accepting new customers » (saturée, réservée aux clients existants) | Déploiement en **Sweden Central** |
| 3 | Port RDP exposé à tout Internet | Règle par défaut d'Azure | Restriction à mon adresse IP |

![Tailles indisponibles en France Central](../captures/03-tailles-indisponibles-france-central.png)

**Méthode suivie :** lire le message d'erreur exact (info-bulle ⓘ, détail JSON du déploiement), en déduire la cause, puis tester une alternative plutôt que de recommencer à l'identique.

---

## Maîtrise des coûts

- Taille B2ls_v2 : environ **0,06 $/heure** en fonctionnement
- VM **arrêtée** (« Arrêter » dans le portail, pas seulement depuis Windows) après chaque séance
- **Arrêt automatique** à 23h00 en cas d'oubli
- Suivi du crédit dans **Gestion des coûts**

## Bilan

- Windows Server 2025 opérationnel dans Azure
- Accès RDP depuis macOS
- Surface d'attaque réduite (RDP limité à une seule IP)
- Coûts maîtrisés

➡️ Étape suivante : [03 – Installation d'Active Directory](03-active-directory.md)
