#!/bin/sh
# Builds the Ada core (software/src) to WebAssembly (AdaWebPack 24, D-006,
# D-027) and embeds it into one page: docs/index.html + docs/version.txt
# (D-005). three.js is vendored beside it in docs/vendor/. Never downloads a
# toolchain (D-016): if AdaWebPack is missing this stops with a message.
set -e
cd "$(dirname "$0")"
ADAWEBPACK=${ADAWEBPACK:-$HOME/toolchains/adawebpack-24}
CC=$ADAWEBPACK/usr/bin/llvm-gcc
RTS=$ADAWEBPACK/usr/lib/rts-native
if [ ! -x "$CC" ]; then
  echo "AdaWebPack not found at $ADAWEBPACK (set ADAWEBPACK; installing it needs Robert's agreement, D-016)"
  exit 1
fi
LD=$(command -v wasm-ld || ls /usr/bin/wasm-ld-* 2>/dev/null | tail -1 || true)
if [ -z "$LD" ]; then
  echo "wasm-ld not found (install the lld package)"
  exit 1
fi
export LD_LIBRARY_PATH="$ADAWEBPACK/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"

# Stamp (D-005): vMAJOR.MINOR bYYYYMMDD-HHMM <short-sha>, Berlin time, + if dirty.
MAJOR=$(sed -n 's/.*Version_Major : constant := \([0-9]*\);.*/\1/p' software/src/rainpocket-api.ads)
MINOR=$(sed -n 's/.*Version_Minor : constant := \([0-9]*\);.*/\1/p' software/src/rainpocket-api.ads)
SHA=$(git rev-parse --short=7 HEAD 2>/dev/null || echo nogit)
DIRTY=""
if [ "$SHA" != nogit ] && [ -n "$(git status --porcelain --untracked-files=no -- . ':!docs/index.html' ':!docs/version.txt')" ]; then
  DIRTY="+"
fi
STAMP="v$MAJOR.$MINOR b$(TZ=Europe/Berlin date +%Y%m%d-%H%M) $SHA$DIRTY"

rm -rf software/obj/wasm
mkdir -p software/obj/wasm docs
cd software/obj/wasm
FLAGS="-c --target=wasm32 -O2 -gnat2022 -gnatwa -gnatwe -gnatw.X -gnatp --RTS=$RTS"
for F in rainpocket.ads rainpocket-types.ads rainpocket-battery.adb rainpocket-motor_control.adb \
         rainpocket-field.adb rainpocket-terrain.adb rainpocket-drive.adb rainpocket-autonomy.adb rainpocket-api.adb; do
  "$CC" $FLAGS -I../../src "../../src/$F"
done
ar x "$RTS/adalib/libgnat.a" s-memcop.o s-memmov.o s-memset.o s-memcom.o
set --
for E in rp_version rp_init rp_configure rp_start rp_set_stop rp_set_bumper rp_press_reset \
         rp_advance rp_get rp_pit rp_lateral_y \
         rp_set_option rp_set_sup_in rp_terrain rp_soil_at rp_stone; do set -- "$@" "--export=$E"; done
"$LD" --no-entry --allow-undefined --strip-all "$@" \
  -z stack-size=1048576 --initial-memory=16777216 \
  -o rainpocket.wasm ./*.o
cd ../../..
# The only import allowed is the runtime's last-chance handler.
if command -v node >/dev/null; then
  node -e 'const m = new WebAssembly.Module(require("fs").readFileSync(process.argv[1]));
    const bad = WebAssembly.Module.imports(m).filter((i) => i.name !== "__gnat_put_exception");
    if (bad.length) { console.error("unexpected wasm imports:", bad.map((i) => i.name).join(" ")); process.exit(1); }' software/obj/wasm/rainpocket.wasm
fi
python3 tools/embed.py software/obj/wasm/rainpocket.wasm web/template.html docs/index.html "$STAMP" hardware/parts.json
printf '%s\n' "$STAMP" > docs/version.txt
echo "Built docs/index.html: $STAMP ($(wc -c < software/obj/wasm/rainpocket.wasm) bytes of WebAssembly)"
