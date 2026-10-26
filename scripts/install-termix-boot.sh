#!/usr/bin/env bash
set -euo pipefail

readonly SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
readonly PROJECT_DIR="$(cd -- "${SCRIPT_DIR}/.." && pwd -P)"
readonly COMPOSE_FILE="${PROJECT_DIR}/compose.yml"
readonly UNIT_DIR="${XDG_CONFIG_HOME:-${HOME}/.config}/systemd/user"
readonly UNIT_FILE="${UNIT_DIR}/termix.service"

COMPOSE_PREFIX=()

fail() {
  printf 'error: %s\n' "$1" >&2
  exit 1
}

require_command() {
  command -v "$1" >/dev/null 2>&1 || fail "required command not found: $1"
}

validate_project_path() {
  [[ "$PROJECT_DIR" =~ ^[A-Za-z0-9_./-]+$ ]] || \
    fail "project path contains unsupported characters: $PROJECT_DIR"
}

select_compose_command() {
  if command -v podman-compose >/dev/null 2>&1; then
    COMPOSE_PREFIX=("$(command -v podman-compose)")
    return
  fi

  if command -v podman >/dev/null 2>&1 && podman compose version >/dev/null 2>&1; then
    COMPOSE_PREFIX=("$(command -v podman)" compose)
    return
  fi

  fail 'podman-compose or podman compose is required'
}

run_compose() {
  "${COMPOSE_PREFIX[@]}" -f "$COMPOSE_FILE" "$@"
}

write_unit() {
  mkdir -p "$UNIT_DIR"
  cat > "$UNIT_FILE" <<UNIT
[Unit]
Description=Termix server via Podman Compose

[Service]
Type=oneshot
RemainAfterExit=yes
WorkingDirectory=${PROJECT_DIR}
Environment=PATH=${HOME}/.local/bin:/usr/local/bin:/usr/bin:/bin
ExecStart=${COMPOSE_PREFIX[*]} -f ${COMPOSE_FILE} up -d
ExecStop=${COMPOSE_PREFIX[*]} -f ${COMPOSE_FILE} down
TimeoutStartSec=0

[Install]
WantedBy=default.target
UNIT
}

install_service() {
  loginctl enable-linger "$USER"
  systemctl --user daemon-reload
  systemctl --user enable --now termix.service
}

main() {
  [[ "${EUID}" -ne 0 ]] || fail 'run this script as the target user, not root'
  validate_project_path
  [[ -f "$COMPOSE_FILE" ]] || fail "compose file not found: $COMPOSE_FILE"

  require_command loginctl
  require_command systemctl
  require_command podman
  select_compose_command
  run_compose config >/dev/null
  write_unit
  install_service

  printf 'Termix boot service enabled: %s\n' "$UNIT_FILE"
  printf 'service=termix.service enabled=%s active=%s\n' \
    "$(systemctl --user is-enabled termix.service)" \
    "$(systemctl --user is-active termix.service)"
  podman ps --filter name=termix \
    --format 'container={{.Names}} status={{.Status}} ports={{.Ports}}'
}

main "$@"
