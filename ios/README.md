# Sensortest für iPhone

Misst gleichzeitig mit der **Frontkamera** den Puls im Gesicht (POS-Verfahren, Gesichtserkennung über Apple Vision) und mit der **Rückkamera** samt Licht den Puls am Finger. Beide Kurven erscheinen live untereinander. Nach dem Stoppen lassen sie sich als CSV teilen, mit Zeitstempel für den Abgleich mit der Webseite.

Technische Erprobung. Kein Medizinprodukt, keine Diagnose. Bilder bleiben auf dem iPhone.

## Voraussetzungen
- iPhone XS/XR oder neuer mit iOS 17 oder neuer (beide Kameras gleichzeitig)
- Mac mit **Xcode 15 oder neuer** (alternativ die App „Swift Playgrounds“ 4.4+ auf dem Mac)
- eine Apple-ID. Ein kostenloses Konto reicht für das eigene iPhone, die App läuft dann 7 Tage und wird danach neu aufgespielt.

## Aufspielen
1. Repo auf den Mac laden (grüner Knopf „Code“ → „Download ZIP“) und entpacken.
2. `ios/Sensortest.swiftpm` doppelklicken. Xcode öffnet das Paket.
3. Oben links auf „Sensortest“ klicken → Ziel „Signing & Capabilities“ → bei **Team** die eigene Apple-ID wählen. Falls die Bundle-ID belegt ist, eine eigene vergeben (z. B. `de.ihrname.sensortest`).
4. iPhone per Kabel anschließen, oben als Ziel auswählen, auf ▶ klicken.
5. Beim ersten Mal am iPhone: Einstellungen → Datenschutz & Sicherheit → **Entwicklermodus** einschalten. Danach unter Allgemein → VPN & Geräteverwaltung dem eigenen Entwicklerzertifikat vertrauen.

## Messen
Das iPhone wie für ein Selfie vor das Gesicht halten, mit dem Zeigefinger der haltenden Hand die Rückkamera und den Blitz abdecken, „Messung starten“, ruhig sitzen und etwa 60 Sekunden halten.
