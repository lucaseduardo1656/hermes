pragma Singleton
import QtQuick

// Maps runtime state to a glyph name from the icon set
// (tools/icons/build_icons.py). Only the helpers Elise needs.
QtObject {
    function getNetworkIcon(strength, isSecure) {
        if (isSecure && strength >= 20) return "wifi-lock";
        if (strength >= 80) return "wifi-full";
        if (strength >= 40) return "wifi-medium";
        if (strength >= 20) return "wifi-low";
        return "wifi-none";
    }

    function getBluetoothIcon(icon) {
        const s = icon || "";
        if (s.includes("headset") || s.includes("headphones")) return "headphones";
        if (s.includes("audio"))    return "speaker";
        if (s.includes("phone"))    return "smartphone";
        if (s.includes("mouse"))    return "mouse";
        if (s.includes("keyboard")) return "keyboard";
        return "bluetooth";
    }

    function getVolumeIcon(volume, isMuted) {
        if (isMuted || volume <= 0) return "volume-off";
        return "volume";
    }

    // Map a notification summary + urgency to a glyph. urgency: 2 = critical.
    function getNotifIcon(summary, urgency) {
        const s = (summary || "").toLowerCase();
        if (s.includes("reboot") || s.includes("reinic")) return "refresh";
        if (s.includes("battery") || s.includes("bateria")) return "power";
        if (s.includes("welcome") || s.includes("bem-vindo")) return "waving-hand";
        if (s.includes("update") || s.includes("atualiza")) return "update";
        if (s.includes("install") || s.includes("instal")) return "download";
        if (s.includes("unable") || s.includes("falha") || s.includes("erro")) return "error";
        if (s.includes("wi-fi") || s.includes("wifi") || s.includes("rede")) return "wifi";
        if (s.includes("bluetooth")) return "bluetooth";
        if (s.includes("rota") || s.includes("route") || s.includes("navega")) return "navigation";
        if (s.includes("file") || s.includes("arquivo")) return "folder";
        if (urgency >= 2) return "warning";
        return "chat";
    }
}
