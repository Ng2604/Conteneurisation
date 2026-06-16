# Client de sauvegarde
# - restic : sauvegarde chiffrée et dédupliquée
# - postgresql-client : pour réaliser les dumps de la base
# - openssh-client : pour le transport via SFTP/SSH
# - dcron : planification des sauvegardes automatiques

FROM alpine:3.19

RUN apk add --no-cache restic openssh-client postgresql16-client bash dcron tzdata jq \
    && mkdir -p /scripts /data/db_dumps

COPY backup.sh /scripts/backup.sh
COPY crontab /etc/crontabs/root
RUN chmod +x /scripts/backup.sh

# Désactive la vérification stricte des clés d'hôte (environnement de test)
RUN mkdir -p /root/.ssh \
    && printf "\nHost *\n  StrictHostKeyChecking no\n  UserKnownHostsFile /dev/null\n" >> /etc/ssh/ssh_config

CMD ["crond", "-f", "-l", "8"]
