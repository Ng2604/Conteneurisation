#!/bin/bash
# restore-test.sh

set -e

echo "1) Horodatage AVANT la perte de données :"
date

echo
echo "2) Simulation d'une perte de données : suppression du contenu de la table 'produits'"
docker exec db psql -U appuser -d appdb -c "DELETE FROM produits;"

echo
echo "3) Vérification : la table est vide"
docker exec db psql -U appuser -d appdb -c "SELECT count(*) AS nb_lignes FROM produits;"

echo
echo "4) Liste des sauvegardes disponibles sur le serveur de sauvegarde :"
docker exec backup-client restic snapshots

LATEST=$(docker exec backup-client restic snapshots --json | jq -r '.[-1].short_id')
SNAPSHOT_DATE=$(docker exec backup-client restic snapshots --json | jq -r '.[-1].time')
echo
echo "Dernier snapshot utilisé : $LATEST (créé le $SNAPSHOT_DATE)"
echo "  -> RPO = écart entre cette date et l'instant de la perte de données."

echo
echo "5) Restauration du dernier dump SQL depuis le dépôt restic"
docker exec backup-client rm -rf /tmp/restore
docker exec backup-client restic restore "$LATEST" --target /tmp/restore --include /data/db_dumps

DUMP_FILE=$(docker exec backup-client sh -c "ls -t /tmp/restore/data/db_dumps/*.dump | head -1")
echo "Fichier de dump restauré : $DUMP_FILE"

echo
echo "6) Restauration du dump dans PostgreSQL (écrase la table)"
docker exec backup-client sh -c "PGPASSWORD=apppass pg_restore -h db -U appuser -d appdb --clean --if-exists '$DUMP_FILE'"

echo
echo "7) Vérification finale : les données sont de retour"
docker exec db psql -U appuser -d appdb -c "SELECT * FROM produits;"

echo
echo "Restauration terminée avec succès."
