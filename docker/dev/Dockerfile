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

# Dockerfile for VillageSQL Server development
# Provides build environment and test infrastructure

FROM ubuntu:24.04

# Prevent interactive prompts during package installation
ENV DEBIAN_FRONTEND=noninteractive

# Install build dependencies using setup script
COPY villagesql/bld_tools/setup_linux_build_env.sh /tmp/
RUN /tmp/setup_linux_build_env.sh && rm -rf /var/lib/apt/lists/* && rm /tmp/setup_linux_build_env.sh

# Extra tools for interactive debugging and reliable reconfiguration. Installed
# here rather than in the shared CI setup script so the CI dependency list stays
# minimal. lsb-release is needed by packaging/deb-in: without it the generated
# build-tree debian/changelog has an empty distribution, which makes
# dpkg-buildflags fail on the next cmake re-run.
RUN apt-get update && \
    apt-get install -y --no-install-recommends gdb less lsb-release && \
    rm -rf /var/lib/apt/lists/*

# Add a non-root user. Use build-args when provided, default otherwise
ARG USER_ID=1000
ARG GROUP_ID=1000
ARG USER_NAME=dev_user
ARG GROUP_NAME=dev_group

COPY docker/dev/add_non_root_docker_user.sh /tmp/
RUN /tmp/add_non_root_docker_user.sh && rm /tmp/add_non_root_docker_user.sh

# Create the mount points before dropping privileges. A named volume mounted
# over a path that does not exist in the image is created root-owned, leaving
# the dev user unable to write the build tree, ccache, or datadir.
RUN mkdir -p /build /ccache /data && \
    chown -R "${USER_NAME}:${GROUP_NAME}" /build /ccache /data

# Switch to the non-root user
USER ${USER_NAME}

# Set environment variables
ENV SOURCE_DIR=/source
ENV BUILD_DIR=/build
ENV DATA_DIR=/data
ENV MYSQLTEST_VARDIR=${BUILD_DIR}/mysql-test/var
ENV CCACHE_DIR=/ccache
# Keep the cache from filling the Docker disk; override at run time if needed.
ENV CCACHE_MAXSIZE=3G
ENV PATH="/usr/lib/ccache:${PATH}"
# Disable NUMA for Docker containers (NUMA syscalls not available) and route
# compilation through ccache. CMake resolves the compiler to an absolute path
# (/usr/bin/cc), so the /usr/lib/ccache symlinks alone do not enable caching;
# the compiler launcher has to be set explicitly.
ENV CMAKE_EXTRA_FLAGS="-DHAVE_LIBNUMA=no -DCMAKE_C_COMPILER_LAUNCHER=ccache -DCMAKE_CXX_COMPILER_LAUNCHER=ccache"

# Set working directory; creates BUILD_DIR if it doesn't exist
WORKDIR ${BUILD_DIR}

# Expose MySQL and X protocol ports
EXPOSE 3306 33060

# Default command drops you into a shell for interactive work
CMD ["/bin/bash"]
