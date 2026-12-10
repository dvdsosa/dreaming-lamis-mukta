#!/usr/bin/env python3
"""Generate the README demo GIF for dreaming-lamis-mukta (illustration, made-up data).

Three acts, as the skill really works in «intermediate» mode:
  1. 03:00, while you sleep: new session text only, secrets masked, Claude reads read-only,
     applies only new memories you stated yourself, backs up first, leaves the rest pending.
  2. The proposal: every change with its origin (you or Claude) and its evidence.
  3. Next morning: "review the dreaming"; Claude asks point by point and applies what you approve.

Usage (macOS, uses the system SF fonts):
  python3 make-demo-gif.py frames/
  ffmpeg -framerate 15 -i frames/f%04d.png -vf palettegen=max_colors=96:stats_mode=diff pal.png
  ffmpeg -framerate 15 -i frames/f%04d.png -i pal.png -lavfi paletteuse=dither=none:diff_mode=rectangle -loop 0 images/demo.gif
"""
import os, sys
from PIL import Image, ImageDraw, ImageFont

OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
W, H, FPS = 1280, 640, 15
MONO = '/System/Library/Fonts/SFNSMono.ttf'
SANS = '/System/Library/Fonts/SFNS.ttf'

def font(path, size, bold=False):
    f = ImageFont.truetype(path, size)
    if bold:
        try:
            f.set_variation_by_name('Bold')
        except Exception:
            pass
    return f

f_title = font(SANS, 28, True)
f_sub = font(SANS, 17)
f_pill = font(SANS, 16, True)
f_bar = font(SANS, 15)
f_mono = font(MONO, 18)
f_monob = font(MONO, 18, True)
f_file = font(MONO, 16)
f_desc = font(SANS, 16)
f_tag = font(SANS, 13, True)
f_head = font(SANS, 13)

BG = (15, 16, 20); TERM = (24, 26, 32); BAR = (36, 39, 48)
WHITE = (230, 232, 238); GREY = (140, 145, 158); ORANGE = (222, 118, 84)
GREEN = (110, 190, 90); PURPLE = (160, 140, 235); AMBER = (230, 170, 60)
LIGHT = (250, 250, 251); LBAR = (232, 233, 236); LINE = (222, 223, 227); DARK = (40, 42, 50)

# ── Acts: (start second, label, bar text, lines) ──────────────────────────────
# A line is (t, text, color, bold, indent[, 'type'[, reply_t, reply_text]]).
# 'type' lines are typed char by char; a reply is appended in green at reply_t.
ACT1 = [
    (0.4, '03:00 · nightly dreaming · mode «intermediate»', PURPLE, True, 0),
    (1.3, '● thesis · 3 new sessions since yesterday', ORANGE, True, 0),
    (1.9, '└ only the new text · secrets → [SECRET-MASKED]', GREY, False, 1),
    (2.8, '● Claude reads them, read-only, with subagents', ORANGE, True, 0),
    (3.4, '└ proposal: 4 changes, each with its evidence', GREY, False, 1),
    (4.4, '✓ 1 applied: a new memory you stated yourself', GREEN, True, 0),
    (4.9, '└ backup first + SHA-256 manifest', GREY, False, 1),
    (5.8, '○ 3 changes wait for your review', AMBER, True, 0),
    (6.7, '● weekly: cross-project review (only proposes)', PURPLE, False, 0),
]
ACT2 = [
    (0.3, '# Dreaming proposal · thesis · 11 Dec', WHITE, True, 0),
    (1.0, '1 create supervisor.md    from you  ✓', GREEN, True, 0),
    (1.4, '└ «she wants Results first» · 10 Dec', GREY, False, 1),
    (2.0, '2 update deadline.md      from you', WHITE, True, 0),
    (2.4, '└ «the deadline moved to 15 Jan» · 10 Dec', GREY, False, 1),
    (3.0, '3 merge  style-*.md       from Claude', WHITE, True, 0),
    (3.4, '└ two notes say the same thing', GREY, False, 1),
    (4.0, '4 create overleaf.md      from Claude', WHITE, True, 0),
    (4.4, '└ Claude\'s idea, not a decision of yours', GREY, False, 1),
    (5.3, '○ intermediate: 1 applied, 3 wait for you', AMBER, True, 0),
]
ACT3 = [
    (0.0, '> review the dreaming', WHITE, False, 0, 'type'),
    (1.4, 'Overnight I added supervisor.md (from you).', WHITE, False, 0),
    (1.8, '└ 3 changes wait. One at a time:', GREY, False, 1),
    (2.8, '1/3 deadline.md · 15 Dec → 15 Jan', ORANGE, True, 0),
    (3.2, '└ you said so on 10 Dec. Update? (recommended)', GREY, False, 1),
    (4.4, '> yes', WHITE, False, 0, 'type', 5.0, '✓ deadline.md updated'),
    (6.0, '2/3 merge 2 style notes → writing-style.md', ORANGE, True, 0),
    (6.4, '└ they repeat each other. Merge? (recommended)', GREY, False, 1),
    (7.6, '> yes', WHITE, False, 0, 'type', 8.2, '✓ merged'),
    (9.2, '3/3 Claude\'s idea, not yours: overleaf.md', ORANGE, True, 0),
    (9.6, '└ "draft the paper in Overleaf". Save it?', GREY, False, 1),
    (10.8, '> no', WHITE, False, 0, 'type', 11.3, '✓ discarded'),
    (12.2, '✓ Done · backup kept · proposal → reviewed/', GREEN, True, 0),
]
A2, A3 = 8.6, 15.4
ACTS = [
    (0.0, '03:00 · while you sleep', 'launchd · 03:00 · nightly job', ACT1),
    (A2, 'A proposal with evidence', 'proposals/thesis-2026-12-11.md', ACT2),
    (A3, 'Next morning · you decide', 'claude · thesis · next morning', ACT3),
]
TOTAL = A3 + 16.5

# ── Memory folder state over time ─────────────────────────────────────────────
def files_at(t):
    files = [
        ['user-profile.md', 'PhD student, marine ecology', None],
        ['deadline.md', 'Paper deadline: 15 Dec', None],
        ['style-dashes.md', 'No em dashes', None],
        ['style-emails.md', 'No em dashes, short emails', None],
    ]
    if t >= 4.4:
        files.append(['supervisor.md', 'Wants Results first', 'new'])
    if t >= A3 + 5.0:
        files[1] = ['deadline.md', 'Paper deadline: 15 Jan', 'updated']
    if t >= A3 + 8.2:
        files[2] = ['writing-style.md', 'No em dashes, short emails', 'merged']
        del files[3]
    return files

def footer_at(t):
    if t >= A3 + 5.0:
        return 'backup-thesis-memory-2026-12-11  ✓'
    if t >= 4.9:
        return 'backups/thesis/…_0300 · SHA-256 manifest ✓'
    return None

TAGCOL = {'new': (70, 160, 70), 'updated': (200, 140, 30), 'merged': (110, 95, 210)}
TAGBG = {'new': (232, 246, 228), 'updated': (252, 243, 222), 'merged': (238, 235, 252)}

def lights(d, x, y):
    for i, c in enumerate([(255, 95, 86), (255, 189, 46), (39, 201, 63)]):
        d.ellipse((x + i * 22, y, x + i * 22 + 12, y + 12), fill=c)

def window(d, box, bg, barbg):
    d.rounded_rectangle(box, 14, fill=bg)
    d.rounded_rectangle((box[0], box[1], box[2], box[1] + 42), 14, fill=barbg)
    d.rectangle((box[0], box[1] + 28, box[2], box[1] + 42), fill=barbg)
    lights(d, box[0] + 16, box[1] + 15)

def frame(t):
    im = Image.new('RGB', (W, H), BG)
    d = ImageDraw.Draw(im)
    d.text((32, 22), 'dreaming-lamis-mukta', font=f_title, fill=WHITE)
    tw = d.textlength('dreaming-lamis-mukta', font=f_title)
    d.text((32 + tw + 18, 32), 'Claude Code memory that consolidates while you sleep.', font=f_sub, fill=GREY)

    act = max(i for i, a in enumerate(ACTS) if t >= a[0])
    start, _, bar, lines = ACTS[act]

    # Step pills
    x = 32
    for i, (_, label, _, _) in enumerate(ACTS):
        active = i == act
        lw = d.textlength(label, font=f_pill)
        bw = lw + 58
        fill = (60, 52, 120) if active else (30, 32, 40)
        d.rounded_rectangle((x, 70, x + bw, 104), 17, fill=fill)
        cc = PURPLE if active else (70, 74, 86)
        d.ellipse((x + 8, 76, x + 30, 98), fill=cc)
        n = str(i + 1)
        d.text((x + 19 - d.textlength(n, font=f_pill) / 2, 77), n, font=f_pill, fill=(255, 255, 255))
        d.text((x + 40, 78), label, font=f_pill, fill=WHITE if active else GREY)
        x += bw + 14

    # Left window
    L = (30, 124, 690, 614)
    window(d, L, TERM, BAR)
    bw = d.textlength(bar, font=f_bar)
    d.text(((L[0] + L[2]) / 2 - bw / 2, L[1] + 13), bar, font=f_bar, fill=GREY)
    t0 = t - start
    y = L[1] + 58
    for item in lines:
        s, text, color, bold, indent = item[:5]
        if t0 < s:
            break
        xx = 56 + indent * 24
        if len(item) > 5 and item[5] == 'type':
            n = int((t0 - s) * 22) + 1
            shown = text[:max(2, n)]
            d.text((xx, y), '>', font=f_monob, fill=ORANGE)
            px = xx + d.textlength('> ', font=f_mono)
            d.text((px, y), shown[2:], font=f_mono, fill=WHITE)
            if n < len(text) and int(t * 3) % 2 == 0:
                cx = xx + d.textlength(shown, font=f_mono) + 2
                d.rectangle((cx, y + 3, cx + 10, y + 22), fill=WHITE)
            if len(item) > 6 and t0 >= item[6]:
                rx = xx + d.textlength(text + '     ', font=f_mono)
                d.text((rx, y), item[7], font=f_monob, fill=GREEN)
        else:
            d.text((xx, y), text, font=f_monob if bold else f_mono, fill=color)
        y += 32 if indent == 0 else 30

    # Right window: memory folder
    R = (710, 124, 1250, 614)
    window(d, R, LIGHT, LBAR)
    d.text((R[0] + 90, R[1] + 12), 'memory/', font=f_bar, fill=(200, 80, 60))
    d.text((R[0] + 90 + d.textlength('memory/ ', font=f_bar), R[1] + 12), '· thesis', font=f_bar, fill=(120, 124, 135))
    d.text((R[0] + 24, R[1] + 60), 'File', font=f_head, fill=(130, 134, 145))
    d.text((R[0] + 214, R[1] + 60), 'What Claude remembers', font=f_head, fill=(130, 134, 145))
    d.line((R[0] + 20, R[1] + 82, R[2] - 20, R[1] + 82), fill=LINE, width=1)
    yy = R[1] + 98
    for name, desc, tag in files_at(t):
        if tag:
            d.rounded_rectangle((R[0] + 12, yy - 9, R[2] - 12, yy + 31), 8, fill=TAGBG[tag])
        d.text((R[0] + 24, yy), name, font=f_file, fill=DARK)
        d.text((R[0] + 214, yy), desc, font=f_desc, fill=(70, 74, 85))
        if tag:
            lw = d.textlength(tag, font=f_tag)
            tx = R[2] - 26 - lw - 16
            d.rounded_rectangle((tx, yy - 1, tx + lw + 16, yy + 21), 10, fill=TAGCOL[tag])
            d.text((tx + 8, yy + 2), tag, font=f_tag, fill=(255, 255, 255))
        yy += 52
    foot = footer_at(t)
    if foot:
        d.line((R[0] + 20, R[3] - 56, R[2] - 20, R[3] - 56), fill=LINE, width=1)
        d.text((R[0] + 24, R[3] - 40), foot, font=f_file, fill=(120, 124, 135))
    return im

n = int(TOTAL * FPS)
for i in range(n):
    frame(i / FPS).save(os.path.join(OUT, f'f{i:04d}.png'))
print(n, 'frames')
