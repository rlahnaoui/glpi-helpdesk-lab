# GLPI Helpdesk Lab – Active Directory, Azure & ITIL

Lab personnel pour me former au métier de **Technicien Support IT N1/N2** : un environnement d'entreprise complet, du contrôleur de domaine jusqu'à la gestion des tickets.

> **Projet en cours**. Je documente chaque étape au fur et à mesure, avec les problèmes rencontrés et la façon dont je les ai résolus.

---

## Objectifs

- Déployer et sécuriser un **Windows Server 2025** dans le cloud (Microsoft Azure)
- Mettre en place **Active Directory** : domaine, utilisateurs, groupes, OU, GPO
- Relier un **poste client Windows 11** au domaine via un **VPN**
- Installer **GLPI** pour la gestion des tickets et du parc, avec authentification sur l'AD
- Traiter des **incidents réalistes** selon les bonnes pratiques **ITIL**

## Architecture

```
            ┌──────────────────── Microsoft Azure (Sweden Central) ────────────────────┐
            │                                                                          │
            │   SRV-AD01 – Windows Server 2025                                         │
            │   Active Directory · DNS · (GLPI)                                        │
            │                                                                          │
            └───────────────────────────────┬──────────────────────────────────────────┘
                                            │  VPN (Tailscale)
            ┌───────────────────────────────┴──────────────────────────────────────────┐
            │   MacBook (UTM)                                                          │
            │   • Poste client Windows 11 Pro  → joint au domaine                      │
            │   • Ubuntu 26.04 LTS             → poste Linux / tests                   │
            └──────────────────────────────────────────────────────────────────────────┘
```

## Technologies

| Domaine | Outils |
|---|---|
| Systèmes | Windows Server 2025, Windows 11 Pro, Ubuntu 26.04 LTS |
| Cloud | Microsoft Azure (VM, groupe de sécurité réseau, arrêt automatique) |
| Virtualisation | UTM sur macOS (Apple Silicon) |
| Annuaire | Active Directory, DNS, GPO |
| Réseau | VPN Tailscale, RDP, TCP/IP |
| ITSM | GLPI, ITIL |
| Scripting | PowerShell |

## Étapes

| # | Étape | Statut |
|---|---|---|
| 01 | [Lab local : VM Windows 11 et Ubuntu sous UTM](docs/01-lab-local-utm.md) | Terminé |
| 02 | [Serveur Windows Server 2025 sur Azure + sécurisation RDP](docs/02-serveur-azure.md) | Terminé |
| 03 | [Installation d'Active Directory et structure VELKOR VENDING](docs/03-active-directory.md) | Terminé |
| 04 | [VPN Tailscale et intégration du poste client au domaine](docs/04-vpn-poste-client.md) | Terminé |
| 05 | [Partages réseau et GPO de lecteurs](docs/05-utilisateurs-gpo.md) | Terminé |
| 06 | [Installation de GLPI et liaison avec l'AD](docs/06-glpi.md) | À venir |
| 07 | [Scénarios de tickets ITIL](docs/07-tickets.md) | À venir |

## Problèmes rencontrés et solutions

| Problème | Cause | Solution |
|---|---|---|
| Windows Server ne tourne pas sur mon Mac | Mac Apple Silicon (ARM), Windows Server disponible uniquement en x64 | Déploiement du serveur dans Azure |
| Installation d'Ubuntu interrompue | Mémoire insuffisante pour l'installateur | Augmentation de la RAM de la VM puis réinstallation |
| Tailles de VM indisponibles en France Central | Restriction sur les abonnements d'essai | Changement de région |
| Région West Europe refusée | Région fermée aux nouveaux clients | Déploiement en Sweden Central |
| Port RDP ouvert à tout Internet | Règle par défaut d'Azure | Accès limité à mon adresse IP (moindre privilège) |
| Connexion RDP impossible, erreur **0x704** | Erreur réseau : la VM était arrêtée dans Azure | Vérification de la cause la plus simple d'abord (état de la VM), puis démarrage depuis le portail |

## Ce que j'apprends

- Diagnostiquer une erreur à partir de son message, puis chercher une solution alternative
- Appliquer le principe du **moindre privilège** dès la mise en service d'un serveur
- Maîtriser les coûts du cloud (taille adaptée, arrêt automatique)
- Documenter clairement une procédure technique

---

 **Rayane Lahnaoui**, futur Technicien Support IT N1/N2, en recherche d'alternance.
[LinkedIn](https://www.linkedin.com/in/rayane-lahnaoui/)
