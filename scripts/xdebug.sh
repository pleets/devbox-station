#!/bin/bash

set -o errexit

show_usage() {
    echo "Usage: $0 <command> [options]"
    echo
    echo "Commands:"
    echo "  enable      Enable xdebug for the specified service"
    echo "  disable     Disable xdebug for the specified service"
    echo "  clean       Clean xdebug logs for the specified service"
    echo "  mode        Set xdebug mode for the specified service"
    echo "  configure   Configure xdebug for the specified service"
    echo
    echo "Options:"
    echo "  -s, --service SERVICE       Specify the service (optional, default: web)"
    echo "  -p, --port PORT             Specify the client port (optional, default: 9001)"
    echo "  -c, --container CONTAINER   Specify the container name (optional, default: web_app)"
    echo
    echo "Available services:"
    echo "  web_app"
}

if [[ -z "$1" ]]; then
    echo "xdebug: missing arguments"
    echo
    show_usage >&2
    exit 1
fi

DEFAULT_SERVICE="web"
DEFAULT_SERVICE_CONTAINER="web_app"
DEFAULT_PORT=9001

# Parse command arguments
case "$1" in
    help)
        show_usage
        exit 0
    ;;
    enable|disable|clean|mode|configure)
        COMMAND=$1; shift
    ;;
    *)
        echo "Unknown command: $1"
        echo
        show_usage >&2
        exit 1
    ;;
esac

OPTIONS=s:p:c:
LONGOPTIONS=service:port:container:

OPTS=$(getopt --options=$OPTIONS --longoptions=$LONGOPTIONS --name "xdebug.sh" -- "$@")
eval set -- "$OPTS"

SERVICE=""
PORT=""
CONTAINER=""

while true; do
    case "$1" in
        -s|--service)
            SERVICE=$2
            shift 2;;
        -p|--port)
            PORT=$2
            shift 2;;
        -c|--container)
            CONTAINER=$2
            shift 2;;
        --)
            shift
            break;;
        *)
            echo "xdebug: unknown option: $1"
            exit 1;;
    esac
done

# default mapping of service names to container names
SERVICE_CONTAINERS=(
    [web]=web_app
)

if [ -z "$SERVICE" ]; then
    echo "Working with default service: $DEFAULT_SERVICE"
    SERVICE=$DEFAULT_SERVICE
fi

if [ -z "$CONTAINER" ]; then
    CONTAINER=${SERVICE_CONTAINERS[$SERVICE]}
    echo "Working container: $CONTAINER"
fi

if [ -z "$PORT" ]; then
    echo "Working with default client port: $DEFAULT_PORT"
    PORT=$DEFAULT_PORT
fi

XDEBUG_INI=$ROOT_DIR/user/$SERVICE/config/php/xdebug.ini
XDEBUG_INI_STUB=$ROOT_DIR/scripts/stubs/php/xdebug.ini.dist

# ensure xdebug configuration file is present
if [ ! -f "$XDEBUG_INI" ]; then
    cp "$XDEBUG_INI_STUB" "$XDEBUG_INI"

    if [ "$KERNEL" == "Linux" ]; then
        sed -i "s/xdebug.client_port = .*/xdebug.client_port = $PORT/" "$XDEBUG_INI"
    fi

    if [ "$KERNEL" == "Darwin" ]; then
        sed -i '' -e "s/xdebug.client_port = .*/xdebug.client_port = $PORT/" "$XDEBUG_INI"
    fi
fi

apply_changes() {
    local container_name=$1
    echo "Applying changes to $container_name..."
    # do not exit if the command fails, otherwise we will no able to see the output from docker exec
    set +o errexit
    docker exec -t $container_name "pkill" "-USR2" "php-fpm"
    docker exec -t $container_name "apachectl" "-k" "restart"
    set -o errexit
}

enable() {
    echo "Enabling xdebug for $SERVICE..."

    if [ "$KERNEL" == "Linux" ]; then
        sed -i 's|;zend_extension.*|zend_extension = xdebug|' "$XDEBUG_INI"
        sed -i 's|xdebug.mode.*|xdebug.mode = debug,profile|' "$XDEBUG_INI"
    fi

    if [ "$KERNEL" == "Darwin" ]; then
        sed -i '' -e 's|;zend_extension.*|zend_extension = xdebug|' "$XDEBUG_INI"
        sed -i '' -e 's|xdebug.mode.*|xdebug.mode = debug,profile|' "$XDEBUG_INI"
    fi

    apply_changes "$CONTAINER"

    echo "Done!"
}

disable() {
    echo "Disabling xdebug for $SERVICE..."

    if [ "$KERNEL" == "Linux" ]; then
        sed -i 's|;?zend_extension.*|;zend_extension = xdebug|' "$XDEBUG_INI"
        sed -i 's|xdebug.mode.*|xdebug.mode = off|' "$XDEBUG_INI"
    fi

    if [ "$KERNEL" == "Darwin" ]; then
        sed -i '' -e 's|zend_extension.*|;zend_extension = xdebug|' "$XDEBUG_INI"
        sed -i '' -e 's|xdebug.mode.*|xdebug.mode = off|' "$XDEBUG_INI"
    fi

    apply_changes "$CONTAINER"

    echo "Done!"
}

clean() {
    echo "Cleaning xdebug logs for $SERVICE..."
    rm -rf "$ROOT_DIR/user/data/$SERVICE/xdebug/"*.gz
    rm -rf "$ROOT_DIR/user/data/$SERVICE/xdebug/"*.log
    touch "$ROOT_DIR/user/data/$SERVICE/xdebug/xdebug.log"
    chmod 777 "$ROOT_DIR/user/data/$SERVICE/xdebug/xdebug.log"
    echo "Done!"
}

mode() {
    echo "Setting xdebug mode for $SERVICE..."
    MODE=""

    case "$1" in
        debug|profile)
            MODE=$1; shift
            ;;
        *)
            echo "xdebug: missing or unknown mode: $1"
            exit 1
            ;;
    esac

    if [ "$KERNEL" == "Linux" ]; then
        sed -i 's|;zend_extension.*|zend_extension = xdebug|' "$XDEBUG_INI"
        sed -i "s|xdebug.mode.*|xdebug.mode = $MODE|" "$XDEBUG_INI"
    fi

    if [ "$KERNEL" == "Darwin" ]; then
        sed -i '' -e 's|;zend_extension.*|zend_extension = xdebug|' "$XDEBUG_INI"
        sed -i '' -e "s|xdebug.mode.*|xdebug.mode = $MODE|" "$XDEBUG_INI"
    fi
    apply_changes "$CONTAINER"

    echo "Xdebug mode set to $MODE for $SERVICE"
}

configure() {
    echo "Configuring xdebug for $SERVICE..."

    chmod 2777 "$ROOT_DIR/user/data/$SERVICE/xdebug"
    rm -f "$ROOT_DIR/user/data/$SERVICE/xdebug/xdebug.log"
    touch "$ROOT_DIR/user/data/$SERVICE/xdebug/xdebug.log"
    chmod 777 "$ROOT_DIR/user/data/$SERVICE/xdebug/xdebug.log"

    apply_changes "$CONTAINER"

    echo "Done!"
}

case "$COMMAND" in
    enable)
        enable "${@}"
        ;;
    disable)
        disable "${@}"
        ;;
    clean)
        clean "${@}"
        ;;
    mode)
        mode "${@}"
        ;;
    configure)
        configure "${@}"
        ;;
    --)
        shift
        ;;
    *)
        echo "Unknown argument: $1"
        exit 1;;
esac

exit 0
