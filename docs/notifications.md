# Notifications: what Omarchy offers, and what omadows does with it

Researched 2026-12-22 on Omarchy 4.x (`$OMARCHY_PATH` = a checkout of omacom-io/omarchy; the same files are under
`/usr/share/omarchy` on an installed system). Read from the source, not from memory.

## Who draws notifications

The shell is the notification daemon: `shell/plugins/notifications/Service.qml` hosts a Quickshell `NotificationServer`
that owns `org.freedesktop.Notifications` on the session bus (`docs/notifications.md` in Omarchy). There is no mako and no
swaync. `bin/omarchy-notification-send` calls `Notify` over D-Bus (`busctl --user call`), never `notify-send`.

| What | Where | Can a theme or an extra change it? |
| --- | --- | --- |
| Card colours: `background`, `background-alpha`, `text`, `border`, `border-alpha`, `border-width`, `countdown` | `[notifications]` of the theme's `shell.toml` (`default/themed/shell.toml.tpl`) | **Yes.** A theme ships `shell.notifications.toml`; `omarchy-theme-set-templates` replaces just that section (`docs/theming.md`, "shell.toml"). This is what omadows does. |
| Corner radius | Hyprland's `decoration:rounding` (`Style.cornerRadius`) | Already 8px in the omadows themes. |
| Place (top right, below the bar) and stacking | `Service.qml`: `anchors { top; bottom; right }`, margins from the bar and `gapsOut` | No. No setting reads it. |
| Appear / leave animation | `Service.qml` (`arriveDuration` 250 ms, `leaveDuration` 200 ms), `Layout.js` | No. |
| Time on screen | `Service.qml`: low 5 s, normal 8 s, at most 30 s; a sender may ask for longer | No setting. |
| Font | `Style.font.*` of the shell | Only the whole shell's `[font]` in `shell.toml` (not notification-specific). |
| Action buttons | `omarchy-notification-send --action LABEL PROGRAM`, up to 3 (`DeedButton.qml`) | Already there. |
| Sound | nothing: no notification, volume, screenshot or battery code plays a sound. The only hook is `battery-low.d` (a `.sample` that plays a freedesktop file) | An extra can listen on the bus. |

So a Windows 11 toast is reproduced in colour, border and corners, and not in place, animation or timing. Making those
match would mean editing `Service.qml`, which `omarchy update` replaces; omadows does not do that.

## Colours chosen

Windows 11's toast is a flat Fluent card with a 1px stroke of about 8% white (dark) or 6% black (light); omadows uses 10% for both, so the line shows on the light card too.

| | dark | light |
| --- | --- | --- |
| `background` | `#2b2b2b` (the `lighter_background` of the theme palette) | `#fbfbfb` |
| `border` | `#ffffff` at alpha 0.10 | `#000000` at alpha 0.10 |
| `border-width` | 1 | 1 |
| `text`, `countdown` | not set: the theme's foreground and accent | same |

`scripts/check` renders each theme with Omarchy's own `omarchy-theme-set-templates` and compares the resulting
`[notifications]` section with the file, so a change in how Omarchy applies it is caught.

## Sounds

`sounds/omadows-sounds` runs as a user service (`~/.config/systemd/user/omadows-sounds.service`, `WantedBy=graphical-session.target`).
It runs `busctl --user monitor --json=short` with a match on the `Notify` method call, reads `app_name`, `replaces_id` and the
`urgency` and `transient` hints from the JSON, and plays a file with `pw-play`, `paplay`, `mpv` or `ffplay`. It asks
`omarchy-shell notifications isDnd` before playing, and trusts "on" for 3 s, so no process runs per notification during Do Not Disturb.
Normal notifications are debounced against each other (1 s); a critical one never is. Players run under `timeout 5`, at most 4 at
once. The service is sandboxed (read-only files, private `/tmp`, unix sockets only: see `extras`). It does not eavesdrop on contents beyond those fields and keeps nothing.
A bus monitor needs no privilege for one's own session bus. It is tested on a private bus and with a stubbed `busctl` (`tests/sounds.sh`).

Files: `~/.config/omadows/sounds/EVENT.*` (yours) before `~/.local/share/omadows/sounds/EVENT.ogg` (shipped). Events:
`notification`, `critical` (urgency critical; falls back to `notification`). Licences: `CREDITS.md`.

Limits: Omarchy silences cards under a fullscreen window; the listener cannot see that and still plays. Anything Omarchy
sends as `omarchy-action` is silent on purpose: its own confirmations, and also timed reminders, battery-low and crash notices. No sound for volume, screenshots, or the lock screen:
Omarchy has no hook for them.
