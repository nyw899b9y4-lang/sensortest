# Rhythmus-Auswertung (nur Studienteam)

`rhythm.py` wertet Messdateien der App bzw. Webseite aus: Schlagerkennung am steilsten Anstieg der Pulswelle (240 Hz interpoliert), Qualität je Schlag (Korrelation mit Mittel-Schlag, Bewegung verworfen), Merkmale je 30 s (HF, RMSSD, nRMSSD, pNN50, Shannon-Entropie, TPR, SD1/SD2, Extraschläge) und eine grobe Einordnung. Finger und Gesicht werden Schlag für Schlag verglichen.

**Nicht validiert, kein Medizinprodukt.** Ergebnisse nur verblindet für das Studienteam, nie für Patienten.

    pip install numpy scipy matplotlib
    python3 rhythm.py messung.csv --png bericht.png

Test mit künstlichen Kurven: `python3 synthetisch.py af 60 > af.csv && python3 rhythm.py af.csv`
