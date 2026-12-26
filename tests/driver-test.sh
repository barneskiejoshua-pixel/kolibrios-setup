#!/bin/bash
# Boot KolibriOS in QEMU on an Intel 82574L (e1000e) with the I219 code path switched on,
# once with interrupts and once without, plus the old code path on an 82540EM.
# Pass = QEMU's DHCP server acknowledged a lease. QEMU has no I219, so this cannot prove the real chip.
set -euo pipefail
exec </dev/null
here=$(dirname "$(realpath "$0")"); root=$here/..; o=$root/out/driver-test; rm -rf "$o"; mkdir -p "$o"
raw=$(ls "$root"/cache/kolibrios-*.raw)
for t in irq:0 noirq:1; do n=${t%:*}
    "$root/build-drivers.sh" "$o/$n" 0x10D38086 "${t#*:}"
    mcopy -n -i "$raw@@1M" ::/KOLIBRI.IMG "$o/$n.img"
    mcopy -D o -o -i "$o/$n.img" "$o/$n/netcfg" ::/NETWORK/NETCFG
    mcopy -D o -o -i "$o/$n.img" "$o/$n/i8254x.sys" ::/DRIVERS/I8254X.SYS
done
python3 - "$o" <<'PY'
import subprocess, sys, time
o = sys.argv[1]; runs = []
for name, img, nic in (("irq", "irq", "e1000e"), ("noirq", "noirq", "e1000e"), ("old-chip", "irq", "e1000")):
    runs.append((name, subprocess.Popen(["qemu-system-x86_64", "-machine", "pc", "-m", "512", "-display", "none", "-snapshot",
        "-drive", f"file={o}/{img}.img,format=raw,if=floppy", "-boot", "a", "-netdev", "user,id=u", "-device", nic + ",netdev=u",
        "-object", f"filter-dump,id=f,netdev=u,file={o}/{name}.pcap"])))
def acks(p):
    d = open(p, "rb").read() if __import__("os").path.exists(p) else b""
    return d.count(b"\x63\x82\x53\x63\x35\x01\x05")
end = time.time() + 110
while time.time() < end and not all(acks(f"{o}/{n}.pcap") for n, _ in runs): time.sleep(2)
time.sleep(1); bad = 0
for n, p in runs:
    p.terminate(); p.wait(); got = acks(f"{o}/{n}.pcap"); bad += not got
    print(f"{'PASS' if got else 'FAIL'} {n}: DHCP ACK expected >=1, got {got}")
sys.exit(bad > 0)
PY
