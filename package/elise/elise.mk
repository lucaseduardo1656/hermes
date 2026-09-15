################################################################################
#
# elise
#
################################################################################

ELISE_VERSION = local
ELISE_SITE = $(BR2_EXTERNAL_HERMES_PATH)/src/elise
ELISE_SITE_METHOD = local

# Must list every Qt component the CMakeLists marks REQUIRED — Buildroot has
# no way to infer them, and an undeclared one just means the package gets
# built too early and fails configure with "Failed to find required Qt
# component". qt6location/qt6positioning back the map; Qt6::Sql comes from
# qt6base (needs BR2_PACKAGE_QT6BASE_SQL) for RoadInfoController's sqlite.
# qt6shadertools brings host qsb, which qt_add_shaders runs for ThinkingOrb.
ELISE_DEPENDENCIES = qt6base qt6declarative qt6svg qt6multimedia \
	qt6location qt6positioning qt6shadertools mpv \
	sdbus-cpp hermes-ipc host-sdbus-cpp

ELISE_CONF_OPTS = \
	-DCMAKE_BUILD_TYPE=Release

$(eval $(cmake-package))
