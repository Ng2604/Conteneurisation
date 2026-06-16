#!/bin/bash
# simulate-failure.sh
# Usage : ./simulate-failure.sh {web1|web2|db|lb|all}
LB_URL="http://localhost:8080"
LOG="failure-test-$(date +%Y%m%d_%H%M%S).log"

log() {
    echo "$(date +%H:%M:%S) - $1" | tee -a "$LOG"
}

http_code() {
    curl -s -o /dev/null -w "%{http_code}" --max-time 2 "$LB_URL"
}

# --- Scénario 1 : panne d'un serveur web -----------------------------------
scenario_web() {
    target="$1"
    log "=== Scénario : arrêt de $target ==="
    docker stop "$target" >> "$LOG" 2>&1
    log "$target arrêté"

    start=$(date +%s)
    while [ "$(http_code)" != "200" ]; do
        sleep 1
        # sécurité anti-boucle infinie (60s max)
        now=$(date +%s)
        if [ $((now-start)) -gt 60 ]; then
            log "ERREUR : le service n'est pas redevenu disponible après 60s"
            break
        fi
    done
    end=$(date +%s)
    log "Service de nouveau disponible (HTTP 200) via le load balancer."
    log "RTO mesuré pour la panne de $target : $((end-start)) seconde(s)"

    log "Redémarrage de $target"
    docker start "$target" >> "$LOG" 2>&1
}

# --- Scénario 2 : panne de la base de données -------------------------------
scenario_db() {
    log "=== Scénario : arrêt de la base de données (db) ==="
    start_down=$(date +%s)
    docker stop db >> "$LOG" 2>&1
    log "db arrêtée"

    sleep 3
    page=$(curl -s --max-time 3 "$LB_URL")
    if echo "$page" | grep -qi "Erreur de connexion"; then
        log "Comportement observé : le serveur web reste joignable mais affiche"
        log "  une erreur de connexion à la base (dégradation gracieuse)."
    fi

    log "Redémarrage de db"
    docker start db >> "$LOG" 2>&1

    start=$(date +%s)
    until docker exec db pg_isready -U appuser > /dev/null 2>&1; do
        sleep 1
        now=$(date +%s)
        if [ $((now-start)) -gt 60 ]; then
            log "ERREUR : la base n'est pas redevenue disponible après 60s"
            break
        fi
    done
    end=$(date +%s)
    log "Base de données de nouveau disponible (pg_isready OK)."
    log "RTO mesuré pour la panne de db : $((end-start)) seconde(s) (depuis le redémarrage)"
    log "Durée totale d'indisponibilité de la base : $((end-start_down)) seconde(s)"
}

# --- Scénario 3 : panne du load balancer (SPOF restant) ---------------------
scenario_lb() {
    log "=== Scénario : arrêt du load balancer (lb) ==="
    docker stop lb >> "$LOG" 2>&1
    log "lb arrêté : le service global devient inaccessible."
    log "  -> Ceci illustre le point unique de défaillance restant"
    log "     (un second load balancer + IP virtuelle/Keepalived serait"
    log "     nécessaire pour l'éliminer)."
    sleep 3
    docker start lb >> "$LOG" 2>&1
    log "lb redémarré"
}

case "$1" in
    web1|web2) scenario_web "$1" ;;
    db) scenario_db ;;
    lb) scenario_lb ;;
    all)
        scenario_web web1
        scenario_web web2
        scenario_db
        scenario_lb
        ;;
    *)
        echo "Usage: $0 {web1|web2|db|lb|all}"
        exit 1
        ;;
esac

log "Journal complet écrit dans $LOG"
