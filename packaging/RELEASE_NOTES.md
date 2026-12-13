lightdm-gtk-greeter with a **login method selector** (Password, Fingerprint, YubiKey) and a **touchscreen mode** with big icon buttons.

## Debian sid / forky packages, amd64

Built by GitHub Actions from this tag, with Debian's own lightdm-gtk-greeter packaging (packaging/debian-sid), against the patched LightDM from https://github.com/styx-tdo/lightdm/releases. Install both; setup steps are in the LightDM release notes.

* Touchscreen mode: `touch-mode=true` under `[greeter]` in `/etc/lightdm/lightdm-gtk-greeter.conf`.
* On-screen keyboard: add `keyboard=onboard` and `a11y-states=+keyboard` (package onboard).

`SHA256SUMS` lists checksums for all files.
