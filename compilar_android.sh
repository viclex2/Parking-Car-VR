#!/bin/bash
# Compila el APK único (Quest 3 + teléfonos). Necesita: Godot 4.6 y sus plantillas, JDK 17+, SDK de Android 35.
# Variables: GODOT, PLANTILLA (android_source.zip), ANDROID_HOME, LLAVE (keystore), LLAVE_ALIAS, LLAVE_CLAVE
set -e
AQUI="$(cd "$(dirname "$0")" && pwd)"; JUEGO="${JUEGO:-$AQUI/game}"; P="${OBRA:-$AQUI/build/android_proj}"; SAL="${SALIDA:-$AQUI/out/AparcarVR-Android-Quest.apk}"
VEND=https://github.com/GodotVR/godot_openxr_vendors/releases/download/5.1.0-stable/godotopenxrvendorsaddon.zip
mkdir -p "$P"; rsync -a --delete --exclude .godot --exclude android --exclude addons/godotopenxrvendors "$JUEGO/" "$P/"
if [ ! -d "$P/addons/godotopenxrvendors" ]; then T=$(mktemp -d); curl -sL -o "$T/v.zip" $VEND; unzip -q "$T/v.zip" -d "$T"; cp -r "$T/asset/addons/godotopenxrvendors" "$P/addons/"; fi
if [ ! -d "$P/android/build" ]; then mkdir -p "$P/android/build"; unzip -q "$PLANTILLA" -d "$P/android/build"; echo -n "4.6.stable" > "$P/android/.build_version"; touch "$P/android/build/.gdignore"; fi
python3 "$AQUI/ajustar_android.py" "$P"
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$LLAVE" GODOT_ANDROID_KEYSTORE_RELEASE_USER="$LLAVE_ALIAS" GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$LLAVE_CLAVE"
"$GODOT" --headless --path "$P" --import
"$GODOT" --headless --path "$P" --export-release Android "$SAL"
