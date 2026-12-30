# Parking Car VR

Juego para aprender a aparcar y conducir, en realidad virtual o en la pantalla del móvil. Hecho con Godot 4.6.

![Belicena](capturas/granada.jpg)

![Paso inferior junto a Maracena](capturas/granada-paso.jpg)

![Tráfico de la ciudad](capturas/ciudad.jpg)

## Descargar

Versión **1.8**. Los archivos están en la carpeta [`descargas`](descargas).

| Dónde vas a jugar | Archivo |
|---|---|
| PC con Windows (gafas VR por cable o wifi, o sin gafas) | [`ParkingCarVR-PC.zip`](https://github.com/viclex2/Parking-Car-VR/raw/main/descargas/ParkingCarVR-PC.zip) (500 MB) |
| Meta Quest 3 sin PC | [`ParkingCarVR-Android-Quest.apk`](https://github.com/viclex2/Parking-Car-VR/raw/main/descargas/ParkingCarVR-Android-Quest.apk) (463 MB) |
| Teléfono o tableta Android | [`ParkingCarVR-Android-Quest.apk`](https://github.com/viclex2/Parking-Car-VR/raw/main/descargas/ParkingCarVR-Android-Quest.apk) (el mismo) |

El APK mira al arrancar si hay gafas: si las hay entra en VR y, si no, muestra los controles táctiles.

- **PC:** descomprime el zip y abre `AparcarVR.exe`. El `.exe` y el `.pck` tienen que estar juntos.
- **Quest 3:** activa el modo desarrollador e instala el APK con SideQuest o `adb install ParkingCarVR-Android-Quest.apk`. Aparece en *Fuentes desconocidas*.
- **Android:** abre el APK desde el teléfono y permite instalar de esa fuente. Hace falta Android 10 o superior, 64 bits y Vulkan.

## Qué hay

| | |
|---|---|
| ![Noche con lluvia](capturas/noche-lluvia.jpg) | ![Carretera](capturas/carretera.jpg) |
| ![Autoescuela](capturas/autoescuela.jpg) | ![Camión](capturas/camion.jpg) |

- **Aparcamientos:** súper (batería y espiga), calle (en línea) y garaje subterráneo.
- **Ciudad:** semáforos, rotondas, pasos de cebra con peatones y tráfico que respeta las normas (coches, motos, autobús, taxi…).
- **Carretera con cuestas:** 2,6 km para llegar a quinta, y una rampa del 10 % para practicar el arranque.
- **Granada:** la ciudad entera y el camino desde Belicena, con sus calles, cuestas, edificios, semáforos, árboles y aparcamientos en su sitio real. El relieve es el oficial de 2 m: los pasos subterráneos bajan de verdad, con sus muros, su techo y la rotonda o la autovía por encima. Los tejados, los campos, las piscinas y los árboles salen de la foto aérea, y las casas siguen los tipos de cada barrio (adosados con porche y verja, casas de pueblo, bloques), aunque no son copias exactas. Se carga por trozos mientras conduces.
- **Pantalla de carga** al abrir el juego y al viajar a otro mapa, también con gafas.
- **Autoescuela:** diez ejercicios con flechas en el suelo, nota del 0 al 10 y repetición desde arriba. Es opcional: fuera de ella no se puntúa nada.
- **Multijugador en la misma red:** PC, Quest 3 y Android juntos, hasta 8. Uno crea la partida y a los demás les sale en la pantalla del coche, en *En red*.
- **Día, anochecer o noche; despejado, nublado o lluvia.** Lloviendo el coche agarra menos y hacen falta los limpiaparabrisas.
- **6 vehículos inventados:** Urbio Cross, Pulga 1.2, Lince Berlina, Centella V8, Atalaya y el camión Mula 35, cada uno con su motor. Los golpes se ven en la chapa y se pueden reparar.
- **Tres formas de cambiar:** con embrague, marchas sin embrague y automático.
- **Interior manejable con las manos en VR:** volante, palanca, freno de mano, llave, luces, espejos y pantalla.
- **Ayudas:** espejos que funcionan, cámara trasera y sensores. La cámara y los sensores se pueden quitar.
- **Volante USB en PC:** los HORI se detectan solos; los demás se configuran una vez.
- **Palanca casera con Arduino** (PC): programa y puente en [`arduino`](arduino).

Para jugar en red hacen falta la misma wifi y la misma versión en todos. En Windows, permite el juego en el cortafuegos la primera vez.

## Controles

### Móvil
![Controles táctiles con embrague](capturas/movil-embrague.jpg)

| Control | Uso |
|---|---|
| Volante | Se gira con el dedo |
| GAS y FRENO | Cuanto más arriba pones el dedo, más fuerte pisas |
| EMBR. | Arriba, pisado. Baja el dedo poco a poco: en la zona verde empieza a agarrar |
| Palanca en H | Arrastra o toca la marcha, con el embrague pisado |
| Embrague / Sin embr. / Auto | Cambia el tipo de marchas |
| Dentro / Detrás / Arriba | Cambia la vista |
| Arrastrar por el centro | Mirar alrededor |
| Menú > Conducción > *Girar inclinando el móvil* | El teléfono hace de volante |
| Menú > Conducción > *Colocar los controles a tu gusto* | Mueve, agranda, encoge u oculta cada control. También hay un modo para zurdos |

Para salir: botón naranja (arrancar), embrague pisado, 1ª, quita la **P** y suelta el embrague despacio mientras das gas.

### VR (PC y Quest)
Grip: agarrar. Gatillo derecho: gas. Gatillo izquierdo: freno. Joystick izquierdo hacia abajo o botón X: embrague. Dedo índice: pantalla y botones. Botón de menú mantenido: centrar la vista.

### Teclado
`E` llave, `W` gas, `S` freno, `A`/`D` girar, `Mayús` embrague, `1`-`5` `R` `N` marchas, `Espacio` freno de mano, `C` vista, `L` luces, `Esc` salir.

## Compilar

Abre la carpeta `game` con Godot 4.6 y exporta con el perfil *Windows*. Para el APK usa `compilar_android.sh`, que baja el complemento OpenXR y comprime las texturas para móvil; las variables que necesita están al principio del archivo.

## Créditos

Los modelos y las texturas son de otras personas. Están modificados para el juego (recortados, simplificados, repintados, sin emblemas y con nombres inventados) y conservan su licencia.

| Modelo original | Autor | Licencia |
|---|---|---|
| Skoda Kamiq GT 2020, Hyundai Kona (para conducir) | RADMATTER12 | CC BY |
| Mercedes CLA (para conducir) | RADMATTER12 | CC BY-SA |
| Suzuki Swift (para conducir) | CasacadeOperations | CC BY |
| Ford Mustang ROUSH (para conducir) | \_the.render.box\_ | CC BY |
| LCT 3000, camión (para conducir) | DanielZhabotinsky | CC BY |
| Generic passenger car pack y Generic civil service vehicles pack (tráfico y aparcados) | comrade1280 | CC BY |
| Vintage Scooter | sanchibbo | CC BY |
| Mapa de Granada: calles, edificios, árboles y aparcamientos | © colaboradores de [OpenStreetMap](https://www.openstreetmap.org/copyright) | ODbL |
| Relieve de Granada (MDT02, MDT25 y MDT200) y foto aérea (PNOA) | scne.es, Instituto Geográfico Nacional | CC BY 4.0 |
| Tipos de casa y alturas | consultados en la Dirección General del Catastro; no se incluye ninguna de sus fotos | |
| Personas y animaciones (Microsoft Rocketbox) | Microsoft, © 2020 | MIT |
| Texturas, césped, cielos, árbol, farola y barrera | Poly Haven | CC0 |
| Motor: Mercedes 190E 16V y Mustang de 1985 | Chippy569, lmbubec (Freesound) | CC0 |
| Motor: BMW M3 V8 | [Nate Lee](https://archive.org/details/2008-bmw-m3-e92-s65-exhaust-sound-recordings) | CC BY 4.0 |
| Motor: Toyota Camry y Corolla, Renault Kangoo y Master, Vauxhall Omega, Mercedes 180D y arranques | DomainHunter, henrique85n, Soundholder, manychefsbroth, hantorio, conleec, yottasounds (Freesound, vía [FSD50K](https://zenodo.org/records/4060432)) | CC BY 3.0 |
| Motor: ralentís de gasolina y diésel | [Dejan Ciric y Marko Milivojčević](https://zenodo.org/records/18777405) | CC BY 4.0 |
| Manos (Godot XR Tools) | Miodrag Sejic | CC0 |
| Motor y complemento OpenXR | Godot Engine y Godot OpenXR Vendors | MIT |

Los modelos de vehículos se publicaron en Sketchfab. Las marcas de los modelos originales son de sus dueños y este juego no tiene relación con ellas.

El mapa de Granada se genera con los programas de [`mapa-granada`](mapa-granada) a partir de OpenStreetMap y del relieve y la foto aérea del IGN. Los datos derivados de OpenStreetMap se comparten con la misma licencia ODbL.
