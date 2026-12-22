#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 LSyaRE
"""Generates presets/: Presetray's recommended EasyEffects 8.3.3 presets, which the app embeds.

Usage: tools/gen_recommended_presets.py <out-dir> [--check <easyeffects-source-dir>]

Writes <out-dir>/output/<name>.json and <out-dir>/input/<name>.json (generated: replaced on each run).
Every enum key is written explicitly: EasyEffects keeps the previous preset's value for a missing enum
instead of the default. With --check, every key and enum string is compared with the EasyEffects
source (src/<id>_preset.cpp and its kcfg files) and the script exits 1 on any mismatch.
The values started from reports/EasyEffects preset profiles.md and were made stronger after
listening tests: the research's gentle starting points were too subtle to notice.
"""
import glob, html, json, os, re, sys

NEG_INF = -80.01
ROUTING = {k: NEG_INF for k in ("input-to-sidechain", "input-to-link", "sidechain-to-input",
                                "sidechain-to-link", "link-to-input", "link-to-sidechain")}

def common(**kw):
    return {"bypass": False, "input-gain": 0.0, "output-gain": 0.0, **kw}

def band(type_, freq, gain=0.0, q=0.71):
    return {"type": type_, "mode": "RLC (BT)", "slope": "x1", "frequency": float(freq), "gain": float(gain),
            "q": float(q), "width": 4.0, "solo": False, "mute": False}

def equalizer(preamp, bands):
    ch = {f"band{i}": b for i, b in enumerate(bands)}
    return common(**{"input-gain": float(preamp), "mode": "IIR", "num-bands": len(bands), "split-channels": False,
                     "balance": 0.0, "pitch-left": 0.0, "pitch-right": 0.0, "decramp": "Off",
                     "left": ch, "right": json.loads(json.dumps(ch))})

def limiter(threshold=-1.0, lookahead=5.0, attack=5.0, release=10.0):
    return common(**{"mode": "Herm Thin", "oversampling": "True Peak/24 bit", "dithering": "None",
                     "threshold": threshold, "gain-boost": False, "lookahead": lookahead, "attack": attack,
                     "release": release, "stereo-link": 100.0, "sidechain-type": "Internal", "sidechain-preamp": 0.0,
                     "alr": False, "alr-attack": 5.0, "alr-release": 50.0, "alr-knee": 0.0, "alr-knee-smooth": -5.0,
                     **ROUTING})

def sidechain(type_):
    return {"type": type_, "mode": "RMS", "source": "Middle", "stereo-split-source": "Left/Right",
            "preamp": 0.0, "reactivity": 10.0, "lookahead": 0.0}

def compressor(threshold, ratio, attack, release, makeup, knee=-6.0):
    return common(**{"mode": "Downward", "threshold": threshold, "ratio": ratio, "knee": knee, "attack": attack,
                     "release": release, "hold": 0.0, "release-threshold": NEG_INF, "makeup": makeup,
                     "boost-threshold": -72.0, "boost-amount": 6.0, "dry": NEG_INF, "wet": 0.0,
                     "dry-wet-balance": 100.0, "stereo-split": False, "hpf-mode": "Off", "lpf-mode": "Off",
                     "hpf-frequency": 10.0, "lpf-frequency": 20000.0, "sidechain": sidechain("Feed-forward"),
                     **ROUTING})

def gate(threshold, reduction, attack, release, hold=0.0, hysteresis=False):
    return common(**{"curve-threshold": threshold, "curve-zone": -6.0, "hysteresis": hysteresis,
                     "hysteresis-threshold": -12.0, "hysteresis-zone": -6.0, "reduction": reduction,
                     "attack": attack, "release": release, "hold": hold, "makeup": 0.0, "dry": NEG_INF, "wet": 0.0,
                     "dry-wet-balance": 100.0, "stereo-split": False, "hpf-mode": "Off", "lpf-mode": "Off",
                     "hpf-frequency": 10.0, "lpf-frequency": 20000.0, "sidechain": sidechain("Internal"), **ROUTING})

def highpass(freq):
    return common(**{"type": "High-pass", "mode": "RLC (BT)", "slope": "x2", "equal-mode": "IIR", "decramp": "Off",
                     "frequency": float(freq), "width": 4.0, "gain": 0.0, "quality": 0.0, "balance": 0.0})

def autogain(target):
    return common(**{"target": float(target), "silence-threshold": -70.0, "maximum-history": 15,
                     "force-silence": False, "reference": "Geometric Mean (MSI)"})

def rnnoise():
    return common(**{"use-standard-model": True, "model-name": "", "enable-vad": False, "vad-thres": 50.0,
                     "wet": 0.0, "release": 20.0})

def deesser(f1, f2, threshold, f2_q=1.5):
    return common(**{"mode": "Split", "detection": "RMS", "threshold": threshold, "ratio": 3.0, "laxity": 15,
                     "makeup": 0.0, "f1-freq": float(f1), "f2-freq": float(f2), "f1-level": 0.0, "f2-level": 12.0,
                     "f2-q": f2_q, "sc-listen": False})

def mb_band(i, split, enabled, attack, release, threshold, ratio, knee):
    b = {"compressor-enable": True, "solo": False, "mute": False, "attack-time": attack, "release-time": release,
         "hold-time": 0.0, "attack-threshold": threshold, "release-threshold": NEG_INF, "ratio": ratio,
         "knee": knee, "makeup": 0.0, "compression-mode": "Downward", "sidechain-type": "Internal",
         "sidechain-mode": "RMS", "sidechain-source": "Middle", "stereo-split-source": "Left/Right",
         "sidechain-lookahead": 0.0, "sidechain-reactivity": 10.0, "sidechain-preamp": 0.0,
         "sidechain-custom-lowcut-filter": False, "sidechain-custom-highcut-filter": False,
         "sidechain-lowcut-frequency": 10.0, "sidechain-highcut-frequency": 20000.0,
         "boost-threshold": -72.0, "boost-amount": 6.0}
    if i > 0:
        b["enable-band"], b["split-frequency"] = enabled, float(split)
    return b

def multiband_laptop():
    splits = [None, 250, 1250, 5000, 8000, 12000, 16000, 19000]
    bands = {"band0": mb_band(0, None, True, 150.0, 300.0, -16.0, 5.0, -12.0)}
    for i in range(1, 8):
        bands[f"band{i}"] = mb_band(i, splits[i], i <= 3, 20.0, 150.0, -18.0, 2.5, -6.0)
    return common(**{"input-gain": -6.0, "compressor-mode": "Modern", "envelope-boost": "None",
                     "slope": "48 dB/oct", "dry": NEG_INF, "wet": 0.0, "dry-wet-balance": 100.0,
                     "stereo-split": False, **ROUTING, **bands})

def bass_enhancer(amount=6.0, harmonics=10.0, scope=180.0, floor=10.0, floor_active=True):
    return common(**{"amount": amount, "harmonics": harmonics, "scope": scope, "floor": floor,
                     "floor-active": floor_active, "blend": 0.0})

def stereo_widen(base):
    return common(**{"mode": "LR > LR (Stereo Default)", "balance-in": 0.0, "balance-out": 0.0, "softclip": False,
                     "mutel": False, "muter": False, "phasel": False, "phaser": False, "side-level": 0.0,
                     "middle-level": 0.0, "side-balance": 0.0, "middle-panorama": 0.0, "stereo-base": base,
                     "delay": 0.0, "sc-level": 1.0, "stereo-phase": 0.0, "dry": -100.0, "wet": 0.0})

def loudness(volume):
    return common(**{"volume": volume, "std": "ISO226-2023", "mode": "FFT", "fft": "4096",
                     "iir-approximation": "Normal", "clipping": False, "clipping-range": 6.0, "compensate": False})

def crossfeed(fcut, feed):
    return common(fcut=fcut, feed=feed)

def preset(kind, chain):
    body = {"blocklist": [], "plugins_order": [f"{name}#0" for name, _ in chain]}
    for name, cfg in chain:
        body[f"{name}#0"] = cfg
    return {kind: body}

# Stronger than the research's gentle starting points, which were too subtle to hear. Preamps
# stay near the -3 dB of the user's own presets; the final limiter catches the overlap of the boosts.
OUTPUT = {
    "Neutral": [("limiter", limiter())],
    "Bass Boost": [("bass_enhancer", bass_enhancer(6.0, 8.5, 100.0, 20.0, False)),  # as in the user's "Bass"
                   ("equalizer", equalizer(-4, [band("Lo-shelf", 100, 8), band("Bell", 50, 3, 1.0)])),
                   ("limiter", limiter())],
    "Gentle V": [("equalizer", equalizer(-3, [band("Lo-shelf", 105, 5), band("Bell", 1000, -1.5, 0.7),
                                              band("Hi-shelf", 6000, 4)])), ("limiter", limiter())],
    "Electronic Bass": [("bass_enhancer", bass_enhancer(5.0, 8.5, 90.0, 20.0, False)),
                        ("equalizer", equalizer(-4, [band("Lo-shelf", 80, 7), band("Bell", 45, 3, 1.2),
                                                     band("Hi-shelf", 10000, 3)])), ("limiter", limiter())],
    "Warm": [("equalizer", equalizer(-2, [band("Lo-shelf", 150, 3.5), band("Bell", 3000, -2, 1.0),
                                          band("Hi-shelf", 10000, 1)])), ("limiter", limiter())],
    "Bright": [("equalizer", equalizer(-3, [band("Bell", 3000, 1.5, 1.0), band("Hi-shelf", 6000, 4)])),
               ("limiter", limiter())],
    "Low Volume": [("loudness", loudness(-30.0)), ("limiter", limiter())],
    "Movie Night": [("equalizer", equalizer(-2, [band("Hi-pass", 40), band("Bell", 250, -2.5, 1.0),
                                                 band("Bell", 2500, 4, 0.8)])),
                    ("compressor", compressor(-30.0, 4.0, 15.0, 250.0, 6.0)), ("limiter", limiter())],
    "Spoken Word": [("equalizer", equalizer(-2, [band("Hi-pass", 100), band("Bell", 250, -3, 1.0),
                                                 band("Bell", 3000, 4, 0.8)])),
                    ("compressor", compressor(-28.0, 4.0, 8.0, 120.0, 5.0)), ("autogain", autogain(-14)),
                    ("limiter", limiter())],
    "Laptop Speakers": [("filter", highpass(120)), ("bass_enhancer", bass_enhancer(10.0)),
                        ("multiband_compressor", multiband_laptop()), ("stereo_tools", stereo_widen(0.3)),
                        ("limiter", limiter())],
    "Gaming": [("equalizer", equalizer(-2, [band("Lo-shelf", 120, -5), band("Bell", 3000, 5, 1.0),
                                            band("Bell", 6000, 3, 2.0)])), ("limiter", limiter())],
    "Headphone Crossfeed": [("crossfeed", crossfeed(700, 6.0)), ("limiter", limiter())],
}

def mic_limiter(threshold):
    return limiter(threshold, lookahead=2.0, attack=2.0, release=4.0)

INPUT = {
    "Clear Call": [("filter", highpass(100)), ("rnnoise", rnnoise()), ("gate", gate(-50.0, -12.0, 5.0, 250.0)),
                   ("equalizer", equalizer(0, [band("Bell", 300, -2, 1.0), band("Bell", 3000, 2, 0.9)])),
                   ("compressor", compressor(-20.0, 3.0, 15.0, 200.0, 3.0)), ("limiter", mic_limiter(-1.5))],
    "Podcast Voice": [("filter", highpass(80)), ("rnnoise", rnnoise()), ("gate", gate(-50.0, -8.0, 5.0, 250.0)),
                      ("equalizer", equalizer(0, [band("Bell", 220, -2, 1.0), band("Bell", 350, -2, 1.0),
                                                  band("Bell", 3500, 2, 0.9), band("Hi-shelf", 10000, 1.5)])),
                      ("compressor", compressor(-18.0, 3.0, 15.0, 200.0, 3.0)),
                      ("deesser", deesser(4000, 8000, -22.0)), ("limiter", mic_limiter(-1.5))],
    "Stream Chat": [("filter", highpass(100)), ("rnnoise", rnnoise()),
                    ("gate", gate(-45.0, -20.0, 4.0, 250.0, hysteresis=True)),
                    ("equalizer", equalizer(0, [band("Bell", 300, -2, 1.0), band("Bell", 3000, 2, 0.9)])),
                    ("compressor", compressor(-22.0, 4.0, 10.0, 150.0, 4.0)),
                    ("deesser", deesser(4000, 6000, -24.0)), ("limiter", mic_limiter(-1.0))],
    "Noisy Room": [("filter", highpass(120)), ("rnnoise", rnnoise()),
                   ("gate", gate(-45.0, -25.0, 5.0, 300.0, hold=50.0)),
                   ("equalizer", equalizer(0, [band("Bell", 2800, 2, 0.9)])),
                   ("compressor", compressor(-20.0, 3.0, 15.0, 200.0, 3.0)), ("limiter", mic_limiter(-1.5))],
}


def check(ee_src):
    """Every key must appear in the effect's preset loader, every enum string in its kcfg labels."""
    problems = 0
    for table in (OUTPUT, INPUT):
        for name, chain in table.items():
            for pid, cfg in chain:
                literals = set(re.findall(r'"([a-z0-9-]+)"', open(f"{ee_src}/src/{pid}_preset.cpp").read()))
                labels = set()
                for k in glob.glob(f"{ee_src}/src/contents/kcfg/easyeffects_db_{pid}*.kcfg"):
                    for m in re.finditer(r'Labels" type="StringList">\s*<default>(.*?)</default>', open(k).read(), re.S):
                        labels |= set(html.unescape(m.group(1)).split(","))
                def walk(obj, path):
                    nonlocal problems
                    for key, v in obj.items():
                        if re.fullmatch(r"band\d+|left|right", key):
                            walk(v, path + [key])
                            continue
                        if key not in literals and key not in ("bypass", "input-gain", "output-gain"):
                            print(f"{name}: {pid} unknown key {'/'.join(path + [key])}")
                            problems += 1
                        if isinstance(v, dict):
                            walk(v, path + [key])
                        elif isinstance(v, str) and key != "model-name" and v not in labels:
                            print(f"{name}: {pid} bad enum {key}={v!r}")
                            problems += 1
                walk(cfg, [])
    print("problems:", problems)
    return problems == 0

def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    out = sys.argv[1]
    if "--check" in sys.argv and not check(sys.argv[sys.argv.index("--check") + 1]):
        sys.exit(1)
    for kind, table in (("output", OUTPUT), ("input", INPUT)):
        os.makedirs(os.path.join(out, kind), exist_ok=True)
        for name, chain in table.items():
            with open(os.path.join(out, kind, name + ".json"), "w") as f:
                json.dump(preset(kind, chain), f, indent=4, sort_keys=True)
                f.write("\n")
            print("wrote", os.path.join(out, kind, name + ".json"))

if __name__ == "__main__":
    main()
