"""mkcpio.py DIR OUT: write DIR as a newc cpio archive owned by root."""
import os, stat, sys
root, out = sys.argv[1], sys.argv[2]
ino = 0
def rec(o, name, mode, data=b""):
    global ino
    ino += 1
    n = name.encode() + b"\0"
    h = "070701" + "".join("%08x" % v for v in
        (ino, mode, 0, 0, 1, 0, len(data), 0, 0, 0, 0, len(n), 0))
    b = h.encode() + n
    o.write(b + b"\0" * (-len(b) % 4) + data + b"\0" * (-len(data) % 4))
with open(out, "wb") as o:
    for d, ds, fs in os.walk(root):
        ds.sort()
        for f in sorted(ds + fs):
            p = os.path.join(d, f); r = os.path.relpath(p, root); m = os.lstat(p).st_mode
            if stat.S_ISLNK(m): rec(o, r, m, os.readlink(p).encode())
            elif stat.S_ISDIR(m): rec(o, r, stat.S_IFDIR | 0o755)
            else: rec(o, r, m, open(p, "rb").read())
    rec(o, "TRAILER!!!", 0)
