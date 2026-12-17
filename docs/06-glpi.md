# 06 - GLPI : installation et liaison avec l'Active Directory

[Retour au README](../README.md)

## Objectif

Mettre en place l'outil de helpdesk de VELKOR VENDING : **GLPI 12**, installé sur la VM Ubuntu, relié à l'Active Directory `lab.local` pour que les salariés se connectent avec leur compte de domaine habituel.

| Élément | Valeur |
|---|---|
| Serveur | VM Ubuntu 26.04 ARM (UTM), `ubuntu-lab` |
| Pile | Apache 2, MariaDB 11.8, PHP 8.5 |
| GLPI | 12.0.3, accessible sur `http://localhost` |
| Annuaire | `SRV-AD01` (Azure), joint via Tailscale en `100.91.251.124:389` |
| Compte de liaison | `svc-glpi@lab.local` (lecture seule, dédié) |

```
[ Ubuntu - GLPI ] --Tailscale (WireGuard)--> [ SRV-AD01 - AD DS / LDAP 389 ]
```

---

## 1. Installation de la pile LAMP

```bash
sudo apt update
sudo apt install -y apache2 mariadb-server php libapache2-mod-php \
  php-{mysql,mbstring,curl,gd,intl,xml,zip,bz2,ldap,bcmath,opcache}
php -v
```

![Version PHP](../captures/40-lamp-php-version.png)

Base de données et utilisateur dédiés à GLPI :

```bash
sudo mysql -e "CREATE DATABASE glpi CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER 'glpi'@'localhost' IDENTIFIED BY '<mot_de_passe_fort>';
GRANT ALL PRIVILEGES ON glpi.* TO 'glpi'@'localhost'; FLUSH PRIVILEGES;"
```

![Base glpi créée](../captures/41-base-glpi-creee.png)

## 2. Déploiement de GLPI

```bash
cd /tmp
wget https://github.com/glpi-project/glpi/releases/download/12.0.3/glpi-12.0.3.tgz
sudo tar -xzf glpi-12.0.3.tgz -C /var/www/
sudo chown -R www-data:www-data /var/www/glpi
```

Virtual host Apache `/etc/apache2/sites-available/glpi.conf` : la racine web pointe sur `/var/www/glpi/public`, ce qui laisse les fichiers de configuration hors de portée du navigateur.

```apache
<VirtualHost *:80>
    ServerName glpi.lab.local
    DocumentRoot /var/www/glpi/public
    <Directory /var/www/glpi/public>
        Require all granted
        RewriteEngine On
        RewriteCond %{HTTP:Authorization} ^(.+)$
        RewriteRule .* - [E=HTTP_AUTHORIZATION:%{HTTP:Authorization}]
        RewriteCond %{REQUEST_FILENAME} !-f
        RewriteRule ^(.*)$ index.php [QSA,L]
    </Directory>
</VirtualHost>
```

```bash
sudo a2enmod rewrite
sudo a2dissite 000-default && sudo a2ensite glpi
sudo sed -i 's/^session.cookie_httponly.*/session.cookie_httponly = On/' /etc/php/8.5/apache2/php.ini
sudo systemctl restart apache2
```

![Virtual host](../captures/42-vhost-apache.png)

## 3. Assistant d'installation

Tous les prérequis sont validés :

![Prérequis](../captures/43-prerequis-glpi.png)

![Installation terminée](../captures/44-installation-terminee.png)

Premier accès : GLPI signale les comptes par défaut et affiche des données de démonstration.

![Premier tableau de bord](../captures/45-premier-tableau-de-bord.png)

## 4. Sécurisation post-installation

| Action | Pourquoi |
|---|---|
| `sudo rm /var/www/glpi/install/install.php` | Empêche de relancer l'assistant et d'écraser la configuration |
| Compte `glpi` renommé, mot de passe fort | Compte Super-Admin de secours, identifiants par défaut connus de tous |
| Comptes `tech`, `normal`, `post-only` désactivés | Comptes génériques inutiles, les vrais utilisateurs viennent de l'AD |
| Données de démonstration désactivées | Tableau de bord lisible |

![Comptes par défaut désactivés](../captures/46-comptes-par-defaut-desactives.png)

![Tableau de bord propre](../captures/47-tableau-de-bord-propre.png)

## 5. Accès réseau vers l'Active Directory (Tailscale)

```bash
curl -fsSL https://tailscale.com/install.sh | sh
sudo tailscale up --accept-dns=true
```

Tests depuis Ubuntu :

```bash
ping -c 3 100.91.251.124
nslookup srv-ad01.lab.local
nc -zv 100.91.251.124 389
```

![Tests Ubuntu vers AD](../captures/50-tests-ubuntu-vers-ad.png)

Le nom `srv-ad01.lab.local` se résout en `172.16.0.4` (IP privée Azure, non routée vers le lab). GLPI utilise donc directement l'IP Tailscale `100.91.251.124`.

## 6. Compte de service LDAP

Un compte dédié, sans droits d'administration, plutôt que le compte admin du domaine :

```powershell
$mdp = Read-Host "Mot de passe svc-glpi" -AsSecureString
New-ADUser -Name "svc-glpi" -SamAccountName "svc-glpi" -UserPrincipalName "svc-glpi@lab.local" `
  -Path "OU=VELKOR VENDING,DC=lab,DC=local" -AccountPassword $mdp -Enabled $true `
  -PasswordNeverExpires $true -CannotChangePassword $true `
  -Description "Compte de liaison LDAP GLPI (lecture seule)"
```

![Compte svc-glpi](../captures/51-compte-svc-glpi.png)

## 7. Annuaire LDAP dans GLPI

Configuration > Authentification > Annuaires LDAP :

| Champ | Valeur |
|---|---|
| Serveur / port | `100.91.251.124` / `389` |
| Filtre de connexion | `(&(objectClass=user)(objectCategory=person)(!(userAccountControl:1.2.840.113556.1.4.803:=2)))` |
| BaseDN | `OU=Utilisateurs,OU=VELKOR VENDING,DC=lab,DC=local` |
| DN du compte | `svc-glpi@lab.local` |
| Champ identifiant | `samaccountname` |
| Champ de synchronisation | `objectguid` |

Le filtre exclut les comptes désactivés dans l'AD : un salarié parti ne peut plus se connecter à GLPI.

![Test LDAP réussi](../captures/56-test-ldap-glpi-vert.png)

## 8. Import des utilisateurs et habilitations

Import via `http://localhost/front/ldap.import.php` : les 6 salariés VELKOR sont créés avec nom et prénom.

![Utilisateurs importés](../captures/57-utilisateurs-ad-importes.png)

Un utilisateur importé reçoit le profil **Self-Service** (déclarer et suivre ses tickets) :

![npetit en Self-Service](../captures/58-npetit-self-service.png)

Nadia Petit (Support IT) reçoit en plus le profil **Technician**, récursif sur l'entité racine, défini comme profil par défaut :

![Habilitation Technician](../captures/59-habilitation-technician.png)

![npetit en Technician](../captures/60-npetit-technician.png)

---

## Problèmes rencontrés

### 1. Installation de Tailscale impossible : erreur SSL

**Symptôme** : `apt` échoue sur `pkgs.tailscale.com` avec `SSL connection failed: unexpected eof while reading`, alors que les dépôts Ubuntu (HTTP) fonctionnent.

![Échec SSL](../captures/48-tailscale-echec-ssl.png)

**Cause** : MTU trop élevée sur l'interface réseau de la VM UTM. Les petits échanges passent, les paquets TLS plus gros sont perdus.

**Solution** : réduire la MTU à 1280, puis la rendre permanente.

```bash
sudo ip link set dev enp0s1 mtu 1280
sudo nmcli connection modify "netplan-enp0s1" 802-3-ethernet.mtu 1280
```

![Tailscale installé](../captures/49-tailscale-installe-mtu.png)

### 2. Compte svc-glpi « déjà existant » après un échec

**Symptôme** : `New-ADUser` refuse un mot de passe trop court, puis au second essai répond `The specified account already exists`.

**Cause** : `New-ADUser` crée l'objet avant d'appliquer le mot de passe. Le compte existait, désactivé et sans mot de passe.

**Solution** : compléter le compte au lieu de le recréer : `Set-ADAccountPassword -Reset`, `Set-ADUser`, `Enable-ADAccount`.

### 3. Bind LDAP refusé : « Strong(er) authentication required (8) »

**Symptôme** : réseau, Base DN et URI valides dans le test GLPI, mais la connexion du compte échoue.

![Strong authentication required](../captures/52-bind-strong-auth-required.png)

**Diagnostic** : `ldapwhoami` depuis Ubuntu isole le problème de GLPI.

```bash
ldapwhoami -x -H ldap://100.91.251.124 -D "svc-glpi@lab.local" -W
```

- `Invalid credentials (49)` / `data 52e` : mauvais mot de passe.
- `Strong(er) authentication required (8)` : le contrôleur de domaine refuse un bind simple non signé.

**Cause** : Windows Server 2025 exige par défaut la signature LDAP. Deux paramètres sont en jeu : *LDAP server signing requirements* et le nouveau *LDAP server signing requirements Enforcement*, qui prime sur le premier.

**Solution** : dans la GPO **Default Domain Controllers Policy** (Stratégies locales > Options de sécurité) :

| Paramètre | Valeur |
|---|---|
| Domain controller: LDAP server signing requirements | None |
| Domain controller: LDAP server signing requirements Enforcement | Disabled |

![GPO signature LDAP](../captures/53-gpo-ldap-signing-enforcement.png)

```powershell
gpupdate /force
Set-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\NTDS\Parameters" -Name LDAPServerEnforceIntegrity -Value 0 -Type DWord
Restart-Service NTDS -Force
```

![Registre](../captures/54-registre-ldap-integrity.png)

![ldapwhoami réussi](../captures/55-ldapwhoami-succes.png)

**Compromis assumé** : le flux LDAP en clair circule uniquement dans le tunnel Tailscale, chiffré par WireGuard. En production, la bonne pratique est **LDAPS (port 636)** avec un certificat délivré au contrôleur de domaine par une autorité de certification (AD CS), ce qui permet de conserver la signature obligatoire. C'est l'amélioration prévue pour ce lab.

### 4. Paramètre introuvable : mauvaise GPO ouverte

**Symptôme** : le paramètre de signature LDAP n'apparaît pas.

**Cause** : modification de **Default Domain Policy** (stratégie du domaine) au lieu de **Default Domain Controllers Policy** (stratégie appliquée aux contrôleurs de domaine), et navigation dans *Restricted Groups* au lieu de *Options de sécurité*.

**Solution** : éditer la GPO liée à l'OU **Domain Controllers**.

---

## Bilan

| Contrôle | Résultat |
|---|---|
| GLPI accessible, prérequis validés | OK |
| Comptes par défaut neutralisés, `install.php` supprimé | OK |
| Ubuntu joint SRV-AD01 via Tailscale (ping, LDAP 389) | OK |
| Test de l'annuaire GLPI (5 étapes, 6 entrées) | OK |
| 6 utilisateurs AD importés | OK |
| Connexion de npetit avec son mot de passe AD | OK |
| npetit en profil Technician | OK |

Étape suivante : [07 - Scénarios de tickets ITIL](07-tickets.md)
