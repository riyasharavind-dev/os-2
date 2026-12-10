# Phosphor assets

SVGs are from @phosphor-icons/core 2.1.1 (https://github.com/phosphor-icons/core), under the MIT license included here. For version 2.1.1, upstream Regular files use assets/regular/{icon-name}.svg and Fill files use assets/fill/{icon-name}-fill.svg. Embedded copies substitute currentColor for matching OS light or dark foreground colors; path geometry and weight are unchanged.

qml/icons/IconRegistry.qml maps the launcher, controls, notifications, application fallback, and
Control Center actions (Wi-Fi, Bluetooth, airplane mode, hotspot, media, brightness, volume,
edit, settings, power mode, night light, dark mode, battery, and screenshot). The Control Center
uses the upstream Regular weight in both embedded light and dark variants. New assets remain in
the same MIT-licensed Phosphor core 2.1.1 collection and are embedded by `src/shell/shell.qrc`.
