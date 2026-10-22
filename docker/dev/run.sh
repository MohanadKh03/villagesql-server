#!/bin/bash
# Copyright (c) 2026 VillageSQL Contributors
#
# This program is free software; you can redistribute it and/or
# modify it under the terms of the GNU General Public License
# as published by the Free Software Foundation; either version 2
# of the License, or (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program; if not, see <https://www.gnu.org/licenses/>.

# Run the VillageSQL development Docker container.
#
# Usage:
#   run.sh              Interactive shell; the container is removed on exit.
#   run.sh --detach     Long-lived container named villagesql-dev. Use
#                       "docker exec -it villagesql-dev bash" to get a shell.
#
# The source tree is mounted read-write so that "mysql-test-run.pl --record"
# can update expected results. Builds are out-of-source, so the checkout stays
# free of build artifacts.

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

CONTAINER_NAME="${VSQL_CONTAINER_NAME:-villagesql-dev}"
IMAGE="${VSQL_DEV_IMAGE:-villagesql-dev:latest}"
DETACH=0

for arg in "$@"; do
  case "$arg" in
    --detach|-d)
      DETACH=1
      ;;
    *)
      echo "Unknown option: $arg" >&2
      echo "Usage: $0 [--detach]" >&2
      exit 2
      ;;
  esac
done

# Check if image exists
if ! docker image inspect "$IMAGE" >/dev/null 2>&1; then
  echo "Image '$IMAGE' not found. Building..."
  "$SCRIPT_DIR/build.sh"
fi

# Mount the source read-write for --record; all generated files go to volumes.
DOCKER_ARGS=(
  -v "$REPO_ROOT:/source"
  -v villagesql-build:/build
  -v villagesql-ccache:/ccache
  -v villagesql-datadir:/data
  --cap-add SYS_NICE
  --shm-size=1g
)

# VSQL_NETWORK_MODE=host is useful on hosts where the Docker bridge has no
# outbound network. Host networking uses the host's ports directly, so port
# publishing is unnecessary (and ignored by Docker).
if [[ -n "${VSQL_NETWORK_MODE:-}" ]]; then
  DOCKER_ARGS+=(--network "$VSQL_NETWORK_MODE")
else
  DOCKER_ARGS+=(-p 3306:3306 -p 33060:33060)
fi

if ((DETACH)); then
  if docker container inspect "$CONTAINER_NAME" >/dev/null 2>&1; then
    echo "Container '$CONTAINER_NAME' already exists; starting it."
    docker start "$CONTAINER_NAME" >/dev/null
  else
    echo "Starting VillageSQL development container '$CONTAINER_NAME'..."
    docker run -d --name "$CONTAINER_NAME" --init \
      "${DOCKER_ARGS[@]}" \
      "$IMAGE" sleep infinity
  fi
  echo ""
  echo "Shell:  docker exec -it $CONTAINER_NAME bash"
  echo "Stop:   docker stop $CONTAINER_NAME"
  exit 0
fi

echo "Starting VillageSQL development container..."
exec docker run -it --rm "${DOCKER_ARGS[@]}" "$IMAGE"
