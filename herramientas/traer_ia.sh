#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-or-later
# Baja el motor de IA local (NobodyWho, EUPL-1.2) a juego/addons. Pesa demasiado para guardarlo en git.
# Sin él, el juego funciona igual: los vecinos usan solo sus frases escritas.
set -e
V=v14.0.0
SUMA=d41a140c9294a0ee2b1cfb108f64e8ffce890c9ac89b6df63fe3b767af6e984e
cd "$(dirname "$0")/../juego"
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
curl -fL --retry 3 -o "$t/nw.zip" "https://github.com/nobodywho-ooo/nobodywho/releases/download/nobodywho-godot-$V/nobodywho-godot-nobodywho-godot-$V.zip"
echo "$SUMA  $t/nw.zip" | sha256sum -c -
unzip -q "$t/nw.zip" 'bin/addons/nobodywho/LICENSE' 'bin/addons/nobodywho/icon.svg' 'bin/addons/nobodywho/*.gdextension' \
	'bin/addons/nobodywho/*aarch64-linux-android*' 'bin/addons/nobodywho/*x86_64-pc-windows*.dll' 'bin/addons/nobodywho/*x86_64-unknown-linux-gnu*' -d "$t"
mkdir -p addons && rm -rf addons/nobodywho && mv "$t/bin/addons/nobodywho" addons/
echo "Listo: addons/nobodywho"
