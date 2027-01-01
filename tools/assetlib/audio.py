"""The music and the sounds of the TPS demo, cut to what the game needs. ffmpeg reads and writes them."""
import shutil
import subprocess

import numpy as np
from scipy import signal

from .surfaces import music_import, sound_import

RATE = 44100
#: Beats of each track, measured on the recording: seconds of the first one, of a bar, and how many bars there are.
LEVEL, MENU = "level/level_music.ogg", "menu/menu_intro_music.ogg"
BARS = {LEVEL: (0.032, 84.19556 / 27), MENU: (0.026, 96.03776 / 24)}
#: Parts of them that go round and round: the track, the first bar and the one after the last.
LOOPS = {
    "level_low": (LEVEL, 3, 15), "level_high": (LEVEL, 15, 27),
    "menu_strings": (MENU, 12, 16), "menu_return": (MENU, 16, 24), "menu_theme": (MENU, 1, 9),
}
#: A bit before the beat, so that its attack is whole.
EARLY = 0.012
#: The end of a loop turns into what came before its beginning.
BLEND = 0.25
#: The sounds: file, where it starts and how long it is, in seconds.
SOUNDS = {
    "door": ("door/open_close.wav", 0.0, 2.2),
    "robot_shot": ("enemies/red_robot/audio/shoot.wav", 0.045, 1.0),
    "robot_hit": ("enemies/red_robot/audio/hit.wav", 0.0, 0.55),
    "robot_charge": ("enemies/red_robot/audio/charge.wav", 0.02, 1.9),
    "robot_step": ("enemies/red_robot/audio/walk.wav", 0.14, 0.38),
    "robot_blast": ("enemies/red_robot/audio/explosion.wav", 0.0, 3.0),
    "step": ("player/audio/step.wav", 0.0, 0.3),
    "land": ("player/audio/land.wav", 0.0, 0.45),
    "shot_end": ("player/bullet/bullet_explode.wav", 0.0, 1.2),
}
#: Under this there is nothing that a phone or most speakers can play, only a loss of volume.
LOWEST = 45.0
PEAK = 0.89


def read(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ac", "2", "-ar", str(RATE), "-"],
                         check=True, capture_output=True).stdout
    return np.frombuffer(raw, np.float32).reshape(-1, 2).astype(float)


def write(samples, path, *options):
    """The same input gives the same file."""
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ac", str(samples.shape[1]), "-ar", str(RATE),
                    "-i", "-", "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", *options, path],
                   check=True, input=samples.astype(np.float32).tobytes())


def loop(track, name, first, last):
    start, bar = BARS[name]
    begin, end = (round((start + bar * at - EARLY) * RATE) for at in (first, last))
    count = round(BLEND * RATE)
    # The last bar can go a little beyond the end of the track.
    track = np.pad(track, ((0, max(end - len(track), 0)), (0, 0)))
    samples = track[begin:end].copy()
    turn = np.linspace(0.0, np.pi / 2.0, count)[:, None]
    samples[-count:] = samples[-count:] * np.cos(turn) + track[begin - count:begin] * np.sin(turn)
    # The tracks are as loud as they can be, and encoding them again needs some room.
    return samples * 0.7


def sound(samples, start, seconds):
    """In mono: the game places it in the room."""
    mono = samples.mean(1)[round(start * RATE):round((start + seconds) * RATE)]
    mono = signal.sosfilt(signal.butter(2, LOWEST, "highpass", fs=RATE, output="sos"), mono)
    head, tail = 64, round(min(seconds * 0.3, 0.5) * RATE)
    mono[:head] *= np.linspace(0.0, 1.0, head)
    mono[-tail:] *= np.linspace(1.0, 0.0, tail) ** 2
    return (mono / np.abs(mono).max() * PEAK)[:, None]


def build(tps, folder, log):
    folder.mkdir(parents=True, exist_ok=True)
    # As it was published, bit for bit.
    whole = folder / "menu_music.ogg"
    shutil.copyfile(tps / MENU, whole)
    music_import(whole)
    tracks = {name: read(tps / name) for name in BARS}
    for title, (name, first, last) in LOOPS.items():
        path = folder / f"{title}.ogg"
        write(loop(tracks[name], name, first, last), path, "-c:a", "libvorbis", "-q:a", "3")
        music_import(path)
    for title, (name, start, seconds) in SOUNDS.items():
        path = folder / f"{title}.wav"
        write(sound(read(tps / name), start, seconds), path, "-c:a", "pcm_s16le")
        sound_import(path)
    log(f"audio: {sum(f.stat().st_size for f in folder.iterdir() if f.suffix in ('.ogg', '.wav')) / 1e6:.1f} MB")
