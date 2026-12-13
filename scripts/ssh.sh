#!/usr/bin/env bash

set -euo pipefail

scripts_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# shellcheck source=libs/connect.sh
source "${scripts_dir}/libs/connect.sh"
# shellcheck source=libs/validate.sh
source "${scripts_dir}/libs/validate.sh"
# shellcheck source=libs/logs.sh
source "${scripts_dir}/libs/logs.sh"

validate_and_ping "$1"

ssh_to_device "$1"
