pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Elise

// Page: Contas — Conta Elise + serviços externos vinculados ao perfil.
// Placeholder content (no auth backend yet), nexus-styled.
VerticalFadeFlickable {
    id: root
    clip: true
    contentWidth: width
    contentHeight: _col.implicitHeight + topMargin + bottomMargin
    topMargin: Tokens.padding.large
    bottomMargin: Tokens.padding.extraLarge

    property bool _sync: false

    ColumnLayout {
        id: _col
        anchors { left: parent.left; right: parent.right; top: parent.top
                  leftMargin: Tokens.padding.large; rightMargin: Tokens.padding.large }
        spacing: Tokens.spacing.extraSmall / 2

        // ── Conta Elise ─────────────────────────────────────────────────────
        SectionHeader { first: true; text: "Conta Elise" }
        NavRow {
            first: true
            label: "Status de login"
            value: "Não autenticado"
        }
        ToggleRow {
            label: "Sincronização"
            checked: root._sync
            onToggled: (checked) => root._sync = checked
        }
        NavRow {
            last: true
            label: "Segurança"
            value: "Senha, autenticação em duas etapas"
        }

        // ── Contas conectadas ───────────────────────────────────────────────
        SectionHeader { text: "Contas conectadas" }
        NavRow {
            first: true
            label: "Spotify"
            value: "Desconectado"
        }
        NavRow {
            label: "YouTube Music"
            value: "Desconectado"
        }
        NavRow {
            last: true
            label: "Google"
            value: "Desconectado"
        }
    }
}
