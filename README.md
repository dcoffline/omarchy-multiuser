# omarchy-multiuser

Repeatable, reversible "factory stamp" to turn a standard single-user [Omarchy](https://omarchy.org/) install into a polished multi-user desktop without modifying a single packaged file under `/usr/share/omarchy/`.

## What It Configures

- **SDDM on native Wayland (`sway` kiosk):** Replaces single-user `greetd` with SDDM running a locked-down Sway greeter (`/etc/sddm/sway.conf`, `layer-shell`, no Xorg, no DPMS blanking hangs on AMD GPUs) and `ReuseSession=true`.
- **Omarchy-native Qt6 SDDM theme:** Installed to `/usr/share/sddm/themes/omarchy/`. Dynamically reads `/var/lib/omarchy/login/colors` so the login screen follows Omarchy's active theme palette, with the 5-band SVG wordmark, user pills (`←`/`→` or `Ctrl+Tab`), error-shake animation, session switcher, and power controls.
- **Shared lock-screen plugin (`local.lock`):** Built dynamically at install/update time by patching the host's own `/usr/share/omarchy/shell/plugins/lock` with `files/lock-plugin/UPSTREAM.patch`:
  - Active username badge above the password field
  - **Switch user (`F2` / `Ctrl+Shift+S`)** button gated on `org.freedesktop.DisplayManager.Seat.CanSwitch`
  - Pauses fingerprint auth and display blanking while switched away to another VT
  - Listens for `org.freedesktop.login1.Session.Unlock` so returning via SDDM (`ReuseSession=true`) unlocks automatically without a second password prompt
- **Direct "Switch User" menu entry:** Adds **System → Switch User** via `~/.config/omarchy/extensions/omarchy-menu.jsonc` and `/usr/local/bin/omarchy-system-switch-user` (locks the session first, then switches seat0 to the greeter).
- **Non-admin theme polish:** Scoped `NOPASSWD` sudoers rule (`/etc/sudoers.d/omarchy-multiuser-browser-policy`) for `/usr/bin/omarchy-theme-set-browser-policy [0-9a-f]{6}` so standard (non-`wheel`) users don't get `pkexec` admin prompts when switching themes.
- **PAM GNOME Keyring unlock:** Mirrors Omarchy's guarded `pam_gnome_keyring.so` auth rule into `/etc/pam.d/sddm` so users with a password-encrypted `login.keyring` unlock seamlessly without creating one for passwordless `Default_keyring` users.
- **Systemd boot/shutdown parity:** Mirrors Omarchy's `greetd.service.d` drop-ins (`omarchy-system-wait-drm` and `omarchy-shutdown-splash.service`) onto `/etc/systemd/system/sddm.service.d/`.
- **Clean non-admin UX:** Configures `/etc/skel` and standard users with `local.lock`, the Switch User menu entry, seeded migration markers, `first-update` marked done, and `omarchy.system-update` hidden from the bar.

## Quick Start (Fresh Omarchy Machine)

```bash
git clone https://github.com/<your-username>/omarchy-multiuser.git
cd omarchy-multiuser

# 1. Stamp the system, SDDM Wayland theme, local.lock, /etc/skel, and your admin user
#    Add --passwordless-luks on a trusted homebound desktop (omit on laptops)
sudo ./omarchy-multiuser install

# 2. Add standard (non-sudo) users (creates account, prompts for password,
#    enables local.lock + Switch User menu, hides update icon, seeds migrations)
sudo ./omarchy-multiuser add-user brooks
sudo ./omarchy-multiuser add-user kyler

# 3. Reboot into SDDM (Wayland/Sway)
reboot
```

## Ongoing Maintenance

Run system updates as your admin (`wheel`) user via `omarchy update`, then sync non-admin users when new Omarchy migrations or lock-screen updates ship:

```bash
# Check non-admin user state & pending migrations
sudo ./omarchy-multiuser status

# Run user-safe pending migrations for non-wheel users
sudo ./omarchy-multiuser sync-users

# Same, and mark root/sudo migrations done (already applied by admin's `omarchy update`)
sudo ./omarchy-multiuser sync-users --mark-done

# Rebuild /usr/local/share/omarchy-plugins/local.lock after an upstream omarchy.lock update
sudo ./omarchy-multiuser update-lock
```

## Rollback

```bash
sudo ./omarchy-multiuser uninstall
```

Reverts back to stock single-user `greetd` + built-in `omarchy.lock`, restores the backed-up `/etc/pam.d/sddm`, and removes all files installed by this repo (existing user accounts are left untouched). Original `/etc` backups are stored in `/var/backups/omarchy-multiuser-*`.
