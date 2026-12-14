#!/bin/sh
set -eu
cd "$(dirname "$0")"
if [ ! -f server/node_modules/embedded-postgres/package.json ]; then
  (cd server && npm ci --no-fund --no-audit)
fi
if [ ! -f server/.dart_tool/package_config.json ]; then
  (cd server && dart pub get)
fi
if [ ! -f build/web/main.dart.js ] || [ "${1:-}" = '--build' ]; then
  flutter pub get
  flutter build web --release --no-web-resources-cdn
fi
exec node server/tool/start.mjs
