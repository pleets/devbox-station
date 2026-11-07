#!/bin/bash

set -o errexit

ROOT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )"
SCRIPTS_DIR="$ROOT_DIR/scripts"
KERNEL=$(uname -s)

case "$1" in
    list)
        echo "Available scripts:"
        for script in "$SCRIPTS_DIR"/*.sh; do
            echo "  - $(basename "$script" .sh)"
        done
        echo
        echo "Usage:"
        echo "$0 run <script_name> [args...]"
    ;;
    run)
        shift
        script_name="$1"

        if [[ -z "$script_name" ]]; then
            echo "Error: No script name provided." >&2
            exit 1
        fi

        # Ensure the script name includes the .sh extension
        if [[ "$script_name" != *.sh ]]; then
            script_name="${script_name}.sh"
        fi

        if [[ ! -f "$SCRIPTS_DIR/$script_name" ]]; then
            echo "Error: Script '$script_name' not found in $SCRIPTS_DIR." >&2
            exit 1
        fi

        shift
        source "$SCRIPTS_DIR/$script_name" "$@"
    ;;
    *)
        echo "Unknown command: $COMMAND" >&2
        exit 1
esac

exit 0
