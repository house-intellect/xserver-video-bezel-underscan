# xserver-video-bezel-underscan

**What this repo is for:** add sharp black video margins around an X11
desktop when the GPU or TV crops the frame edges (TV overscan / underscan
compensation) and `xrandr --transform` cannot produce real margins.

It ships `underscan-borders` (a python-xlib daemon pinning four black strut
DOCK windows at the framebuffer edges), `fix-underscan` (safety net:
re-pin the identity transform and framebuffer size, then enable), a login
autostart entry, an installer, and an agent skill. The margins are true
1:1 pixels — no rescaling, no softness.

## Problem

On Intel modesetting (and several other drivers) the usual "underscan"
knobs do not give margins:

- `xrandr --transform` with `a > 1` grows the framebuffer to fit the
  transformed footprint (RRSetScreenSize invariant); the result is a soft
  bilinear full-screen image with **no black margins**.
- `xrandr --setmonitor` is client-side metadata only; the CRTC ignores it.

Meanwhile TV overscan crops a few percent off every edge, so the edges of
video frames get lost.

## Solution

Four opaque black DOCK windows pinned to the framebuffer edges, created with
python-xlib:

- `_NET_WM_STRUT_PARTIAL` makes the WM shrink `_NET_WORKAREA`, so maximized
  windows stay clear of the borders.
- `WM_NORMAL_HINTS` with fixed position+size: the WM cannot move or resize
  them.
- Sticky + above + dock type: they stay on top of everything except
  fullscreen clients.
- A keepalive loop watches the windows and exits when they die; re-create
  via `on`/`set` or the login autostart.

The borders are true 1:1 pixels — no rescaling, no softness. Fullscreen apps
and the wallpaper paint underneath; the borders stay.

## Install

    ./install.sh

Copies `bin/*` to `~/.local/bin`, the autostart entry to
`~/.config/autostart`, and writes a default `~/.config/underscan-borders.conf`.
Requires `python3` + `python-xlib` (`sudo apt install python3-xlib`).

## Usage

    underscan-borders on          # create borders with margins from conf
    underscan-borders off         # remove them
    underscan-borders status      # conf + live geometry
    underscan-borders set LR TB   # margins in px, persisted to
                                  # ~/.config/underscan-borders.conf ("LR TB")
    fix-underscan                 # re-pin identity transform + fb size, then on

## Verify

    xwininfo -root -tree | grep underscan-border   # 4 windows, exact geo
    xprop -root _NET_WORKAREA                      # insets == LR/TB
    import -window root /tmp/s.png                 # black bands in screenshot

## If margins still look thin on a real TV

The framebuffer side is provably exact (see Verify). If the visible band is
thinner, the display is still overscanning: set the TV picture size to
1:1 / Just Scan / PC / "Original". If you cannot, compensate in software:
measure the crop (e.g. a tick-marked test image) and
`underscan-borders set (target+crop)`; reset to the target once the TV is 1:1.

## Design notes: instruments, performance, day-to-day

### Why this approach (instrument choice)

| Option | Verdict | Why |
|---|---|---|
| TV "Just Scan" / 1:1 picture size | first choice, free | zero host cost; but many TVs hide or rename it, and some models overscan regardless |
| `xrandr --transform` | rejected | `a > 1` grows the framebuffer (RRSetScreenSize invariant): soft bilinear image, no real margins, and the GPU re-samples **every frame** — real cost on a low-end iGPU |
| `xrandr --setmonitor` | rejected | client-side metadata; the CRTC ignores it |
| compositor tricks (picom/compton shaders) | rejected | extra GPU passes, extra daemon, fragile across WMs |
| **four black DOCK strut windows** | chosen | WM-native contract: struts shrink `_NET_WORKAREA`, fixed `WM_NORMAL_HINTS` pin geometry, no compositor dependency, true 1:1 pixels |

### Why Python + python-xlib

The daemon is **control plane, not data plane**: it creates ~4 windows once,
then idles in a 1 Hz keepalive loop (4 `get_geometry` round-trips + event
drain per second). There is no per-frame code path, so interpreter speed is
irrelevant; protocol correctness and tweakability are what matter.

- `python3-xlib` ships with Mint/Debian/Ubuntu — no build toolchain, no
  compile step at install, single readable file to hand-tune.
- A bash + `xprop`/`xdotool` variant works but adds moving parts and fragile
  property parsing for no benefit here.
- Cost of the choice: ~19 MB RSS vs ~1 MB for a C rewrite. On any machine
  with 4 GB+ that is noise; a C port is straightforward if RAM is critical.

### Performance by mode (measured: i5-4200U, 4 GB-class laptop)

| Mode | Cost |
|---|---|
| `on` | one-shot setup (a few ms of X round-trips), then ~0.5% of one core lifetime-avg, ~19 MB RSS, 1 Hz polling |
| `set LR TB` | destroy + recreate windows, milliseconds; old keepalive exits, new one takes over |
| `off` / `status` | one-shot, milliseconds |
| video playback | **zero added per-frame cost** — the black bands are ordinary pixels the GPU already composites; no resampling (unlike `--transform`, which forces a per-frame bilinear filter) |

### Effect on day-to-day use

- **Idle/battery:** negligible — one sleeping Python process; no wakeups
  beyond 1 Hz.
- **Maximized apps** stay clear of the margins automatically (struts feed
  `_NET_WORKAREA`); nothing to configure per application.
- **Fullscreen video/games** paint underneath by design, so the borders act
  as a bezel around them; decode and playback are untouched.
- **Suspend/resume:** the windows normally survive suspend untouched. If
  something destroys them (WM crash, stray kill), the keepalive notices and
  exits — `underscan-borders on`, `set`, or the autostart entry (`sleep 5`)
  re-creates them; in the `set` flow the destroying process becomes the new
  keepalive.
- **What this does not fix:** TV-side overscan (set the TV to 1:1 first, or
  compensate with `set`), and it is X11-only — Wayland compositors would
  need an equivalent at the compositor level.

## Layout

- `bin/underscan-borders` — python-xlib strut border daemon (the solution)
- `bin/fix-underscan` — safety net: identity transform + fb size, then `on`
- `autostart/underscan.desktop` — runs at login (`sleep 5; fix-underscan`)
- `skills/xserver-video-bezel-underscan/SKILL.md` — agent skill; `install.sh`
  copies it to `~/.agents/skills/` so agents discover it automatically

Tested on: Linux Mint 22.3 / Cinnamon 6.6.9 / X11 + LightDM, Intel Haswell
GT2 modesetting, xserver 21.1.22, 3840x2160@30 HDMI into a 32" OLED TV.