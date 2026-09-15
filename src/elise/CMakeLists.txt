cmake_minimum_required(VERSION 3.16)
project(elise VERSION 0.1 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(Qt6 REQUIRED COMPONENTS Core Gui Qml Quick Svg Network Multimedia Location Positioning Sql ShaderTools)

find_package(PkgConfig REQUIRED)
pkg_check_modules(SDBUS_CPP REQUIRED IMPORTED_TARGET sdbus-c++)
pkg_check_modules(MPV      REQUIRED IMPORTED_TARGET mpv)

# HermesIpc is optional in dev (host build without buildroot may not have it).
# When available, we use it to generate proxy stubs from canonical XML; when
# not, the controllers fall back to string-based dispatch on raw IProxy.
find_package(HermesIpc QUIET)

qt_standard_project_setup(REQUIRES 6.5)

qt_add_executable(elise
    main.cpp
    core/SystemController.h
    core/SystemController.cpp
    core/PlayerController.h
    core/PlayerController.cpp
    core/NavigationController.h
    core/NavigationController.cpp
    core/WeatherController.h
    core/WeatherController.cpp
    core/settings/SettingsController.h
    core/settings/SettingsController.cpp
    core/settings/SystemInfoController.h
    core/settings/SystemInfoController.cpp
    core/settings/NetworkController.h
    core/settings/NetworkController.cpp
    core/settings/BluetoothController.h
    core/settings/BluetoothController.cpp
    core/settings/AppearanceController.h
    core/settings/AppearanceController.cpp
    core/settings/AudioController.h
    core/settings/AudioController.cpp
    core/settings/OfflineMapsController.h
    core/settings/OfflineMapsController.cpp
    core/GpsController.h
    core/GpsController.cpp
    core/CompassController.h
    core/CompassController.cpp
    core/RoadInfoController.h
    core/RoadInfoController.cpp
    core/SpeechController.h
    core/SpeechController.cpp
    core/components/WavyLine.h
    core/components/WavyLine.cpp
    core/components/LinearIndicatorManager.h
    core/components/LinearIndicatorManager.cpp
    core/orbs/OrbEngine.h
    core/orbs/OrbEngine.cpp
    core/orbs/ThinkingOrb.h
    core/orbs/ThinkingOrb.cpp
)

set_source_files_properties(ui/Keyboard.qml PROPERTIES
    QT_QML_SINGLETON_TYPE TRUE
)
set_source_files_properties(ui/ActionSheet.qml PROPERTIES
    QT_QML_SINGLETON_TYPE TRUE
)
set_source_files_properties(ui/MapBridge.qml PROPERTIES
    QT_QML_SINGLETON_TYPE TRUE
)
set_source_files_properties(ui/Tokens.qml PROPERTIES
    QT_QML_SINGLETON_TYPE TRUE
)
set_source_files_properties(ui/Colours.qml PROPERTIES
    QT_QML_SINGLETON_TYPE TRUE
)
set_source_files_properties(ui/CUtils.qml PROPERTIES
    QT_QML_SINGLETON_TYPE TRUE
)
set_source_files_properties(ui/MaterialSymbols.qml PROPERTIES
    QT_QML_SINGLETON_TYPE TRUE
)
set_source_files_properties(ui/Icons.qml PROPERTIES
    QT_QML_SINGLETON_TYPE TRUE
)
set_source_files_properties(ui/Poi.qml PROPERTIES
    QT_QML_SINGLETON_TYPE TRUE
)
set_source_files_properties(ui/Notifs.qml PROPERTIES
    QT_QML_SINGLETON_TYPE TRUE
)
set_source_files_properties(ui/MaterialSymbolsCodepoints.qml PROPERTIES
    QT_QML_SINGLETON_TYPE TRUE
    # 4k-line codepoint map. Compiling it to C++ via qmlcache balloons to a
    # ~2.6 MB TU that OOM-kills the cross compiler; ship it interpreted instead.
    QT_QML_SKIP_CACHEGEN TRUE
)

qt_add_qml_module(elise
    URI Elise
    VERSION 1.0
    QML_FILES
        ui/Main.qml
        ui/CarMap.qml
        ui/MapSearchBar.qml
        ui/PlayerCard.qml
        ui/WeatherCard.qml
        ui/Popover.qml
        ui/Modal.qml
        ui/ListRow.qml
        ui/NavigationOverlay.qml
        ui/NotificationLayer.qml
        ui/GlobalInputBlocker.qml
        ui/SvgIcon.qml
        ui/Fab.qml
        ui/DragPill.qml
        ui/Menu.qml
        ui/SettingsMenu.qml
        ui/SettingsSidebarItem.qml
        ui/SettingsSidebarHeader.qml
        ui/SettingsPagePerfil.qml
        ui/SettingsPageContas.qml
        ui/SettingsPageVeiculo.qml
        ui/SettingsPageConectividade.qml
        ui/SettingsPageBluetooth.qml
        ui/SoftKeyboard.qml
        ui/Keyboard.qml
        ui/ActionSheet.qml
        ui/MapBridge.qml
        ui/SettingsPageMapasOffline.qml
        ui/CompassRose.qml
        ui/CompassCalibrationModal.qml
        ui/ActionSheetView.qml
        ui/TrackList.qml
        ui/TrackCarousel.qml
        ui/SettingsPageInterface.qml
        ui/SettingsPageSom.qml
        ui/SettingsPageSistema.qml
        ui/SignalBars.qml
        ui/Tokens.qml
        ui/Colours.qml
        ui/Anim.qml
        ui/CAnim.qml
        ui/StyledRect.qml
        ui/StyledText.qml
        ui/MaterialIcon.qml
        ui/Elevation.qml
        ui/FilledSlider.qml
        ui/CUtils.qml
        ui/MaterialSymbols.qml
        ui/MaterialSymbolsCodepoints.qml
        ui/StateLayer.qml
        ui/CustomMouseArea.qml
        ui/ButtonBase.qml
        ui/IconButton.qml
        ui/TextButton.qml
        ui/StyledSwitch.qml
        ui/ToggleRow.qml
        ui/StyledTextField.qml
        ui/StyledRadioButton.qml
        ui/StyledScrollBar.qml
        ui/IconTextButton.qml
        ui/CollapsibleSection.qml
        ui/SectionHeader.qml
        ui/SectionContainer.qml
        ui/AnimLoader.qml
        ui/AnchorAnim.qml
        ui/StyledSlider.qml
        ui/StyledProgressBar.qml
        ui/ConnectedRect.qml
        ui/InfoRow.qml
        ui/StyledFlickable.qml
        ui/VerticalFadeFlickable.qml
        ui/Mask.qml
        ui/SliderRow.qml
        ui/NavRow.qml
        ui/ItemList.qml
        ui/Icons.qml
        ui/Poi.qml
        ui/Notifs.qml
        ui/LoadingIndicator.qml
        ui/SpeedHud.qml
        ui/SpeedLimitSign.qml
        ui/PoiCard.qml
        ui/SpeedCameraAlert.qml
        ui/MarkerStylePicker.qml
        ui/LocationPill.qml
        ui/MapAttribution.qml
        ui/DroppedPin.qml
        ui/DestinationPin.qml
        ui/PoiMarker.qml
        ui/SpeedCameraMarker.qml
        ui/LocationMarker.qml
)

qt_add_resources(elise "elise_icons"
    PREFIX "/icons"
    BASE "icons"
    FILES
        icons/play.svg
        icons/pause.svg
        icons/skip-back.svg
        icons/skip-forward.svg
        icons/search.svg
        icons/bluetooth.svg
        icons/usb.svg
        icons/radio.svg
        icons/chevron-up.svg
        icons/chevron-down.svg
        icons/close.svg
        icons/arrow-straight.svg
        icons/arrow-left.svg
        icons/arrow-right.svg
        icons/music-note.svg
        icons/heart.svg
        icons/refresh.svg
        icons/download.svg
        icons/settings.svg
        icons/user.svg
        icons/accounts.svg
        icons/car.svg
        icons/wifi.svg
        icons/monitor.svg
        icons/volume.svg
        icons/info.svg
        icons/chevron-right.svg
        icons/backspace.svg
        icons/mic.svg
        icons/eye.svg
        icons/eye-off.svg
        icons/lock.svg
        icons/speed-camera.svg
        icons/fuel.svg
        icons/charging.svg
        icons/food.svg
        icons/hospital.svg
        icons/pharmacy.svg
        icons/place.svg
        icons/shopping.svg
        icons/supermarket.svg
        icons/bank.svg
        icons/lodging.svg
        icons/phone.svg
        icons/globe.svg
        icons/star.svg
        icons/clock.svg
        icons/chevron-left.svg
        icons/shift.svg
        icons/home.svg
        icons/work.svg
        icons/cog.svg
        icons/church.svg
        icons/park.svg
        icons/school.svg
        icons/attraction.svg
        icons/beauty.svg
        icons/gym.svg
        icons/plus.svg
        icons/devices.svg
        icons/check.svg
        icons/sliders.svg
        icons/speaker.svg
        icons/mic-fill.svg
        icons/elise-logo.svg
)

target_link_libraries(elise PRIVATE
    Qt6::Core
    Qt6::Gui
    Qt6::Qml
    Qt6::Quick
    Qt6::Svg
    Qt6::Network
    Qt6::Multimedia
    Qt6::Location
    Qt6::Positioning
    Qt6::Sql
    PkgConfig::SDBUS_CPP
    PkgConfig::MPV
)

# Generate the org.hermes.System1 client proxy from the canonical XML.
# Only wired when hermes-ipc is available (Buildroot installs it; pure host
# dev builds without the package skip codegen and rely on the runtime
# string-based proxy in SystemInfoController).
if (HermesIpc_FOUND)
    hermes_ipc_generate(
        TARGET    elise
        INTERFACE org.hermes.System1
        PROXY
    )
endif()

# So qmltyperegistrar's `#include <WavyLine.h>` (and other QML_ELEMENT headers
# under core/components) resolves.
target_include_directories(elise PRIVATE
    ${CMAKE_CURRENT_SOURCE_DIR}/core/components
    ${CMAKE_CURRENT_SOURCE_DIR}/core/orbs
)

# ThinkingOrb draws through its own scene-graph material. qsb compiles these
# once at build time into every shading language the RHI might pick (GLSL ES
# for the Pi, desktop GLSL for a dev run); they land at :/orbs/shaders/*.qsb.
qt_add_shaders(elise "elise_orb_shaders"
    PREFIX "/orbs"
    BASE "core/orbs"
    FILES
        core/orbs/shaders/orb.vert
        core/orbs/shaders/orb.frag
)

# Golden-vector test for the orb engine against upstream's own output. Host
# only — it needs the JSON from the source tree and has no business on the
# image.
if(NOT CMAKE_CROSSCOMPILING)
    enable_testing()
    add_executable(orbs_golden tests/orbs_golden.cpp core/orbs/OrbEngine.cpp)
    target_link_libraries(orbs_golden PRIVATE Qt6::Core)
    target_compile_definitions(orbs_golden PRIVATE
        ORBS_GOLDEN_PATH="${CMAKE_CURRENT_SOURCE_DIR}/third_party/thinking-orbs/orbs-golden.json")
    add_test(NAME orbs_golden COMMAND orbs_golden)

    # Every colour and font size must come from the tokens, or a rebrand stops
    # reaching the component that bypassed them. See tests/ui_tokens.py.
    find_package(Python3 COMPONENTS Interpreter)
    if(Python3_Interpreter_FOUND)
        add_test(NAME ui_tokens COMMAND Python3::Interpreter ${CMAKE_CURRENT_SOURCE_DIR}/tests/ui_tokens.py
                                        ${CMAKE_CURRENT_SOURCE_DIR}/ui)
    endif()

    # Pixel parity of the scene-graph renderer against Chromium's canvas; see
    # the header of tests/orbs_parity.cpp for where the references come from.
    add_executable(orbs_parity tests/orbs_parity.cpp
        core/orbs/OrbEngine.cpp core/orbs/ThinkingOrb.cpp core/orbs/ThinkingOrb.h)
    target_include_directories(orbs_parity PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/core/orbs)
    target_link_libraries(orbs_parity PRIVATE Qt6::Quick Qt6::Qml)
    qt_add_shaders(orbs_parity "orbs_parity_shaders"
        PREFIX "/orbs"
        BASE "core/orbs"
        FILES
            core/orbs/shaders/orb.vert
            core/orbs/shaders/orb.frag
    )

    # Scripted touch for reproducing input bugs on the desktop, loaded into an
    # unmodified elise as a Qt generic plugin; see
    # tools/input-replay/InputReplay.cpp. Never built for the image.
    find_package(Qt6 REQUIRED COMPONENTS GuiPrivate)
    qt_add_plugin(elise_input_replay SHARED PLUGIN_TYPE generic CLASS_NAME InputReplayPlugin)
    target_sources(elise_input_replay PRIVATE tools/input-replay/InputReplay.cpp)
    target_link_libraries(elise_input_replay PRIVATE Qt6::Gui Qt6::GuiPrivate Qt6::Quick)
    set_target_properties(elise_input_replay PROPERTIES
        LIBRARY_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/plugins/generic)
endif()

install(TARGETS elise DESTINATION /usr/bin)
