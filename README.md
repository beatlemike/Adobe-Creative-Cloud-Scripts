<img src="Adobe%20CC%20Scripts%20Icon.png" alt="Adobe CC Scripts" width="128">

# Adobe Creative Cloud Scripts
![platform][platform-Jamf-shield] ![language][language-zshell-shield]

Scripts for deploying, licensing, and maintaining Adobe Creative Cloud on lab/classroom and Self Service Mac computers via Jamf.

---

## Script Overview

| Script | Purpose | Type |
|--------|---------|------|
| [Install NUL](Install%20NUL.zsh) | Writes and locks Adobe ServiceConfig.xml for Named User License Mac computers | Install |
| [Install SDL - Self Service](Install%20SDL%20-%20Self%20Service.zsh) | Configures Self Service ServiceConfig.xml, activates Shared Device License | Install |
| [Install SDL - Labs & Classrooms](Install%20SDL%20-%20Labs%20&%20Classrooms.zsh) | Configures locked-down ServiceConfig.xml, activates Shared Device License | Install |
| [Uninstall Old Adobe Versions](Uninstall%20Old%20Adobe%20Versions.zsh) | Removes old major versions and unapproved Adobe apps | Uninstall |
| [Fix Adobe Premiere 26 First Launch](Fix%20Adobe%20Premiere%2026%20First%20Launch.zsh) | Pre-stages Premiere 26 preferences to stop the first launch hang | Fix |

---

## Table of Contents

- [Logging](#logging)
- [Install NUL](#install-nul)
- [Install SDL - Self Service](#install-sdl---self-service)
- [Install SDL - Labs & Classrooms](#install-sdl---labs--classrooms)
- [Generating the Preconditioning JSON Base64 Payload](#generating-the-preconditioning-json-base64-payload)
- [Uninstall Old Adobe Versions](#uninstall-old-adobe-versions)
- [Fix Adobe Premiere 26 First Launch](#fix-adobe-premiere-26-first-launch)

---

## Logging

All scripts are built on the macOS Script Template and log every step to the terminal (visible in Jamf policy logs) and to a timestamped log file.

| Script | Log Location |
|--------|--------------|
| Install NUL, Install SDL (both), Fix Adobe Premiere 26 First Launch | `~/Library/Logs/ORG` if a user is logged in, otherwise `/Library/Logs/ORG` |
| Uninstall Old Adobe Versions | `/Library/Logs/ORG` |

Log files are named `<Script Name> YYYY-MM-DD HH.MM.SS.log`. Each run opens with a banner and closes with a ✅ Complete or ❌ Failed (exit code) banner.

---

## Install NUL

**Purpose:** Writes and locks the Adobe `ServiceConfig.xml` file for Mac computers on Named User Licensing (no Shared Device License activation needed).

**What It Does**
1. Writes `/Library/Application Support/Adobe/OOBE/Configs/ServiceConfig.xml` with Self Service panels visible, `SelfServeInstalls` and `AppsAutoUpdate` enabled
2. Sets it to `root:wheel` / `644` and locks it (`chflags uchg`) so Adobe installs and updates can't overwrite it, then verifies the lock stuck
3. Removes any existing `/Library/Application Support/Adobe/OperatingConfigs`

**Usage:** Deployed via Jamf. Exits `1` if the ServiceConfig.xml write, permissions, or lock fails, `0` otherwise.

---

## Install SDL - Self Service

**Purpose:** Provisions a Mac computer for Adobe Shared Device Licensing (SDL) with Self Service enabled, so users can install Adobe apps on demand.

**What It Does**
1. Writes `ServiceConfig.xml` with `AppsPanel` visible and `SelfServeInstalls` enabled
2. Locks `ServiceConfig.xml` so apps can't overwrite it, then verifies the lock stuck
3. Removes any existing `/Library/Application Support/Adobe/OperatingConfigs`
4. Downloads the Adobe Licensing Toolkit DMG directly from Adobe, mounts it, and copies the `adobe-licensing-toolkit` binary to `/Library/Application Support/JAMF/ORG/ORG SDL License/`
5. Writes the embedded preconditioning JSON (see [below](#generating-the-preconditioning-json-base64-payload)) to that same folder
6. Runs `--precondition --install`, then `--activate`, then `--licenseInformation` to verify the license landed correctly (expects at least 24 active SDL licenses)

**Usage:** Deployed via Jamf.
- Exits `1` right away if the ServiceConfig.xml, toolkit download, or JSON write fails
- If precondition, activate, or verify fails, the script keeps going so everything gets logged, then exits `1` at the end
- Exits `0` otherwise

---

## Install SDL - Labs & Classrooms

**Purpose:** Identical licensing flow to Install SDL - Self Service, but for locked-down lab/classroom Mac computers where users should not see Self Service panels or trigger their own installs/updates.

**What It Does**

Same six steps as Install SDL - Self Service, except the `ServiceConfig.xml` it writes has:
- `AppsPanel` and `FilesPanel` hidden
- `MarketPanel` masked
- `SelfServeInstalls`, `SelfServePluginsInstall`, and `AppsAutoUpdate` all disabled

**Usage:** Deployed via Jamf. Same exit behavior as Install SDL - Self Service.

---

## Generating the Preconditioning JSON Base64 Payload

Both SDL install scripts embed a `writePreconditioningJson` function that decodes a base64 blob directly into `ngl-preconditioning-data.json`, rather than downloading it at runtime. This keeps the script self-contained and avoids depending on network access to a source we don't control at that step.

**Where the source file comes from:** Adobe generates `ngl-preconditioning-data.json` from the Adobe Admin Console, tied to the org's Shared Device License package for deployment mode `NAMED_USER_EDUCATION_LAB`. Download it from the same Admin Console package page you'd use to pull the Licensing Toolkit itself.

**To generate the base64 payload:**

```zsh
base64 -i /path/to/ngl-preconditioning-data.json -o /path/to/preconditioning.b64
```

- `-i` is the input JSON file from Adobe
- `-o` writes the encoded output to a text file so it's easy to copy/paste

**To embed it in the script:**

1. Open `preconditioning.b64` and copy its full contents
2. In the script, replace the placeholder line:
   ```
   <<base64 version of Preconditioning JSON>>
   ```
   with the copied base64 text, keeping it between the `<<'ADOBE_PRECONDITIONING_JSON_PAYLOAD'` and `ADOBE_PRECONDITIONING_JSON_PAYLOAD` heredoc markers already in the script
3. At runtime, `writePreconditioningJson` pipes that block through `base64 -D` and writes the decoded result to `ngl-preconditioning-data.json` on disk before the toolkit's `--precondition` step reads it

**When to regenerate:** Whenever Adobe reissues the SDL package (e.g., licensing changes, renewed term, or a support-directed reset), re-download the JSON from Admin Console and repeat the steps above to refresh the embedded payload in both SDL scripts.

---

## Uninstall Old Adobe Versions

**What It Does**

- Scans `/Applications` for Adobe apps with year-based major versions (e.g., `Photoshop 2025`, `Photoshop 2026`)
- Removes any Adobe apps not in the approved product list. If anything other than an Adobe title is listed, it will remove all Adobe apps.
- Keeps only the newest year version of each approved product
- Removes matching uninstall payloads from `/Library/Application Support/Adobe/Uninstall`
- Removes matching Utilities wrappers from `/Applications/Utilities/Adobe Installers`

**Where It Looks**

| Location | Reason |
|----------|--------|
| `/Applications` | Scans up to 2 levels deep for `Adobe *.app` bundles |
| `/Library/Application Support/Adobe/Uninstall` | Matches and removes leftover uninstall payloads |
| `/Applications/Utilities/Adobe Installers` | Matches and removes leftover installer wrappers |

**Why It Exists**

Every year Creative Cloud deployments include new major versions when apps are upgraded. Older installs consume disk space and can interfere with support workflows. This script enforces a single-version-per-product standard and removes any apps not included in the licensed All Apps package.

**How It Works**

1. **Scan `/Applications`**
   - Finds all `Adobe *.app` directories up to 2 levels deep
   - Extracts a 4-digit year from either the app name or its parent folder
   - Groups discovered apps by base product name into a lookup map
   - Exits `0` early if no year-versioned Adobe apps are found

2. **Remove Unapproved Products (Year-Versioned)**
   - Iterates the product map and removes any entry not matching the `required_apps` list
   - Removed entries are unset from the map before version comparison

3. **Remove Unapproved Products (Non-Year-Versioned)**
   - Scans `/Applications` at depth 1 for `Adobe *` folders without a year in the name
   - Skips `/Applications/Adobe Creative Cloud` (system managed)
   - Removes any folder whose base name is not in `required_apps`

4. **Remove Older Major Versions**
   - For each remaining product, compares all detected years
   - Keeps the newest; removes all older year-versioned folders
   - Reads `CFBundleShortVersionString` from the app bundle plist to get the internal major version number

5. **Clean Uninstall Payloads**
   - For each removed app, checks `$uninstall_root` for `.app` bundles whose name contains `_<internal_major>_`
   - Removes any matches

6. **Clean Utilities Wrappers**
   - For each removed app, scans `$util_installers` and uses `strings` to check binary contents for `_<internal_major>_`
   - Removes any matches

**Usage:** Deployed via Jamf. Exits `0`.

**Jamf Parameters:**

| Parameter | Default | Description |
|-----------|---------|-------------|
| `$4` | `no` | Dry run mode — set to `yes` to log actions without removing anything |
| `$5` | _(empty)_ | Comma-separated product override list (e.g., `Photoshop,Illustrator,Premiere Pro`) |

**Default approved products (if no override is set):**

`Creative Cloud`, `Acrobat`, `After Effects`, `Audition`, `Bridge`, `Character Animator`, `Dimension`, `Dreamweaver`, `Illustrator`, `InCopy`, `InDesign`, `Lightroom Classic`, `Media Encoder`, `Photoshop`, `Premiere Pro`, `Premiere Rush`, `XD`

**Notes for Developers**

- Year detection uses a regex match (`[0-9]{4}`) and apps without a year are skipped but may still be caught by the unapproved removal
- The `safeRm` guard refuses to delete an empty path, `/`, or `/Applications`
- A dry run parameter is included to test before any deployment

---

## Fix Adobe Premiere 26 First Launch

**Purpose:** Pre-stages Premiere Pro 26 preferences for the logged-in user so Premiere doesn't hang on first launch while initializing a microphone or audio interface driver.

**What It Does**
1. Gets the logged-in user and exits `0` if no one is logged in (or it's `loginwindow` / `root`)
2. Creates `~/Documents/Adobe/Premiere Pro/26.0/Profile-<username>` if it doesn't already exist
3. Writes `Adobe Premiere Pro Prefs` with the default audio input set to "No Input" and UI GPU rendering disabled
4. Sets the user as owner of `~/Documents/Adobe`

**Notes**
- The prefs file is overwritten every time the script runs
- "No Input" stays set until the user picks an input in Premiere's Audio Hardware preferences
- Only targets Premiere 26 (the `26.0` folder), since that's the version with the hang
- Needs a user logged in, so it won't do anything at the login window

**Usage:** Deployed via Jamf. Exits `1` if creating the directories, writing the prefs file, or setting ownership fails, `0` otherwise.

[platform-Jamf-shield]: https://img.shields.io/badge/platform-Jamf-blue
[language-zshell-shield]: https://img.shields.io/badge/language-zshell-green