#!/usr/bin/env python3
"""Counts the flashes, and the movement of the camera, in what tools/comfort_film.gd has filmed.

    python3 tools/comfort_report.py FILM...      (without .rgb nor .csv)

Limits: WCAG 2.3.1, ITU-R BT.1702-3 and Xbox Accessibility Guideline 118. A flash is a pair of opposing changes of
relative luminance of 10 % or more whose darker side is under 0.8, or of saturated red. There may be three in any
second, or more if together they take less than 25 % of the screen (20 % for Xbox), and for WCAG less than 25 % of any
10 degrees of view: here, of any part of a third by a third. It is an aid, not a certified analyser."""
import os
import sys

import numpy as np

W, H, FPS = 160, 90, 60
CONCURRENT = 4  # frames in which changes count as the same one


def swings(value, least, ok):
    """+1 or -1 in the frames in which each pixel completes a change of `least` since its last turning point."""
    out = np.zeros(value.shape, np.int8)
    low, high = value[0].copy(), value[0].copy()
    way = np.zeros(value.shape[1:], np.int8)
    for i in range(1, len(value)):
        now = value[i]
        up = (way <= 0) & (now - low >= least) & ok(low, now)
        down = (way >= 0) & (high - now >= least) & ok(now, high)
        out[i] = up.astype(np.int8) - down.astype(np.int8)
        low = np.where(up | down, now, np.minimum(low, now))
        high = np.where(up | down, now, np.maximum(high, now))
        way = np.where(up, 1, np.where(down, -1, way)).astype(np.int8)
    return out


def most_in_a_second(marks):
    total = np.concatenate([np.zeros((1,) + marks.shape[1:], int), np.cumsum(marks, 0)])
    start = np.maximum(np.arange(len(marks)) + 1 - FPS, 0)
    return total[1:] - total[start]


def together(change, part):
    """Flashes in the worst second, of those in which at least `part` of the area changes at once."""
    share = []
    for way in (1, -1):
        seen = np.stack([(change == way).reshape(len(change), -1)])[0]
        near = np.zeros(seen.shape, bool)
        for back in range(CONCURRENT):
            near[back:] |= seen[:len(seen) - back]
        share.append(near.mean(1))
    turns, last = np.zeros(len(change), int), 0
    for i in range(len(change)):
        for way in (0, 1):
            # When the view turns, as much gets lighter as darker, all the time: only what most of it does counts.
            if share[way][i] >= part and share[way][i] > share[1 - way][i] and last != way + 1:
                turns[i], last = 1, way + 1
                break
    return most_in_a_second(turns).max() / 2, max(share[0].max(), share[1].max())


def flashes(change):
    whole, area = together(change, 0.20)
    each = most_in_a_second(change != 0) >= 7
    fast = each.reshape(len(change), -1).mean(1).max()
    worst, part = 0.0, 0.0
    for y in range(0, H - H // 3 + 1, H // 6):
        for x in range(0, W - W // 3 + 1, W // 6):
            box = (slice(None), slice(y, y + H // 3), slice(x, x + W // 3))
            worst = max(worst, together(change[box], 0.25)[0])
            part = max(part, each[box].reshape(len(change), -1).mean(1).max())
    return whole, area, worst, fast, part


WIDE_PHONE = 2800 / 1280


def report_light(path):
    rgb = np.fromfile(path + ".rgb", np.uint8).reshape(-1, H, W, 3).astype(np.float32) / 255
    linear = np.where(rgb <= 0.04045, rgb / 12.92, ((rgb + 0.055) / 1.055) ** 2.4)
    light = linear @ np.float32([0.2126, 0.7152, 0.0722])
    red = np.maximum(linear[..., 0] - linear[..., 1] - linear[..., 2], 0) * 320
    red = np.where(linear[..., 0] >= 0.8 * np.maximum(linear.sum(-1), 1e-4), red, 0)
    print(f"== {path.split('/')[-1]}: {len(rgb) / FPS:.1f} s")
    for name, change in (("light", swings(light, 0.1, lambda dark, _: dark < 0.8)), ("red", swings(red, 20, lambda a, b: True))):
        whole, area, worst, fast, part = flashes(change)
        bad = whole > 3 or worst > 3 or fast > 0.2 or part > 0.25
        print(f"  {name:5}  whole screen {whole:.1f}/s (most at once {area:4.0%})  worst part {worst:.1f}/s"
              f"  over 3/s by itself: {fast:5.1%} of the screen, {part:5.1%} of a part  {'OVER' if bad else 'ok'}")


def worst(values):
    """The value that 99 % of the frames do not reach, and the largest."""
    values = np.abs(values)
    return f"{np.percentile(values, 99):.1f} ({values.max():.1f})"


def report_camera(path):
    move = np.genfromtxt(path + ".csv", delimiter=",", names=True)
    dt = move["dt"][1:]
    print(f"== {path.split('/')[-1]}: camera, {len(dt) / dt.sum():.0f} frames a second, 99 % of them (most)")
    turn = {k: np.degrees(np.diff(np.unwrap(move[k]))) / dt for k in ("yaw", "pitch", "roll")}
    speed = np.stack([np.diff(move[k]) for k in "xyz"], 1) / dt[:, None]
    # A cut to another view is not a movement.
    cut = np.linalg.norm(speed, axis=1) > 60
    keep = ~(cut | np.roll(cut, 1) | np.roll(cut, -1))
    for k in turn:
        gain = np.diff(turn[k]) / dt[1:]
        print(f"  {k:5}  {worst(turn[k][keep])} deg/s, {worst(gain[keep[1:]])} deg/s2,"
              f" turning (over 20 deg/s) {np.mean(np.abs(turn[k][keep]) > 20):.0%} of the time")
    gain = np.diff(speed, axis=0) / dt[1:, None]
    up = speed[:, 1]
    print(f"  up/down  {worst(up[keep])} m/s, {worst(gain[:, 1][keep[1:]])} m/s2, turns back {np.sum(np.diff(np.sign(np.where(np.abs(up) > 0.05, up, 0))) != 0) / dt.sum():.1f}/s")
    print(f"  along    {worst(np.hypot(speed[:, 0], speed[:, 2])[keep])} m/s, {worst(np.hypot(gain[:, 0], gain[:, 2])[keep[1:]])} m/s2")
    away = np.stack([move[k] - move["p" + k] for k in "xyz"], 1)
    far = np.linalg.norm(away - [0, 2.85, 0], axis=1)
    print(f"  to the player  {far.min():.2f}-{far.max():.2f} m, nearer or farther at {worst((np.diff(far) / dt)[keep])} m/s")
    # In and out: each time that it turns back after moving at least 0.3 m.
    turns, last, way = 0, far[0], 0
    for one in far:
        if way >= 0 and one < last - 0.3 or way <= 0 and one > last + 0.3:
            turns += way != 0
            way = 1 if one > last else -1
            last = one
        elif way * (one - last) > 0:
            last = one
    zoom = np.abs(np.diff(far) / dt)[keep]
    print(f"  zoom     by itself (over 0.5 m/s) {np.mean(zoom > 0.5):.0%} of the time, over 15 m/s in {np.sum(zoom > 15) / dt.sum() * 60:.0f} frames a minute, turns back {turns / dt.sum() * 60:.0f} times a minute,"
          f" near (under 4 m) {np.mean(far < 4.0):.0%}")
    # How much of the width of a wide phone what is seen goes by in a second, in the middle and at the edge.
    half = np.arctan(np.tan(np.radians(move["fov"].max()) / 2) * WIDE_PHONE)
    fast = np.radians(np.percentile(np.abs(turn["yaw"][keep]), 99))
    print(f"  seen     {np.degrees(half * 2):.0f} degrees wide on a phone; in the fastest turn, {fast / 2 / np.tan(half):.2f} screens/s"
          f" in the middle and {fast / np.sin(half * 2):.2f} at the edge")
    print(f"  fov {move['fov'].min():.0f}-{move['fov'].max():.0f}, slow motion {np.mean(move['scale'] < 0.99):.0%} of the time and"
          f" {np.sum(np.diff((move['scale'] < 0.99).astype(int)) > 0)} times, carried {np.mean(move['carried'] > 0):.0%}")


for one in sys.argv[1:]:
    if os.path.getsize(one + ".rgb") > 0:
        report_light(one)
    report_camera(one)
