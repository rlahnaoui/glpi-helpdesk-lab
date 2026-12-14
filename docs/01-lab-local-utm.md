# 01 - Lab local : VM Windows 11 et Ubuntu sous UTM

[Retour au README](../README.md)

## Objectif

Disposer sur mon MacBook Air (Apple Silicon) de deux postes clients virtuels pour m'entraîner au support utilisateur :

| VM | Système | Rôle dans le lab |
|---|---|---|
| Windows 11 | Windows 11 Pro ARM64 | Poste de travail de l'entreprise (PC-VELKOR-01), membre du domaine |
| Ubuntu | Ubuntu 26.04.1 LTS ARM64 | Poste Linux, tests et ligne de commande |

Hyperviseur : **UTM** (basé sur QEMU), qui virtualise des systèmes ARM64 sur les puces Apple.

## Installation

| Paramètre | Windows 11 | Ubuntu |
|---|---|---|
| Architecture | ARM64 (aarch64) | ARM64 (aarch64) |
| Mémoire | 4 Go | 4 Go |
| Disque | 64 Go | environ 27 Go |
| Carte graphique | par défaut | virtio-gpu-pci |

![Ubuntu 26.04 installé](../captures/01a-ubuntu-a-propos.png)

---

## Incidents traités

Ces incidents sont de vrais cas de support N1/N2 : installation qui échoue, mot de passe oublié, compte verrouillé.

### Incident 1 - Installation d'Ubuntu interrompue

- **Symptôme** : l'installateur se fermait, puis la VM démarrait sur un shell UEFI avec une partition EFI vide.
- **Cause** : mémoire insuffisante (3 Go), le processus d'installation était tué par le système.
- **Solution** : passage de la VM à 4 Go de RAM puis réinstallation.

### Incident 2 - Mot de passe Ubuntu oublié

- **Cause** : mot de passe perdu, aucun autre compte administrateur.
- **Solution** : démarrage d'un shell root depuis GRUB.

1. Afficher le menu GRUB (Échap au démarrage, puis `set timeout=-1` et `normal` pour bloquer le compte à rebours)

![Menu GRUB](../captures/01b-grub-menu.png)

2. Éditer l'entrée Ubuntu avec `e` et ajouter `rw init=/bin/bash` en fin de ligne `linux`, puis Ctrl + X

![Édition de l'entrée GRUB](../captures/01c-grub-edition.png)

3. Dans le shell root :

```bash
ls /home
passwd <utilisateur>
sync
```

**Pièges rencontrés :**

| Symptôme | Cause | Solution |
|---|---|---|
| Échap envoie dans la ligne de commande `grub>` | Touche pressée trop de fois | Taper `normal` pour revenir au menu |
| Écran « Display output is not active » après GRUB | Carte graphique `virtio-ramfb` : Linux ne l'utilise pas | Passage à `virtio-gpu-pci` dans les réglages de la VM |
| Caractères faux dans GRUB et le shell root | Clavier en QWERTY à ce stade du démarrage | Correspondance des touches (a/q, z/w, m, /), mot de passe temporaire simple puis changement avec `passwd` |

![Display output is not active](../captures/01d-display-output-not-active.png)

![Ligne de commande GRUB](../captures/01e-grub-ligne-de-commande.png)

![Réglage de la carte graphique dans UTM](../captures/01f-utm-carte-graphique.png)

### Incident 3 - Compte Windows local verrouillé et mot de passe oublié

- **Symptôme** : « Le compte référencé est actuellement verrouillé ».
- **Cause** : trop de tentatives échouées (inversion de clavier), compte local sans adresse mail ni questions de sécurité.

![Compte verrouillé](../captures/01g-windows-compte-verrouille.png)

**Solution** : réinitialisation via l'environnement de récupération Windows (WinRE).

1. Écran de connexion : Shift + Redémarrer, puis Dépannage, Options avancées, Invite de commandes
2. Remplacement temporaire de l'outil d'accessibilité par une invite de commandes :

```
copy C:\Windows\System32\utilman.exe C:\
copy /y C:\Windows\System32\cmd.exe C:\Windows\System32\utilman.exe
```

3. Au redémarrage, icône Accessibilité de l'écran de connexion, puis `net user <utilisateur> <nouveau_mot_de_passe>`
4. Restauration du fichier d'origine

La restauration a d'abord échoué avec **« Accès refusé »** : les fichiers de System32 appartiennent à TrustedInstaller.

![Accès refusé sur utilman.exe](../captures/01h-utilman-acces-refuse.png)

```
takeown /f C:\Windows\System32\utilman.exe
icacls C:\Windows\System32\utilman.exe /grant *S-1-5-32-544:F
copy /y C:\utilman.exe C:\Windows\System32\utilman.exe
icacls C:\Windows\System32\utilman.exe /setowner "NT SERVICE\TrustedInstaller"
del C:\utilman.exe
```

> Cette méthode n'est à utiliser que sur une machine dont on est responsable. En entreprise, un compte du domaine se réinitialise depuis l'Active Directory, et BitLocker empêche ce type de manipulation.

---

## Ce que j'en retiens

- Toujours noter les mots de passe dans un gestionnaire dès l'installation
- La disposition du clavier change selon l'étape du démarrage : vérifier ce qui s'affiche
- Restaurer l'état d'origine après une manipulation de dépannage (utilman.exe et son propriétaire)

Étape suivante : [02 - Serveur Windows Server 2025 sur Azure](02-serveur-azure.md)
