# Roku remote for Omarchy

A bar widget for [Omarchy](https://omarchy.org) that turns your Omarchy bar into a Roku remote. Click the
remote icon and you get a popup laid out like the real thing: D-pad, playback,
volume, and one-click app buttons. It finds every Roku on your network by
itself, so there's nothing to configure.

<p align="center"><img src="assets/remote.png" alt="The Roku remote popup" width="286"></p>

## Features

- **Finds your Rokus automatically.** No IP addresses to look up. It works
  with Omarchy's firewall turned on.
- **Switch between Rokus** from the dropdown at the top. Your choice is
  remembered.
- **Full remote:** Back, Home, D-pad with OK, Instant Replay, Search,
  Options (\*), Rewind, Play/Pause, Fast forward, and volume.
- **App buttons** for Netflix, Disney+, Apple TV, and Paramount+.
- **Matches your theme.** It uses Omarchy's own control styles, and hovering
  the D-pad lights it up in your theme's accent color.
- **Bar shortcuts:** right-click the icon to play/pause, middle-click for
  Home, and scroll to change the volume.
- **Keyboard shortcut helper** for controlling your Roku from anywhere (see
  below).

## Install

You need Omarchy with shell plugins (Omarchy Quattro or later). Then run:

```sh
omarchy plugin add https://github.com/GITHUB_USER/omarchy-roku.git --enable
```

Omarchy shows a security warning and asks you to confirm, because plugins run
code on your system. This one is three short files (`BarWidget.qml`,
`roku.sh`, `manifest.json`), so it's quick to read first.

The remote icon appears on the right side of your bar. To move it:

```sh
omarchy bar move amorey.roku --section left
```

**Update:** `omarchy plugin update amorey.roku`
**Remove:** `omarchy plugin remove amorey.roku`

## Keyboard shortcut

The plugin includes `roku.sh`, which sends a button press to whichever Roku
is picked in the dropdown. To pause and play with **Super + numpad plus**, add
this line to `~/.config/hypr/bindings.lua`:

```lua
o.bind("SUPER + KP_Add", "Roku play/pause", "~/.config/omarchy/plugins/amorey.roku/roku.sh key Play", { locked = true })
```

Any Roku button name works in place of `Play`, for example `Home`, `Select`,
`Up`, `Rev`, `Fwd`, or `InstantReplay`. `roku.sh` also has these commands:

```sh
roku.sh discover     # list the Rokus on your network
roku.sh select <ip>  # choose which one to control
roku.sh host         # show the one that's chosen
```

## Settings

Settings are optional. Set one from the terminal:

```sh
omarchy bar set amorey.roku dpadColor roku
```

Or add them to the widget's entry in `~/.config/omarchy/shell.json`:

```json
{
  "id": "amorey.roku",
  "host": "192.168.1.50",
  "name": "Living room",
  "dpadColor": "roku"
}
```

| Setting | What it does |
|---|---|
| `host` | A Roku to fall back on if none are found automatically, for example one on a different network. |
| `name` | The name to show for that `host`. |
| `dpadColor` | Leave it out to follow your theme. Use `roku` for Roku purple, `theme` for a solid accent color, or any `#rrggbb` color. |

### Changing the app buttons

The app buttons are near the bottom of `BarWidget.qml`. Each one needs the
app's Roku ID, and your Roku will list all of them:

```sh
curl http://<roku-ip>:8060/query/apps
```

Find the app you want, copy its `id`, and put it in a button's `appId`.

## Volume

On a **Roku TV**, the volume buttons work directly. On a **Roku player** (a
Roku Ultra, Express, or Streaming Stick), the physical remote sets volume by
signaling your TV itself, so the Roku box can't change it. Turning on HDMI-CEC
on the TV and the Roku (on the Roku, Settings → System → Control other devices)
may let volume work there too, depending on your TV.

## Troubleshooting

- **"No Roku found":** make sure the Roku and your computer are on the same
  network. The search checks the local network your computer is on.
- **Buttons do nothing:** on the Roku, go to Settings → System → Advanced
  system settings → Control by mobile apps, and set Network access to
  **Default** or **Permissive**.
- **Keyboard shortcut does nothing:** open the widget once so it picks a
  Roku, or run `roku.sh select <ip>` yourself.

## How it works

Rokus accept commands on port 8060 of your home network through Roku's
[External Control Protocol](https://developer.roku.com/docs/developer-program/dev-tools/external-control-api.md),
with no pairing or account needed. To find Rokus, `roku.sh` checks every
address on your local network for that port, which takes about a second. It
doesn't use SSDP, the usual discovery method, because Omarchy's firewall
blocks its replies. The Roku you pick is saved in
`~/.local/state/omarchy/amorey.roku/host`, where the widget and the keyboard
shortcut both read it.

## License

[MIT](LICENSE)
