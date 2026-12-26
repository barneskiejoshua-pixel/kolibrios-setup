# kolibrios-setup

A bootable ISO that lets you try [KolibriOS](https://kolibrios.org) and then install it to a PC's internal disk
through a five-step wizard. It also carries a changed Intel network driver for the I219-LM Ethernet chip
(PCI `8086:15E3`).

This is an unofficial build, not made or endorsed by the KolibriOS team. It wraps their official image
0.7.7.0-9286-g3bab28f5 (English); it is not a fork of the whole system.

## Why it exists

It was built for one PC, an HP EliteDesk 800 G3 SFF, where stock KolibriOS had three problems:

| problem on that PC | what this does | state |
|---|---|---|
| black screen when started in UEFI mode | a Legacy install switches the UEFI loader off, so the PC can't pick it | Legacy start works on the PC |
| USB mouse and keyboard dead | version 1 leaves out `XHCI.SYS`, so the PC's firmware keeps running USB | works on the PC |
| Ethernet finds no network | changed `I8254X.SYS`, see below | **not confirmed on the PC yet**, QEMU only |

## Warning

Installing erases the **whole disk** you pick. Setup asks you to type `ERASE` first and writes nothing before that.
Unplug every disk you want to keep.

## Build

Linux or WSL, Debian/Ubuntu package names. There is no ready-made ISO here; the build takes a few commands.

```sh
sudo apt install curl python3 squashfs-tools xorriso mtools grub-common grub-pc-bin grub-efi-amd64-bin
./fetch.sh      # downloads the inputs into cache/, each checked against a pinned SHA-256
./build.sh      # writes out/kolibrios-setup.iso
```

`fetch.sh` gets the KolibriOS image, a Tiny Core Linux 17 kernel and tools (they run the wizard), and fasm.

## Use

1. Write the ISO to a USB stick. In Rufus, pick "DD Image" mode. This erases the stick.
2. Turn on Legacy (CSM) support in the PC's firmware settings and turn Secure Boot off.
3. Start the stick from its Legacy entry (F9 on HP).
4. Try KolibriOS from the menu. It runs from memory and installs nothing.
   - **Try 1**: the firmware runs USB. No USB sticks, phones or USB adapters.
   - **Try 2**: KolibriOS runs USB with its own driver.
   - **Try 3**: the original files.
5. Start the stick again, pick "Install KolibriOS", and choose the version that worked.

The Try entries need Legacy mode. The wizard itself starts in UEFI mode too.

## What Setup does

- Checks its own copy of KolibriOS before it touches a disk.
- Lists each internal disk with size, model and serial number, and says why a disk isn't offered. USB disks,
  removable disks and disks that can't be read are left out.
- Copies the image, reads it back and compares it.
- Turns the rest of the disk into one FAT32 partition named DATA and saves its log there as `SETUP.LOG`.

## The Ethernet driver

`kolibrios/drivers/ethernet/i8254x.asm` is the KolibriOS driver with these changes, used only for `8086:15E3`:

- sets bit 13 of `FEXTNVM11` around the reset, the i219 reset-hang workaround that iPXE and Linux `e1000e` use
- keeps the chip's own packet buffer split instead of setting the receive side to 4 KB
- sets `DRV_LOAD`, so the management firmware knows the OS owns the port, plus the `TXDCTL`, `TARC0` and `CTRL_EXT`
  bits Linux sets
- checks for received packets every 20 ms as well as on interrupts
- logs its state to the debug board (`DBGBOARD`) after 10 and 40 seconds

`git log -p kolibrios/` shows the exact difference from upstream: the first commit holds the unmodified files.

## Not included

I found no KolibriOS driver for ordinary Wi-Fi cards or Bluetooth, so neither works. NVMe disks have no KolibriOS
driver either.

## Tests

They need `qemu-system-x86` (and `ovmf` for the UEFI one).

```sh
tests/driver-test.sh           # DHCP lease with interrupts on, with them off, and on an older chip
tests/install-test.py bios     # full install next to a second disk that must stay unchanged
tests/install-test.py uefi
```

QEMU has no I219, so the driver test runs the new code on its 82574L. A pass there says the code works, not that the
real chip does.

## License

GPL-2.0, see [LICENSE](LICENSE). Files under `kolibrios/` are by the KolibriOS team and keep their own headers.
