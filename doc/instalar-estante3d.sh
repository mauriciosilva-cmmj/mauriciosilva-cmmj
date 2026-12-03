#!/bin/sh
# Instalador da Estante 3D em /mnt/SDCARD/Apps/Estante3D.
# Rode com o ZIP ao lado deste script. Preferencias, favoritos e recentes sao mantidos.
set -eu
base=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
archive="$base/Estante3D-TrimUI.zip"
apps=/mnt/SDCARD/Apps
target="$apps/Estante3D"
stage="$apps/.Estante3D-instalar-$$"
result="$base/RESULTADO-INSTALACAO-Estante3D.txt"
log="$stage.log"
status="FALHOU"
fail() { printf '%s\n' "$*" | tee -a "$log" >&2; exit 1; }
report() {
    {
        printf 'Instalacao da Estante 3D 0.1.0: %s\n' "$status"
        printf 'Data: %s\n' "$(date)"
        [ -x "$target/Estante3D" ] && printf 'Programa: presente (%s bytes)\n' "$(wc -c < "$target/Estante3D")" || printf 'Programa: AUSENTE\n'
        printf '\n--- log ---\n'
        cat "$log" 2>/dev/null
    } > "$result" 2>/dev/null || true
    rm -f "$log"
}
[ -d "$apps" ] || { echo 'Pasta Apps nao encontrada no cartao.' >&2; exit 1; }
: > "$log" || { echo 'Nao foi possivel gravar no cartao.' >&2; exit 1; }
cleanup() { case "$stage" in "$apps"/.Estante3D-instalar-[0-9]*) rm -rf -- "$stage";; esac; report; }
trap cleanup EXIT HUP INT TERM
command -v unzip >/dev/null 2>&1 || fail 'O comando unzip nao existe no console.'
[ -f "$archive" ] || fail "ZIP nao encontrado ao lado do instalador: $archive"
if command -v sha256sum >/dev/null 2>&1; then
    printf "%s  %s\n" "34b499c18206dd1ac07ce48cbb89f361995929bd74fd06528021f378cbd4bbb9" "$archive" | sha256sum -c - >> "$log" 2>&1 || fail 'O ZIP nao corresponde a este instalador.'
fi
mkdir "$stage" || fail 'Nao foi possivel criar a pasta temporaria.'
unzip -q "$archive" -d "$stage" >> "$log" 2>&1 || fail 'Falha ao extrair o ZIP.'
src="$stage/Estante3D"
[ -f "$src/Estante3D" ] && [ -f "$src/launch.sh" ] && [ -f "$src/res/font.ttf" ] || fail 'O pacote nao tem os arquivos esperados.'
if command -v sha256sum >/dev/null 2>&1; then
    (cd "$src" && sha256sum -c SHA256SUMS.txt) >> "$log" 2>&1 || fail 'As somas de verificacao nao conferem.'
fi
mkdir -p "$target"
# arquivos do usuario ficam; o resto e substituido
for name in estante.cfg favoritos.txt recentes.txt estado.cfg historico.log; do
    if [ -f "$target/$name" ]; then cp "$target/$name" "$src/$name" || fail "Falha ao preservar $name."; fi
done
cp -R "$src/." "$target/" || fail 'Falha ao copiar os arquivos.'
chmod +x "$target/Estante3D" "$target/launch.sh"
rm -f "$target/SHA256SUMS.txt.bak"
sync
status="OK"
printf 'Pronto: abra Apps > Estante 3D.\n' | tee -a "$log"
