#!/bin/sh
# Instalador do FileManager 2.0 na MEMORIA INTERNA do TrimUI (/mnt/UDISK/FileManager).
# Rode com o ZIP ao lado deste script (por exemplo, no cartao SD).
# O app fica fora do cartao para poder ejetar e formatar o SD sem se apagar.
# No SD e criado apenas um atalho (Apps/FileManager) que abre o app interno.
set -eu
base=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
archive="$base/FileManager-atualizado.zip"
internal=/mnt/UDISK
target="$internal/FileManager"
sd=/mnt/SDCARD
shortcut="$sd/Apps/FileManager"
stamp=$(date +%Y%m%d-%H%M%S)
backup="$internal/FileManager-backup-$stamp-$$"
stage="$internal/.FileManager-instalar-$$"
log="$internal/FileManager-instalacao.log"
fail() { printf '%s\n' "$*" | tee -a "$log" >&2; exit 1; }
[ -d "$internal" ] || { echo 'Memoria interna nao encontrada em /mnt/UDISK.' >&2; exit 1; }
: > "$log" 2>/dev/null || { echo 'Nao foi possivel gravar em /mnt/UDISK.' >&2; exit 1; }
command -v unzip >/dev/null 2>&1 || fail 'O comando unzip nao esta disponivel no console.'
[ -f "$archive" ] || fail "ZIP nao encontrado ao lado do instalador: $archive"
command -v sha256sum >/dev/null 2>&1 || fail "O comando sha256sum nao esta disponivel no console."
printf "%s  %s\n" "e03cdc06e181541482dab2723b10687ec34f317ed7777e9c71f0eba37b39e000" "$archive" | sha256sum -c - >> "$log" 2>&1 || fail "O ZIP nao corresponde a esta versao do instalador."
[ ! -L "$target" ] || fail 'A pasta de destino e um link simbolico; instalacao interrompida.'
# Espaco: ZIP extraido + copia de seguranca (aprox. 3x o tamanho do ZIP) em /mnt/UDISK.
zipkb=$(( $(wc -c < "$archive") / 1024 ))
freekb=$(df -P "$internal" | awk 'NR==2 {print $4}')
need=$(( zipkb * 4 + 2048 ))
[ "$freekb" -ge "$need" ] || fail "Pouco espaco na memoria interna: livre ${freekb} KiB, necessario ${need} KiB."
mkdir "$stage" || fail 'Nao foi possivel criar a pasta temporaria.'
cleanup() {
    case "$stage" in "$internal"/.FileManager-instalar-[0-9]*) rm -rf -- "$stage";; esac
}
trap cleanup EXIT HUP INT TERM
printf 'Conferindo pacote...\n' | tee -a "$log"
unzip -t "$archive" >> "$log" 2>&1 || fail 'O ZIP esta incompleto ou danificado.'
unzip -q "$archive" -d "$stage" >> "$log" 2>&1 || fail 'Falha ao extrair o pacote.'
src="$stage/FileManager"
[ -f "$src/DinguxCommander" ] && [ -f "$src/launch.sh" ] && [ -f "$src/res/consoles.tsv" ] || fail 'O pacote nao contem os arquivos esperados.'
(cd "$src" && sha256sum -c SHA256SUMS.txt) >> "$log" 2>&1 || fail 'As somas de verificacao nao conferem.'

# Copia de seguranca do que ja existe (interno e, se for a versao antiga, o app que estava no SD).
mkdir "$backup" || fail 'Nao foi possivel criar o backup; nada foi alterado.'
if [ -d "$target" ]; then
    printf 'Backup da instalacao interna em %s\n' "$backup" | tee -a "$log"
    cp -R "$target/." "$backup/" || fail 'Falha no backup; nada foi alterado.'
fi
old_sd_app=0
if [ -f "$shortcut/DinguxCommander" ]; then
    old_sd_app=1
    printf 'Encontrada instalacao antiga no SD; copiando para o backup.\n' | tee -a "$log"
    mkdir -p "$backup/sd-anterior" && cp -R "$shortcut/." "$backup/sd-anterior/" || fail 'Falha no backup da versao do SD; nada foi alterado.'
fi

mkdir -p "$target" "$target/lib" "$target/res" "$target/licenses" || fail 'Nao foi possivel criar as pastas do aplicativo.'
# Configuracoes pessoais da instalacao antiga do SD vem junto, se ainda nao existirem no interno.
if [ "$old_sd_app" = 1 ]; then
    for name in preferences.cfg shortcuts.cfg lastpaths.cfg; do
        [ -e "$target/$name" ] || [ ! -f "$shortcut/$name" ] || cp "$shortcut/$name" "$target/$name" || fail "Falha ao migrar $name. Backup: $backup"
    done
    [ -e "$target/res/consoles.tsv" ] || [ ! -f "$shortcut/res/consoles.tsv" ] || { mkdir -p "$target/res"; cp "$shortcut/res/consoles.tsv" "$target/res/consoles.tsv"; }
fi
cp -R "$src/lib/." "$target/lib/" || fail "Falha nas bibliotecas. Backup: $backup"
for file in "$src"/res/*; do
    name=${file##*/}
    [ -f "$file" ] || continue
    # Tabela de consoles editada pelo usuario tem prioridade, mas so se ja for o formato novo
    # (com coluna de BIOS). A versao antiga e guardada como consoles.tsv.antes e substituida.
    if [ "$name" = consoles.tsv ] && [ -f "$target/res/consoles.tsv" ]; then
        if grep -q 'BIOS (opcional)' "$target/res/consoles.tsv" 2>/dev/null; then continue; fi
        cp "$target/res/consoles.tsv" "$target/res/consoles.tsv.antes" 2>/dev/null
    fi
    cp "$file" "$target/res/$name" || fail "Falha nos recursos. Backup: $backup"
done
cp -R "$src/licenses/." "$target/licenses/" || fail "Falha nas licencas. Backup: $backup"
for name in config.json trimui.cfg; do
    [ -e "$target/$name" ] || cp "$src/$name" "$target/$name" || fail "Falha em $name. Backup: $backup"
done
for name in commander.png commanderr.png; do
    cp "$src/$name" "$target/$name" || fail "Falha no icone $name. Backup: $backup"
done
cp "$src/LEIA-ME.txt" "$target/LEIA-ME.txt" || fail "Falha na documentacao. Backup: $backup"
cp "$src/launch.sh" "$target/launch.sh.novo" || fail "Falha no launcher. Backup: $backup"
cp "$src/DinguxCommander" "$target/DinguxCommander.novo" || fail "Falha no executavel. Backup: $backup"
chmod +x "$target/launch.sh.novo" "$target/DinguxCommander.novo" || fail "Falha ao marcar arquivos executaveis. Backup: $backup"
mv -f "$target/launch.sh.novo" "$target/launch.sh" || fail "Falha no launcher. Backup: $backup"
mv -f "$target/DinguxCommander.novo" "$target/DinguxCommander" || fail "Falha no executavel. Backup: $backup"
sync
printf 'Aplicativo instalado em %s (memoria interna)\n' "$target" | tee -a "$log"

# Atalho no SD (aparece em Apps). Substitui a versao antiga do SD, que ja esta no backup.
if [ -d "$sd" ]; then
    mkdir -p "$sd/Apps" "$shortcut" || fail "Nao foi possivel criar o atalho no SD. O app interno esta pronto em $target."
    if [ "$old_sd_app" = 1 ]; then
        for item in DinguxCommander lib res licenses LEIA-ME.txt Readme.txt commanderr.png trimui.cfg preferences.cfg shortcuts.cfg lastpaths.cfg SHA256SUMS.txt launch.sh.novo; do
            rm -rf -- "$shortcut/$item"
        done
    fi
    cp "$src/config.json" "$shortcut/config.json" || fail "Falha ao criar o atalho. O app interno esta pronto em $target."
    cp "$src/commander.png" "$shortcut/commander.png" || fail "Falha no icone do atalho."
    cat > "$shortcut/launch.sh" <<'ATALHO'
#!/bin/sh
APP=/mnt/UDISK/FileManager
[ -x "$APP/launch.sh" ] || { echo "FileManager nao encontrado em $APP"; exit 1; }
exec "$APP/launch.sh" "$@"
ATALHO
    chmod +x "$shortcut/launch.sh" 2>/dev/null || true
    sync
    printf 'Atalho criado em %s\n' "$shortcut" | tee -a "$log"
else
    printf 'Cartao SD nao encontrado: o atalho em Apps nao foi criado. Use Y > Ejetar / formatar o SD > Recriar o atalho.\n' | tee -a "$log"
fi
printf 'Backup: %s\n' "$backup" | tee -a "$log"
printf 'Preferencias e atalhos existentes foram preservados.\n' | tee -a "$log"
