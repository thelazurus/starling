# Starling: Zirconium (Fedora bootc + niri + Dux Shell) plus the Starling layer.
ARG BASE=ghcr.io/zirconium-dev/zirconium:latest
FROM ${BASE}
ARG VOXTYPE_VERSION=1.3.2
RUN --mount=type=bind,source=build/packages.sh,target=/tmp/packages.sh,z --mount=type=bind,source=build/keys,target=/tmp/keys,z bash /tmp/packages.sh
RUN --mount=type=bind,source=build/boot.sh,target=/tmp/boot.sh,z --mount=type=bind,source=build/boot,target=/tmp/boot,z bash /tmp/boot.sh
RUN --mount=type=bind,source=build/virtualization.sh,target=/tmp/virtualization.sh,z bash /tmp/virtualization.sh
COPY system/ /
COPY themes/ /usr/share/starling/palettes/
RUN --mount=type=bind,source=build,target=/tmp/build,z --mount=type=bind,source=vendor,target=/tmp/vendor,z \
  VOXTYPE_VERSION=${VOXTYPE_VERSION} bash /tmp/build/build.sh
# Not in build.sh: podman mounts its own /etc/hostname over this one during RUN
COPY hostname /etc/hostname
RUN bootc container lint
# Last, so a new date doesn't rebuild everything. bootupd refuses an image without one.
ARG BUILD_DATE
ARG VERSION=dev
RUN test -n "${BUILD_DATE}" && printf 'IMAGE_VERSION="%s"\n' "${VERSION}" >> /usr/lib/os-release
LABEL org.opencontainers.image.title="Starling" org.opencontainers.image.version="${VERSION}" org.opencontainers.image.created="${BUILD_DATE}"
