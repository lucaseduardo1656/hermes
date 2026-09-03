pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Elise

// Page: Veículo — preferências do carro. Placeholder content (no vehicle bus
// backend yet); toggles keep local state so they animate. Nexus-styled.
VerticalFadeFlickable {
    id: root
    clip: true
    contentWidth: width
    contentHeight: _col.implicitHeight + topMargin + bottomMargin
    topMargin: Tokens.padding.large
    bottomMargin: Tokens.padding.extraLarge

    property bool _autoHead:   true
    property bool _ambient:    false
    property bool _lockStart:  true
    property bool _unlockOff:  false
    property bool _laneWarn:   false
    property bool _autoBrake:  false
    property bool _eco:        false

    ColumnLayout {
        id: _col
        anchors { left: parent.left; right: parent.right; top: parent.top
                  leftMargin: Tokens.padding.large; rightMargin: Tokens.padding.large }
        spacing: Tokens.spacing.extraSmall / 2

        // ── Iluminação ──────────────────────────────────────────────────────
        SectionHeader { first: true; text: "Iluminação" }
        ToggleRow {
            first: true
            text: "Faróis automáticos"
            checked: root._autoHead
            onToggled: (checked) => root._autoHead = checked
        }
        ToggleRow {
            text: "Luz ambiente interna"
            checked: root._ambient
            onToggled: (checked) => root._ambient = checked
        }
        NavRow {
            last: true
            label: "Intensidade"
            status: "Médio"
        }

        // ── Travas ──────────────────────────────────────────────────────────
        SectionHeader { text: "Travas" }
        ToggleRow {
            first: true
            text: "Travamento ao iniciar"
            checked: root._lockStart
            onToggled: (checked) => root._lockStart = checked
        }
        ToggleRow {
            last: true
            text: "Destravar ao desligar"
            checked: root._unlockOff
            onToggled: (checked) => root._unlockOff = checked
        }

        // ── Assistência de direção ──────────────────────────────────────────
        SectionHeader { text: "Assistência de direção" }
        ToggleRow {
            first: true
            text: "Aviso de faixa"
            checked: root._laneWarn
            onToggled: (checked) => root._laneWarn = checked
        }
        ToggleRow {
            text: "Frenagem automática"
            checked: root._autoBrake
            onToggled: (checked) => root._autoBrake = checked
        }
        NavRow {
            last: true
            label: "Sensibilidade"
            status: "Padrão"
        }

        // ── Economia de energia ─────────────────────────────────────────────
        SectionHeader { text: "Economia de energia" }
        ToggleRow {
            first: true
            text: "Modo eco"
            checked: root._eco
            onToggled: (checked) => root._eco = checked
        }
        NavRow {
            last: true
            label: "Limite de partida"
            status: "12.0 V"
        }

        // ── Bússola ─────────────────────────────────────────────────────────
        // Magnetometer on the BN-880. A car is a lump of steel with its own
        // permanent field, so the sensor reads a fixed offset that averaging
        // cannot remove — until it is calibrated against a full turn,
        // Compass.valid stays false and the map falls back to GPS course.
        SectionHeader { text: "Bússola" }
        InfoRow {
            first: true
            label: "Sensor"
            value: !Compass.available ? "Não detectado"
                   : Compass.calibrated ? "Calibrada"
                   : "Sem calibração"
            subtext: !Compass.available
                       ? "QMC5883L não encontrado no barramento I2C"
                       : Compass.valid
                           ? "QMC5883L · " + Math.round(Compass.heading) + "°"
                           : "QMC5883L · aguardando calibração"
        }
        NavRow {
            last: true
            enabled: Compass.available
            chevron: !Compass.calibrating
            // While sweeping, say whether the turn is far enough yet. Tapping
            // "concluir" too early no longer ends the sweep — it would produce
            // a confident but wrong heading — so the label has to explain that
            // rather than leave the tap looking broken.
            label: !Compass.calibrating
                     ? "Calibrar bússola"
                     : (Compass.calibrationUsable()
                          ? "Volta suficiente — toque para concluir"
                          : "Gire devagar uma volta completa")
            status: Compass.calibrating
                      ? Math.round(Compass.calibrationProgress * 100) + "%"
                      : (Compass.calibrated ? "Refazer" : "")
            onClicked: {
                if (Compass.calibrating) Compass.finishCalibration()
                else                     Compass.startCalibration()
            }
        }
    }
}
