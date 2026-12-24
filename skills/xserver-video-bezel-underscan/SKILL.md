---
name: xserver-video-bezel-underscan
description: Add sharp black video margins (bezel / underscan compensation) on X11 when the GPU or TV crops frame edges — strut DOCK border windows with on/off/status/set knobs, autostart, and verification steps.
---

# X11 video bezel / underscan borders

Use when content on a display is cut off at the edges (TV overscan), or the
user wants true black margins around the desktop / video frame on X11
(Intel modesetting, Cinnamon, other WMs).

## Diagnose first

- `xwininfo -root -tree | grep underscan-border` and
  `xprop -root _NET_WORKAREA`: if insets already match the target, the
  framebuffer side is exact — remaining thin margins are display-side (TV
  overscan). Fix: TV picture size 1:1 / Just Scan / PC mode, or compensate
  with `set`.
- Borders missing and someone used `xrandr --transform`: wrong knob. With
  `a > 1` it grows the framebuffer (RRSetScreenSize invariant) giving a soft
  bilinear full-screen image, no margins. `--setmonitor` is metadata only.

## Mechanism (repo: xserver-video-bezel-underscan)

Four black DOCK windows at the fb edges (python-xlib), each with
`_NET_WM_STRUT_PARTIAL` (WM shrinks `_NET_WORKAREA`), fixed position+size
`WM_NORMAL_HINTS`, sticky + above; a keepalive loop watches the windows and
exits when they die (re-create via `on`/`set` or login autostart). True 1:1
pixels, no rescale. Fullscreen clients paint underneath by design; struts
only protect maximized windows.

## Commands

- `underscan-borders on|off|status`
- `underscan-borders set LR TB` — margins in px, persisted to
  `~/.config/underscan-borders.conf` as `"LR TB"`
- `fix-underscan` — identity transform + `--fb WxH` safety net, then `on`
  (autostart entry runs `sleep 5; fix-underscan` at login)
- Install: `install.sh` (scripts to `~/.local/bin`, desktop entry to
  `~/.config/autostart`, default conf). Needs python3 + python-xlib.

## Verify after any change

1. `xwininfo -root -tree | grep underscan-border` — 4 windows; side geo
   `LRxH` (left/right) and `WxTB` (top/bottom), right at `W-LR`, bottom at
   `H-TB`.
2. `xprop -root _NET_WORKAREA` — first pair equals `LR, TB, W-2*LR, H-2*TB`.
3. Screenshot and crop a corner (`import -window root out.png`) — exact
   black bands. A screenshot is pre-display: it proves the fb, not the TV.

## Gotchas

- python-xlib: pass `border_width=0, depth=0` to `create_window`; some
  versions lack predefined atom constants (`X.ATOM` etc.) — use
  `d.intern_atom("ATOM"/"CARDINAL"/"STRING"/"WM_SIZE_HINTS")`.
- Struts only take effect with `_NET_WM_WINDOW_TYPE_DOCK` +
  `_NET_WM_STRUT_PARTIAL`; without them the WM ignores the windows.
- `underscan-borders set` destroys the old windows; the previous keepalive
  sees them die and exits, and the `set` process becomes the new keepalive
  (background it with nohup).
- User reports margins "look smaller than they should be": measure the
  display crop with a tick-marked test image, then
  `underscan-borders set (target + crop)`; once the display is 1:1, reset
  to the target values.