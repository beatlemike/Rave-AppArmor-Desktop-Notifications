<img src="Rave%20AppArmor%20Notifications%20Icon.png" alt="Rave AppArmor Notifications" width="128">

# RAVE AppArmor Desktop Notifications
![platform][platform-Jamf-shield] ![language][language-zshell-shield]

**macOS** package scripts for use in **Jamf** that boot out, rewrite and restart the RAVE AppArmor Desktop Notifications LaunchAgent during install.

---

## Overview

| Script | Boots Out Old Agent | Writes LaunchAgent | Validates Plist | Starts Agent for User | Skips Without User |
|--------|---------------------|--------------------|-----------------|-----------------------|--------------------|
| [Pre Install Rave AppArmor](Pre%20Install%20Rave%20AppArmor.zsh) | ✅ | ❌ | ❌ | ❌ | ✅ |
| [Post Install Rave AppArmor](Post%20Install%20Rave%20AppArmor.zsh) | ❌ | ✅ | ✅ | ✅ | ✅ |

---

## Table of Contents

- [What It Does](#what-it-does)
- [Where It Looks](#where-it-looks)
- [How It Works](#how-it-works)
- [Usage](#usage)
- [Notes for Developers](#notes-for-developers)

---

## What It Does

- Boots out the running AppArmor LaunchAgent before the app is updated
- Writes the LaunchAgent with your AppArmor server URL after install
- Validates the plist and sets root ownership so launchd will load it
- Starts (or restarts) Desktop Notifications for the logged-in user
- Leaves the agent to start at next login when no one is logged in

---

## Where It Looks

**LaunchAgent:**
```
/Library/LaunchAgents/com.cutcom.apparmor.apparmordesktopmac.plist
```

**System-level paths:**
- `/Applications/Desktop Notifications.app`
- `gui/<uid>/com.cutcom.apparmor.apparmordesktopmac` (launchd service)

**Log file:**
```
~/Library/Logs/ORG/Pre Install Rave AppArmor <date>.log
~/Library/Logs/ORG/Post Install Rave AppArmor <date>.log
```
Logs go to `/Library/Logs/ORG` when no one is logged in.

---

## How It Works

1. **Pre Install: Check for a user**
   - Exits cleanly if no one is logged in or the LaunchAgent plist doesn't exist

2. **Pre Install: Boot out the agent**
   - Runs `launchctl bootout` in the user's GUI session so the app can be replaced
   - Logs a warning if the agent wasn't loaded

3. **Post Install: Write the LaunchAgent**
   - Fails if `Desktop Notifications.app` isn't installed
   - Writes the plist with the server URL, `RunAtLoad` and `KeepAlive`
   - Sets `root:wheel 644` and validates it with `plutil -lint`

4. **Post Install: Start the agent**
   - Skips if no one is logged in (launchd starts it at next login)
   - Runs `launchctl enable`, `bootstrap`, then `kickstart -k` to start or restart it
   - Fails if `kickstart` doesn't succeed

---

## Usage

Intended to be deployed as the preinstall and postinstall scripts of the RAVE AppArmor package in Jamf:

- Must be run as root
- Installs on all managed Mac computers in scope of the AppArmor policy
- Doesn't require a logged-in user; the agent starts at next login if no one is logged in

---

## Notes for Developers

- The server URL lives in `server_url` in the Post Install script
- `KeepAlive` is on, so the agent relaunches if Desktop Notifications quits
- `launchctl bootstrap` fails if the agent is already loaded; that's expected and only logged as a warning, `kickstart -k` handles the restart
- Both scripts exit `0` when skipping so the package install doesn't fail

[platform-Jamf-shield]: https://img.shields.io/badge/platform-Jamf-blue
[language-zshell-shield]: https://img.shields.io/badge/language-zshell-green
