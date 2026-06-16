#!/bin/bash
# test-resilience.sh

LB_URL="http://localhost:8080"

echo "1) Disponibilité avant panne (3 requêtes) :"
for i in 1 2 3; do
    code=$(curl -s -o /dev/null -w "%{http_code}" "$LB_URL")
    echo "   requête $i -> HTTP $code"
done

echo
echo "2) Arrêt de web1..."
docker stop web1 > /dev/null

echo
echo "3) Disponibilité PENDANT la panne (10 requêtes, 1/s) :"
fail=0
for i in $(seq 1 10); do
    code=$(curl -s -o /dev/null -w "%{http_code}" --max-time 2 "$LB_URL")
    echo "   requête $i -> HTTP $code"
    [ "$code" != "200" ] && fail=$((fail+1))
    sleep 1
done

echo
if [ "$fail" -eq 0 ]; then
    echo "RESULTAT : 0 requête en échec -> le load balancer a basculé"
    echo "           tout le trafic vers web2, le service est resté disponible."
else
    echo "RESULTAT : $fail requête(s) en échec sur 10."
fi

echo
echo "4) Redémarrage de web1..."
docker start web1 > /dev/null
echo "Terminé."
