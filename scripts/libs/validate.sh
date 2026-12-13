#!/usr/bin/env bash

set -euo pipefail

validate_ip() {
  ip_address="$1"

  if ! [[ $ip_address =~ ^[0-9]+(\.[0-9]+){3}$ ]]; then
    log_error "Invalid IP address format"
    return 1
  fi

  IFS='.' read -r -a octets <<< "$ip_address"

  if [[ ${#octets[@]} -ne 4 ]]; then
    log_error "Invalid IP address format"
    return 1
  fi

  for octet in "${octets[@]}"; do
    if ! [[ $octet =~ ^[0-9]+$ ]]; then
      log_error "Invalid IP address format"
      return 1
    fi
    if ((octet < 0 || octet > 255)); then
      log_error "Invalid IP address range"
      return 1
    fi
  done
  log_success "Valid IP address: $ip_address"
}

ping_ip() {
  ip_address="$1"

  log_info "Checking if device is online..."
  if ping -c 2 -W 2 "$ip_address" &> /dev/null; then
    log_success "Device is online!"
    return 0
  else
    log_error "Device is not responding to ping"
    return 1
  fi
}

validate_and_ping() {
  ip_address="$1"

  if [[ -z "$ip_address" ]]; then
    log_error "IP address cannot be empty"
    return 1
  fi

  if ! validate_ip "$ip_address"; then
    return 1
  fi

  if ! ping_ip "$ip_address"; then
    return 1
  fi

  return 0
}
