#!/bin/bash
# fetch.sh: download the pinned build inputs into cache/ and check each SHA-256.
set -euo pipefail
cd "$(dirname "$(realpath "$0")")"; mkdir -p cache; cd cache
TC=http://tinycorelinux.net/17.x/x86_64
V=0.7.7.0-9286-g3bab28f5
while read -r sum url; do
    f=${url##*/}
    echo "$sum  $f" | sha256sum -c --status >/dev/null 2>&1 && { echo "have $f"; continue; }
    curl -fL --connect-timeout 20 --max-time 1800 --retry 4 --no-progress-meter -o "$f.part" "$url"
    echo "$sum  $f.part" | sha256sum -c --status || { echo "SHA-256 of $f is wrong. Expected $sum"; sha256sum "$f.part"; exit 1; }
    mv "$f.part" "$f"; echo "ok   $f"
done <<LIST
093e6d18e859fbfa4922c1831b76ba05a38b2cb21b91ef1e418d4d61ccca4693 $TC/archive/17.0/TinyCorePure64-17.0.iso
147c9533d51c5442d3c10a32e6347d84106fa23ea8fdde3ce9e94a6accd8a5d2 $TC/tcz/gdisk.tcz
dd1aacf6558098dc68bfa59f1588a22406547e67e8cb866364d49fa8c7bccdcf $TC/tcz/popt.tcz
3877cb66fc959991f857dbb888fdfc0971d8871cbfb8c2db60e5160742a4362f $TC/tcz/util-linux.tcz
eaa65306bced2758d90084a644291a2cbec3861d55a0c719b35e06fc8e71ffac $TC/tcz/dosfstools.tcz
47fc3ece66b626334a3cef675184190f5455fcb350676873d71f38942d55e704 $TC/tcz/dialog.tcz
e7b93de3c68a3ce9d730108a8ea1488dfd2b11c35a91e73412b99124be9a811a $TC/tcz/ncursesw.tcz
a34dec7d0bc2dc79faabb68bd8bc2f62b6cfb31d69c01449367ce4cd8098934e https://flatassembler.net/fasm-1.73.35.tgz
709d55a4a0db7313989c4f71921da5bf37cd49d27e9e22d80b78f90a1afe3ae1 https://builds.kolibrios.org/ci/$V/en_US/kolibrios-$V-en_US.raw
LIST
tar xzf fasm-1.73.35.tgz
# Kernel and root file system come from the release ISO: the loose copies on the mirror get updated.
rm -f vmlinuz64 corepure64.gz
xorriso -osirrox on -indev TinyCorePure64-17.0.iso -extract /boot/vmlinuz64 vmlinuz64 \
    -extract /boot/corepure64.gz corepure64.gz >/dev/null 2>&1
sha256sum -c <<LIST
38a5d29762066b8a4f866e41c173c8eb740bbce7f1735e4641b4417f3a21a4bb  vmlinuz64
28bb54114b75060a6f0e00b814a371e41995be0ba645aa20050a62ddcb3593e7  corepure64.gz
LIST
