# sudo-unlock

Touch ID for sudo is nice until you're running a script or a coding agent that calls `sudo` every few minutes, and every call means another fingerprint prompt. sudo-unlock lets you approve once and have sudo stop asking for a time you pick: 30 minutes, an hour, four hours or the rest of the day. A shield in the menu bar shows whether sudo is unlocked and how long is left, and locks it again with one click.

<p align="center">
  <img src="screenshots/locked.png" width="300" alt="The menu bar with sudo locked: an outline shield with a lock">
  &nbsp;&nbsp;
  <img src="screenshots/unlocked.png" width="300" alt="The menu bar with sudo unlocked: a shield with a slash through it and 45m left">
</p>

The unlock covers every terminal and every process running as you, not just the window you approved it in. When the time is up, or you lock it, sudo asks for Touch ID again as normal.

## Install

You need macOS 14 or later and Apple's Command Line Tools (`xcode-select --install`).

```sh
git clone https://github.com/ailio-technologies-inc/sudo-unlock
cd sudo-unlock
sh install.sh
```

That builds the app, copies it to `/Applications`, links the `sudo-unlock` command into `~/.local/bin`, and runs the one-time setup, which asks for Touch ID or your password once. The app opens at login from then on; turn that off from its menu.

## Use

Click the shield and pick how long. Touch ID appears once. While sudo is unlocked the shield has a slash through it and shows the time left. "Lock Now" ends it early, and picking a time again extends it.

The same from a terminal:

```sh
sudo-unlock 30m       # or 1h, 4h, 90m, today (until 23:59); no argument means 1h
sudo-unlock status    # "sudo unlocked until 14:20" or "sudo locked"
sudo-unlock lock      # lock now
```

The menu bar and the command share their state, so an unlock from either shows up in both straight away.

## What setup changes

`sudo-unlock setup` makes two changes, and both survive macOS updates:

- **`/etc/sudoers.d/sudo-unlock`** sets `Defaults timestamp_type=global`. By default sudo remembers an approval per terminal window, so an unlock in one window would do nothing for an agent running in another. With this rule one approval counts for every terminal and process running as you. It's checked with `visudo` before it's installed. While sudo is *locked* this only means a normal approval also lasts sudo's usual 5 minutes in every window instead of one.
- **`/etc/pam.d/sudo_local`** turns on Touch ID for sudo, if it isn't on already. If [pam-reattach](https://github.com/fabianishere/pam_reattach) is installed it's added too, so Touch ID also works inside tmux and other terminal multiplexers. The previous file is kept as `sudo_local.sudo-unlock.bak`.

`sudo-unlock unsetup` removes the sudoers rule and leaves Touch ID as it is.

## How it works

An unlock runs `sudo -v` once, which shows the Touch ID prompt, then starts a small background loop that runs `sudo -n -v` every 30 seconds to keep sudo's approval fresh until the time you picked. Then it runs `sudo -K`, which makes sudo ask again. The loop's process ID and end time live in `~/.cache/sudo-unlock`, which is how the menu bar knows the state. Nothing runs as root, and nothing stores your password.

The menu bar app is a few hundred lines of Swift with no dependencies. It runs the bundled `sudo-unlock` script and watches its state folder. When the app has no terminal to ask in, it still uses Touch ID first. If you cancel Touch ID, or it isn't available (lid closed, say), it falls back to a password dialog.

## Before you use it

While sudo is unlocked, **anything running as your user can use sudo without asking you**. That includes coding agents, scripts and anything malicious that happens to run. That's the point of the tool, so keep unlocks as short as the work needs, and lock it when you're done.

It covers `sudo` only. macOS's own administrator dialogs (the "Allow administrator access for …" windows) and password managers' approvals are separate and still ask each time. Homebrew deliberately resets sudo's approval, so a `brew` command can end an unlock early; the menu bar shows it as locked when that happens.

## Build from source

```sh
sh scripts/build.sh          # builds build/sudo-unlock.app (universal, ad-hoc signed)
swift scripts/make-icon.swift  # redraws assets/AppIcon.icns
```

## Uninstall

```sh
sudo-unlock unsetup
rm -rf /Applications/sudo-unlock.app ~/.local/bin/sudo-unlock ~/.local/bin/sudo-lock ~/.cache/sudo-unlock
```

## License

MIT
