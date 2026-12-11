#!/usr/bin/env python3
"""Rhythmus-Auswertung der Sensortest-Messdateien (nur Studienteam, verblindet).

Kein Medizinprodukt. Die Einordnung ist nicht validiert und dient nur der
technischen Erprobung. Ergebnisse gehen nicht an Patienten.

Aufruf:
    python3 rhythm.py messung.csv [--png bericht.png]

Liest die CSV der iPhone-App (Spalten kanal, zeit_ms_epoch, rohsignal, gefiltert,
..., rot, gruen, blau) oder der Webseite (ohne Spalte kanal, Kommentarzeile '#').
"""
import argparse
import csv
import sys

import numpy as np
from scipy.interpolate import CubicSpline
from scipy.signal import butter, filtfilt, find_peaks

FS_UP = 240.0  # Zielrate nach Interpolation (Hz)


# ---------------------------------------------------------------- Einlesen
def read_channels(path):
    """Gibt {kanal: (t[s], signal)} zurück. Finger: -log(Rot), Gesicht: gefiltertes POS."""
    with open(path, newline="") as f:
        lines = [l for l in f if not l.startswith("#")]
    rows = list(csv.DictReader(lines))
    if not rows:
        return {}
    out = {}
    if "kanal" in rows[0]:
        groups = {}
        for r in rows:
            # Nur Rohkanäle; die App hängt eigene Zeilen (schlag, rhythmus, abgleich) an
            if r["kanal"] in ("finger", "gesicht"):
                groups.setdefault(r["kanal"], []).append(r)
    else:
        mode = "finger" if "kanal" in rows[0] or rows[0].get("rot") else "gesicht"
        groups = {mode: rows}
    for ch, rs in groups.items():
        t = np.array([float(r["zeit_ms_epoch"]) for r in rs]) / 1000.0
        if ch == "finger" and rs[0].get("rot"):
            x = -np.log(np.maximum(np.array([float(r["rot"]) for r in rs]), 1.0))
        elif ch == "finger":
            x = np.array([float(r["rohsignal"]) for r in rs])
        else:
            x = np.array([float(r["gefiltert"]) for r in rs])
        o = np.argsort(t)
        t, x = t[o], x[o]
        keep = np.concatenate([[True], np.diff(t) > 0])
        out[ch] = (t[keep], x[keep])
    return out


# ---------------------------------------------------------------- Schläge
def bandpass(x, fs, lo=0.5, hi=8.0):
    hi = min(hi, 0.45 * fs)
    b, a = butter(3, [lo / (fs / 2), hi / (fs / 2)], btype="band")
    return filtfilt(b, a, x)


def detect_beats(t, x, settle=4.0):
    """Schlagzeitpunkte am steilsten Anstieg der Pulswelle.

    Rückgabe: Zeiten (s), Qualität je Schlag (0..1), Kurve (tu, y) zur Darstellung.
    """
    t0 = t[0] + settle
    m = t >= t0
    t, x = t[m], x[m]
    if len(t) < 100:
        return np.array([]), np.array([]), (t, x)
    # gleichmäßig auf 240 Hz
    tu = np.arange(t[0], t[-1], 1.0 / FS_UP)
    y = CubicSpline(t, x)(tu)
    y = bandpass(y - np.mean(y), FS_UP)
    # Grundfrequenz für den Mindestabstand
    f = np.fft.rfftfreq(len(y), 1 / FS_UP)
    P = np.abs(np.fft.rfft(y)) ** 2
    band = (f > 0.7) & (f < 3.5)
    f0 = f[band][np.argmax(P[band])]
    period = 1.0 / f0
    # Anstieg = Maximum der ersten Ableitung
    d = np.gradient(y) * FS_UP
    pk, _ = find_peaks(d, distance=int(0.5 * period * FS_UP), prominence=0.3 * np.std(d))
    # parabolische Verfeinerung
    tb = []
    for i in pk:
        if 0 < i < len(d) - 1:
            a, b, c = d[i - 1], d[i], d[i + 1]
            den = a - 2 * b + c
            off = 0.5 * (a - c) / den if den != 0 else 0.0
            tb.append(tu[i] + off / FS_UP)
    tb = np.array(tb)
    # Qualität: Korrelation mit dem Mittel-Schlag
    w0, w1 = int(0.25 * period * FS_UP), int(0.55 * period * FS_UP)
    segs, idx = [], []
    for k, i in enumerate(pk[: len(tb)]):
        if i - w0 >= 0 and i + w1 < len(y):
            s = y[i - w0 : i + w1]
            segs.append((s - s.mean()) / (s.std() + 1e-12))
            idx.append(k)
    q = np.zeros(len(tb))
    if segs:
        S = np.array(segs)
        tmpl = np.median(S, axis=0)
        for k, s in zip(idx, S):
            q[k] = float(np.corrcoef(s, tmpl)[0, 1])
    # Bewegung: große Sprünge in der Rohkurve verwerfen
    raw = CubicSpline(t, x)(tu)
    jump = np.abs(np.gradient(raw)) * FS_UP
    thr = 6 * np.median(jump) + 1e-12
    for k, tt in enumerate(tb):
        j = np.searchsorted(tu, tt)
        lo, hi = max(0, j - int(period * FS_UP)), min(len(tu), j + int(period * FS_UP))
        if np.max(jump[lo:hi]) > thr * 3:
            q[k] = min(q[k], 0.0)
    return tb, q, (tu, y)


# ---------------------------------------------------------------- Merkmale
def rr_from_beats(tb, q, qmin=0.8):
    """RR-Abstände (ms) nur zwischen zwei guten, direkt aufeinanderfolgenden Schlägen."""
    rr, tr = [], []
    for k in range(1, len(tb)):
        if q[k] >= qmin and q[k - 1] >= qmin:
            d = (tb[k] - tb[k - 1]) * 1000
            if 300 < d < 2000:
                rr.append(d)
                tr.append(tb[k])
    return np.array(rr), np.array(tr)


def features(rr):
    if len(rr) < 8:
        return None
    d = np.diff(rr)
    rmssd = float(np.sqrt(np.mean(d**2)))
    med = np.median(rr)
    h, _ = np.histogram(rr, bins=16)
    p = h[h > 0] / h.sum()
    shannon = float(-(p * np.log2(p)).sum() / np.log2(16))
    tp = sum(1 for i in range(1, len(rr) - 1) if (rr[i] - rr[i - 1]) * (rr[i] - rr[i + 1]) > 0)
    tpr = tp / (len(rr) - 2)
    sd1 = float(np.std(d) / np.sqrt(2))
    sd2 = float(np.sqrt(max(2 * np.var(rr) - sd1**2, 0)))
    pac = sum(1 for i in range(len(rr) - 1) if rr[i] < 0.8 * med and rr[i + 1] > 1.15 * med)
    return dict(
        n=len(rr), hf=60000 / np.mean(rr), rmssd=rmssd, nrmssd=rmssd / np.mean(rr),
        pnn50=float(np.mean(np.abs(d) > 50)), shannon=shannon, tpr=tpr,
        sd1=sd1, sd2=sd2, extraschlaege=pac,
    )


def classify(fe):
    """Grobe, NICHT validierte Einordnung (nur Studienteam).

    Schwellen angelehnt an Literatur zu RR-basierter VHF-Erkennung
    (z. B. Dash et al. 2009; McManus et al. 2013): nRMSSD, Shannon-Entropie, TPR.
    """
    if fe is None:
        return "zu wenig saubere Schläge"
    tpr_random = 0.54 < fe["tpr"] < 0.77
    if fe["nrmssd"] > 0.10 and fe["shannon"] > 0.70 and tpr_random:
        return "unregelmäßig (VHF-Verdacht, nicht validiert)"
    if fe["extraschlaege"] >= 1:
        return "einzelne Extraschläge"
    return "regelmäßig"


def windows(rr, tr, tb, q, length=30.0, step=15.0, min_good=0.8):
    """Fenster nur werten, wenn mindestens 80 % der Schläge darin sauber sind."""
    if len(tr) == 0:
        return []
    def one(a, b):
        fe = features(rr[(tr >= a) & (tr < b)])
        mb = (tb >= a) & (tb < b)
        good = float(np.mean(q[mb] >= 0.8)) if mb.any() else 0.0
        cls = classify(fe) if good >= min_good else f"nicht auswertbar ({good:.0%} saubere Schläge)"
        return fe, cls
    out, a = [], tr[0]
    while a + length <= tr[-1] + 1e-6:
        fe, cls = one(a, a + length)
        out.append((a - tr[0], fe, cls))
        a += step
    if not out:
        fe, cls = one(tr[0], tr[-1] + 1e-6)
        out.append((0.0, fe, cls))
    return out


def compare(tf, qf, tg, qg, qmin=0.8):
    """Finger gegen Gesicht: Schläge paaren, Abweichung der Schlagabstände."""
    gf, gg = tf[qf >= qmin], tg[qg >= qmin]
    if len(gf) < 5 or len(gg) < 5:
        return None
    best = max(((np.mean([np.min(np.abs(gg - (x + o))) < 0.1 for x in gf]), o)
                for o in np.arange(-0.6, 0.6, 0.005)))
    o = best[1]
    pairs = [(x, gg[np.argmin(np.abs(gg - (x + o)))]) for x in gf if np.min(np.abs(gg - (x + o))) < 0.1]
    pairs = np.array(pairs)
    if len(pairs) < 4:
        return None
    dp = np.diff(pairs, axis=0) * 1000
    ok = (dp[:, 0] > 300) & (dp[:, 0] < 2000)
    dp = dp[ok]
    diff = np.abs(dp[:, 0] - dp[:, 1])
    return dict(versatz_ms=o * 1000, gepaart=len(pairs), rr_abweichung_median_ms=float(np.median(diff)),
                rr_abweichung_mittel_ms=float(np.mean(diff)),
                r=float(np.corrcoef(dp[:, 0], dp[:, 1])[0, 1]) if len(dp) > 2 else float("nan"))


# ---------------------------------------------------------------- Bericht
def report(path, png=None):
    chans = read_channels(path)
    res = {}
    print(f"Datei: {path}")
    print("Hinweis: technische Erprobung, nicht validiert, nur Studienteam.\n")
    for ch, (t, x) in chans.items():
        tb, q, curve = detect_beats(t, x)
        rr, tr = rr_from_beats(tb, q)
        res[ch] = (tb, q, curve, rr, tr)
        good = float(np.mean(q >= 0.8)) if len(q) else 0.0
        print(f"[{ch}] Schläge {len(tb)}, davon sauber {good:.0%}, RR-Paare {len(rr)}")
        for a, fe, cls in windows(rr, tr, tb, q):
            if fe and not cls.startswith("nicht"):
                print(f"  ab {a:5.1f} s: HF {fe['hf']:.0f}/min, RMSSD {fe['rmssd']:.0f} ms, "
                      f"nRMSSD {fe['nrmssd']:.3f}, Shannon {fe['shannon']:.2f}, TPR {fe['tpr']:.2f}, "
                      f"Extraschläge {fe['extraschlaege']} -> {cls}")
            else:
                print(f"  ab {a:5.1f} s: {cls}")
    if "finger" in res and "gesicht" in res:
        c = compare(res["finger"][0], res["finger"][1], res["gesicht"][0], res["gesicht"][1])
        if c:
            print(f"\nFinger vs. Gesicht: {c['gepaart']} gepaarte Schläge, Versatz {c['versatz_ms']:.0f} ms, "
                  f"Abweichung der Schlagabstände Median {c['rr_abweichung_median_ms']:.0f} ms, "
                  f"Mittel {c['rr_abweichung_mittel_ms']:.0f} ms, r = {c['r']:.2f}")
    if png:
        import matplotlib
        matplotlib.use("Agg")
        import matplotlib.pyplot as plt
        n = len(res)
        fig, ax = plt.subplots(n, 2, figsize=(13, 3.6 * n), squeeze=False)
        for i, (ch, (tb, q, (tu, y), rr, tr)) in enumerate(res.items()):
            t0 = tu[0] if len(tu) else 0
            m = (tu - t0 > 10) & (tu - t0 < 20)
            ax[i, 0].plot(tu[m] - t0, y[m], lw=1)
            for tt, qq in zip(tb, q):
                if 10 < tt - t0 < 20:
                    ax[i, 0].axvline(tt - t0, color="g" if qq >= 0.8 else "r", lw=0.8)
            ax[i, 0].set_title(f"{ch}: Pulswelle 10–20 s, Schlagmarken (grün = sauber)")
            if len(rr) > 2:
                ax[i, 1].scatter(rr[:-1], rr[1:], s=12)
                ax[i, 1].plot([300, 2000], [300, 2000], "k:", lw=0.8)
                lo, hi = np.min(rr) - 100, np.max(rr) + 100
                ax[i, 1].set_xlim(lo, hi); ax[i, 1].set_ylim(lo, hi)
            ax[i, 1].set_title(f"{ch}: Poincaré (RR n gegen RR n+1, ms)")
        fig.suptitle("Sensortest – Rhythmus (Studienteam, nicht validiert)")
        plt.tight_layout()
        plt.savefig(png, dpi=80)
        print(f"\nBild: {png}")
    return res


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("csv")
    ap.add_argument("--png")
    a = ap.parse_args()
    report(a.csv, a.png)
