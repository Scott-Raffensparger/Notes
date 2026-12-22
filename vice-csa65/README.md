# CS/A65 support for VICE 3.10

This directory holds a patch that adds André Fachat's CS/A65 to VICE 3.10, so GeckOS/A65 can boot on a current emulator. Stock VICE has no CS/A65 model.

The patch adds an `xpet` model named `csa65`. Until the first write to the 74LS610 registers at `$EFF0-$EFFF`, the machine behaves like a PET 8032: BASIC 4, 80 columns, and 2K I/O, so the GeckOS BASIC loader can run. After the mapper is enabled, the CPU sees sixteen 4K windows into the CS/A bus, `$E800-$EFFF` stays I/O, and the CRTC reads the 64K video RAM.

GeckOS CS/A65 is built for the PET graphics keyboard (`PET_KEYB_GRAPHICS` in `arch/csa65/csa_devices.a65`). The `csa65` model therefore uses that keyboard. This VICE PET runs at 1 MHz, and GeckOS selects a 40-column console at that speed.

## Apply and build

VICE 3.10 source: [vice-3.10.tar.gz](https://sourceforge.net/projects/vice-emu/files/releases/vice-3.10.tar.gz).

```sh
tar -xzf vice-3.10.tar.gz
cd vice-3.10
patch -p1 < /path/to/vice-3.10-csa65.patch
./configure --enable-gtk3ui
make -j"$(getconf _NPROCESSORS_ONLN)"
```

The GTK3 `xpet` binary is `src/xpet`. VICE also needs its `data` directory on the system file path. A normal `make install` does that. If install cannot write to the prefix, copy `data/` to `~/.local/share/vice`.

Linux packages used for the boot test: a C compiler, `g++`, GTK 3, SDL2, GLEW, `libevdev`, `xa65`, bison, and flex.

## Boot GeckOS

Use the CS/A65 boot disk from GeckOS V2, `arch/csa65/boot/geckoscsa.d80`. Drive 8 must be an 8050 so the `.d80` image mounts.

```sh
src/xpet -model csa65 -drive8type 8050 \
  -8 /path/to/geckoscsa.d80 \
  -autostart "/path/to/geckoscsa.d80:loader"
```

The loader prints `Press key to Start GeckOS`. Press a key. Boot pauses briefly while `lmon` and `lsh` load from the 8050, then the shell prompt is `#`. `ls` lists the disk.

## What was checked

On Linux, the patched GTK3 `xpet` booted `geckoscsa.d80` to the GeckOS shell. Typing `ls` ran the directory command and printed the listing, ending with `392448 BYTES FREE.` The shell echoes letters in uppercase.

## Limits

- Snapshot save and restore do not include the CS/A mapper, video RAM, or expansion RAM.
- The CS/A serial port was not part of this boot test.
- This patch is against VICE 3.10. It is not a full VICE tree.
