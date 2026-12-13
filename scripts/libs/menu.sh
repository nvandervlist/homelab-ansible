#!/usr/bin/env bash

set -euo pipefail

hosts_file="inventories/hosts.yml"
host_vars_dir="inventories/host_vars"
playbooks_dir="playbooks"

excluded_playbooks=("admiral-ubuntu.yml" "general-pod.yml")
excluded_groups=("pod-cameras" "pod-door" "pod-xphase" "studio-controller")

validate_environment() {
  if [[ ! -f $hosts_file ]]; then
    log_error "Error: $hosts_file not found"
    exit 1
  fi
}

get_device_ip() {
  local device="$1"
  local host_var_file_json="${host_vars_dir}/${device}.json"
  local ansible_host group_name group_dir group group_vars_file subnet_prefix

  if [[ -f $host_var_file_json ]]; then
    ansible_host=$(jq -r '.ansible_host // empty' "$host_var_file_json" 2> /dev/null)

    if [[ -n $ansible_host ]]; then
      if [[ $ansible_host =~ \{\{\ ?subnetPrefix\ ?\}\} ]]; then
        group_name=""
        for group_dir in inventories/group_vars/*/; do
          group="${group_dir%/}"
          group="${group##*/}"
          if [[ $device == ${group}* ]]; then
            group_name="$group"
            break
          fi
        done

        if [[ -n $group_name ]]; then
          group_vars_file="inventories/group_vars/${group_name}/main.json"
          if [[ -f $group_vars_file ]]; then
            subnet_prefix=$(jq -r '.subnetPrefix // empty' "$group_vars_file" 2> /dev/null)
            if [[ -n $subnet_prefix ]]; then
              ansible_host=$(sed -E "s/\{\{ ?subnetPrefix ?\}\}/$subnet_prefix/g" <<< "$ansible_host")
            fi
          fi
        fi
      fi
      echo "$ansible_host"
      return 0
    fi
  fi
}

get_studios() {
  local studio excluded excluded_group

  while IFS= read -r studio; do
    [[ -z $studio ]] && continue

    excluded=false
    for excluded_group in "${excluded_groups[@]}"; do
      if [[ $studio == "$excluded_group" ]]; then
        excluded=true
        break
      fi
    done

    [[ $excluded == false ]] && echo "$studio"
  done < <(yq eval '.all.children | keys | .[]' "$hosts_file" | sort -u)
}

get_devices_for_group() {
  local group="$1"

  if ! yq eval ".all.children | has(\"${group}\")" "$hosts_file" | grep -q "true"; then
    return 1
  fi

  yq eval ".all.children[\"${group}\"].hosts | keys | .[]" "$hosts_file" | sort
}

get_playbooks() {
  local playbook playbook_name excluded excluded_playbook

  for playbook in "${playbooks_dir}"/*.yml; do
    [[ -e $playbook ]] || continue
    playbook_name="${playbook##*/}"
    excluded=false
    for excluded_playbook in "${excluded_playbooks[@]}"; do
      if [[ $playbook_name == "$excluded_playbook" ]]; then
        excluded=true
        break
      fi
    done
    [[ "$excluded" == false ]] && echo "$playbook"
  done | sort
}

get_playbook_hosts() {
  local playbook="$1"
  yq eval '.[] | select(.hosts) | .hosts' "$playbook"
}

display_menu_items() {
  local items="$1"
  local show_ip="${2:-false}"
  local item ip index=1

  declare -ga item_array=()

  while IFS= read -r item; do
    [[ -z $item ]] && continue
    item=$(echo "$item" | tr -d '[:space:]')
    [[ -z $item ]] && continue

    ip=""
    if [[ $show_ip == true ]]; then
      ip=$(get_device_ip "$item")
    fi
    printf '%s) %s%s\n' "$index" "$item" "${ip:+ ($ip)}" >&2

    item_array[index]="$item"
    ((index++))
  done <<< "$items"
}

select_from_menu() {
  local prompt="$1"
  local allow_back="${2:-false}"
  local choice selected_item

  if [[ $allow_back == true ]]; then
    log_selection " " "0) Go back"
  fi
  log_selection " " "$prompt"

  read -r choice || return 1
  if [[ ! $choice =~ ^[0-9]+$ ]]; then
    log_error "Invalid selection"
    return 1
  fi

  choice=$((10#$choice))
  if [[ $allow_back == true && $choice == 0 ]]; then
    return 1
  fi

  selected_item="${item_array[$choice]:-}"

  if [[ -z $selected_item ]]; then
    log_error "Invalid selection"
    return 1
  fi

  echo "$selected_item"
}
