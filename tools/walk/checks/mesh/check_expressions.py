"""Assert expression timing on the actual academy, race and furniture takes."""
import argparse
import csv
import json
import re
from pathlib import Path

import numpy as np


def bouts(mask):
    return np.count_nonzero(np.diff(np.r_[0, mask, 0]) > 0)


def verify(path, report):
    a = json.loads(path.read_text())
    n = a["frames"]
    names = a["bones"]
    base = len(names) - a["facial"]
    face = np.fromfile(path.with_suffix(".face"), "<f4").reshape(n, -1, 3) * 1000
    q = np.fromfile(path.with_suffix(".f32"), "<f4").reshape(n, -1)[:, 3:].reshape(n, -1, 4)
    meta = a["metadata"]
    checks = failed = 0

    def check(ok, label, evidence):
        nonlocal checks, failed
        checks += 1
        if not ok:
            print("FAIL", a["slug"], clip, label, evidence)
            failed += 1
        report.writerow((a["slug"], clip, label, int(bool(ok)), evidence))

    def field(name):
        return np.array([row[name] for row in rows])

    def marker(name):
        j = names.index(name) - base
        assert j >= 0
        return face[span, j]

    clip = "rig"
    check(np.isfinite(face).all() and np.isfinite(q).all(), "finite", n)
    check(a["facial"] >= 80, "facial controls", a["facial"])
    links = [j for j, name in enumerate(names) if name.startswith("Sp_") and
             re.search("He_Hair|He_Ear|He_Acc|Ribbon|Robbon|Jacket|Mantle", name)]
    motions = q[:, links, :].astype(float)
    motions /= np.linalg.norm(motions, axis=2, keepdims=True)
    changes = np.abs((motions * motions[:1]).sum(2)).min(0)
    spans = np.degrees(2*np.arccos(changes.clip(0, 1)))
    check(len(links) >= 3 and spans.min() > .05, "all bound passive chains move", round(spans.min(), 4))
    for clip, info in a["clips"].items():
        span = slice(info["start"], info["start"] + info["length"])
        rows = meta[span]
        closure = field("lids").min(axis=1)
        mouth = marker("Mouth_up_01_C")[:, 2] - marker("Mouth_bottom_01_C")[:, 2]
        gaze = marker("Eye_L")[:, 0]
        # Both eyes must track together, apart from the slight blink offset.
        separation = abs(gaze - marker("Eye_R")[:, 0]).max()
        check(separation < .66, "conjugate gaze mm", round(float(separation), 4))
        if clip == "idle":
            count = bouts(closure > .94)
            check(1 <= count <= 4, "automatic closures", count)
            check(np.ptp(gaze) > 5, "saccade excursion mm", round(float(np.ptp(gaze)), 4))
            # Different skins distribute the same closure between
            # the two upper rows. Check both contours on both sides.
            travel = [max(-marker(f"Eye_up_{j:02}_{side}")[:, 2].min() for j in (2, 3, 4, 12, 13, 14))
                      for side in "LR"]
            check(min(travel) > 9, "upper lid travel mm", round(float(min(travel)), 3))
        if clip == "greet":
            corner = marker("Mouth_middle_R")[:, 2].max()
            cheek = marker("Cheek_R")[:, 2].max()
            check(corner > 2.9 and cheek > 1.5 and field("smile")[-1] < .01,
                  "smile corners and cheek mm", [round(float(x), 2) for x in (corner, cheek)])
            check(gaze.min() < -1.95, "look at friend mm", round(float(gaze.min()), 3))
        if clip == "rest":
            hold = (field("elapsed") > .70) & (field("weight") > .999)
            closed = closure[hold] > .985
            check(closed.sum() > 38 and closed[:40].all(), "sleep frames", int(closed.sum()))
            awake = closure[(field("elapsed") > 1.6) & (field("weight") < .86) & (field("weight") > .6)]
            check(len(awake) and awake.min() < .02 and field("smile")[hold].max() > .26,
                  "wake before rise", round(awake.min(), 4) if len(awake) else "missing")
        if clip == "eat":
            # Phase is MealProps.turns_at(elapsed) modulo one in the
            # recorded pose. Count its wraps, including the final docking.
            phase = field("phase")
            turn = np.cumsum(np.diff(phase, prepend=0) < -.5)
            smile = field("smile")
            delivered, chew, relish = [], [], []
            for bite in range(4):
                window = (turn == bite) & (phase >= .31) & (phase <= .36)
                delivered.append(round(float(mouth[window].max(initial=0)), 2))
                window = (turn == bite) & (phase >= .50) & (phase <= .80)
                chew.append(round(float(np.ptp(mouth[window])), 2) if window.any() else 0)
                relish.append(int(np.count_nonzero(window & (closure > .45) & (smile > .5))))
                check(smile[window].max(initial=0) > .3, f"bite {bite+1} smile", smile[window].max(initial=0))
            check(turn[-1] == 4 and min(delivered) > 5 and max(delivered) < 9.5 and bouts(mouth > 5) == 4,
                  "bite peaks mm", delivered)
            check(.9 < min(chew) and max(chew) < 3 and abs(mouth[-1]) < .02 and smile[-1] < .01,
                  "chew travel mm and release", chew)
            check(min(relish[1::2]) > 8 and max(relish[::2]) == 0, "alternating savor frames", relish)
        if clip == "read":
            page = field("opening") > .93
            check(np.ptp(gaze[page]) > 4.7 and np.median(marker("Eye_R")[page, 2]) < -1.35,
                  "page scan excursion mm", round(float(np.ptp(gaze[page])), 3))
        if clip in ("dash", "bank", "launch", "kick", "climb"):
            focused = (field("focus") > .83) & (mouth > 1.8)
            angle = np.degrees(2 * np.arcsin(abs(q[span, names.index("Eyebrow_offset_L"), 2])))
            check(focused.sum() >= 5 and angle.max() > 7, "focus and exertion frames", int(focused.sum()))
        if clip in ("dive", "splash", "plunge", "block"):
            time = field("entry")
            glide = ((time >= .21) & (time <= .62) if clip == "splash" else
                     (time >= .39) & (time <= .79))
            check(glide.sum() > 20 and closure[glide].min() > .98, "sealed underwater frames", int(glide.sum()))
            clear = time > .89
            check(closure[clear].min() < .05 and mouth[clear].max() > 1, "surface release", int(clear.sum()))
        if clip == "swim":
            breaths = (closure < .15) & (mouth > 2.6)
            check(breaths.sum() > 10 and (closure > .96).sum() > 80, "crawl breathing frames", int(breaths.sum()))
        if clip == "gears":
            # Match the settled windows in check_race_acting. Use the eye
            # offsets and ear root rotations actually sent to the skin.
            aim = gaze.reshape(5, 72)[:, 25:].mean(axis=1)
            roots = [names.index("Ear_01_L"), names.index("Ear_01_R")]
            ear = np.degrees(2 * np.arcsin(q[span, roots, 1])).reshape(5, 72, 2)[:, 25:].mean(axis=(1, 2))
            check(aim[3] > 1 and aim[4] < -1 and np.max(abs(aim[:3])) < .2,
                  "look into both bends mm", np.round(aim, 2).tolist())
            check(ear[1] - ear[0] > 2 and ear[0] - ear[2] > 4,
                  "ear release and pin degrees", np.round(ear[:3], 2).tolist())
        if clip == "grid":
            held = field("speed") == 0
            fixed = gaze[held][-10:]
            check(gaze[held].min() < -3 and closure[held].max() > .97 and
                  np.max(abs(fixed)) < .2 and closure[held][-1] < .1,
                  "gate glance, blink and refocus mm", round(float(np.max(abs(fixed))), 3))
        if clip in ("duel", "straight", "inside_pull", "outside_pull") or re.fullmatch(r"near\d+_\d+", clip):
            # The eye excursion should precede the peak turn. Check the sign
            # of the recorded neck + head rotation too (Blender Z is up).
            turn = field("glance")
            yaw = q[span, names.index("Neck"), 3] + q[span, names.index("Head"), 3]
            signs = [1, -1] if clip == "straight" else [np.sign(turn[np.argmax(abs(turn))])]
            if clip in ("inside_pull", "outside_pull"):
                signs = [1 if clip == "inside_pull" else -1]
            for sign in signs:
                peak = int(np.argmax(sign * turn))
                # An overlapping blink attenuates the visible pupil offset.
                # Require actual onset before the head reaches 20% of its
                # excursion, then full eye travel when the head catches up.
                start = max(0, peak - 16)
                lead = (sign * gaze[start:peak] > 1) & (abs(turn[start:peak]) < .2)
                check(lead.any() and sign * gaze[peak] > 3 and sign * yaw[peak] > .01 and
                      abs(gaze[-1]) < .2, "eyes lead turn and refocus",
                      [int(sign), start + int(np.argmax(lead)) if lead.any() else None, peak])
        if clip == "duel":
            follow = slice(75, 115)
            check(1 < -gaze[follow].min() < 1.6 and np.max(abs(turn[follow])) < .01,
                  "peripheral recheck without second head turn mm", round(float(-gaze[follow].min()), 3))
        if clip == "exchange":
            # Constant pace, same neighbour. Measure the brow, ear roots
            # and lips themselves, including the automatic breath layer.
            brow = np.degrees(2 * np.arcsin(abs(q[span, names.index("Eyebrow_offset_L"), 2])))
            ears = sum(np.degrees(np.arcsin(q[span, names.index(f"Ear_01_{side}"), 1])) for side in "LR")
            cheek = marker("Cheek_R")[:, 2]
            check(cheek[51] > .15 and cheek[120] < .03 and ears[51] - ears[120] > 7,
                  "pass then pin ears, degrees", round(float(ears[51] - ears[120]), 2))
            check(brow[120] > 12 and mouth[120] < 1.8 and mouth[136] > 5.6,
                  "clench then chase mm", np.round(mouth[[120, 136]], 2).tolist())
            check(brow[200] > 11 and mouth[200] > 6 and mouth[200] - mouth[-1] > 2,
                  "skill and release mm", np.round(mouth[[200, -1]], 2).tolist())
        if clip == "straight":
            # Two settled windows at 22 m/s, before and during the last
            # 100 m. Compare against this face's own cruising lip gap.
            rise = mouth[600:780].mean() - mouth[380:470].mean()
            check(rise > 2, "final chase breath gain mm", round(float(rise), 3))
        finishes = ("gold", "silver", "photo", "spent", "straight", "slow", "inside", "outside", "long", "late")
        if clip in finishes or clip.startswith("tape"):
            tape = field("dip") > .97
            arch = np.degrees(2 * np.arcsin(abs(q[span, names.index("Eyebrow_offset_L"), 2])))
            # The 14.5 m/s trials use less of the normal speed-based frown.
            # Check for the extra effort above that baseline at every pace.
            minimum = 10 if clip == "slow" or clip.startswith("tape145_") else 11
            effort = arch - np.degrees(.172 * field("focus"))
            check(tape.any() and arch[tape].min() > minimum and effort[tape].min() > 3 and mouth[tape].min() > 4 and
                  closure[tape].max() < .1 and abs(gaze[tape]).max() < .2,
                  "focused at tape, brow degrees", round(float(arch.max()), 2))
        if clip in ("gold", "silver", "photo", "spent"):
            # Measure the moving close-up separately from the stopped salute.
            orbit = (field("remaining") >= .34) & (field("remaining") <= 1.08)
            cheek = marker("Cheek_R")[orbit, 2].max(initial=0)
            amplitude = float(np.ptp(mouth[orbit])) if orbit.any() else 0.
            reaction = cheek < .1 if clip == "spent" else cheek > (1.1 if clip == "gold" else .65)
            check(orbit.sum() >= 43 and amplitude > 2.5 and reaction,
                  "orbit exhale and cheek mm", [round(amplitude, 2), round(float(cheek), 2)])
        if clip in ("gold", "spent", "photo"):
            # The rear chase camera reaches 60 degrees at .483 s and
            # 20 degrees at .617 s. Measure the front before the arc ends.
            remaining = field("remaining")
            front = (remaining > .34) & (remaining < .46)
            exhale = mouth[front].mean()
            check(exhale > (5.8 if clip == "gold" else 4.6), "front exhale mm", round(float(exhale), 2))
            if clip == "photo":
                quarter = (remaining > .55) & (remaining < .61)
                lift = marker("Cheek_R")[:, 2]
                check(gaze[quarter].mean() > 1 and mouth[quarter].mean() < 1.6 and
                      lift[quarter].mean() < .05 and lift[front].mean() > .6 and gaze[front].mean() < 0,
                      "hold through three-quarter, smile at front mm",
                      np.round([gaze[quarter].mean(), lift[front].mean()], 2).tolist())
        if clip in ("photo", "silver"):
            # Same placing and lanes, only the official time gap differs.
            hold = (field("remaining") > .79) & (field("remaining") < .87)
            glance = gaze[hold].mean()
            intake = mouth[hold].mean()
            lift = marker("Cheek_R")[hold, 2].mean()
            caught = glance > 1 and intake < 1.6 and lift < .1
            relieved = glance < 0 and intake > 4 and lift > .2
            check(caught if clip == "photo" else relieved, "initial gaze, breath, cheek mm",
                  np.round([glance, intake, lift], 2).tolist())
        if clip in ("gold", "silver", "photo", "spent") or clip.startswith("victory"):
            rest = field("speed") == 0
            cheek = marker("Cheek_R")[rest, 2]
            lip = marker("Mouth_middle_R")[rest, 2]
            if clip == "spent":
                check(cheek.max() < .1 and lip.max() < .1 and np.ptp(mouth[rest]) > 3,
                      "open mouth recovery mm", round(float(np.ptp(mouth[rest])), 2))
            else:
                happy = closure[rest] > .96
                check(happy.any() and cheek[happy].max() > (1.4 if clip in ("silver", "photo") else 1.9) and
                      lip[happy].max() > 2.4 and cheek[-1] < .1,
                      "closed eye smile, cheek mm", round(float(cheek.max()), 2))
        if clip in ("goal", "resume", "cheer", "pacer", "second", "third") or clip.startswith("wave"):
            cheek = marker("Cheek_L")[:, 2]
            lip = marker("Mouth_middle_L")[:, 2]
            check(cheek.max() > 1.9 and lip.max() > 3.1 and cheek[-1] < .1,
                  "cheer and release, lip mm", round(float(lip.max()), 2))
            if clip.startswith("wave") or clip in ("pacer", "second", "third"):
                cheer = (field("smile") > .89) & (field("speed") < .01)
                excursion = float(np.max(abs(gaze[cheer]))) if cheer.any() else np.inf
                check(excursion < .2, "eyes stay on partner during wave mm", round(excursion, 3))
            if clip == "resume":
                # Movement resumes at tick 27. Allow a quarter second to blend out.
                check(cheek[27] > 1.7 and cheek[42:].max() < .1,
                      "interrupt smile mm", round(float(cheek[42:].max()), 2))
        if clip in ("peer", "answer"):
            toward = gaze * (-1 if clip == "peer" else 1)
            check(toward.max() > 3 and abs(toward[-1]) < .2 and
                  marker("Cheek_L")[toward > 2, 2].max() > .8,
                  "look and smile toward classmate mm", round(float(toward.max()), 2))
    return checks, failed


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("source", type=Path)
    parser.add_argument("--csv", required=True, type=Path)
    args = parser.parse_args()
    paths = sorted(args.source.glob("*.json"))
    with args.csv.open("w", newline="") as file:
        report = csv.writer(file)
        report.writerow(("rig", "clip", "condition", "passed", "value"))
        count = failed = 0
        for path in paths:
            n, bad = verify(path, report)
            count += n
            failed += bad
    print(f"Expression tracks: {count-failed}/{count} passed on {len(paths)} rigs")
    if not paths or failed:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
