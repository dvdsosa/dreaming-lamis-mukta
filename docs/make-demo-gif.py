#!/usr/bin/env python3
"""Generate the README demo GIF frames for dreaming-lamis-mukta (illustration, made-up data).

Usage (macOS, uses the system SF fonts):
  python3 make-demo-gif.py frames/
  ffmpeg -framerate 15 -i frames/f%04d.png -vf palettegen=max_colors=96:stats_mode=diff pal.png
  ffmpeg -framerate 15 -i frames/f%04d.png -i pal.png -lavfi paletteuse=dither=none:diff_mode=rectangle -loop 0 images/demo.gif
"""
import os, sys
from PIL import Image, ImageDraw, ImageFont

OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
W, H, FPS = 1280, 560, 15
MONO = '/System/Library/Fonts/SFNSMono.ttf'
SANS = '/System/Library/Fonts/SFNS.ttf'
f_title = ImageFont.truetype(SANS, 28)
f_sub = ImageFont.truetype(SANS, 17)
f_bar = ImageFont.truetype(SANS, 15)
f_mono = ImageFont.truetype(MONO, 17)
f_monob = ImageFont.truetype(MONO, 17)
try:
    f_monob = ImageFont.truetype(MONO, 17, index=0)
    f_monob.set_variation_by_name('Bold')
except Exception:
    pass
f_file = ImageFont.truetype(MONO, 15)
f_desc = ImageFont.truetype(SANS, 15)
f_tag = ImageFont.truetype(SANS, 12)

BG = (15, 16, 20); TERM = (24, 26, 32); BAR = (36, 39, 48)
WHITE = (230, 232, 238); GREY = (140, 145, 158); ORANGE = (222, 118, 84)
GREEN = (110, 190, 90); PURPLE = (160, 140, 235); AMBER = (230, 170, 60)
LIGHT = (250, 250, 251); LBAR = (232, 233, 236); LINE = (222, 223, 227); DARK = (40, 42, 50)

# ── Timeline: (start_second, kind, payload) ────────────────────────────────────
# Left panel lines: (text, color, bold, indent). 'type' lines are typed char by char.
NIGHT = [
    (0.4, ('03:00 · nightly dreaming · mode «intermediate»', PURPLE, True, 0)),
    (1.2, ('● thesis: 3 new sessions → Claude (read-only)', ORANGE, True, 0)),
    (1.7, ('└ new text only · secrets masked', GREY, False, 1)),
    (2.5, ('● proposal: 4 changes', ORANGE, True, 0)),
    (3.2, ('✓ applied 2 new memories (things you said)', GREEN, False, 0)),
    (3.7, ('└ backup + SHA-256 manifest', GREY, False, 1)),
    (4.3, ('○ 2 changes wait for your review', AMBER, False, 0)),
]
MORNING_START = 6.6
MORNING = [
    (0.0, ('> review the dreaming', WHITE, False, 0, 'type')),
    (1.3, ('Overnight I added 2 memories:', WHITE, False, 0)),
    (1.6, ('└ journal-choice.md · supervisor.md', GREY, False, 1)),
    (2.4, ('Pending 1/2 · deadline.md', ORANGE, True, 0)),
    (2.7, ('└ 15 Dec → 15 Jan (you said so on 9 Dec).', GREY, False, 1)),
    (3.0, ('  Update it? (recommended)', GREY, False, 1)),
    (3.8, ('> yes', WHITE, False, 0, 'type')),
    (4.4, ('✓ deadline.md updated · backup saved', GREEN, False, 0)),
    (5.1, ('Pending 2/2 · Claude\'s idea, not yours:', ORANGE, True, 0)),
    (5.4, ('└ "draft in Overleaf". Save it?', GREY, False, 1)),
    (6.1, ('> no', WHITE, False, 0, 'type')),
    (6.6, ('✓ Done. Proposal moved to reviewed/', GREEN, False, 0)),
]
TOTAL = MORNING_START + 9.0

# Right panel: memory files. state per time.
BASE_FILES = [
    ['user-profile.md', 'PhD student; prefers short emails', None],
    ['deadline.md', 'Paper deadline: 15 Dec', None],
    ['writing-style.md', 'No em dashes in anything I sign', None],
]

def files_at(t):
    files = [list(f) for f in BASE_FILES]
    if t >= 3.2:
        files.insert(2, ['journal-choice.md', 'Target journal: J. Mar. Syst.', 'new'])
        files.insert(3, ['supervisor.md', 'Supervisor wants Results first', 'new'])
    if t >= MORNING_START + 4.4:
        files[1] = ['deadline.md', 'Paper deadline: 15 Jan', 'updated']
    if t >= MORNING_START and t < MORNING_START + 4.4:
        for f in files:
            if f[2] == 'new':
                f[2] = None if t >= MORNING_START + 2.4 else 'new'
    if t >= MORNING_START + 4.4:
        for f in files:
            if f[2] == 'new':
                f[2] = None
    return files

def rounded(d, box, r, fill):
    d.rounded_rectangle(box, r, fill=fill)

def lights(d, x, y):
    for i, c in enumerate([(255, 95, 86), (255, 189, 46), (39, 201, 63)]):
        d.ellipse((x + i * 22, y, x + i * 22 + 12, y + 12), fill=c)

def wrap_draw(d, x, y, text, font, fill, maxw):
    d.text((x, y), text, font=font, fill=fill)

def frame(t):
    im = Image.new('RGB', (W, H), BG)
    d = ImageDraw.Draw(im)
    d.text((32, 26), 'dreaming-lamis-mukta', font=f_title, fill=WHITE)
    tw = d.textlength('dreaming-lamis-mukta', font=f_title)
    d.text((32 + tw + 18, 36), 'Claude Code memory that consolidates while you sleep.', font=f_sub, fill=GREY)

    # Left terminal
    L = (30, 96, 630, 532)
    rounded(d, L, 14, TERM)
    d.rounded_rectangle((L[0], L[1], L[2], L[1] + 42), 14, fill=BAR)
    d.rectangle((L[0], L[1] + 28, L[2], L[1] + 42), fill=BAR)
    lights(d, L[0] + 16, L[1] + 15)
    night = t < MORNING_START
    bar = 'launchd · 03:00 · while you sleep' if night else 'claude · thesis · next morning'
    bw = d.textlength(bar, font=f_bar)
    d.text(((L[0] + L[2]) / 2 - bw / 2, L[1] + 13), bar, font=f_bar, fill=GREY)

    y = L[1] + 62
    if night:
        items = [(s, p) for s, p in NIGHT]
        t0 = t
    else:
        items = [(s, p) for s, p in MORNING]
        t0 = t - MORNING_START
    for s, p in items:
        if t0 < s:
            break
        text, color, bold, indent = p[:4]
        if len(p) > 4 and p[4] == 'type':
            n = int((t0 - s) * 26) + 1
            shown = text[:max(2, n)]
            col = ORANGE if text.startswith('>') else color
            d.text((54, y), '>', font=f_monob, fill=ORANGE)
            d.text((54 + d.textlength('> ', font=f_mono), y), shown[2:], font=f_mono, fill=WHITE)
            if n < len(text) and int(t * 3) % 2 == 0:
                cx = 54 + d.textlength(shown, font=f_mono) + 2
                d.rectangle((cx, y + 3, cx + 9, y + 21), fill=WHITE)
        else:
            x = 54 + indent * 22
            d.text((x, y), text, font=f_monob if bold else f_mono, fill=color)
        y += 31 if indent == 0 else 29

    # Right panel: memory folder
    R = (650, 96, 1250, 532)
    rounded(d, R, 14, LIGHT)
    d.rounded_rectangle((R[0], R[1], R[2], R[1] + 42), 14, fill=LBAR)
    d.rectangle((R[0], R[1] + 28, R[2], R[1] + 42), fill=LBAR)
    lights(d, R[0] + 16, R[1] + 15)
    d.text((R[0] + 90, R[1] + 12), 'memory/', font=f_bar, fill=(200, 80, 60))
    d.text((R[0] + 90 + d.textlength('memory/ ', font=f_bar), R[1] + 12), '· thesis', font=f_bar, fill=(120, 124, 135))
    d.text((R[0] + 24, R[1] + 60), 'File', font=f_tag, fill=(130, 134, 145))
    d.text((R[0] + 250, R[1] + 60), 'What Claude remembers', font=f_tag, fill=(130, 134, 145))
    d.line((R[0] + 20, R[1] + 80, R[2] - 20, R[1] + 80), fill=LINE, width=1)
    yy = R[1] + 92
    for name, desc, tag in files_at(t):
        if tag:
            hl = (232, 246, 228) if tag == 'new' else (252, 243, 222)
            d.rounded_rectangle((R[0] + 14, yy - 7, R[2] - 14, yy + 29), 8, fill=hl)
        d.text((R[0] + 24, yy), name, font=f_file, fill=DARK)
        d.text((R[0] + 250, yy), desc, font=f_desc, fill=(70, 74, 85))
        if tag:
            col = (70, 160, 70) if tag == 'new' else (200, 140, 30)
            tx = R[2] - 70
            d.rounded_rectangle((tx - 6, yy - 1, tx + 52, yy + 19), 9, fill=col)
            lw = d.textlength(tag, font=f_tag)
            d.text((tx + 23 - lw / 2, yy + 2), tag, font=f_tag, fill=(255, 255, 255))
        yy += 46

    # footer line in right panel
    if t >= 3.7:
        foot = 'backups/thesis/2026-12-11_0300  ·  MANIFEST.sha256  ✓'
        d.line((R[0] + 20, R[3] - 52, R[2] - 20, R[3] - 52), fill=LINE, width=1)
        d.text((R[0] + 24, R[3] - 38), foot, font=f_file, fill=(120, 124, 135))
    return im

n = int(TOTAL * FPS)
for i in range(n):
    frame(i / FPS).save(os.path.join(OUT, f'f{i:04d}.png'))
print(n, 'frames')
