# Omarchy Island

A Dynamic Island for the Omarchy bar. It sits in the middle, stretches and
splits like liquid, and follows your theme's accent colour.

![demo](preview.gif)

![toggles](screenshots/card.png)
![player](screenshots/player.png)
![search](screenshots/search.png)
![screenshot card](screenshots/shot.png)

## What it does

- Music with controls, timers, screen recording, volume, brightness, Caps Lock
- Plugging in pours liquid into the island; unplugging drains it again
- Headphones arrive on their own card with a battery ring
- While recording, hover for a Stop button
- Time-synced lyrics for Spotify, looked up on lrclib.net (sends artist and song title)
- A low battery warning with a power saver button
- Notifications drop out of it, and a click opens one in full. Ones with buttons show them
  there; urgent ones send off red rings, shake and pulse until you deal with them
- Long commands show a running clock, then a tick or a red cross (fish, see below)
- Hover card with quick toggles: Do Not Disturb, Stay Awake, Night Light, Screen Record and
  Reminder, passwordless sudo, plus red warnings for passwordless login and remote sessions. It can stand
  in for the `omarchy.indicators` bar widget
- Type `timer 10`, `timer 90s`, `timer 1h` or `timer stop` in search
- Optional: `touch ~/.local/state/island-autoclear` and every notification clears itself,
  urgent ones after 12 seconds (restart the shell afterwards)
- Screenshots land in it: drag out, copy, copy the text in it, send to your phone, edit or delete
- A drop shelf for files and links; drop a file on the other half to send it with LocalSend
- Search `qr` to show your clipboard as a QR code, or `scan` to read one off the screen
- Clipboard, emoji, audio, Bluetooth and Wi-Fi as search pages
- USB drives drop in with free space and an eject button
- Browser downloads show size and speed; Steam downloads show percent
- Omarchy's menu, browsable and searchable, plus apps and a calculator
- Finds files by name, falls back to a web search, and confirms Shutdown, Reboot and Logout (`omarchy-shell island search`)
- A settings panel (gear on the opened island) and three looks: black, glass, theme
- Orange and green dots while the mic or camera is in use, and the name of the app using it
- Optional: Claude Code status, and music and timer on the lock screen

## Install

Needs Omarchy with the Quickshell bar. On a top or bottom bar the island sits in it;
with a side bar it sits at the top middle of the screen. It also uses `jq`,
`python3`, `patch`, `pactl`, `fuser`, `wl-copy`, `gio` and `fd`, which the installer checks for. Text copying, QR codes and sending use `tesseract`,
`qrencode`, `zbarimg` and `localsend`, which ship with Omarchy.

The island on its own, which leaves Omarchy's plugins untouched:

    omarchy plugin add https://github.com/rustyisacat/omarchy-island.git --enable

To have notifications, volume and brightness drop out of it too, then run:

    ~/.config/omarchy/plugins/rustyisacat.island/install.sh    # add --with-lock and/or --with-claude

Or install everything from a clone:

    git clone https://github.com/rustyisacat/omarchy-island
    cd omarchy-island
    ./install.sh

## Read before installing

- Notifications and popups are redirected by cloning Omarchy's built-in plugins
  and patching the copies. **Clones do not receive Omarchy updates.**
- The installer records what it creates in `~/.local/state/island-install`. It only
  updates or removes a copy that still matches that record, so your own clones and
  edits are left alone. Backups go to `~/.local/state/island-backups` and are never
  deleted.
- `--with-lock` clones the lock screen. Test it with `omarchy-shell lock preview`.
  If a lock ever misbehaves, switch to a console (Ctrl+Alt+F3), log in and run
  `omarchy plugin disable` with the id of your lock clone.

## Terminal commands

For fish, copy the hook and open a new terminal:

    cp ~/.config/omarchy/plugins/rustyisacat.island/fish/island-terminal.fish ~/.config/fish/conf.d/

From a clone, copy `fish/island-terminal.fish` instead.

## Pages on a shortcut

`omarchy-shell island open clipboard` (or `emoji`, `audio`, `bluetooth`, `wifi`)
opens that page; running it again closes it. Bind it in `~/.config/hypr/bindings.lua`.

## Settings

Most features have a switch in the island's settings panel.


A wake word or other always-on listener would keep the mic dot lit. Ignore it by
stream-name prefix in the island's entry in `~/.config/omarchy/shell.json`:

    { "id": "rustyisacat.island", "ignoreMics": ["my-wakeword"] }

## Switching features off

    { "id": "rustyisacat.island", "disable": ["notifications", "privacy"] }

Names: `media`, `popups` (volume and brightness), `notifications`, `screenshots`,
`shelf`, `search`, `claude`, `recording`, `charging`, `bluetooth`, `privacy`, `drives`, `downloads`, `lyrics`, `battery`,
`micapps`, `terminal`, `urgent`, `headset`, `capslock`, `unplug`, `qr`, `phone`, `shotextras`, `stopbutton`, `sudo`.
Anything switched off behaves as it did before.

## Replace the Omarchy launcher

To open island search with SUPER+Space, with the Omarchy menu as a fallback, add
to `~/.config/hypr/bindings.lua`:

    o.rebind("SUPER + SPACE", "Search", [=[test "$(omarchy-shell island search)" = ok || omarchy-menu toggle root]=])

## Glass blur

For the glass look to blur what is behind it, add to `~/.config/hypr/looknfeel.lua`:

    hl.layer_rule({ match = { namespace = "rustyisacat-island" }, blur = true, ignore_alpha = 0.3 })

## Your own progress bars

    omarchy-shell island job "Building" 40
    omarchy-shell island done "Build finished"
    omarchy-shell island timer 300

## Remove

If you ran `install.sh`, this removes the island, the clones it patched (Omarchy's
originals come back) and the Claude hook:

    ~/.config/omarchy/plugins/rustyisacat.island/uninstall.sh

If you only used `omarchy plugin add`:

    omarchy plugin remove rustyisacat.island

Delete any lines you added to your Hyprland config yourself, and
`~/.config/fish/conf.d/island-terminal.fish` if you copied it.

MIT. Patched files come from [Omarchy](https://github.com/basecamp/omarchy), also MIT.
