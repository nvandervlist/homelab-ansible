#!/usr/bin/env bash

set -euo pipefail

scripts_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
project_root="$(cd "${scripts_dir}/.." && pwd)"

cd "${project_root}" || exit 1

# shellcheck source=libs/logs.sh
source "${scripts_dir}/libs/logs.sh"
# shellcheck source=libs/menu.sh
source "${scripts_dir}/libs/menu.sh"
# shellcheck source=libs/connect.sh
source "${scripts_dir}/libs/connect.sh"
# shellcheck source=libs/validate.sh
source "${scripts_dir}/libs/validate.sh"

connect_to_device() {
  while true; do
    log_success " ""Available options:"
    printf "%s\n" \
      "1) Select from studio list" \
      "2) Enter IP address manually" \
      "0) Go back" \
      ""
    read -r -p "Select option: " connect_choice

    case "$connect_choice" in
    0)
      return 0
      ;;
    1)
      # Continue with studio selection
      ;;
    2)
      log_info " " "Enter the IP address of the device:"
      read -r manual_ip

      if [[ -z $manual_ip ]]; then
        log_error "IP address cannot be empty"
        continue
      fi

      if ! validate_and_ping "$manual_ip"; then
        continue
      fi

      log_success "Connecting to $manual_ip via SSH..."
      ssh_to_device "$manual_ip"
      continue
      ;;
    *)
      log_error "Invalid selection"
      continue
      ;;
    esac

    log_success " " "Available studios:"

    studios=$(get_studios)

    if [[ -z $studios ]]; then
      log_error "No studios found"
      return 1
    fi

    display_menu_items "$studios"
    if ! selected_studio=$(select_from_menu \
      "Select a studio:" "true"); then
      return 0
    fi

    log_success "Selected studio: $selected_studio"

    while true; do
      log_success " " "Available devices for $selected_studio:"

      devices=$(get_devices_for_group "$selected_studio")

      if [[ -z $devices ]]; then
        log_error "No devices found for studio $selected_studio"
        break
      fi

      display_menu_items "$devices" "true"
      if ! selected_device=$(select_from_menu \
        "Select a device (enter number, 0 to go back):" "true"); then
        break
      fi

      ip_address=$(get_device_ip "$selected_device")

      if [[ -z $ip_address ]]; then
        log_error "No IP address found for $selected_device"
        continue
      fi

      if ! validate_and_ping "$ip_address"; then
        continue
      fi

      log_success "Connecting to $selected_device ($ip_address) via SSH..."
      ssh_to_device "$ip_address"
    done
  done
}

run_playbook() {
  while true; do
    log_success " " "Available playbooks:"

    playbooks=$(get_playbooks)

    if [[ -z $playbooks ]]; then
      log_error "No playbooks found"
      return 1
    fi

    declare -ga playbook_name_array
    declare -ga playbook_path_array
    j=1
    while IFS= read -r playbook; do
      playbook_name_array[j]="$(basename "$playbook")"
      playbook_path_array[j]="$playbook"
      ((j++))
    done <<< "$playbooks"

    playbook_names=$(printf '%s\n' "${playbook_name_array[@]}" | sed '/^$/d')

    display_menu_items "$playbook_names"

    if ! selected_playbook_name=$(select_from_menu \
      "Select a playbook (enter number):" "true"); then
      break
    fi

    selected_index=""
    for idx in "${!playbook_name_array[@]}"; do
      if [[ ${playbook_name_array[$idx]} == "$selected_playbook_name" ]]; then
        selected_index=$idx
        break
      fi
    done

    if [[ -z $selected_index ]]; then
      log_error "Could not find selected playbook"
      continue
    fi

    selected_playbook="${playbook_path_array[$selected_index]}"
    log_success "Selected playbook: $selected_playbook_name"

    playbook_hosts=$(get_playbook_hosts "$selected_playbook")

    if [[ -z $playbook_hosts ]]; then
      log_error "Could not determine hosts from playbook"
      continue
    fi

    log_success "Playbook targets: $playbook_hosts"

    log_success " " "Available devices for $playbook_hosts:"

    devices=$(get_devices_for_group "$playbook_hosts")

    if [[ -z $devices ]]; then
      log_error "No devices found for $playbook_hosts"
      continue
    fi

    display_menu_items "$devices" "true"
    if ! selected_device=$(select_from_menu \
      "Select a device to deploy to (enter number, 0 to go back):" "true"); then
      continue
    fi

    ip_address=$(get_device_ip "$selected_device")

    if [[ -z $ip_address ]]; then
      log_error "Selected device: $selected_device does not have a configured IP address"
      continue
    fi

    log_success "Selected device: $selected_device ($ip_address)"

    if ! validate_and_ping "$ip_address"; then
      continue
    fi

    ask_pass=--ask-vault-pass
    if [[ -v ANSIBLE_VAULT_PASSWORD_FILE && -f $ANSIBLE_VAULT_PASSWORD_FILE ]]; then
      ask_pass=""
    fi

    log_info " " "Running ansible-playbook on $selected_device..."
    ansible-playbook -l "$selected_device" \
      "$selected_playbook" --ssh-common-args "-F .ssh/config" $ask_pass

    log_success " " "Playbook deployment completed!"
    break
  done
}

deploy_image() {
  while true; do

    printf "%s\n" \
      "" \
      "What do you want to run?" \
      "1) general-pod" \
      "2) admiral-ubuntu" \
      "0) Exit" \
      ""
    read -r -p "Select option (1 or 2): " playbook_choice

    case $playbook_choice in
    0)
      return 0
      ;;
    1)
      playbook="playbooks/general-pod.yml"
      log_success "Selected: general-pod"
      ;;
    2)
      playbook="playbooks/admiral-ubuntu.yml"
      log_success "Selected: admiral-ubuntu"
      ;;
    *)
      log_error "Invalid choice"
      exit 1
      ;;
    esac

    log_info " " "Enter the IP address of the device:"
    read -r ip_address

    if ! validate_and_ping "$ip_address"; then
      continue
    fi

    log_info " " "Running playbook on ${ip_address}..."

    ansible-playbook -i "${ip_address}," --user pm \
      "$playbook" --ssh-common-args "-F .ssh/config" \
      -e "target=${ip_address}"

    log_success " " "Deployment completed!"
    break
  done
}

main_menu() {
  while true; do
    printf "%s\n" \
      "Homelab JPCoen" \
      "" \
      "1) SSH to a device" \
      "2) Run a playbook" \
      "3) Deploy blank image" \
      "0) Exit" \
      ""
    log_info "Select an option:"
    read -r main_choice

    case "$main_choice" in
    0)
      log_success "Goodbye!"
      exit 0
      ;;
    1)
      connect_to_device
      ;;
    2)
      run_playbook
      ;;
    3)
      deploy_image
      ;;
    *)
      log_error "Invalid selection"
      ;;
    esac
  done
}

validate_environment

studios=$(get_studios)
if [[ -z $studios ]]; then
  log_error "No studios found in $hosts_file"
  exit 1
fi

main_menu
