"""The spectrum of what raspotify plays, live, with CamillaDSP's EQ over it.

Reads the loopback's output through `loopcap' (~/.asoundrc: dsnoop, shared
with CamillaDSP), and serves a page on http://pi:5006: the spectrum before
the EQ, after it, and the EQ's curve, read from CamillaDSP's GUI
(localhost:5005).  Needs only numpy.
"""

import json
import subprocess
import threading
import time
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

import numpy as np

DEVICE = "loopcap"
RATE = 44100
FFT = 8192  # 5.4 Hz apart: the bass resolved
HOP = 2048  # 21 spectra a second
PORT = 5006
CAMILLA = "http://localhost:5005/api/"
# The page's frequencies: 1/24 octave from 20 Hz to 20 kHz
BANDS = np.geomspace(20, 20000, 240)
PAGE = Path(__file__).with_name("index.html")

latest = {"seq": 0, "levels": None}
changed = threading.Condition()


def band_edges():
    """The FFT bins of each band, between its neighbours' geometric middles."""
    freqs = np.fft.rfftfreq(FFT, 1 / RATE)
    middles = np.sqrt(BANDS[:-1] * BANDS[1:])
    edges = np.concatenate(([BANDS[0] / 1.03], middles, [BANDS[-1] * 1.03]))
    lo = np.searchsorted(freqs, edges[:-1])
    hi = np.searchsorted(freqs, edges[1:])
    # In the bass, bands narrower than the bins hold none: read between bins
    return freqs, lo, hi > lo


def capture():
    """Read the sound, and publish a spectrum every HOP frames."""
    window = np.hanning(FFT)
    # A full-scale sine at 0 dB
    scale = window.sum() / 2
    freqs, lo, has_bins = band_edges()
    while True:
        proc = subprocess.Popen(
            ["arecord", "-q", "-D", DEVICE, "-f", "S32_LE", "-r", str(RATE),
             "-c", "2", "-t", "raw"],
            stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
        buffer = np.zeros(FFT)
        try:
            while True:
                raw = proc.stdout.read(HOP * 8)
                if len(raw) < HOP * 8:
                    break
                frames = np.frombuffer(raw, dtype="<i4").reshape(-1, 2)
                mono = frames.mean(axis=1) / 2**31
                buffer = np.concatenate((buffer[HOP:], mono))
                power = np.abs(np.fft.rfft(buffer * window)) / scale
                # The loudest bin of each band, as an analyser shows a sine
                loudest = np.maximum.reduceat(power, np.minimum(lo, len(power) - 1))
                between = np.interp(BANDS, freqs, power)
                levels = 20 * np.log10(np.where(has_bins, loudest, between) + 1e-10)
                with changed:
                    latest["seq"] += 1
                    latest["levels"] = np.round(np.maximum(levels, -120), 1).tolist()
                    changed.notify_all()
        finally:
            proc.kill()
            proc.wait()
        # The device gone (the loopback reloaded): try again
        time.sleep(2)


def camilla(path, body=None):
    request = urllib.request.Request(
        CAMILLA + path,
        data=json.dumps(body).encode() if body is not None else None,
        headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(request, timeout=3) as response:
        return json.load(response)


def eq_curve():
    """The response in dB of the filters of the pipeline, at BANDS: those
    not bypassed, but the plain gains (the headroom)."""
    config = camilla("getconfig")
    total = np.zeros(len(BANDS))
    names = []
    for step in config.get("pipeline") or []:
        if step.get("type") != "Filter" or step.get("bypassed"):
            continue
        for name in step.get("names", []):
            spec = config["filters"].get(name)
            if not spec or spec.get("type") == "Gain":
                continue
            result = camilla("evalfilter", {"name": name, "config": spec,
                                            "samplerate": RATE, "channels": 2, "volume": 0})
            total += np.interp(np.log(BANDS), np.log(result["f"]), result["magnitude"])
            names.append(name)
    return {"curve": np.round(total, 2).tolist(), "filters": names,
            "title": config.get("description") or ""}


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def send(self, code, kind, data):
        self.send_response(code)
        self.send_header("Content-Type", kind)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        if self.path == "/":
            self.send(200, "text/html; charset=utf-8", PAGE.read_bytes())
        elif self.path == "/bands":
            self.send(200, "application/json", json.dumps(BANDS.round(2).tolist()).encode())
        elif self.path == "/eq":
            try:
                self.send(200, "application/json", json.dumps(eq_curve()).encode())
            except Exception as error:
                self.send(502, "application/json", json.dumps({"error": str(error)}).encode())
        elif self.path == "/events":
            self.send_response(200)
            self.send_header("Content-Type", "text/event-stream")
            self.send_header("Cache-Control", "no-cache")
            self.end_headers()
            seen = 0
            try:
                while True:
                    with changed:
                        changed.wait_for(lambda: latest["seq"] != seen, timeout=5)
                        seen, levels = latest["seq"], latest["levels"]
                    if levels is not None:
                        self.wfile.write(f"data: {json.dumps(levels)}\n\n".encode())
                        self.wfile.flush()
            except (BrokenPipeError, ConnectionResetError):
                pass
        else:
            self.send(404, "text/plain", b"not found")


if __name__ == "__main__":
    threading.Thread(target=capture, daemon=True).start()
    server = ThreadingHTTPServer(("0.0.0.0", PORT), Handler)
    server.daemon_threads = True
    server.serve_forever()
