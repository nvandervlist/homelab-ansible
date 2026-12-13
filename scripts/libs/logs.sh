#!/usr/bin/env bash

set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

log_error() {
  for arg in "$@"; do
    [[ -n $arg ]] && echo -e "${RED}${arg}${NC}" >&2
  done
}

log_success() {
  for arg in "$@"; do
    [[ -n $arg ]] && echo -e "${GREEN}${arg}${NC}"
  done
}

log_info() {
  for arg in "$@"; do
    [[ -n $arg ]] && echo -e "${YELLOW}${arg}${NC}"
  done
}

log_selection() {
  for arg in "$@"; do
    [[ -n $arg ]] && echo -e "${GREEN}${arg}${NC}" >&2
  done
}
