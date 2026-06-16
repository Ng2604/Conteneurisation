# Serveur de sauvegarde : expose un dépôt restic via SFTP/SSH
# - L'utilisateur "backupuser" est restreint à du SFTP (ForceCommand internal-sftp)
# - Il est confiné (chroot) dans son répertoire personnel
# - Authentification par clé publique uniquement (pas de mot de passe)

FROM alpine:3.19

RUN apk add --no-cache openssh-server bash \
    && ssh-keygen -A \
    && addgroup -S backupgroup \
    && adduser -S -G backupgroup -s /sbin/nologin backupuser \
    && mkdir -p /home/backupuser/.ssh /home/backupuser/repo \
    # Pour le chroot SFTP, le répertoire racine doit appartenir à root
    # et ne doit pas être modifiable par d'autres utilisateurs.
    && chown root:root /home/backupuser /home/backupuser/.ssh \
    && chmod 755 /home/backupuser /home/backupuser/.ssh \
    # En revanche le sous-répertoire "repo" appartient à backupuser
    # et c'est lui qui contiendra le dépôt restic chiffré.
    && chown backupuser:backupgroup /home/backupuser/repo \
    && chmod 700 /home/backupuser/repo

# Configuration SSH : SFTP interne uniquement, chroot, pas de mot de passe
RUN sed -i 's/#Subsystem\tsftp\t\/usr\/lib\/ssh\/sftp-server/Subsystem sftp internal-sftp/' /etc/ssh/sshd_config \
    && sed -i 's/#PasswordAuthentication yes/PasswordAuthentication no/' /etc/ssh/sshd_config \
    && printf '\nMatch User backupuser\n  ChrootDirectory /home/backupuser\n  ForceCommand internal-sftp -d /repo\n  AllowTcpForwarding no\n  X11Forwarding no\n' >> /etc/ssh/sshd_config

EXPOSE 22

CMD ["/usr/sbin/sshd", "-D", "-e"]
