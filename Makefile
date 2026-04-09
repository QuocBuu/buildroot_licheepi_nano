SHELL := /usr/bin/env bash

PROJECT_ROOT := $(CURDIR)
BUILD_SCRIPT := $(PROJECT_ROOT)/scripts/build.sh
CONFIG_FILE := $(PROJECT_ROOT)/configs/build.env
DEFAULT_IMAGE_GLOB ?= *.img
SD_DEVICE ?= /dev/sdX
SD_BS ?= 4M

ifeq ($(shell test -t 1; echo $$?),0)
COLOR_RESET := \033[0m
COLOR_BOLD := \033[1m
COLOR_BLUE := \033[1;34m
COLOR_CYAN := \033[1;36m
COLOR_GREEN := \033[1;32m
COLOR_YELLOW := \033[1;33m
COLOR_RED := \033[1;31m
else
COLOR_RESET :=
COLOR_BOLD :=
COLOR_BLUE :=
COLOR_CYAN :=
COLOR_GREEN :=
COLOR_YELLOW :=
COLOR_RED :=
endif

.PHONY: help check build continue rebuild clean distclean package list-images sdimg

help:
	@printf "$(COLOR_CYAN)$(COLOR_BOLD)Available targets:$(COLOR_RESET)\n"
	@printf "  $(COLOR_GREEN)make check$(COLOR_RESET)        - Kiem tra tool, config va tinh trang workspace\n"
	@printf "  $(COLOR_GREEN)make build$(COLOR_RESET)        - Build tiep tren thu muc build hien tai\n"
	@printf "  $(COLOR_GREEN)make continue$(COLOR_RESET)     - Alias cua make build\n"
	@printf "  $(COLOR_GREEN)make rebuild$(COLOR_RESET)      - Xoa build output va build lai toan bo\n"
	@printf "  $(COLOR_GREEN)make clean$(COLOR_RESET)        - Xoa build output, giu source\n"
	@printf "  $(COLOR_GREEN)make distclean$(COLOR_RESET)    - Xoa build output, release package va image da dong goi\n"
	@printf "  $(COLOR_GREEN)make package$(COLOR_RESET)      - Dong goi image da build kem thong tin ngay gio build\n"
	@printf "  $(COLOR_GREEN)make list-images$(COLOR_RESET)  - Liet ke image hien co trong output/images\n"
	@printf "  $(COLOR_GREEN)make sdimg$(COLOR_RESET)        - Ghi image vao the SD theo bien SD_DEVICE\n"
	@printf "\n"
	@printf "$(COLOR_CYAN)$(COLOR_BOLD)Config trong Makefile:$(COLOR_RESET)\n"
	@printf "  $(COLOR_BLUE)SD_DEVICE$(COLOR_RESET)=%s\n" "$(SD_DEVICE)"
	@printf "  $(COLOR_BLUE)DEFAULT_IMAGE_GLOB$(COLOR_RESET)=%s\n" "$(DEFAULT_IMAGE_GLOB)"

check:
	@set -euo pipefail; \
	for tool in bash git make rsync sed cp find date sha256sum tar dd sync; do \
		command -v "$$tool" >/dev/null 2>&1 || { printf "$(COLOR_RED)Missing tool:$(COLOR_RESET) %s\n" "$$tool" >&2; exit 1; }; \
	done; \
	[[ -f "$(CONFIG_FILE)" ]] || { printf "$(COLOR_RED)Missing config:$(COLOR_RESET) %s\n" "$(CONFIG_FILE)" >&2; exit 1; }; \
	source "$(CONFIG_FILE)"; \
	[[ -f "$$DEFCONFIG_FILE" ]] || { printf "$(COLOR_RED)Missing defconfig:$(COLOR_RESET) %s\n" "$$DEFCONFIG_FILE" >&2; exit 1; }; \
	[[ -d "$$BR2_EXTERNAL_DIR" ]] || { printf "$(COLOR_RED)Missing BR2_EXTERNAL dir:$(COLOR_RESET) %s\n" "$$BR2_EXTERNAL_DIR" >&2; exit 1; }; \
	mkdir -p "$$SOURCES_DIR" "$$BUILD_DIR" "$$OUTPUT_DIR" "$$LOG_DIR" "$$IMAGES_DIR" "$$OUTPUT_DIR/releases"; \
	printf "$(COLOR_GREEN)$(COLOR_BOLD)Workspace check: OK$(COLOR_RESET)\n"; \
	printf "$(COLOR_BLUE)Config file$(COLOR_RESET)     : %s\n" "$(CONFIG_FILE)"; \
	printf "$(COLOR_BLUE)Build script$(COLOR_RESET)    : %s\n" "$(BUILD_SCRIPT)"; \
	printf "$(COLOR_BLUE)BR2_EXTERNAL$(COLOR_RESET)    : %s\n" "$$BR2_EXTERNAL_DIR"; \
	printf "$(COLOR_BLUE)LCD panel$(COLOR_RESET)       : %s\n" "$$LCD_PANEL"; \
	printf "$(COLOR_BLUE)Source dir$(COLOR_RESET)      : %s\n" "$$BUILDROOT_SRC_DIR"; \
	printf "$(COLOR_BLUE)Build dir$(COLOR_RESET)       : %s\n" "$$BUILDROOT_OUT_DIR"; \
	printf "$(COLOR_BLUE)Images dir$(COLOR_RESET)      : %s\n" "$$IMAGES_DIR"; \
	printf "$(COLOR_BLUE)Release dir$(COLOR_RESET)     : %s\n" "$$OUTPUT_DIR/releases"; \
	if [[ "$(SD_DEVICE)" == "/dev/sdX" ]]; then \
		printf "$(COLOR_YELLOW)SD device$(COLOR_RESET)       : %s (placeholder, hay doi truoc khi make sdimg)\n" "$(SD_DEVICE)"; \
	else \
		printf "$(COLOR_BLUE)SD device$(COLOR_RESET)       : %s\n" "$(SD_DEVICE)"; \
	fi

build: check
	@$(BUILD_SCRIPT)

continue: build

rebuild: check
	@FORCE_CLEAN=1 $(BUILD_SCRIPT)

clean: check
	@set -euo pipefail; \
	source "$(CONFIG_FILE)"; \
	printf "$(COLOR_YELLOW)Removing build output:$(COLOR_RESET) %s\n" "$$BUILDROOT_OUT_DIR"; \
	rm -rf "$$BUILDROOT_OUT_DIR"

distclean: clean
	@set -euo pipefail; \
	source "$(CONFIG_FILE)"; \
	printf "$(COLOR_YELLOW)Removing packaged outputs$(COLOR_RESET)\n"; \
	rm -rf "$$OUTPUT_DIR/releases"; \
	find "$$IMAGES_DIR" -mindepth 1 -maxdepth 1 ! -name '.gitkeep' -exec rm -rf {} +

list-images: check
	@set -euo pipefail; \
	source "$(CONFIG_FILE)"; \
	printf "$(COLOR_CYAN)Images in %s:$(COLOR_RESET)\n" "$$IMAGES_DIR"; \
	find "$$IMAGES_DIR" -maxdepth 1 -type f | sort

package: check
	@set -euo pipefail; \
	source "$(CONFIG_FILE)"; \
	ts="$$(date +%Y%m%d-%H%M%S)"; \
	release_root="$$OUTPUT_DIR/releases"; \
	release_dir="$$release_root/licheepi-nano-$$ts"; \
	archive="$$release_root/licheepi-nano-$$ts.tar.gz"; \
	manifest="$$release_dir/BUILD-INFO.txt"; \
	sha_file="$$release_dir/SHA256SUMS"; \
	mkdir -p "$$release_dir"; \
	if ! find "$$IMAGES_DIR" -maxdepth 1 -type f | grep -q .; then \
		printf "$(COLOR_RED)No built images found in$(COLOR_RESET) %s. Hay chay 'make build' truoc.\n" "$$IMAGES_DIR" >&2; \
		exit 1; \
	fi; \
	rsync -a "$$IMAGES_DIR/" "$$release_dir/"; \
	{ \
		echo "Project      : Lichee Pi Nano Buildroot"; \
		echo "Build date   : $$(date '+%Y-%m-%d %H:%M:%S %Z')"; \
		echo "Timestamp    : $$ts"; \
		echo "LCD panel    : $$LCD_PANEL"; \
		echo "Build script : $(BUILD_SCRIPT)"; \
		echo "Config file  : $(CONFIG_FILE)"; \
		echo "Image glob   : $(DEFAULT_IMAGE_GLOB)"; \
		if [[ -d "$$BUILDROOT_SRC_DIR/.git" ]]; then \
			echo "Repo         : $$(git -C "$$BUILDROOT_SRC_DIR" remote get-url origin)"; \
			echo "Branch       : $$(git -C "$$BUILDROOT_SRC_DIR" rev-parse --abbrev-ref HEAD)"; \
			echo "Commit       : $$(git -C "$$BUILDROOT_SRC_DIR" rev-parse HEAD)"; \
		else \
			echo "Repo         : not cloned yet"; \
		fi; \
	} > "$$manifest"; \
	( cd "$$release_dir" && sha256sum * > "$$sha_file" ); \
	tar -czf "$$archive" -C "$$release_root" "$$(basename "$$release_dir")"; \
	printf "$(COLOR_GREEN)Package folder$(COLOR_RESET) : %s\n" "$$release_dir"; \
	printf "$(COLOR_GREEN)Archive$(COLOR_RESET)        : %s\n" "$$archive"; \
	printf "$(COLOR_GREEN)Build info$(COLOR_RESET)     : %s\n" "$$manifest"

sdimg: check
	@set -euo pipefail; \
	source "$(CONFIG_FILE)"; \
	if [[ "$(SD_DEVICE)" == "/dev/sdX" ]]; then \
		printf "$(COLOR_RED)SD_DEVICE van dang la placeholder.$(COLOR_RESET) Hay sua trong Makefile hoac goi: make sdimg SD_DEVICE=/dev/sdb\n" >&2; \
		exit 1; \
	fi; \
	if [[ ! -b "$(SD_DEVICE)" ]]; then \
		printf "$(COLOR_RED)SD device khong ton tai hoac khong phai block device:$(COLOR_RESET) %s\n" "$(SD_DEVICE)" >&2; \
		exit 1; \
	fi; \
	image_path="$$(find "$$IMAGES_DIR" -maxdepth 1 -type f -name "$(DEFAULT_IMAGE_GLOB)" | sort | tail -n 1)"; \
	if [[ -z "$$image_path" ]]; then \
		printf "$(COLOR_RED)Khong tim thay image phu hop voi pattern$(COLOR_RESET) %s trong %s\n" "$(DEFAULT_IMAGE_GLOB)" "$$IMAGES_DIR" >&2; \
		exit 1; \
	fi; \
	printf "$(COLOR_CYAN)Writing image$(COLOR_RESET)  : %s\n" "$$image_path"; \
	printf "$(COLOR_CYAN)Target SD card$(COLOR_RESET) : %s\n" "$(SD_DEVICE)"; \
	printf "$(COLOR_CYAN)Block size$(COLOR_RESET)     : %s\n" "$(SD_BS)"; \
	dd if="$$image_path" of="$(SD_DEVICE)" bs="$(SD_BS)" status=progress conv=fsync; \
	sync; \
	printf "$(COLOR_GREEN)Write complete.$(COLOR_RESET)\n"
