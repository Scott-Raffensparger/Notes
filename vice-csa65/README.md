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

The CS/A65 model starts at 300% speed, so the machine runs faster than the 1 MHz PET clock. `+warp` keeps real-time speed. `-warp` runs as fast as the host allows. Unlimited warp makes keys repeat, so use it for disk waits and turn warp off before typing. On Linux the warp shortcut is Alt+W. On a Mac, use the warp control in the VICE window, because Alt+W can type a character instead. The speed can also be changed from the VICE status bar.

The GTK3 build opens a second window, `CS/A65 mapper and GeckOS tasks`. It shows the live 74LS610 map, the GeckOS task table, and each thread state. GeckOS V2 has no separate ready queue or wait queue. The scheduler scans the thread table, and the window marks ready and waiting threads from that state. The task view matches the kernel on `geckoscsa.d80`.

## What was checked

On Linux, the patched GTK3 `xpet` booted `geckoscsa.d80` to the GeckOS shell at 300% speed. Typing `ls` ran the directory command and printed the listing, ending with `392448 BYTES FREE.` `ps` listed `INIT`, `FSDEV`, `FSIEC`, `C:LMON`, and `C:LSH`. The mapper window showed the mapper on, those tasks, and the matching thread states. The shell echoes letters in uppercase.

## Limits

- Snapshot save and restore do not include the CS/A mapper, video RAM, or expansion RAM.
- The CS/A serial port was not part of this boot test.
- The task window reads the GeckOS V2 CS/A65 kernel tables. A rebuilt kernel with a different memory layout will not match those addresses.
- This patch is against VICE 3.10. It is not a full VICE tree.
- The machine still has the CS/A memory map, including 512K of expansion RAM. It does not add a full 1 MB of RAM or demand-paged virtual memory.
