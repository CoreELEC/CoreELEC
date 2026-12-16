# SPDX-License-Identifier: GPL-2.0
# Copyright (C) 2017-present Team CoreELEC (https://coreelec.org)

PKG_NAME="RTL8189ES"
PKG_VERSION="d4303dc"
PKG_SHA256="544933e991b5499ff09b720351d7a74bb63bf38accab9ccb940c1f514be349bd"
PKG_ARCH="arm aarch64"
PKG_LICENSE="GPL"
PKG_SITE="https://github.com/jwrdegoede/rtl8189ES_linux"
PKG_URL="https://github.com/jwrdegoede/rtl8189ES_linux/archive/$PKG_VERSION.tar.gz"
PKG_DEPENDS_TARGET="toolchain linux"
PKG_NEED_UNPACK="$LINUX_DEPENDS"
PKG_LONGDESC="Realtek RTL8189ES Linux driver"
PKG_IS_KERNEL_PKG="yes"
PKG_TOOLCHAIN="manual"

make_target() {
  kernel_make \
    KSRC=$(kernel_path) \
    CONFIG_POWER_SAVING=n \
    CONFIG_RTW_DEBUG=n
}

makeinstall_target() {
  mkdir -p $INSTALL/$(get_full_module_dir)/$PKG_NAME
    cp *.ko ${INSTALL}/$(get_full_module_dir)/${PKG_NAME}
}
