#!/usr/bin/env bash
# set -e: Exit when any command returns a non-zero status.
# set -u: Treats any reference to an undefined variable as an error.
# set -o pipefail: Catch failures inside of pipelines.

set -euo pipefail
IFS=$'\n\t'

function set_shell() {
  # Set zsh as my shell.
  zshPath=$(which zsh)
  if [[ $SHELL != $zshPath ]]; then
    chsh --shell $(which zsh)
  else
    echo "Shell is already zsh!"
  fi
}

function main() {
  set_shell
  echo "Done setting shell!"
}

main

{{- end }}
