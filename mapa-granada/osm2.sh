for i in 0 1 2 3 4 5; do for j in 0 1 2 3; do
 a=$(python3 -c "print('%.5f,%.5f,%.5f,%.5f'%(-3.712+$i*.012,37.150+$j*.0125,-3.712+($i+1)*.012,37.150+($j+1)*.0125))"); f=osm/w$i-$j.osm
 [ -s $f ] && continue
 c=$(curl -sS -m 120 -A "AparcarVR-mapa/1.0 (juego libre; uso puntual)" -o $f -w "%{http_code}" "https://api.openstreetmap.org/api/0.6/map?bbox=$a"); [ "$c" = 200 ] || { echo "$i $j $c"; rm -f $f; sleep 20; }; sleep 2
done; done
