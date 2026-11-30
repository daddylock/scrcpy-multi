#!/usr/bin/env bash
#
# scrcpy-multi — wireless android mirror driver
# https://github.com/daddylock/scrcpy-multi
#
set -euo pipefail

readonly SELF="$(basename "$0")"
readonly VERSION="3.1.0"
readonly INSTALL_DIR="$HOME/.local/bin"
readonly INSTALL_NAME="scrcpy-multi"
readonly LOG_DIR="${TMPDIR:-/tmp}"

readonly EXIT_OK=0
readonly EXIT_ERR_NO_DEVICE=1
readonly EXIT_ERR_DEP=2
readonly EXIT_ERR_CONN=3

REAL_PATH="$(readlink -f "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(cd "$(dirname "$REAL_PATH")" && pwd)"

# shellcheck source=lib/00-ui.sh
source "$SCRIPT_DIR/lib/00-ui.sh"
# shellcheck source=lib/01-deps.sh
source "$SCRIPT_DIR/lib/01-deps.sh"
# shellcheck source=lib/02-devices.sh
source "$SCRIPT_DIR/lib/02-devices.sh"
# shellcheck source=lib/03-flags.sh
source "$SCRIPT_DIR/lib/03-flags.sh"
# shellcheck source=lib/04-actions.sh
source "$SCRIPT_DIR/lib/04-actions.sh"
# shellcheck source=lib/05-main.sh
source "$SCRIPT_DIR/lib/05-main.sh"
# shellcheck source=lib/06-config.sh
source "$SCRIPT_DIR/lib/06-config.sh"

main "$@"
