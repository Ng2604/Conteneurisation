#!/bin/bash
# Script de sauvegarde automatique
#
# - Étape 2 : sauvegarde régulière du serveur web (code/config) et de la
#   base de données (dump PostgreSQL), envoyée vers le serveur de sauvegarde.
# - Étape 3 : sauvegarde chiffrée (clé restic = RESTIC_PASSWORD) et transfert
#   via SFTP/SSH (clé publique uniquement, dépôt en chroot sur le serveur cible).

set -e

DATE=$(date +%Y-%m-%d_%H-%M-%S)
DUMP_DIR="/data/db_dumps"
LOG_FILE="/var/log/backup.log"

mkdir -p "$DUMP_DIR"

echo "[$DATE] === Démarrage de la sauvegarde ===" | tee -a "$LOG_FILE"

# 1. Dump logique de la base PostgreSQL (format custom, compressé)
echo "[$DATE] Dump de la base PostgreSQL..." | tee -a "$LOG_FILE"
PGPASSWORD="$PGPASSWORD" pg_dump -h "$DB_HOST" -U "$DB_USER" -d "$DB_NAME" -F c -f "$DUMP_DIR/appdb_$DATE.dump"

# 2. Initialisation du dépôt restic si c'est la première exécution
if ! restic snapshots > /dev/null 2>&1; then
    echo "[$DATE] Initialisation du dépôt restic distant..." | tee -a "$LOG_FILE"
    restic init
fi

# 3. Sauvegarde chiffrée vers le serveur de sauvegarde (transport SSH/SFTP)
echo "[$DATE] Envoi de la sauvegarde vers le serveur de sauvegarde..." | tee -a "$LOG_FILE"
restic backup /data/web /data/db_dumps --tag "auto-$DATE" | tee -a "$LOG_FILE"

# 4. Politique de rétention (Etape 3 - hygiène / nettoyage du dépôt)
echo "[$DATE] Application de la politique de rétention..." | tee -a "$LOG_FILE"
restic forget --keep-daily 7 --keep-weekly 4 --keep-monthly 6 --prune | tee -a "$LOG_FILE"

# 5. Nettoyage local : on ne garde que les 3 derniers dumps en local
ls -1t "$DUMP_DIR"/*.dump 2>/dev/null | tail -n +4 | xargs -r rm -f

echo "[$DATE] === Sauvegarde terminée avec succès ===" | tee -a "$LOG_FILE"
