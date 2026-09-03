################################################################################
#
# qt6location
#
################################################################################
#
# Qt Location is not packaged by upstream Buildroot, so it lives here in the
# external tree rather than in a Buildroot fork. That distinction matters: this
# project previously carried it inside a forked buildroot/ submodule, and when
# that fork became unreachable the package was lost with it, taking the build
# down. An external-tree package survives any Buildroot bump.
#
# Version and site are inherited from the Buildroot qt6 infrastructure, so a
# Qt upgrade upstream carries this module along instead of stranding it.

QT6LOCATION_VERSION = $(QT6_VERSION)
QT6LOCATION_SITE = $(QT6_SITE)
QT6LOCATION_SOURCE = qtlocation-$(QT6_SOURCE_TARBALL_PREFIX)-$(QT6LOCATION_VERSION).tar.xz
QT6LOCATION_INSTALL_STAGING = YES
QT6LOCATION_SUPPORTS_IN_SOURCE_BUILD = NO
QT6LOCATION_CMAKE_BACKEND = ninja

QT6LOCATION_LICENSE = GPL-2.0 or GPL-3.0 or LGPL-3.0

QT6LOCATION_LICENSE_FILES = \
	LICENSES/GPL-2.0-only.txt \
	LICENSES/GPL-3.0-only.txt \
	LICENSES/LGPL-3.0-only.txt

QT6LOCATION_DEPENDENCIES = qt6base qt6declarative qt6positioning

$(eval $(cmake-package))
