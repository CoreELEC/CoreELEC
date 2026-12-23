# SPDX-License-Identifier: GPL-2.0-only

PKG_NAME="adla-aml"
PKG_VERSION="3a11a86a02e759fc57fc79410215f7c0c3a0d8e0"
PKG_SHA256="e4bfccb970775b34f04e94a37e3373c16962dc36ab44ae8a85c80b04ce620500"
PKG_ARCH="aarch64"
PKG_LICENSE="GPL-2.0-only"
PKG_SITE="https://github.com/khadas/common_drivers"
PKG_URL="${PKG_SITE}/archive/${PKG_VERSION}.tar.gz"
PKG_SOURCE_DIR="common_drivers-${PKG_VERSION}"
PKG_IS_KERNEL_PKG="yes"
PKG_TOOLCHAIN="manual"
PKG_LONGDESC="Kernel driver of the Amlogic ADLA NPU"

make_target() {
  kernel_make -C "$(kernel_path)" M="${PKG_BUILD}/drivers/adla/kmd" modules
}

makeinstall_target() {
  # Keep it out of the module tree: load-adla only loads it on tested devices.
  install -Dm0644 "${PKG_BUILD}/drivers/adla/kmd/adla_core.ko" "${INSTALL}/usr/lib/am9/adla_core.ko"
  install -Dm0755 "${PKG_DIR}/scripts/load-adla" "${INSTALL}/usr/lib/am9/load-adla"
}

post_install() {
  enable_service am9-adla.service
}
