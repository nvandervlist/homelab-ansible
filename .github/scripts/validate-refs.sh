#!/usr/bin/env bash
set -euo pipefail

failed=0

validate_file() {
  local file=$1
  local missing

  missing="$(jq -c '
    def topics:
      [
        (.powerSwitch.config.devices[]?.mqttTopic // empty),
        (.unifi.config.devices[]?.mqttTopic // empty)
      ]
      | map(select(type == "string" and length > 0))
      | unique;

    topics as $topics
    | [ to_entries[]
        | select(.value | type == "object" and has("refs"))
        | {base: [.key, "refs"], vals: (.value.refs // [])}
      ]
    | [
        .[] as $group
        | $group.vals
        | to_entries[]
        | .value as $ref
        | select($ref | type == "string" and length > 0)
        | select(($topics | index($ref)) == null)
        | {path: ($group.base + [.key]), ref: $ref}
      ]
  ' "$file")"

  errors=$(jq -r --arg file "$file" '
      .[]
      | "\($file):1:1: \(.path | map(tostring) | join(".")) -> ref \"\(.ref)\" not allowed"
    ' <<< "$missing")

  if [[ -n $errors ]]; then
    echo "$errors"
    failed=1
  fi

  return 0
}

for file in "$@"; do
  if [[ -f $file && $file =~ -controller\.json$ ]]; then
    validate_file "$file"
  fi
done

exit "$failed"
