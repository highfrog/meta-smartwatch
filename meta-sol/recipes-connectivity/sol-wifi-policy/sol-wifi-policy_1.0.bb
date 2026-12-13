SUMMARY = "Keep the sol Wi-Fi Aware interface out of ConnMan station selection"
LICENSE = "GPL-3.0-only"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/GPL-3.0-only;md5=c79ff39f19dfec6d293b95dea7b07891"

COMPATIBLE_MACHINE = "sol"
PACKAGE_ARCH = "${MACHINE_ARCH}"
RDEPENDS:${PN} = "connman"

SRC_URI = "file://70-sol-wifi.conf"
S = "${UNPACKDIR}"

do_install() {
    install -d ${D}${systemd_system_unitdir}/connman.service.d
    install -m 0644 ${UNPACKDIR}/70-sol-wifi.conf \
        ${D}${systemd_system_unitdir}/connman.service.d/70-sol-wifi.conf
}

FILES:${PN} = "${systemd_system_unitdir}/connman.service.d/70-sol-wifi.conf"
