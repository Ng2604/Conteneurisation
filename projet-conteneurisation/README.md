# Projet Conteneurisation

## Pré-requis

- Docker + Docker Compose
- `jq` et `curl` sur la machine hôte

## Mise en route

### 1.1 Générer la paire de clés SSH du backup-client

```bash
ssh-keygen -t ed25519 -f backup-client/ssh/id_ed25519 -N "" -C "backup-client"
cat backup-client/ssh/id_ed25519.pub > backup-server/authorized_keys
chmod 600 backup-client/ssh/id_ed25519
```

### 1.2 Générer clé publique

```bash
Get-Content backup-client\ssh\id_ed25519.pub | Set-Content backup-server\authorized_keys

#pour vérifier
Get-Content backup-server\authorized_keys
```

### 2. Démarrer le projet

```bash
docker compose up -d --build

#Vérifier
docker compose ps
```

### 3. Vérifier les serveurs web

```bash
curl http://localhost:8080        
docker exec web1 curl -s http://web1/   
docker exec web2 curl -s http://web2/
```

### 4. Vérifier la sauvegarde 

Lancer une sauvegarde manuelle immédiatement (sans attendre le cron) :

```bash
docker exec backup-client /scripts/backup.sh
```

Lister les sauvegardes (chiffrées) présentes sur le serveur de sauvegarde :

```bash
docker exec backup-client restic snapshots
```

Vérifier que le dépôt est chiffré (mot de passe `RESTIC_PASSWORD`) :

```bash
docker exec backup-server sh -c "head -c 100 /home/backupuser/repo/config"
```


### 5. Tester la résilience 

```bash
./scripts/test-resilience.sh
```

arrête `web1`, vérifie que le service reste disponible via le load balancer
(bascule automatique sur `web2`), puis redémarre `web1`.

### 6. Simuler des pannes et mesurer RTO/RPO

```bash
./scripts/simulate-failure.sh web1   # panne serveur web
./scripts/simulate-failure.sh db     # panne base de données
./scripts/simulate-failure.sh lb     # panne load balancer 
./scripts/simulate-failure.sh all    # tous les panne à la suite
```

### 7. Tester une restauration complète

```bash
./scripts/restore-test.sh
```

## Sécurité des sauvegardes

- **Chiffrement** : chiffre toutes les données (AES-256) avec la clé
  `RESTIC_PASSWORD`.
- **Transport sécurisé** : les sauvegardes transitent en SFTP sur un canal SSH
  chiffré et authentifié par la clé publique uniquement.
- **Accès restreint** : `backup-server` confine `backupuser` dans un `chroot`
  SFTP (`ForceCommand internal-sftp`), 
