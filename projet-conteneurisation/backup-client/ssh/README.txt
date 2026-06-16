Ce répertoire doit contenir la paire de clés SSH du backup-client :
  - id_ed25519       (clé privée)
  - id_ed25519.pub   (clé publique)

Génération (à faire une seule fois, avant "docker compose up") :

  ssh-keygen -t ed25519 -f backup-client/ssh/id_ed25519 -N "" -C "backup-client"
  cat backup-client/ssh/id_ed25519.pub > backup-server/authorized_keys

Important : positionner les permissions correctes sur la clé privée
(lecture seule pour le propriétaire) :

  chmod 600 backup-client/ssh/id_ed25519
