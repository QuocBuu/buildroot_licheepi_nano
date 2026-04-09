# Lichee Pi Nano Buildroot Workspace

This repository provides a clean Buildroot workspace for the Lichee Pi Nano with a 40-pin RGB LCD.

The project is organized so that source code, build output, and generated images stay separate:

- `sources/` keeps the upstream Buildroot checkout
- `build/` stores the Buildroot output tree
- `external/licheepi_nano/` contains board-specific files
- `output/` stores logs, generated images, and release bundles
- `scripts/` contains the step-by-step build automation
- `configs/` contains project-level configuration

## Features

- Step-by-step build script with colored progress output
- Sticky terminal header showing the current build stage
- `BR2_EXTERNAL` board support for Lichee Pi Nano
- LCD panel profiles for `800x480` and `480x272`
- Automatic `sdcard.img` generation with `genimage`
- Packaging target with build timestamp and checksums

## Repository Layout

```text
build_root_licheepi_nano/
├── config.mk
├── configs/
│   └── build.env
├── external/
│   └── licheepi_nano/
├── scripts/
│   └── build.sh
├── Makefile
└── README.md
```

The following directories are generated at runtime and are intentionally not meant to be committed:

- `sources/`
- `build/`
- `output/`

`config.mk` contains the user-facing Makefile configuration, grouped by purpose.

## LCD Configuration

The default panel profile is:

```bash
LCD_PANEL="480x272"
```

Supported values:

- `480x272` for the user's GC3047 40-pin RGB TFT panel
- `800x480` for the original 40-pin RGB LCD profile

The build script generates a custom DTS before each build based on the selected panel.

## Build Requirements

On Debian or Ubuntu, install the required host tools with:

```bash
sudo apt update && sudo apt install -y bash git make rsync sed coreutils tar
```

This covers the commands used by the build flow, including `cp`, `find`, `date`, `sha256sum`, `dd`, and `sync` from `coreutils`.

## Quick Start

Adjust Makefile-side options in:

```bash
config.mk
```

Check the workspace:

```bash
make check
```

Build using the current output tree:

```bash
make build
```

Force a full rebuild:

```bash
make rebuild
```

Package the generated firmware:

```bash
make package
```

List generated images:

```bash
make list-images
```

## Main Make Targets

```bash
make check
make build
make continue
make rebuild
make clean
make distclean
make list-images
make package
make sdimg SD_DEVICE=/dev/sdX
make sdimg SD_SOURCE=path SD_IMAGE_PATH=/path/to/sdcard.img SD_DEVICE=/dev/sdX
```

## Generated Artifacts

After a successful build, the main files are copied to `output/images/`.

Typical outputs include:

- `sdcard.img`
- `zImage`
- `suniv-f1c100s-licheepi-nano-custom.dtb`
- `u-boot-sunxi-with-spl.bin`
- `rootfs.ext2`
- `boot.vfat`

## What Should Be Committed

Only commit the project files needed to reproduce the build:

- `config.mk`
- `Makefile`
- `README.md`
- `configs/`
- `scripts/`
- `external/`

Do not commit:

- cloned Buildroot sources
- build output
- generated images
- release archives
- logs

## Notes

- The project currently targets Buildroot `2024.02.x`
- The board support uses an external tree under `external/licheepi_nano`
- A local U-Boot patch is included to fix `pylibfdt` version normalization with newer `setuptools`
