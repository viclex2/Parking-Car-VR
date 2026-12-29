# Parking Car VR

Juego para aprender a aparcar y conducir, en realidad virtual o en la pantalla del móvil. Hecho con Godot 4.6.

![Conduciendo por la ciudad](capturas/vr-ciudad.jpg)

## Descargar

Versión **1.4**. Los archivos están en la carpeta [`descargas`](descargas).

| Dónde vas a jugar | Archivo |
|---|---|
| PC con Windows (gafas VR por cable o wifi, o sin gafas) | [`ParkingCarVR-PC.zip`](https://github.com/viclex2/Parking-Car-VR/raw/main/descargas/ParkingCarVR-PC.zip) (260 MB) |
| Meta Quest 3 sin PC | [`ParkingCarVR-Android-Quest.apk`](https://github.com/viclex2/Parking-Car-VR/raw/main/descargas/ParkingCarVR-Android-Quest.apk) (221 MB) |
| Teléfono o tableta Android | [`ParkingCarVR-Android-Quest.apk`](https://github.com/viclex2/Parking-Car-VR/raw/main/descargas/ParkingCarVR-Android-Quest.apk) (el mismo) |

El APK mira al arrancar si hay gafas: si las hay entra en VR y, si no, muestra los controles táctiles.

- **PC:** descomprime el zip y abre `AparcarVR.exe`. El `.exe` y el `.pck` tienen que estar juntos.
- **Quest 3:** activa el modo desarrollador e instala el APK con SideQuest o `adb install ParkingCarVR-Android-Quest.apk`. Aparece en *Fuentes desconocidas*.
- **Android:** abre el APK desde el teléfono y permite instalar de esa fuente. Hace falta Android 10 o superior, 64 bits y Vulkan.

## Qué hay

- **Aparcamientos:** súper (batería y espiga), calle (en línea) y garaje subterráneo.
- **Ciudad:** semáforos, rotondas, cedas el paso y tráfico que respeta las normas. Conduces a tu aire.
- **5 coches:** Skoda Kamiq, Suzuki Swift, Mercedes CLA, Ford Mustang y Hyundai Kona, en 8 colores.
- **Tres formas de cambiar:** con embrague, marchas sin embrague y automático.
- **Interior manejable con las manos en VR:** volante, palanca, freno de mano, llave, luces, espejos y pantalla.
- **Ayudas:** espejos que funcionan, cámara trasera y sensores. La cámara y los sensores se pueden quitar.
- **Volante USB en PC:** los HORI se detectan solos; los demás se configuran una vez.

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

Para salir: botón naranja (arrancar), embrague pisado, 1ª, quita la **P** y suelta el embrague despacio mientras das gas.

### VR (PC y Quest)
Grip: agarrar. Gatillo derecho: gas. Gatillo izquierdo: freno. Joystick izquierdo hacia abajo o botón X: embrague. Dedo índice: pantalla y botones. Botón de menú mantenido: centrar la vista.

### Teclado
`E` llave, `W` gas, `S` freno, `A`/`D` girar, `Mayús` embrague, `1`-`5` `R` `N` marchas, `Espacio` freno de mano, `C` vista, `L` luces, `Esc` salir.

## Compilar

Abre la carpeta `game` con Godot 4.6 y exporta con el perfil *Windows*. Para el APK usa `compilar_android.sh`, que baja el complemento OpenXR y comprime las texturas para móvil; las variables que necesita están al principio del archivo.

## Créditos

Los modelos y las texturas son de otras personas. Están modificados para el juego (recortados, simplificados y repintados) y conservan su licencia.

| Qué | Autor | Licencia |
|---|---|---|
| Skoda Kamiq GT 2020, Hyundai Kona | RADMATTER12 | CC BY |
| Mercedes CLA | RADMATTER12 | CC BY-SA |
| Suzuki Swift | CasacadeOperations | CC BY |
| Ford Mustang ROUSH | \_the.render.box\_ | CC BY |
| Seat León, Volkswagen Golf 2017 | ArnaudGaidon | CC BY |
| Seat Arosa | Blas.Flores | CC BY |
| Skoda Fabia | straton.geo | CC BY |
| Peugeot 3008 | David_Holiday | CC BY |
| Dodge Caliber | huangjinxiu155 | CC BY |
| Golf R32 | nickbroad | CC BY |
| Texturas, césped, cielo, árbol, farola y barrera | Poly Haven | CC0 |
| Manos (Godot XR Tools) | Miodrag Sejic | CC0 |
| Motor y complemento OpenXR | Godot Engine y Godot OpenXR Vendors | MIT |

Los coches se publicaron en Sketchfab. Las marcas son de sus dueños y este juego no tiene relación con ellas.
