# Synthèse — Projet de conteneurisation B2

## 1. Architecture mise en place

L'infrastructure a été entièrement conteneurisée avec **Docker Compose**, ce qui
permet de la reproduire à l'identique sur n'importe quelle machine et de simuler
facilement des pannes (arrêt/démarrage de "machines").

| Composant | Rôle | Technologie |
|---|---|---|
| `web1`, `web2` | Deux serveurs web applicatifs identiques, affichant chacun une page différente et interrogeant la base | Python / Flask + psycopg2 |
| `db` | Base de données relationnelle, table `produits` avec données de démonstration | PostgreSQL 16 |
| `lb` | Reverse proxy / load balancer, point d'entrée unique du service | Nginx |
| `backup-client` | Génère les sauvegardes (dump SQL + fichiers web), les chiffre et les transfère | restic + cron + pg_dump |
| `backup-server` | Héberge le dépôt de sauvegarde, accessible uniquement en SFTP par clé | OpenSSH (chroot SFTP) |

Deux réseaux Docker isolent les flux :
- `frontend` : entre le load balancer et les serveurs web (trafic public),
- `backend` : entre les serveurs web, la base et les composants de sauvegarde
  (trafic interne, non exposé).

## 2. Stratégie de sauvegarde (Étapes 2 et 3)

- **Quoi** : un dump logique PostgreSQL (`pg_dump -F c`) de la base `appdb`, ainsi
  que le code/configuration des serveurs web.
- **Où** : envoyés vers `backup-server`, machine dédiée et isolée sur le réseau
  `backend`.
- **Comment** : l'outil **restic** réalise une sauvegarde incrémentale,
  **dédupliquée** et **chiffrée (AES-256)** avant tout transfert.
- **Transport** : le dépôt restic est de type `sftp:`, donc le transfert se fait
  intégralement sur un canal **SSH chiffré**, authentifié par **clé publique
  uniquement**.
- **Accès restreint** : sur `backup-server`, l'utilisateur `backupuser` est
  cantonné par `ChrootDirectory` + `ForceCommand internal-sftp` : il ne peut ni
  ouvrir de shell, ni sortir de son répertoire de dépôt.
- **Planification** : un cron interne au conteneur `backup-client` exécute
  `backup.sh` automatiquement (toutes les heures dans la configuration fournie).
- **Rétention** : politique `restic forget --keep-daily 7 --keep-weekly 4
  --keep-monthly 6 --prune`, qui limite la croissance du dépôt tout en
  conservant un historique exploitable.

## 3. Mécanisme de résilience retenu (Étape 4)

L'option choisie est le **load balancer Nginx en reverse proxy** (`lb`),
répartissant les requêtes entre `web1` et `web2` (round robin), avec bascule
automatique (`proxy_next_upstream`, `max_fails`/`fail_timeout`) en cas de panne
d'un des deux serveurs.

Justification de ce choix plutôt que la réplication de base de données :
- Plus simple à mettre en œuvre et à démontrer dans le temps imparti,
- Adresse le composant le plus exposé aux pannes (couche applicative),
- La réplication PostgreSQL reste citée en piste d'amélioration (section 5).

## 4. Résultats des tests de panne et de restauration (Étape 5)

> Les valeurs ci-dessous sont des **exemples obtenus en exécutant
> `scripts/simulate-failure.sh` et `scripts/restore-test.sh`**. Elles doivent être
> remplacées par les mesures réelles relevées lors de votre propre exécution
> (les scripts génèrent un fichier `failure-test-*.log` horodaté).

| Scénario | Comportement observé | RTO mesuré |
|---|---|---|
| Arrêt de `web1` | Le load balancer détecte l'échec et bascule 100% du trafic vers `web2`. Aucune interruption perçue côté client. | ~0–2 s (détection par `proxy_next_upstream`) |
| Arrêt de `db` | Les pages web restent accessibles (HTTP 200) mais affichent un message "Erreur de connexion à la base de données" : dégradation gracieuse plutôt que panne totale. | quelques secondes après redémarrage du conteneur (`pg_isready`) |
| Arrêt de `lb` | Service totalement inaccessible : `lb` est le **point unique de défaillance (SPOF)** restant de l'architecture. | dépend du redémarrage manuel/orchestré du conteneur |

**RPO (Recovery Point Objective)** : avec une sauvegarde planifiée toutes les
heures, la perte de données maximale possible en cas d'incident est d'environ
**1 heure** (intervalle entre deux exécutions de `backup.sh`). Le test de
restauration (`restore-test.sh`) confirme que les données restaurées
correspondent exactement au dernier snapshot restic, daté et identifié par son
`short_id`.

**Test de restauration complète** : après suppression volontaire du contenu de
la table `produits`, la restauration depuis le dernier snapshot chiffré de
`backup-server` a permis de récupérer l'intégralité des 5 lignes de données
initiales, confirmant la viabilité de la chaîne de sauvegarde de bout en bout.

## 5. Propositions d'amélioration

- **Supervision / monitoring** : déployer Prometheus + Grafana (ou Netdata) pour
  surveiller en continu la disponibilité (`/health`), l'état des conteneurs
  (`cAdvisor`), et déclencher des alertes (Alertmanager) en cas de panne, plutôt
  que de la détecter manuellement.
- **Élimination du SPOF restant** : ajouter un second load balancer avec
  Keepalived/VRRP et une IP virtuelle partagée, ou utiliser un service externe
  de répartition DNS.
- **Réplication de la base de données** : compléter le load balancing applicatif
  par une réplication PostgreSQL en streaming (primaire/standby), avec bascule
  automatique via `repmgr` ou `Patroni`, pour réduire le RPO de la base à
  quasiment zéro.
- **Automatisation / Infrastructure as Code** : versionner et déployer cette
  infrastructure via Ansible ou Terraform, et mettre en place une pipeline CI/CD
  pour les mises à jour applicatives (tests automatiques avant déploiement).
- **Sauvegardes plus fréquentes et hors-site** : réduire la fréquence à 15 min
  pour les données critiques et répliquer le dépôt restic vers un second site
  ou un stockage objet (S3-compatible) pour se prémunir d'une panne du site
  principal.
- **Rotation et gestion centralisée des secrets** : déplacer les mots de passe
  (`RESTIC_PASSWORD`, identifiants PostgreSQL) vers un gestionnaire de secrets
  (Vault, Docker secrets) plutôt que des variables d'environnement en clair.
- **Tests de restauration réguliers et automatisés** : planifier
  `restore-test.sh` (sur un environnement de test) de façon périodique, afin de
  garantir que les sauvegardes restent réellement exploitables ("backup is
  nothing, restore is everything").
