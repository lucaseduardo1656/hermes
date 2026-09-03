################################################################################
#
# maplibre-native-qt
#
################################################################################
#
# Provides QMapLibre and, more importantly here, the Qt Location geoservices
# plugin that CarMap.qml asks for by name ("maplibre"). Without it the map
# surface stays blank — Qt Location itself only supplies the Map item and the
# service abstraction, never a renderer.
#
# Not in upstream Buildroot. It lived in a forked buildroot/ submodule that was
# lost, taking the package with it; it belongs here in the external tree so a
# Buildroot bump can never strand it again.
#
# The source is a git checkout because upstream ships no release tarball that
# includes vendor/maplibre-native, and that submodule is the renderer itself.

# Pinned to a main commit, not to v3.0.0: that release is from 2024-10 and
# predates Qt 6.11 entirely, while main carries "Update to Qt 6.11.2 and
# drop older releases from CI" (2026-08-23) — the Qt we actually build.
# A commit, never a branch, so the build stays reproducible.
MAPLIBRE_NATIVE_QT_VERSION = ed7cc1dfcbdba50aa54c0b472146a33b07dc8c57
MAPLIBRE_NATIVE_QT_SITE = https://github.com/maplibre/maplibre-native-qt.git
MAPLIBRE_NATIVE_QT_SITE_METHOD = git
MAPLIBRE_NATIVE_QT_GIT_SUBMODULES = YES
MAPLIBRE_NATIVE_QT_INSTALL_STAGING = YES
MAPLIBRE_NATIVE_QT_SUPPORTS_IN_SOURCE_BUILD = NO
MAPLIBRE_NATIVE_QT_CMAKE_BACKEND = ninja

MAPLIBRE_NATIVE_QT_LICENSE = BSD-2-Clause
MAPLIBRE_NATIVE_QT_LICENSE_FILES = LICENSE.md

MAPLIBRE_NATIVE_QT_DEPENDENCIES = \
	qt6base qt6declarative qt6location qt6positioning \
	libcurl sqlite libpng jpeg zlib

# Widgets is off because the image has no Qt Widgets and a head unit never
# needs the QWidget map view — building it would only add size.
#
# ICU is bundled rather than taken from the system: label shaping needs it,
# but Buildroot's icu package drags in ~30 MB of locale data for an image
# that targets under 512 MB total.
#
# The renderer backend has to be picked explicitly — maplibre-native gained
# Metal/Vulkan/WebGPU backends and now refuses to configure without exactly
# one chosen. OpenGL ES is the one the Pi 5 actually has: VideoCore VII via
# Mesa's v3d driver, which is also what docs/architecture.md targets. Vulkan
# exists on the Pi (v3dv) but buys nothing here and is less proven for this.
# MLN_WITH_WERROR defaults ON upstream, which is right for their CI and wrong
# for an integrator on a different compiler: src/core passes
# -Wno-sfinae-incomplete unconditionally, GCC 15 does not know that flag,
# so the warning it was meant to suppress fires and -Werror turns it fatal.
# Upstream warnings are upstream's to fix; they must not break our build.
MAPLIBRE_NATIVE_QT_CONF_OPTS = \
	-DMLN_WITH_OPENGL=ON \
	-DBUILD_TESTING=OFF \
	-DMLN_WITH_WERROR=OFF \
	-DMLN_QT_WITH_LOCATION=ON \
	-DMLN_QT_WITH_WIDGETS=OFF \
	-DMLN_QT_WITH_INTERNAL_ICU=ON \
	-DMLN_QT_STATIC=OFF

# Upstream installs the geoservices plugin and the QML module using its own
# layout, under $(prefix)/plugins and $(prefix)/qml. Buildroot's Qt looks in
# $(prefix)/lib/qt6/{plugins,qml}, so as installed the plugin is invisible:
# CarMap.qml asks for Plugin { name: "maplibre" }, Qt finds nothing, and the
# map surface stays blank with no error anywhere. Relocate both trees.
define MAPLIBRE_NATIVE_QT_FIX_QT_PATHS
	if [ -d "$(1)/usr/plugins" ]; then \
		mkdir -p "$(1)/usr/lib/qt6/plugins" ; \
		cp -a "$(1)/usr/plugins/." "$(1)/usr/lib/qt6/plugins/" ; \
		rm -rf "$(1)/usr/plugins" ; \
	fi
	if [ -d "$(1)/usr/qml" ]; then \
		mkdir -p "$(1)/usr/lib/qt6/qml" ; \
		cp -a "$(1)/usr/qml/." "$(1)/usr/lib/qt6/qml/" ; \
		rm -rf "$(1)/usr/qml" ; \
	fi
endef

define MAPLIBRE_NATIVE_QT_FIX_STAGING
	$(call MAPLIBRE_NATIVE_QT_FIX_QT_PATHS,$(STAGING_DIR))
endef

define MAPLIBRE_NATIVE_QT_FIX_TARGET
	$(call MAPLIBRE_NATIVE_QT_FIX_QT_PATHS,$(TARGET_DIR))
endef

MAPLIBRE_NATIVE_QT_POST_INSTALL_STAGING_HOOKS += MAPLIBRE_NATIVE_QT_FIX_STAGING
MAPLIBRE_NATIVE_QT_POST_INSTALL_TARGET_HOOKS  += MAPLIBRE_NATIVE_QT_FIX_TARGET

$(eval $(cmake-package))
