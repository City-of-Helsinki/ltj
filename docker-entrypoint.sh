#!/bin/sh
set -eu

if [ "${APPLY_MIGRATIONS:-0}" = "1" ]; then
    python manage.py migrate --noinput
fi

exec "$@"
