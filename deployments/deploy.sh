#!/usr/bin/env bash
# Dijalankan di server: deploy.sh <folder_repo> <versi> <prefix_image>
set -euo pipefail

APP_DIR="$1"
VERSION="$2"
export IMAGE_PREFIX="$3"

cd "$APP_DIR"
git fetch --tags --force origin
git checkout -f "v$VERSION"

ENV_FILE=deployments/.env
[ -f "$ENV_FILE" ] || ENV_FILE=.env
COMPOSE=(docker compose --env-file "$ENV_FILE" -f deployments/docker-compose.yml)
[ -f deployments/docker-compose.override.yml ] && COMPOSE+=(-f deployments/docker-compose.override.yml)

PREVIOUS="$(cat .current_release 2>/dev/null || true)"
if [ -n "$PREVIOUS" ]; then echo "$PREVIOUS" > .last_good_release; fi

export IMAGE_TAG="$VERSION"
"${COMPOSE[@]}" pull api worker frontend

rollback() {
  echo "Deploy v$VERSION gagal."
  if [ -n "$PREVIOUS" ]; then
    echo "Rollback ke $PREVIOUS"
    IMAGE_TAG="$PREVIOUS" "${COMPOSE[@]}" up -d --no-build --wait api worker frontend
  fi
  exit 1
}

"${COMPOSE[@]}" up -d --wait postgres redis || rollback
"${COMPOSE[@]}" run --rm --no-deps api node src/db/migrate.js || rollback
"${COMPOSE[@]}" up -d --no-build --wait || rollback
curl -fsS --retry 12 --retry-delay 5 --retry-all-errors http://127.0.0.1:3000/healthz/ready || rollback

echo "$VERSION" > .current_release
echo
echo "Deploy v$VERSION sukses."
