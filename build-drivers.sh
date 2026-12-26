#!/bin/bash
# build-drivers.sh OUT_DIR [PCI_ID] [NO_IRQ]   assemble I8254X.SYS and NETCFG with fasm
# PCI_ID and NO_IRQ are for tests/driver-test.sh. The defaults are the release build.
set -euo pipefail
here=$(dirname "$(realpath "$0")"); FASM=${FASM:-$here/cache/fasm/fasm.x64}
mkdir -p "$1"; out=$(realpath "$1"); id=${2:-0x15E38086}; noirq=${3:-0}
w=$(mktemp -d); trap 'rm -rf "$w"' EXIT; cp -r "$here/kolibrios/." "$w"
cd "$w/drivers/ethernet"; "$FASM" i8254x.asm "$out/i8254x.sys" -d PCH_ID="$id" -d NO_IRQ="$noirq" >/dev/null
cd "$w/programs/network/netcfg"; echo "lang fix en_US" > lang.inc
[ "$id" = 0x15E38086 ] || sed -i "s/^dd  0x15E38086/dd  $id/" drivers.inc
"$FASM" netcfg.asm "$out/netcfg" >/dev/null
