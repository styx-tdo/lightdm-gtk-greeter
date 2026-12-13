#!/bin/bash
# Builds Debian sid packages of this tree, using the Debian packaging in
# packaging/debian-sid/debian. Run as root in a debian:sid system or container
# (GitHub Actions: .github/workflows/debian-sid-release.yml).
#
#   packaging/build-debian-sid.sh [TAG]
#
# TAG like v2.0.12-styx2 sets the Debian revision to 0+styx2 (default styx1).
# Needs the patched liblightdm-gobject from https://github.com/styx-tdo/lightdm:
# set LIGHTDM_DEBS to a directory with its liblightdm-gobject-1-0, -dev and
# gir1.2-lightdm-1 .deb files (the workflow downloads the latest release).
# Packages, source package and SHA256SUMS end up in ./dist.
set -euo pipefail

SRC_NAME=lightdm-gtk-greeter
TOP=$(cd "$(dirname "$0")/.." && pwd)
cd "$TOP"

TAG=${1:-${GITHUB_REF_NAME:-}}
UPSTREAM=$(sed -n 's/^AC_INIT(\[lightdm-gtk-greeter\],\[\([^]]*\)\].*/\1/p' configure.ac)
[ -n "$UPSTREAM" ] || { echo "Cannot read version from configure.ac" >&2; exit 1; }
N=$(printf '%s' "$TAG" | sed -n 's/.*-styx\([0-9][0-9]*\)$/\1/p')
DEBVER="${UPSTREAM}-0+styx${N:-1}"
echo "Building $SRC_NAME $DEBVER (tag: ${TAG:-none})"

export DEBIAN_FRONTEND=noninteractive
export DEBFULLNAME="styx-tdo" DEBEMAIL="styx-tdo@users.noreply.github.com"
apt-get update -q
apt-get install -y -q --no-install-recommends devscripts dpkg-dev git ca-certificates xfce4-dev-tools
# checkout in a container is owned by another uid
git config --global --add safe.directory "$TOP"

# patched LightDM library with lightdm_greeter_authenticate_with_method()
if [ -n "${LIGHTDM_DEBS:-}" ]; then
    apt-get install -y -q --no-install-recommends \
        "$LIGHTDM_DEBS"/liblightdm-gobject-1-0_*.deb \
        "$LIGHTDM_DEBS"/liblightdm-gobject-dev_*.deb \
        "$LIGHTDM_DEBS"/gir1.2-lightdm-1_*.deb
fi

WORK=$(mktemp -d)
git archive --format=tar --prefix="${SRC_NAME}-${UPSTREAM}/" HEAD | tar -x -C "$WORK"
# Generated headers that upstream release tarballs ship ("make dist"); the
# Debian build does not run maintainer mode and would miss them otherwise.
(
    cd "$WORK/${SRC_NAME}-${UPSTREAM}/src"
    xdt-csource --static --strip-comments --strip-content --name=lightdm_gtk_greeter_ui lightdm-gtk-greeter.glade > lightdm-gtk-greeter-ui.h
    xdt-csource --static --name=lightdm_gtk_greeter_css_fallback lightdm-gtk-greeter-fallback.css > lightdm-gtk-greeter-css-fallback.h
    xdt-csource --static --name=lightdm_gtk_greeter_css_application lightdm-gtk-greeter-application.css > lightdm-gtk-greeter-css-application.h
)
tar -C "$WORK" --sort=name --owner=0 --group=0 --numeric-owner -cf - "${SRC_NAME}-${UPSTREAM}" | gzip -n > "$WORK/${SRC_NAME}_${UPSTREAM}.orig.tar.gz"
cp -a packaging/debian-sid/debian "$WORK/${SRC_NAME}-${UPSTREAM}/"

cd "$WORK/${SRC_NAME}-${UPSTREAM}"
dch --newversion "$DEBVER" --distribution unstable --force-distribution \
    "Build of $(git -C "$TOP" rev-parse --short HEAD) from https://github.com/styx-tdo/lightdm-gtk-greeter (${TAG:-untagged})."

apt-get build-dep -y -q "$WORK/${SRC_NAME}-${UPSTREAM}"
DEB_BUILD_OPTIONS="parallel=$(nproc)" dpkg-buildpackage -us -uc -sa

# refuse a greeter that silently lost the login method selector
dpkg-deb -x "$WORK"/${SRC_NAME}_${DEBVER}_*.deb "$WORK/check"
grep -aq auth-method-button "$WORK/check/usr/sbin/lightdm-gtk-greeter" \
    || { echo "ERROR: built without login method support (patched liblightdm-gobject missing?)" >&2; exit 1; }

mkdir -p "$TOP/dist"
cd "$WORK"
cp ./${SRC_NAME}*.dsc ./${SRC_NAME}*.debian.tar.* ./${SRC_NAME}*.orig.tar.* ./${SRC_NAME}*.buildinfo ./${SRC_NAME}*.changes "$TOP/dist/"
cp ./*.deb "$TOP/dist/"
cd "$TOP/dist" && sha256sum ./*.deb ./*.dsc ./*.tar.* > SHA256SUMS
echo "Done: $TOP/dist"
ls -l "$TOP/dist"
