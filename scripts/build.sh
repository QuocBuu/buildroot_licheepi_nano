#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
CONFIG_FILE="${PROJECT_ROOT}/configs/build.env"

if [[ ! -f "${CONFIG_FILE}" ]]; then
    echo "Missing config file: ${CONFIG_FILE}" >&2
    exit 1
fi

# shellcheck source=/dev/null
source "${CONFIG_FILE}"

TOTAL_STEPS=9
CURRENT_STEP=0
BUILD_LOG=""
CURRENT_STEP_NAME=""
STEP_START_TS="$(date +%s)"
HEADER_ACTIVE=0
HEADER_LINES=5
TERMINAL_LINES=0
HEADER_TIMER_PID=""

if [[ -t 1 ]]; then
    C_RESET=$'\033[0m'
    C_BOLD=$'\033[1m'
    C_BLUE=$'\033[1;34m'
    C_CYAN=$'\033[1;36m'
    C_GREEN=$'\033[1;32m'
    C_YELLOW=$'\033[1;33m'
    C_RED=$'\033[1;31m'
else
    C_RESET=""
    C_BOLD=""
    C_BLUE=""
    C_CYAN=""
    C_GREEN=""
    C_YELLOW=""
    C_RED=""
fi

cleanup_terminal() {
    if [[ -n "${HEADER_TIMER_PID}" ]]; then
        kill "${HEADER_TIMER_PID}" 2>/dev/null || true
        wait "${HEADER_TIMER_PID}" 2>/dev/null || true
    fi
    if [[ "${HEADER_ACTIVE}" == "1" ]]; then
        printf '\033[r%s' "${C_RESET}"
        tput cnorm 2>/dev/null || true
    fi
}

enable_sticky_header() {
    [[ -t 1 ]] || return 0
    command -v tput >/dev/null 2>&1 || return 0

    TERMINAL_LINES="$(tput lines 2>/dev/null || echo 0)"
    if [[ "${TERMINAL_LINES}" =~ ^[0-9]+$ ]] && (( TERMINAL_LINES > HEADER_LINES + 2 )); then
        HEADER_ACTIVE=1
        printf '\033[2J\033[H'
        printf '\033[%d;%dr' "$((HEADER_LINES + 1))" "${TERMINAL_LINES}"
        tput civis 2>/dev/null || true
        printf '\033[%d;1H' "$((HEADER_LINES + 1))"
    fi
}

render_header() {
    [[ "${HEADER_ACTIVE}" == "1" ]] || return 0
    (( CURRENT_STEP > 0 )) || return 0

    local now elapsed_total elapsed_minutes elapsed_seconds
    now="$(date +%s)"
    elapsed_total=$((now - STEP_START_TS))
    elapsed_minutes=$((elapsed_total / 60))
    elapsed_seconds=$((elapsed_total % 60))

    printf '\033[s'
    printf '\033[1;1H\033[2K%sLichee Pi Nano Buildroot%s\n' "${C_CYAN}${C_BOLD}" "${C_RESET}"
    printf '\033[2;1H\033[2K%sStep:%s %s[%d/%d]%s %s%s%s\n' \
        "${C_BLUE}" "${C_RESET}" \
        "${C_BLUE}${C_BOLD}" "${CURRENT_STEP}" "${TOTAL_STEPS}" "${C_RESET}" \
        "${C_CYAN}" "${CURRENT_STEP_NAME}" "${C_RESET}"
    printf '\033[3;1H\033[2K%sPanel:%s %s    %sRuntime:%s %02d:%02d\n' \
        "${C_BLUE}" "${C_RESET}" "${LCD_PANEL}" \
        "${C_BLUE}" "${C_RESET}" "${elapsed_minutes}" "${elapsed_seconds}"
    printf '\033[4;1H\033[2K%sOutput:%s %s\n' \
        "${C_BLUE}" "${C_RESET}" "${BUILDROOT_OUT_DIR}"
    printf '\033[5;1H\033[2K%s%s%s\n' "${C_BLUE}" "------------------------------------------------------------------------" "${C_RESET}"
    printf '\033[u'
}

start_header_timer() {
    [[ "${HEADER_ACTIVE}" == "1" ]] || return 0

    if [[ -n "${HEADER_TIMER_PID}" ]]; then
        kill "${HEADER_TIMER_PID}" 2>/dev/null || true
        wait "${HEADER_TIMER_PID}" 2>/dev/null || true
    fi

    (
        while true; do
            sleep 1
            render_header
        done
    ) &
    HEADER_TIMER_PID="$!"
}

generate_custom_dts() {
    case "${LCD_PANEL}" in
        800x480)
            cp "${CUSTOM_DTS_TEMPLATE_DIR}/suniv-f1c100s-licheepi-nano-800x480.dts" "${CUSTOM_DTS_FILE}"
            ;;
        480x272)
            cp "${CUSTOM_DTS_TEMPLATE_DIR}/suniv-f1c100s-licheepi-nano-480x272.dts" "${CUSTOM_DTS_FILE}"
            ;;
        *)
            fail "unsupported LCD_PANEL=${LCD_PANEL} (supported: 800x480, 480x272)"
            ;;
    esac
}

step() {
    CURRENT_STEP=$((CURRENT_STEP + 1))
    CURRENT_STEP_NAME="$1"
    STEP_START_TS="$(date +%s)"
    render_header
    start_header_timer
    printf '\n%s[%d/%d]%s %s%s%s\n' \
        "${C_BLUE}${C_BOLD}" "${CURRENT_STEP}" "${TOTAL_STEPS}" "${C_RESET}" \
        "${C_CYAN}" "$1" "${C_RESET}"
}

info() {
    printf '    %s-%s %s\n' "${C_GREEN}" "${C_RESET}" "$1"
}

warn() {
    printf '    %s!%s %s\n' "${C_YELLOW}" "${C_RESET}" "$1"
}

fail() {
    printf '\n%sBuild failed:%s %s\n' "${C_RED}${C_BOLD}" "${C_RESET}" "$1" >&2
    if [[ -n "${BUILD_LOG}" ]]; then
        printf '%sSee log:%s %s\n' "${C_YELLOW}" "${C_RESET}" "${BUILD_LOG}" >&2
    fi
    exit 1
}

trap 'fail "unexpected error at line ${LINENO}"' ERR
trap cleanup_terminal EXIT

enable_sticky_header

step "Load workspace and validate tools"
for tool in git make rsync sed cp find nproc tee date; do
    command -v "${tool}" >/dev/null 2>&1 || fail "required tool not found: ${tool}"
done
[[ -f "${DEFCONFIG_FILE}" ]] || fail "defconfig not found: ${DEFCONFIG_FILE}"
[[ -d "${BR2_EXTERNAL_DIR}" ]] || fail "missing BR2_EXTERNAL directory: ${BR2_EXTERNAL_DIR}"
info "Config file: ${CONFIG_FILE}"
info "Defconfig file: ${DEFCONFIG_FILE}"
info "BR2_EXTERNAL: ${BR2_EXTERNAL_DIR}"
info "LCD panel: ${LCD_PANEL}"

step "Create separated source/build/output directories"
mkdir -p "${SOURCES_DIR}" "${BUILD_DIR}" "${OUTPUT_DIR}" "${LOG_DIR}" "${IMAGES_DIR}"
info "Sources dir: ${SOURCES_DIR}"
info "Build dir: ${BUILD_DIR}"
info "Output dir: ${OUTPUT_DIR}"

step "Fetch or update Buildroot sources"
if [[ ! -d "${BUILDROOT_SRC_DIR}/.git" ]]; then
    info "Cloning Buildroot branch ${BUILDROOT_BRANCH}"
    git clone --branch "${BUILDROOT_BRANCH}" --depth "${GIT_DEPTH}" "${BUILDROOT_REPO}" "${BUILDROOT_SRC_DIR}"
else
    info "Updating existing Buildroot checkout"
    git -C "${BUILDROOT_SRC_DIR}" fetch --depth "${GIT_DEPTH}" origin "${BUILDROOT_BRANCH}"
    git -C "${BUILDROOT_SRC_DIR}" checkout "${BUILDROOT_BRANCH}"
    git -C "${BUILDROOT_SRC_DIR}" pull --ff-only origin "${BUILDROOT_BRANCH}"
fi
info "Buildroot source ready at ${BUILDROOT_SRC_DIR}"

step "Prepare clean build directory"
if [[ "${FORCE_CLEAN}" == "1" && -d "${BUILDROOT_OUT_DIR}" ]]; then
    warn "FORCE_CLEAN=1, removing previous build output"
    rm -rf "${BUILDROOT_OUT_DIR}"
fi
mkdir -p "${BUILDROOT_OUT_DIR}"
info "Build output directory: ${BUILDROOT_OUT_DIR}"

step "Prepare external board files"
generate_custom_dts
info "Generated custom DTS: ${CUSTOM_DTS_FILE}"
info "Panel profile: ${LCD_PANEL}"

step "Generate .config from defconfig"
make -C "${BUILDROOT_SRC_DIR}" O="${BUILDROOT_OUT_DIR}" BR2_EXTERNAL="${BR2_EXTERNAL_DIR}" "${DEFCONFIG_NAME}"
info "Buildroot configuration generated"

step "Build firmware and root filesystem"
BUILD_LOG="${LOG_DIR}/build-$(date +%Y%m%d-%H%M%S).log"
info "Log file: ${BUILD_LOG}"
make -C "${BUILDROOT_SRC_DIR}" O="${BUILDROOT_OUT_DIR}" -j"${MAKE_JOBS}" 2>&1 | tee "${BUILD_LOG}"

step "Collect generated images"
if [[ -d "${BUILDROOT_OUT_DIR}/images" ]]; then
    rsync -a --delete "${BUILDROOT_OUT_DIR}/images/" "${IMAGES_DIR}/"
    info "Copied images to ${IMAGES_DIR}"
else
    fail "Build completed but no images directory found at ${BUILDROOT_OUT_DIR}/images"
fi

step "Print summary"
printf '\n%sBuild completed successfully.%s\n' "${C_GREEN}${C_BOLD}" "${C_RESET}"
printf '%sSource tree :%s %s\n' "${C_BLUE}" "${C_RESET}" "${BUILDROOT_SRC_DIR}"
printf '%sBuild output:%s %s\n' "${C_BLUE}" "${C_RESET}" "${BUILDROOT_OUT_DIR}"
printf '%sImages      :%s %s\n' "${C_BLUE}" "${C_RESET}" "${IMAGES_DIR}"
printf '%sLog         :%s %s\n' "${C_BLUE}" "${C_RESET}" "${BUILD_LOG}"
printf '%sLCD panel   :%s %s\n' "${C_BLUE}" "${C_RESET}" "${LCD_PANEL}"
