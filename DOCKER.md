# Docker Development Environment for VillageSQL

This Docker setup provides a containerized build and test environment for VillageSQL Server that **matches the GitHub Actions CI environment**.

## Quick Start

```bash
# Build and run the Docker container (one command!)
./docker/dev/run.sh

# Inside the container: configure build
cmake /source $CMAKE_EXTRA_FLAGS

# Build VillageSQL (ccache speeds up rebuilds)
make -j$(getconf _NPROCESSORS_ONLN)

# Run tests
./mysql-test/mysql-test-run.pl --suite=villagesql
```

## Environment Details

- **Base image**: Ubuntu 24.04 (matches GitHub Actions `ubuntu-latest`)
- **Dependencies**: The same build packages as `.github/actions/setup-villagesql-build`, plus `gdb`, `less`, and `lsb-release` for debugging and reliable cmake re-runs
- **Resources**: no CPU or memory limits are set; the container sees the host's
  CPUs and memory. Use `make -j4` on an 8-core/16GB machine.
- **ccache**: Enabled for faster rebuilds (cached in a Docker volume, capped at
  3GB by `CCACHE_MAXSIZE`)
- **NUMA disabled**: `-DHAVE_LIBNUMA=no` (Docker containers don't support NUMA syscalls)

## File Organization

```
/
├── docker/
│   └── dev/
│       ├── Dockerfile                # Development container definition
│       ├── Dockerfile.dockerignore   # Files to exclude from the build context
│       ├── build.sh                  # Build the Docker image
│       └── run.sh                    # Run the container
└── DOCKER.md               # This file
```

## Architecture

- **Build context**: Repository root (allows access to all source files)
- **Source code**: Your local repository is mounted read-write at `/source`.
  The mount must be writable so `mysql-test-run.pl --record` can update expected
  results. Builds are out-of-source, so no build artifacts appear in the checkout.
- **Build artifacts**: Stored in a Docker volume at `/build` (persists between runs)
- **ccache**: Stored in a Docker volume at `/ccache` (speed up rebuilds, capped at 3GB)
- **Server datadir**: Stored in a Docker volume at `/data` for manual `mysqld` runs
- **Edit locally**: Use your IDE/editor on your host machine - changes are immediately visible in the container

## Common Commands

### Container Management

```bash
# Start container
./docker/dev/run.sh

# Or start a long-lived container and exec into it (several shells, server stays up)
./docker/dev/run.sh --detach
docker exec -it villagesql-dev bash

# Exit and re-enter (build artifacts persist)
exit
./docker/dev/run.sh

# Stop the long-lived container (volumes persist)
docker stop villagesql-dev

# Rebuild Docker image (after updating Dockerfile)
./docker/dev/build.sh

# Start fresh (delete build artifacts and ccache)
docker volume rm villagesql-build villagesql-ccache
./docker/dev/run.sh
```

### Building (inside container)

```bash
# Use the CI build script (recommended - automatically includes CMAKE_EXTRA_FLAGS)
cd /source
PARALLEL_JOBS=4 ./villagesql/bld_tools/build_ci.sh

# Or manual build (standard release)
cd /build
cmake /source $CMAKE_EXTRA_FLAGS
make -j4

# Debug build
cd /build
cmake /source -DWITH_DEBUG=1 $CMAKE_EXTRA_FLAGS
make -j4

# Rebuild from scratch
rm CMakeCache.txt
cmake /source $CMAKE_EXTRA_FLAGS
make -j4

# Check ccache statistics
ccache -s
```

**Note:** Adjust the number of parallel jobs based on available memory. With 8GB RAM, use `-j2` or `-j4`. With 16GB+, you can use `-j8` or more.

### Testing (inside container)

```bash
# Run all VillageSQL tests
./mysql-test/mysql-test-run.pl --do-suite=villagesql

# Run specific test
./mysql-test/mysql-test-run.pl test_name

# Run tests in parallel
./mysql-test/mysql-test-run.pl --parallel=auto --suite=villagesql

# Create/update test results
./mysql-test/mysql-test-run.pl --record my_new_test
```

## Environment Variables

The following are pre-configured in the container:

- `SOURCE_HOME=/source` - Your source code
- `BUILD_HOME=/build` - Build directory
- `MYSQLTEST_VARDIR=/build/mysql-test/var` - Test artifacts
- `CMAKE_EXTRA_FLAGS=-DHAVE_LIBNUMA=no -DCMAKE_C_COMPILER_LAUNCHER=ccache -DCMAKE_CXX_COMPILER_LAUNCHER=ccache` - Additional cmake flags for the Docker environment. The launcher flags are what make ccache effective; CMake uses absolute compiler paths, so the `/usr/lib/ccache` symlinks alone are not enough.

## Workflow

1. **Edit code** on your host machine using your preferred editor
2. **Build** in the container: `make -j$(getconf _NPROCESSORS_ONLN)`
3. **Test** in the container: `./mysql-test/mysql-test-run.pl`
4. **Repeat** - exit and re-enter as needed, build artifacts persist

## Troubleshooting

### Build artifacts from previous runs
```bash
# Clean the build directory
cd /build
rm -rf *
cmake /source $CMAKE_EXTRA_FLAGS
make -j$(getconf _NPROCESSORS_ONLN)
```

### NUMA-related errors during tests
NUMA (Non-Uniform Memory Access) syscalls are not available in Docker containers. The container automatically sets `CMAKE_EXTRA_FLAGS=-DHAVE_LIBNUMA=no` to disable NUMA support at compile time. Always include `$CMAKE_EXTRA_FLAGS` in your cmake commands, or use the CI build script which handles this automatically.

### Permission denied in /build, /ccache, or /data
A named volume mounted over a path that does not exist in the image is created
root-owned. Current images create and chown `/build`, `/ccache`, and `/data`
before switching to the non-root user, but volumes created by an older image
keep the old ownership. Fix them once:

```bash
docker exec -u root villagesql-dev chown -R "$(id -u):$(id -g)" /build /ccache /data
```

### Image updates not taking effect
```bash
./docker/dev/build.sh
```

### Port 3306 already in use
```bash
# Stop any running MySQL on your host
# Or edit docker/dev/run.sh to change the port mapping
```
