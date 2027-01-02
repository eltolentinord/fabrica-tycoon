#!/usr/bin/env bash
# Godot 4.7 para Linux. Aislar también el autoload que se ejecuta antes de cada escena.
set -euo pipefail
cd "$(dirname "$0")/.."
profile=$(mktemp -d /tmp/ciudad-donut.XXXXXXXX)
export XDG_DATA_HOME="$profile/data" XDG_CONFIG_HOME="$profile/config" XDG_CACHE_HOME="$profile/cache"
export CIUDAD_TEST=1
godot=${GODOT:-godot}
echo "Perfil temporal en $profile"
"$godot" --headless --import
run_test() {
    local name=$1
    shift
    local log="$profile/$name.log"
    timeout 300 "$godot" --headless --audio-driver Dummy "$@" "res://tests/$name.tscn" 2>&1 | tee "$log"
    grep -q 'FALLOS 0' "$log"
    if grep -E '(SCRIPT ERROR:|ERROR:|instances were leaked)' "$log"; then
        return 1
    fi
}
run_test journey --max-fps 60
run_test check_run --resolution 360x800 --fixed-fps 60
run_test expansion --fixed-fps 30
run_test shift --fixed-fps 30

run_test rush --fixed-fps 30
