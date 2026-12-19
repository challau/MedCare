#!/bin/sh
set -eu
cd "$(dirname "$0")"
if [ -x .local/flutter/bin/flutter ]; then
  export PATH="$PWD/.local/flutter/bin:$PATH"
fi
if ! (cd backend && npm ls --depth=0 >/dev/null 2>&1); then
  (cd backend && npm ci)
fi
(cd flutter_app && flutter --no-version-check build web --no-web-resources-cdn --no-wasm-dry-run)
cd backend
exec npm run preview
