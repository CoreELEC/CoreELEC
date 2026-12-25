# SPDX-License-Identifier: GPL-2.0-only

PKG_NAME="am9rife"
PKG_VERSION="a7532fc3f9f8f008cd6eecd6f2ffe2a9698e0cf7"
PKG_SHA256="f334ed2260149ce0188a6dcf049844e8b0cdd912e01cbcfb63553157d2508958"
PKG_LICENSE="MIT"
PKG_SITE="https://github.com/nihui/rife-ncnn-vulkan"
PKG_URL="https://raw.githubusercontent.com/nihui/rife-ncnn-vulkan/${PKG_VERSION}/models/rife-v4.6/flownet.bin"
PKG_LONGDESC="Weights of the RIFE 4.6 motion interpolation network for Kodi"
PKG_TOOLCHAIN="manual"

unpack() {
  mkdir -p "${PKG_BUILD}"
    cp "${SOURCES}/${PKG_NAME}/${PKG_SOURCE_NAME}" "${PKG_BUILD}/flownet.bin"
}

make_target() {
  :
}

makeinstall_target() {
  :
}
