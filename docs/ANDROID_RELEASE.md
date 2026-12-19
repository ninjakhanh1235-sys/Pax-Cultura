# Android APK Release & Auto-Update Guide (Pax Cultura)

Pax Cultura is configured for **Android APK** distribution via **GitHub Releases** (`ninjakhanh1235-sys/Pax-Cultura`), with a built-in in-game update checker (`scripts/core/app_updater.gd`).

## How Auto-Updates Work
1. On startup, `AppUpdater` queries `https://api.github.com/repos/ninjakhanh1235-sys/Pax-Cultura/releases/latest`.
2. It compares the latest GitHub release tag (e.g. `v0.7.0`) against `application/config/version` in `project.godot` (currently `0.6.0`).
3. If a newer version is available, an **Update Available** modal pops up in-game with release notes and a **Download & Install** button that opens the direct `.apk` download link in Android so players can update in-place.

> **Important for In-Place Updates:** Android only allows installing a newer APK over an existing install (keeping save data) if **both APKs are signed with the same keystore**.

---

## One-Time Setup: Create a Release Keystore (Recommended)
Run this once on your PC (requires JDK 17 `keytool`):
```powershell
keytool -genkeypair -v -keystore pax-cultura-release.keystore -alias paxcultura -keyalg RSA -keysize 2048 -validity 10000
```
Keep `pax-cultura-release.keystore` somewhere safe (**never commit it to git**).

### To Use Automated GitHub Actions Releases
Encode the keystore to Base64 in PowerShell:
```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("pax-cultura-release.keystore")) | Set-Clipboard
```
In your GitHub repository → **Settings → Secrets and variables → Actions**, add:
- `ANDROID_KEYSTORE_BASE64` — the Base64 string from above
- `ANDROID_KEYSTORE_USER` — `paxcultura` (the `-alias` you used)
- `ANDROID_KEYSTORE_PASS` — the password you chose

---

## Releasing a New Version
1. Bump the version in **two places**:
   - `project.godot`: `config/version="0.7.0"`
   - `export_presets.cfg`: `version/name="0.7.0"` and increment `version/code` (e.g. `2` → `3`)
2. Commit and push a matching `v` tag:
   ```powershell
   git add project.godot export_presets.cfg
   git commit -m "Release v0.7.0"
   git tag v0.7.0
   git push origin main --tags
   ```
3. GitHub Actions (`.github/workflows/android-release.yml`) automatically exports `pax-cultura-v0.7.0.apk` and creates the GitHub Release.
4. Everyone running `v0.6.0` will automatically get the **Update Available: v0.7.0** popup on next launch!

## Exporting Locally in Godot Editor (Alternative)
1. In Godot Editor → **Editor → Manage Export Templates** → install templates for `4.8.stable`.
2. **Editor → Editor Settings → Export → Android** → set your **Java SDK (JDK 17)** and **Android SDK** paths.
3. **Project → Export → Android** → attach your release keystore (under Keystore) → **Export Project** to `build/android/pax-cultura.apk`, then upload that `.apk` to a new GitHub Release tagged `v0.6.0`.
