#!/bin/sh
# runs the server inside a dbus session with an unlocked gnome-keyring,
# since it stores credentials through secret-tool on linux
set -eu
: "${KEYRING_PASSWORD:?KEYRING_PASSWORD must be set}"
: "${D2L_HTTP_TOKEN:?D2L_HTTP_TOKEN must be set}"

if [ "${1:-}" != "--in-session" ]; then
  exec dbus-run-session -- "$0" --in-session "$@"
fi
shift

mkdir -p "$HOME/.local/share/keyrings"
eval "$(printf '%s' "$KEYRING_PASSWORD" | gnome-keyring-daemon --unlock --components=secrets)"
unset KEYRING_PASSWORD
export GNOME_KEYRING_CONTROL

exec brightspace-mcp-server http "$@"
