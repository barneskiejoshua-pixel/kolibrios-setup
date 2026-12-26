#!/usr/bin/env python3
"""install-test.py bios|uefi: run Setup from the ISO in QEMU onto a blank disk, next to a disk that must not change.

Then start the installed disk alone and save out/install-MODE/desktop.png to look at. Keys are timed for
QEMU without KVM; on a slow machine raise SLOW (environment variable, default 1)."""
import hashlib, os, socket, subprocess, sys, time
mode = sys.argv[1]; slow = float(os.environ.get("SLOW", 1))
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
o = f"{root}/out/install-{mode}"; os.makedirs(o, exist_ok=True)
new, other = o + "/new.img", o + "/other.img"
for p, tag in ((new, b""), (other, b"do not touch")):
    with open(p, "wb") as f: f.write(tag); f.truncate(2 << 30)
def sha(p): return hashlib.sha256(open(p, "rb").read()).hexdigest()
def qemu(args, steps):
    mon = o + "/mon"
    if os.path.exists(mon): os.remove(mon)
    # KolibriOS hangs in Legacy mode on QEMU's q35 machine, the official image too.
    q = ["qemu-system-x86_64", "-machine", "q35" if mode == "uefi" else "pc", "-m", "2048", "-display", "none",
         "-nic", "none", "-monitor", f"unix:{mon},server,nowait"]
    if mode == "uefi":
        subprocess.check_call(["cp", "/usr/share/OVMF/OVMF_VARS_4M.fd", o + "/vars"])
        q += ["-drive", "if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd", "-drive", f"if=pflash,format=raw,file={o}/vars"]
    p = subprocess.Popen(q + args)
    while not os.path.exists(mon): time.sleep(.1)
    time.sleep(.5); s = socket.socket(socket.AF_UNIX); s.connect(mon)
    def cmd(c): s.sendall((c + "\n").encode()); time.sleep(.2); s.recv(65536)
    for st in steps:
        if isinstance(st, (int, float)): time.sleep(st * slow)
        else: cmd(st)
    s.sendall(b"quit\n"); p.wait(20)
def disk(p, n): return ["-drive", f"file={p},format=raw,if=none,id=d{n}", "-device", f"ide-hd,drive=d{n},serial=DISK{n},bootindex={n + 1}" + (f",bus=ide.{n}" if mode == "uefi" else "")]
ent = "sendkey ret"; down = "sendkey down"
before = sha(other)
qemu(["-device", "qemu-xhci", "-drive", f"file={root}/out/kolibrios-setup.iso,format=raw,if=none,id=u,snapshot=on",
      "-device", "usb-storage,drive=u,bootindex=0,removable=on"] + disk(new, 0) + disk(other, 1),
     [30] + [down] * (2 if mode == "uefi" else 3) + [ent, 55, ent, 20, ent, 6, ent, 5, ent, 5] +
     ["sendkey shift-" + c for c in "erase"] + [ent, 90, f"screendump {o}/setup.png -f png"])
log = subprocess.run(["mtype", "-i", f"{new}@@{260096 * 512}", "::/SETUP.LOG"], capture_output=True, text=True, stdin=subprocess.DEVNULL).stdout
bad = 0
for what, want, got in (("Setup finished", True, "install complete" in log), ("second disk SHA-256", before, sha(other))):
    ok = want == got; bad += not ok; print("PASS" if ok else "FAIL", f"{what}: expected {want}, got {got}")
if not bad:
    qemu(disk(new, 0), [75, f"screendump {o}/desktop.png -f png"]); print("look at", o + "/desktop.png")
sys.exit(bad > 0)
