#!/usr/bin/env bash

set -euo pipefail

ssh_to_device() {
  if [[ $# -eq 0 ]]; then
    echo "Provide the SSH-host to connect to!" >&2
    exit 1
  fi
  ssh -F .ssh/config "niels@$1"
}
