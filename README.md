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
- A keepalive loop re-asserts them if anything destroys them.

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

## Layout

- `bin/underscan-borders` — python-xlib strut border daemon (the solution)
- `bin/fix-underscan` — safety net: identity transform + fb size, then `on`
- `autostart/underscan.desktop` — runs at login (`sleep 5; fix-underscan`)
- `skills/xserver-video-bezel-underscan/SKILL.md` — agent skill; `install.sh`
  copies it to `~/.agents/skills/` so agents discover it automatically

Tested on: Linux Mint 22.3 / Cinnamon 6.6.9 / X11 + LightDM, Intel Haswell
GT2 modesetting, xserver 21.1.22, 3840x2160@30 HDMI into a 32" OLED TV.