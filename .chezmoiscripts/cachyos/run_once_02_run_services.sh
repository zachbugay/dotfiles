{{- if eq .chezmoi.os "linux" -}}
{{- /* CachyOS */}}
{{- if eq .chezmoi.osRelease.id "cachyos" -}}

#!/usr/bin/env bash
# set -e: Exit when any command returns a non-zero status.
# set -u: Treats any reference to an undefined variable as an error.
# set -o pipefail: Catch failures inside of pipelines.

set -euo pipefail
IFS=$'\n\t'

function run_services() {
  if ! systemctl is-active --user --quiet docker.service; then
    echo "Running dockerd-rootless-setuptool.sh..."
    dockerd-rootless-setuptool.sh install
    echo "Done!"
  fi
}

function main() {
  run_services
  echo "Done running services!"
}

main

{{- end }}
