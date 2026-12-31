"""Breakdowns for the editable armature action in bake_activities.py.

Rotation vectors are in degrees about the three rest-model axes (lateral,
vertical, forward). Local bone bases and mirroring are handled by the baker.
Contacts are solved in Godot after the upstream controls are evaluated.
"""
from math import cos, pi, sin, tau

# Gameplay take, then the controls contributing to it in evaluation order.
STAGES = {
    "jump": ("jump",), "leap": ("leap",),
    "upstairs": ("ascent",), "downstairs": ("descent",),
    "climb": ("climb", "mantle", "grip", "dust"),
    "swim": ("entry", "swim", "exit", "dry"),
    "dive": ("dive",), "splash": ("splash",),
    "bike": ("mount", "bike", "balance", "drive"), "kick": ("kick", "recover"),
    "sit": ("pull", "sit", "settle", "brace"), "eat": ("eat", "savor"),
    "read": ("read", "close", "page"), "rest": ("rest", "stretch"),
    "launch": ("set", "launch"), "finish": ("coast",), "dash": ("rush",),
    "idle": ("idle",), "door": ("door",), "greet": ("wave",),
}
LOOPS = ("ascent", "descent", "climb", "swim", "bike", "eat", "launch", "coast",
         "idle", "rush", "settle", "savor", "drive")


def between(t, start, end):
    u = max(0, min(1, (t-start)/(end-start)))
    return u*u*(3-2*u)


def beat(t, start, apex, end):
    return between(t, start, apex) * (1-between(t, apex, end))


def breakdown(stage, t):
    """Evaluate a control block on the fully posed armature, including both sides."""
    turns = {}
    wave, step = sin(tau*t), cos(tau*t)
    arch = sin(pi*t)
    if stage in ("jump", "leap"):
        bound = float(stage == "leap")
        load = beat(t, 0, .075, .2) * (1-bound)
        reach = beat(t, .08, .34, .72)
        settle = beat(t, .69, .83, 1)
        turns["Waist"] = (2.5*load - 2*reach + 2.8*settle, -2*reach*bound, 0)
        turns["Spine"] = (1.6*load - 2.4*reach + 2*settle, -2.7*reach*bound, 0)
        turns["Chest"] = (-2.8*reach + 1.2*settle, 0, 1.6*bound*reach)
        turns["Neck"] = (2.6*reach - 2*settle, 1.8*bound*reach, 0)
        turns["Head"] = (2*reach + 4*beat(t,.4,.64,.8), 1.4*bound*reach, 0)
        for side, s in (("L", 1), ("R", -1)):
            drive = reach * (s if bound else -1)
            turns["Shoulder_"+side] = (-1.1*reach, 3.3*s*drive, s*(4.1*reach + 2*settle))
            turns["Arm_"+side] = (4*drive + 4*load, 0, 1.7*s*settle)
            turns["Elbow_"+side] = (-3*reach, s*(3*drive - 1.2*settle), 0)
            turns["Wrist_"+side] = (5.5*load - 5*reach + 6.5*settle, -2*s*reach, 0)
    elif stage in ("ascent", "descent", "launch", "coast"):
        lift, drive, open_arm = {
            "ascent": (1.6, 4.1, 1.1), "descent": (-1.0, 2.2, 3.0),
            "launch": (2.2, 5.6, 1.8), "coast": (-1.7, -2.7, 1.1),
        }[stage]
        turns["Chest"] = (lift + .54*cos(2*tau*t), -.45*wave, .62*step)
        turns["Neck"] = (-lift*.66, .6*wave, -.45*step)
        turns["Head"] = ((4.8 if stage == "descent" else -.46*lift) + .44*sin(2*tau*t), 0, 0)
        for side, s in (("L", 1), ("R", -1)):
            turns["Shoulder_"+side] = (0, -drive*.46*wave, open_arm*s - .8*wave)
            turns["Arm_"+side] = (-s*drive*wave, 0, s*open_arm)
            turns["Wrist_"+side] = (2.2*s*step + lift, -.71*wave, 0)
    elif stage in ("climb", "mantle"):
        high = 1 if stage == "climb" else 0
        press = arch*(1-high)
        turns["Waist"] = (-1.8*press, 1.4*wave*high, -.85*wave*high)
        turns["Spine"] = (2.6*press, -1.2*wave*high, 1.4*wave*high)
        turns["Chest"] = (1.9*press, -1.3*wave*high, 0)
        turns["Neck"] = (-1.9*high + 3.5*press, 2.6*step*high, 0)
        turns["Head"] = (-2.4*high + 5.1*press, 2.0*step*high, -.94*wave)
        for side,s in (("L", 1), ("R", -1)):
            turns["Shoulder_"+side] = (-1.2*press, -1.4*wave*high, 2.5*wave*high - 2*s*press)
    elif stage in ("entry", "exit"):
        up = stage == "exit"
        turns["Spine"] = ((3.2 if up else 2.4)*arch, 2*wave, -.8*wave)
        turns["Chest"] = (1.8*arch, -1.3*wave, 1.9*arch)
        turns["Head"] = (-3.2*wave + (2.4 if up else 5.2)*arch, 2.1*wave, -.9*arch)
        for side,s in (("L", 1), ("R", -1)):
            turns["Shoulder_"+side] = (0, -s*3.4*arch, s*2.4*wave)
    elif stage == "dive":
        # Finish the push through the ankles, lead the reach with the
        # collar bones. Keep the two hands in line through the surface.
        load = beat(t, .02, .15, .25)
        lengthen = beat(t, .17, .30, .44)
        slip = beat(t, .29, .43, .61)
        rise = beat(t, .55, .78, .95)
        turns["Spine"] = (2.7*load - 1.7*lengthen, -.81*load, 0)
        turns["Chest"] = (-1.7*load + 2.0*lengthen - .86*rise, .73*load, 0)
        turns["Neck"] = (-2.9*load + 2.3*slip - 3.1*rise, 0, 0)
        turns["Head"] = (1.7*load + 2.4*slip - 4.1*rise, .91*load, 0)
        for side, s in (("L", 1), ("R", -1)):
            turns["Shoulder_"+side] = (0, 2.0*s*load, s*(1.6*load + .84*lengthen))
            turns["Arm_"+side] = (2.1*load - 1.6*lengthen, 0, .5*s*lengthen)
            turns["Wrist_"+side] = (6.1*load - 2.4*lengthen + 2.1*rise, -3.2*s*slip, 0)
            flutter = s * rise * sin(tau*6.2*t - 1.12)
            turns["Ankle_"+side] = (2.9*slip + 2.6*flutter, 0, 0)
            turns["Toe_"+side] = (3.6*slip + 4.4*flutter, 0, 0)
    elif stage == "splash":
        fold = beat(t, 0, .24, .58)
        release = beat(t, .32, .61, .94)
        turns["Spine"] = (2.8*fold - 1.4*release, -2.6*fold, 1.1*fold)
        turns["Head"] = (4.1*fold - 6.0*release, 1.4*fold, -.7*release)
        for side, s in (("L", 1), ("R", -1)):
            turns["Shoulder_"+side] = (-1.2*fold, 1.3*s*fold, s*(1.8*release + 1.6*fold))
            turns["Wrist_"+side] = (-6.2*fold, 7*s*release, 3*s*fold)
            turns["Toe_"+side] = (4.7*release, 0, 0)
    elif stage == "swim":
        turns["Waist"] = (0, -1.1*step, .84*wave)
        turns["Spine"] = (.89*cos(2*tau*t), 1.6*step, -.93*wave)
        turns["Neck"] = (-1.25*cos(2*tau*t), -1.6*step, 1.42*wave)
        for side,s in (("L", 1), ("R", -1)):
            catch = s*sin(tau*t - .41)
            turns["Shoulder_"+side] = (.7*catch, -2.4*wave, 3.1*step)
            turns["Elbow_"+side] = (3.3*catch, -2.5*wave, -2.1*step)
            turns["Wrist_"+side] = (6.7*catch, -2.4*step, 3.4*wave)
            turns["Ankle_"+side] = (s*3*sin(tau*3*t - 1.68), 0, .96*wave)
            turns["Toe_"+side] = (s*3.5*sin(tau*3*t - 2.38), 0, 0)
    elif stage in ("mount", "bike"):
        turn = step if stage == "bike" else 3.1*arch
        rock = wave if stage == "bike" else -2.1*arch
        turns["Waist"] = (.86*rock, -1.12*turn, .91*rock)
        turns["Spine"] = (.39*rock, .83*turn, -.62*rock)
        turns["Chest"] = (.23*wave, 1.18*turn, -.44*rock)
        turns["Neck"] = (-.86*rock, -.51*turn, .71*rock)
        turns["Head"] = ((3.5*arch if stage == "mount" else -.36*rock), -1.02*turn, -.39*rock)
        for side,s in (("L", 1), ("R", -1)):
            turns["Shoulder_"+side] = (s*.87*rock, -.91*turn, .81*turn)
    elif stage == "kick":
        back = beat(t, 0, .37, .61)
        follow = beat(t, .42, .73, 1)
        twist = back - follow
        turns["Waist"] = (1.4*follow, 2*twist, -1.6*back)
        turns["Spine"] = (1.7*back, 2.9*twist, 1.8*follow)
        turns["Chest"] = (-1.3*back, 3.9*twist, 0)
        turns["Neck"] = (2.7*back, -3.6*twist, -.9*follow)
        turns["Head"] = (2.9*back - 5*follow, -3.5*twist, -1.6*follow)
        for side,s in (("L", 1), ("R", -1)):
            turns["Shoulder_"+side] = (1.3*back, -2.4*twist, 2.7*s*arch)
            turns["Arm_"+side] = (s*5.1*twist, -2.5*twist, s*2.1*arch)
            turns["Wrist_"+side] = (s*6.7*twist, -2.8*twist, 3.8*s*follow)
    elif stage == "recover":
        plant = beat(t, .015, .19, .47)
        watch = beat(t, .59, .82, 1)
        turns["Chest"] = (1.8*plant, 1.3*plant - 2.2*watch, -.93*watch)
        turns["Neck"] = (1.8*plant, -2.9*plant, 1.22*watch)
        turns["Head"] = (2.7*plant - 4.6*watch, 2.1*watch, 1.2*plant)
        turns["Shoulder_L"] = (.9*plant, -2.6*plant, 2.8*watch)
        turns["Arm_R"] = (2.6*watch, 1.71*watch, -2.9*watch)
        turns["Wrist_L"] = (-4.8*watch, 3.9*plant, -5.1*watch)
    elif stage == "rush":
        # Pull on the backswing. The wrist trails by one eighth cycle.
        turns["Chest"] = (.95 + .47*cos(2*tau*t), -1.14*wave, .58*step)
        turns["Neck"] = (-1.14, .68*wave, -.43*step)
        turns["Head"] = (-1.1 + .42*sin(2*tau*t), .3*wave, 0)
        for side, s in (("L", 1), ("R", -1)):
            turns["Shoulder_"+side] = (.44*s*step, -.86*wave, .61*s)
            turns["Wrist_"+side] = (2.4*s*sin(tau*t-.79), -.75*step, .42*wave)
    elif stage in ("grip", "drive", "balance"):
        if stage == "grip":
            nod, turn, lean = 3.7*wave, -4.7*step, 1.6*arch
        elif stage == "drive":
            nod, turn, lean = -2.6 + 1.33*cos(2*tau*t), 1.56*step, .86*wave
        else:
            nod, turn, lean = 3.42*t, -4.2*t, -2.2*t
        turns["Chest"] = (lean*.48, turn*.21, .36*lean)
        turns["Neck"] = (.42*nod - lean*.4, turn*.51, -.29*lean)
        turns["Head"] = (.75*nod, turn*.49, -.34*lean)
        turns["Shoulder_L"] = (-.65*lean, .45*turn, .28*lean)
        turns["Shoulder_R"] = (.65*lean, -.25*turn, .31*lean)
    elif stage == "set":
        push = beat(t, .02, .46, .99)
        turns["Spine"] = (1.6 + 2.6*push, -1.49*step, 0)
        turns["Chest"] = (1.4*push, -1.28*step, -.94*wave)
        turns["Head"] = (-2.4 - 1.44*push, 2.1*step, 0)
        for side,s in (("L", 1), ("R", -1)):
            turns["Shoulder_"+side] = (1.2*push, -2.12*wave, s*1.34*arch)
            turns["Arm_"+side] = (s*4*step, 0, s*(2 + 2.8*push))
            turns["Wrist_"+side] = (-s*3.4*step, -1.8*arch, 0)
    elif stage == "idle":
        glance = beat(t, .15, .25, .38) - beat(t, .61, .72, .84)
        turns["Chest"] = (-.58*sin(2*tau*t), .89*glance, .34*wave)
        turns["Neck"] = (.6*step, 1.4*glance, -.53*wave)
        turns["Head"] = (-.93*wave, 1.32*glance, -1.54*glance)
        for side, s in (("L", 1), ("R", -1)):
            turns["Wrist_"+side] = (.88*step, 1.88*s*wave, .91*wave)
            turns["Ear_03_"+side] = (2.4*s*glance, 0, s*1.18*step)
    elif stage == "door":
        lead = beat(t, 0, .26, .59)
        release = beat(t, .48, .71, 1)
        turns["Neck"] = (3.1*lead - 2.8*release, 1.9*lead, .81*release)
        turns["Head"] = (2.2*lead - 3.6*release, -3.7*release, 1.6*lead)
        turns["Shoulder_R"] = (1.4*lead, 2.2*lead, -1.3*release)
        turns["Arm_L"] = (3.6*lead - 3.8*release, 1.5*lead, 2.7*lead)
        turns["Wrist_L"] = (4.3*release, -3.9*lead, 2.24*release)
    elif stage == "wave":
        hello = beat(t, .01, .26, .53)
        flick = sin(4*tau*(t-.36)) * beat(t, .22, .46, .76)
        turns["Neck"] = (2.1*hello, 1.1*arch, .83*step)
        turns["Head"] = (-1.6*wave, -.83*arch, 2.1*hello)
        turns["Ear_03_R"] = (6.1*hello + 3.1*flick, 0, 3.9*flick)
        turns["Ear_03_L"] = (4.6*arch - 2.1*flick, 0, -1.3*hello)
        turns["Elbow_R"] = (-1.9*flick, -3.2*hello, 2.41*flick)
        turns["Wrist_R"] = (-6.1*hello, 8.1*flick, -5.2*flick)
        turns["Thumb_02_R"] = (-2.4*arch, 4.3*hello, 3.7*arch)
    elif stage in ("dust", "dry"):
        shake = sin(tau*t*2.8)*arch
        wet = stage == "dry"
        turns["Head"] = ((-4.4 if wet else 5.6)*arch, 3.6*shake, -2.4*shake)
        for side, s in (("L", 1), ("R", -1)):
            lag = sin(tau*t*2.8 - .85 + .57*s)*arch
            turns["Ear_03_"+side] = (s*4.9*lag, 0, 2.91*shake)
            turns["Shoulder_"+side] = (s*2.3*shake, 1.42*lag, s*1.61*arch)
            turns["Elbow_"+side] = (-1.7*lag, -s*(2.6 if wet else 6.2)*arch, 0)
            turns["Wrist_"+side] = (5.6*lag, 7.2*s*lag, 4.9*shake)
    else:
        # Hands are constrained to the actual rail, cover, page or utensils.
        # Direct the reach upstream so these hard points stay in place.
        notice = beat(t, .17, .31, .43)
        chew = beat(t, .5, .68, .93)
        bow, look, turn, tilt, lift = {
            "pull": (1.2*t, 3.9*t, 3*t, -1.4*t, 1.7*t),
            "sit": (3*arch, 2.4*arch, -.9*wave, .95*wave, -1.5*arch),
            "eat": (.65*step, 1.9*step, -.62*wave, .81*wave, .79*step),
            "read": (1.2*arch, 3.4*arch, -1.9*arch, .72*arch, .84*arch),
            "page": (.51*arch, 1.9*arch, 3.2*wave, -1.5*arch, 1.3*arch),
            "rest": (1.8*arch, -3.6*t, 3.4*t, -2.4*arch, -1.3*arch),
            "brace": (.97*arch, 3.9*arch, 1.4*wave, -.61*arch, -1.2*arch),
            "settle": (.43*wave, -.97*step, 2.0*notice, -.59*notice, -.4*step),
            "savor": (-.39*chew, -2.1*chew, -1.71*chew, 1.8*chew, -.59*chew),
            "close": (1.17*arch, 2.3*arch, -3.6*wave, .91*arch, .95*arch),
            "stretch": (-1.9*arch, -4.1*arch, 2.3*wave, 1.8*arch, 1.8*arch),
        }[stage]
        turns["Spine"] = (bow*.51, turn*.27, tilt*.51)
        turns["Chest"] = (bow*.49, turn*.33, tilt*.49)
        turns["Neck"] = (.28*look - .45*bow, .62*turn, -tilt)
        turns["Head"] = (.72*look, turn, .36*tilt)
        turns["Shoulder_L"] = (0, -.53*lift, lift)
        turns["Shoulder_R"] = (0, .93*lift, -.59*lift)
    return turns
