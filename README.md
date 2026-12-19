# Fabriklicht

Native macOS-Menüleisten-App für die Logitech G513 (046d:c33c) und Factorio-Mod für 2.1.

## Bauen

Mit den macOS Command Line Tools und einem aktuellen macOS-SDK im Repo `zsh build.sh` ausführen. Für lokale Updates auf dem ursprünglichen Mac `zsh build.sh --sign` verwenden. Das Zertifikat dafür liegt im Anmeldeschlüsselbund. Eine Ad-hoc-Signatur kann eine erneute Freigabe erfordern.

## Installieren

Fabriklicht beenden, die App aus `build/` nach Programme kopieren und die ZIP aus `build/` in `~/Library/Application Support/factorio/mods/` installieren. In Steam unter Factorio → Eigenschaften → Allgemein bei Startoptionen `--enable-lua-udp 0` eintragen. Factorio 2.1.10 oder neuer benötigt diese Option für die lokale UDP-Schnittstelle. Factorio danach neu starten. Im Mehrspieler benötigen alle dieselbe Mod. Die Eingabeüberwachung ermöglicht den USB-Zugriff. Bildschirmaufnahme ist nur zur Erkennung des Ladebalkens nötig.

## Datenfluss

`mod/control.lua` sendet alle zwölf Ticks Gesundheit, Schild, Tick und Alarmstatus per UDP an `127.0.0.1:43821`. Forschungsabschlüsse werden ebenfalls direkt an die App gesendet. Die Mod schreibt keine Telemetrie-Dateien. Factorio muss mit `--enable-lua-udp 0` gestartet werden. Die App liest weiterhin `factorio-current.log` ausschließlich zur Schätzung des Ladefortschritts. Die F-Reihe zeigt zuerst Schild, dann Gesundheit. M blinkt bei aktiven Angriffen, Zerstörungen und neuen Feindbasen rot. T blinkt bei Forschungsabschluss acht Sekunden grün.

## Lizenz

Fabriklicht steht unter der [PolyForm Noncommercial License 1.0.0](LICENSE). Die Lizenz erlaubt nichtkommerzielle Nutzung, Änderungen und Weitergabe unter ihren Bedingungen. Kommerzielle Nutzung ist durch diese Lizenz nicht gestattet.
