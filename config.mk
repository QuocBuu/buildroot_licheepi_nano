# Lichee Pi Nano Buildroot Workspace
# Centralized Makefile configuration

# -----------------------------------------------------------------------------
# Project files
# -----------------------------------------------------------------------------
PROJECT_ROOT ?= $(CURDIR)
BUILD_SCRIPT ?= $(PROJECT_ROOT)/scripts/build.sh
CONFIG_FILE ?= $(PROJECT_ROOT)/configs/build.env

# -----------------------------------------------------------------------------
# Image selection
# -----------------------------------------------------------------------------
DEFAULT_IMAGE_GLOB ?= *.img
# SD_SOURCE ?= latest
SD_SOURCE ?= path
SD_IMAGE_PATH ?= output/releases/licheepi-nano-20260409-011310

# -----------------------------------------------------------------------------
# SD card write settings
# -----------------------------------------------------------------------------
SD_DEVICE ?= /dev/sdX
SD_BS ?= 4M
