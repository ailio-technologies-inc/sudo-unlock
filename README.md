# sudo-unlock

A menu bar app for macOS. Approve `sudo` with Touch ID once and it won't ask again for the time you pick: 30 minutes, an hour, four hours or the rest of the day. That helps when a script or coding agent runs sudo often. A shield in the menu bar shows whether sudo is unlocked and how long is left. One click locks it again.

<p align="center">
  <img src="screenshots/locked.png" width="300" alt="The menu bar with sudo locked: an outline shield with a lock">
  &nbsp;&nbsp;
  <img src="screenshots/unlocked.png" width="300" alt="The menu bar with sudo unlocked: a shield with a slash through it and 45m left">
</p>

The unlock covers every terminal and every process running as you, not just the window you approved it in. When the time is up, or you lock it, sudo asks for Touch ID again as normal.

## Install

You need macOS 14 or later. Homebrew installs the notarized app:

```sh
brew install --cask ailio-technologies-inc/tap/sudo-unlock
sudo-unlock setup
```

Setup runs once and asks for Touch ID or your password once. The app opens at login from then on. You can turn that off from its menu.

To build from source instead, you need Apple's Command Line Tools (`xcode-select --install`):

```sh
git clone https://github.com/ailio-technologies-inc/sudo-unlock
cd sudo-unlock
sh install.sh
```

`install.sh` builds the app, copies it to `/Applications`, links the `sudo-unlock` command into `~/.local/bin` and runs setup.

## Use

Click the shield and pick how long. Touch ID appears once. While sudo is unlocked the shield has a slash through it and shows the time left. "Lock Now" ends it early, and picking a time again extends it.

From a terminal:

```sh
sudo-unlock 30m       # or 1h, 4h, 90m, today (until 23:59); no argument means 1h
sudo-unlock status    # "sudo unlocked until 14:20" or "sudo locked"
sudo-unlock lock      # lock now (also: sudo-lock)
```

The menu bar and the command share their state, so an unlock from either shows in both at once.

## Admin dialogs too (optional)

macOS administrator windows don't use sudo, so they still ask every time. That covers "Allow administrator access for sfltool?", installer packages, apps adding a privileged helper or a background service, and the lock in System Settings. Turn on **Also Approve Admin Prompts** in the menu, or:

```sh
sudo-unlock admin-prompts on    # off to turn it off again
```

While sudo is unlocked, those five kinds of request are approved without a window:

| Right | What asks for it |
| --- | --- |
| `system.privilege.admin` | "Allow administrator access for …" (tools run as root through `AuthorizationExecuteWithPrivileges`) |
| `system.install.software` | installer packages |
| `com.apple.ServiceManagement.blesshelper` | apps installing a privileged helper |
| `com.apple.ServiceManagement.daemons.modify` | apps adding or removing background services |
| `system.preferences` | the lock in System Settings |

Before it changes a right, sudo-unlock saves the right's definition. When the unlock ends, it writes it back exactly as it was. A root-owned guard (`/usr/local/libexec/sudo-unlock-admin`, run by the LaunchDaemon `com.ailio.sudo-unlock.admin-guard` at startup, every 15 seconds and whenever the unlock changes) restores them however the unlock ends: you lock it, the time runs out, you log out, something crashes or the Mac restarts. The list of rights is fixed inside that root-owned file, so nothing running as you can add to it.

## What setup changes

`sudo-unlock setup` makes these changes, and they survive macOS updates:

- **`/etc/sudoers.d/sudo-unlock`** sets `Defaults timestamp_type=global`. By default sudo remembers an approval per terminal window, so an unlock in one window would do nothing for an agent running in another. With this rule one approval counts for every terminal and process running as you. It's checked with `visudo` before it's installed. While sudo is locked, this only means a normal approval also lasts sudo's usual 5 minutes in every window instead of one.
- **`/etc/pam.d/sudo_local`** turns on Touch ID for sudo, if it isn't on already. If [pam-reattach](https://github.com/fabianishere/pam_reattach) is installed it's added too, so Touch ID also works inside tmux and other terminal multiplexers. The previous file is kept as `sudo_local.sudo-unlock.bak`.

- **`/usr/local/libexec/sudo-unlock-admin`** and **`/Library/LaunchDaemons/com.ailio.sudo-unlock.admin-guard.plist`**: the guard for active unlocks and the optional admin-dialog approvals above. Admin approvals stay off unless you turn them on.
- **`/etc/sudoers.d/zz-sudo-unlock-timeout`**, only on a Mac whose sudo policy keeps no approval, and only if you say yes. See below.

`sudo-unlock unsetup` restores any approved rights, removes the sudoers rules and the guard, and leaves Touch ID as it is.

### Managed Macs that make sudo ask every time

Some company Macs set `Defaults timestamp_timeout=0`. Jamf, for one, installs it as `/etc/sudoers.d/sudo_timeout`. sudo then forgets each approval as soon as it's given, so every `sudo` asks again, and an unlock locks again the moment it starts.

`sudo-unlock setup` checks for this first. If the setting that wins is 0, it names the file and asks before changing anything. Say yes and it adds `/etc/sudoers.d/zz-sudo-unlock-timeout` with `Defaults timestamp_timeout=5`, macOS's usual default. sudoers reads that folder in name order and the last setting wins, so this file is named to come after the policy's. It's checked with `visudo` and installed in a single `sudo` call, so you approve once. After that, unlocks hold, and the rest of setup doesn't ask again for each step. Say no and nothing changes.

The menu bar shows **Unlocks Can't Hold Here: Fix…** while this applies. It opens the same setup in Terminal. `sudo-unlock 1h` also says so instead of starting an unlock that can't last.

Whoever manages the Mac set that policy on purpose. Check that you're allowed to change it before you say yes. Your device management may put its file back or report the change.

## How it works

An unlock runs `sudo -v` once, which shows the Touch ID prompt. The root-owned guard then installs `/etc/sudoers.d/zz-sudo-unlock-active`, a temporary rule that lets only your user run sudo without a password until the time you pick. It's checked with `visudo` before it's installed. Unlike sudo's timestamp, this rule survives Homebrew and other tools running `sudo -K`.

The loop's process ID and end time live in `~/.cache/sudo-unlock`, which is how the menu bar knows the state. When your time is up, or you lock it, the guard removes the temporary rule and sudo asks again. The LaunchDaemon also checks at startup, every 15 seconds and whenever the unlock changes, so the rule is removed if the loop crashes or the Mac restarts. Nothing stores your password.

The menu bar app is a few hundred lines of Swift with no dependencies. It runs the bundled `sudo-unlock` script and watches its state folder. When the app has no terminal to ask in, it still uses Touch ID first. If you cancel Touch ID, or it isn't available (lid closed, say), it falls back to a password dialog.

## Before you use it

While sudo is unlocked, **anything running as your user can use sudo without asking you**. That includes coding agents, scripts and anything malicious that happens to run. That's the point of the tool, so keep unlocks as short as the work needs, and lock it when you're done.

With admin prompts turned on, the same goes for macOS administrator dialogs: any app can do what an administrator password would let it, without you seeing a window. Leave it off unless you need it. Password managers' approvals are separate and still ask each time.

## Build from source

```sh
sh scripts/build.sh          # builds build/sudo-unlock.app (universal, ad-hoc signed)
swift scripts/make-icon.swift  # redraws assets/AppIcon.icns
```

## Uninstall

```sh
sudo-unlock unsetup
brew uninstall --cask sudo-unlock    # if you installed with Homebrew
rm -rf ~/.cache/sudo-unlock
```

If you built from source, remove the app and the links instead of running `brew uninstall`:

```sh
rm -rf /Applications/sudo-unlock.app ~/.local/bin/sudo-unlock ~/.local/bin/sudo-lock
```

## License

MIT
