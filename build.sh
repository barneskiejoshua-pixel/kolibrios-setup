#!/bin/bash
# build.sh [OUT_ISO]   (Linux or WSL). Run ./fetch.sh once first.
# Needs: python3 squashfs-tools xorriso mtools grub-common grub-pc-bin grub-efi-amd64-bin
set -euo pipefail
here=$(dirname "$(realpath "$0")"); src=$here/setup; BASE=$here/cache
raw=$(ls "$BASE"/kolibrios-*.raw) || { echo "run ./fetch.sh first"; exit 1; }
out=$(realpath -m "${1:-$here/out/kolibrios-setup.iso}"); mkdir -p "$(dirname "$out")"
for d in i386-pc x86_64-efi; do [ -d /usr/lib/grub/$d ] || { echo "missing GRUB $d"; exit 1; }; done
w=$(mktemp -d); trap 'rm -rf "$w"' EXIT
r=$w/r; mkdir -p "$r/payload" "$w/iso/boot/grub" "$w/iso/try"
"$here/build-drivers.sh" "$w/drv"

# --- Setup environment
for t in gdisk popt util-linux dosfstools dialog ncursesw; do
    unsquashfs -q -n -f -d "$w/x" "$BASE/$t.tcz" >/dev/null
done
cd "$w/x"
find . \( -name sgdisk -o -name mkfs.fat -o -name dialog -o -path '*terminfo/l/linux' \
    -o -name 'libpopt.so*' -o -name 'libuuid.so*' -o -name 'libblkid.so*' \
    -o -name 'libncursesw.so*' -o -name 'libtinfo*.so*' -o -name 'libdialog.so*' \) \( -type f -o -type l \) |
while read -r f; do mkdir -p "$r/$(dirname "$f")"; cp -a "$f" "$r/$f"; done
for n in sgdisk mkfs.fat dialog; do [ -n "$(find "$r" -name $n)" ] || { echo "missing $n"; exit 1; }; done
tr -d '\r' < "$src/init" > "$r/init"; chmod 755 "$r/init"
tr -d '\r' < "$src/dialogrc" > "$r/payload/dialogrc"

# --- three system images
p=$r/payload
mcopy -n -i "$raw@@1M" ::/KOLIBRI.IMG "$p/orig.img"
cp "$p/orig.img" "$p/kosusb.img"
mcopy -D o -o -i "$p/kosusb.img" "$w/drv/netcfg" ::/NETWORK/NETCFG
mcopy -D o -o -i "$p/kosusb.img" "$w/drv/i8254x.sys" ::/DRIVERS/I8254X.SYS
cp "$p/kosusb.img" "$p/fwusb.img"
mdel -i "$p/fwusb.img" ::/DRIVERS/XHCI.SYS
# Read the edits back: file lists differ only where intended.
mcopy -n -i "$p/fwusb.img" ::/NETWORK/NETCFG "$w/nc"; cmp "$w/nc" "$w/drv/netcfg"
mcopy -n -i "$p/fwusb.img" ::/DRIVERS/I8254X.SYS "$w/i8"; cmp "$w/i8" "$w/drv/i8254x.sys"
ls_img() { mdir -i "$1" -b -/ ::; }
[ "$(diff <(ls_img "$p/orig.img") <(ls_img "$p/kosusb.img"))" = "" ]
[ "$(diff <(ls_img "$p/orig.img") <(ls_img "$p/fwusb.img") | grep '^[<>]')" = "< ::/DRIVERS/XHCI.SYS" ]
(cd "$p" && md5sum orig.img kosusb.img fwusb.img > images.md5)
gzip -9 -c "$raw" > "$p/kolibri.raw.gz"
stat -c %s "$raw" > "$p/size"; md5sum "$raw" | cut -c1-32 > "$p/md5"
basename "$raw" .raw | sed 's/^kolibrios-//' > "$p/version"

# --- stick
python3 "$src/mkcpio.py" "$r" "$w/iso/boot/setup.cpio"
cp "$BASE/vmlinuz64" "$w/iso/boot/"; cp "$BASE/corepure64.gz" "$w/iso/boot/core.gz"
cp "$p"/*.img "$w/iso/try/"; mcopy -n -i "$raw@@1M" ::/HD_LOAD/memdisk "$w/iso/try/memdisk"
tr -d '\r' < "$src/grub.cfg" > "$w/iso/boot/grub/grub.cfg"
grub-script-check "$w/iso/boot/grub/grub.cfg"
grub-mkrescue -o "$out" "$w/iso" -- -volid KOLIBRI_SETUP >"$w/log" 2>&1 || { cat "$w/log"; exit 1; }
xorriso -indev "$out" -report_el_torito plain 2>/dev/null | grep -E 'BIOS|UEFI'
ls -l "$out"; sha256sum "$out"
