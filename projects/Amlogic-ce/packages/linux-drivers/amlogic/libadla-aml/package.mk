# SPDX-License-Identifier: GPL-2.0-only

PKG_NAME="libadla-aml"
PKG_VERSION="87fb5800051e73f274b60db272c43aad21d465c0"
PKG_SHA256="1ef9b01f184d738c5fb00b1c8e5c5df74bf516725e253e78f4923cd78c3403d6"
PKG_ARCH="aarch64"
PKG_LICENSE="LicenseRef-nonfree AND MIT"
PKG_SITE="https://github.com/numbqq/libadla_deb_aml"
PKG_URL="https://raw.githubusercontent.com/numbqq/libadla_deb_aml/${PKG_VERSION}/jammy/arm64/VIM4/libadla_0.6-202409_arm64.deb"
PKG_DEPENDS_TARGET="toolchain"
PKG_TOOLCHAIN="manual"
PKG_LONGDESC="Runtime of the Amlogic ADLA NPU and RIFE 4.6 models for Kodi"

unpack() {
  mkdir -p "${PKG_BUILD}"
  ar p "${SOURCES}/${PKG_NAME}/${PKG_SOURCE_NAME}" data.tar.xz | tar -xJ -C "${PKG_BUILD}"
}

make_target() {
  ${CXX} ${CXXFLAGS} -std=c++17 -fPIC -shared -Wl,-soname,librife-adla.so -I"${PKG_BUILD}/usr/include" "${PKG_BUILD}/rife.cpp" \
    ${LDFLAGS} -ldl -o "${PKG_BUILD}/librife-adla.so"
}

makeinstall_target() {
  for stage in 0 1 2 3; do
    install -Dm0644 "${PKG_BUILD}/if${stage}.adla" "${INSTALL}/usr/share/am9/rife/if${stage}.adla"
    install -Dm0644 "${PKG_BUILD}/hd/if${stage}.adla" "${INSTALL}/usr/share/am9/rife/hd/if${stage}.adla"
    install -Dm0644 "${PKG_BUILD}/ultimate/if${stage}.adla" "${INSTALL}/usr/share/am9/rife/ultimate/if${stage}.adla"
  done
  install -Dm0755 "${PKG_BUILD}/librife-adla.so" "${INSTALL}/usr/lib/librife-adla.so"
  for lib in libadla.so libnnsdk.so; do
    install -Dm0755 "${PKG_BUILD}/usr/lib/aarch64-linux-gnu/${lib}" "${INSTALL}/usr/lib/${lib}"
  done
  install -Dm0644 "${PKG_BUILD}/LICENSE.rife" "${INSTALL}/usr/share/licenses/libadla-aml/LICENSE.rife"
}
