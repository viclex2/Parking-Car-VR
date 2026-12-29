# baja Granada ciudad de la API de OpenStreetMap por trozos pequeños, despacio
mkdir -p osm
for i in 0 1 2 3 4 5 6 7; do for j in 0 1 2 3 4 5; do
 a=$(python3 -c "print('%.5f,%.5f,%.5f,%.5f'%(-3.640+$i*.010,37.140+$j*.0117,-3.640+($i+1)*.010,37.140+($j+1)*.0117))"); f=osm/$i-$j.osm
 [ -s $f ] && continue
 c=$(curl -sS -m 120 -A "AparcarVR-mapa/1.0 (juego libre; uso puntual)" -o $f -w "%{http_code}" "https://api.openstreetmap.org/api/0.6/map?bbox=$a"); echo "$i-$j $a $c $(stat -c%s $f)"; [ "$c" = 200 ] || { head -c 200 $f; rm $f; sleep 20; }; sleep 2
done; done
