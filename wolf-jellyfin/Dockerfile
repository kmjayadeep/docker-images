# syntax=docker/dockerfile:1.29
# Jellyfin Desktop as a Wolf (Games on Whales) app, following the upstream gow app pattern
# (apps/emby/build-fedora). Wolf starts it in the pod's Docker-in-Docker sidecar on titania-gpu.
FROM ghcr.io/games-on-whales/base-app:fedora

# Upstream ships Linux builds only as an AppImage. It is extracted at build time because app
# containers have no FUSE. v2.x is still tagged pre-release; v1.12.0 has no Linux build.
ARG JELLYFIN_DESKTOP_VERSION=v2.1.0-pre2
ARG JELLYFIN_DESKTOP_SHA256=a4b8a26e8b569c0623db1cada9c7899302a4844b26ebf8d6fd7bc645278e4bbf

RUN <<_INSTALL
set -e
# The AppImage takes GL, EGL and Mesa from the host, as GPU drivers must match the system.
dnf install -y unzip libglvnd-opengl libglvnd-egl libglvnd-glx mesa-dri-drivers mesa-libEGL mesa-libgbm
cd /tmp
curl -fsSL -o jf.zip "https://github.com/jellyfin/jellyfin-desktop/releases/download/${JELLYFIN_DESKTOP_VERSION}/jellyfin-desktop-${JELLYFIN_DESKTOP_VERSION}-linux-appimage-x86_64.zip"
echo "${JELLYFIN_DESKTOP_SHA256}  jf.zip" | sha256sum -c -
unzip -q jf.zip
chmod +x JellyfinDesktop-x86_64.AppImage
./JellyfinDesktop-x86_64.AppImage --appimage-extract >/dev/null
mv squashfs-root /opt/jellyfin-desktop
chmod -R a+rX /opt/jellyfin-desktop
rm -rf /tmp/jf.zip /tmp/JellyfinDesktop-x86_64.AppImage
dnf remove -y unzip
dnf clean all
_INSTALL

COPY --chmod=777 scripts/startup.sh /opt/gow/startup-app.sh

ENV XDG_RUNTIME_DIR=/tmp/.X11-unix

LABEL org.opencontainers.image.source=https://github.com/kmjayadeep/docker-images
