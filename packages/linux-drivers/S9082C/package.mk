# SPDX-License-Identifier: GPL-2.0-or-later
# Copyright (C) 2026 Neur-alx (https://github.com/Neur-alx)
# Copyright (C) 2026-present Team CoreELEC (https://coreelec.org)

PKG_NAME="S9082C"
PKG_VERSION="1.0.1"
PKG_SHA256="8de0397b559ca5b4da9ea3d4d067102709d745a237ad35b03699d1f83ae70131"
PKG_LICENSE="GPL"
PKG_SITE="https://github.com/Neur-alx/s9082c-linux-driver"
PKG_URL="https://github.com/Neur-alx/s9082c-linux-driver/archive/refs/tags/v${PKG_VERSION}.tar.gz"
PKG_SOURCE_NAME="s9082c-linux-driver-${PKG_VERSION}.tar.gz"
PKG_LONGDESC="SmartChip S9082C / S9082xs SDIO Wi-Fi Linux driver"
PKG_IS_KERNEL_PKG="yes"

make_target() {
  kernel_make \
    KSRC=$(kernel_path) \
    USER_MODULE_NAME=s9082c
}

makeinstall_target() {
  mkdir -p ${INSTALL}/$(get_full_module_dir)/${PKG_NAME}
  cp *.ko ${INSTALL}/$(get_full_module_dir)/${PKG_NAME}
}
