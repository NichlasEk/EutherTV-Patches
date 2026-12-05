"""Synthesize either of the two EutherTV power melodies."""
import argparse
from math import cos, exp, sin, tau
from pathlib import Path
import struct
import subprocess


def power_sound(power_on):
    """Synthesize a rising neon arpeggio or a descending, detuned power-down."""
    rate = 44100
    notes = ((0.04, 220), (0.17, 330), (0.30, 440), (0.45, 554.37), (0.61, 659.25))
    if not power_on:
        notes = ((0.035, 659.25), (0.17, 493.88), (0.31, 329.63), (0.49, 220))
    length = 1.48 if power_on else 1.26
    pcm = bytearray()
    for i in range(round(rate * length)):
        t = i / rate
        channels = []
        for pan in (-1, 1):
            value = 0.0
            for n, (start, hz) in enumerate(notes):
                delayed_channel = 1 if n % 2 else -1
                stereo_delay = 0.006 if pan == delayed_channel else 0.0
                age = t - start - stereo_delay
                if age <= 0:
                    continue
                env = (1 - exp(-age * 115)) * exp(-age * 5.2)
                phase = tau * hz * (1 + pan * 0.0016) * age
                value += 0.24 * env * sin(phase + 2.4 * exp(-age * 12) * sin(2 * phase))
            # A quiet oscillator sweep below the arpeggio gives each cue a tail.
            glide = 64 * t + 23 * t * t if power_on else 124 * t - 27 * t * t
            value += 0.14 * sin(tau * glide) * (1 - exp(-t * 13)) * exp(-t * 3)
            fade = (1 - cos(3.141592653589793 * min(1, (length - t) / 0.13))) / 2
            channels.append(round(32767 * value * fade))
        pcm.extend(struct.pack('<hh', *channels))
    return subprocess.check_output([
        'ffmpeg', '-v', 'error', '-f', 's16le', '-ar', str(rate), '-ac', '2',
        '-i', 'pipe:0', '-c:a', 'libmp3lame', '-b:a', '192k', '-id3v2_version', '3',
        '-write_xing', '0', '-fflags', '+bitexact', '-f', 'mp3', 'pipe:1'
    ], input=pcm)


def padded_mp3(mp3):
    if mp3[:6] != b'ID3\x03\0\0':
        raise ValueError("Unexpected MP3 ID3 header")
    shifts = (21, 14, 7, 0)
    tag = sum(x << shift for x, shift in zip(mp3[6:10], shifts))
    pad = -len(mp3) % 2048
    tag_size = bytes(((tag + pad) >> s) & 127 for s in shifts)
    return mp3[:6] + tag_size + mp3[10:10 + tag] + bytes(pad) + mp3[10 + tag:]


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("cue", choices=("on", "off"))
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    cue = padded_mp3(power_sound(args.cue == "on"))
    with args.output.open("xb") as handle:
        handle.write(cue)
