
<h1>PackageSwitcher</h1>
<img src="./docs/assets/AppIcon-iOS-Default-1024x1024@1x.png" alt="PackageSwitcher icon" width="90" align="right">

<p>
  PackageSwitcher is a native macOS utility for switching the shell environment in your existing
  <code>.bash_profile</code> between Homebrew and MacPorts.
</p>

## What's New in v1.0.2

[Download PackageSwitcher v1.0.2 (ZIP)](https://github.com/BlackRockCity/PackageSwitcher/releases/download/v1.0.2/PackageSwitcher-1.0.2.zip) · [Release notes](https://github.com/BlackRockCity/PackageSwitcher/releases/tag/v1.0.2)

- Choose **PackageSwitcher → Check for Updates…** to view release notes and download the latest ZIP.
- See which manager is active and which one you've selected. Use **Cancel Selection** to discard a pending switch.
- **Current Profile** and **Preview After Applying** now show line numbers, with clearer contrast and smoother horizontal scrolling for long lines. **Diff** handles repeated lines more accurately.
- Collapsing the preview now gives you a more compact window with a smoother transition.
- New tooltips explain the controls, with improved accessibility and translations across all ten languages.

## Overview

PackageSwitcher is designed for people who use Homebrew and MacPorts on the same Mac and want a clearer, safer way to choose which package manager takes precedence in new Terminal sessions.

Both package managers can coexist. When they provide commands with the same name, the version found earlier in `PATH` usually runs. PackageSwitcher makes the relevant profile lines visible, previews the result, and shows a diff before writing any changes.

## Is This Even a Good Idea?

MacPorts has some security advantages because it requires `sudo` before installing packages, while Homebrew offers some packages that are not available in MacPorts. I decided to complicate my life by using both package managers, and PackageSwitcher makes it easier to switch between them. I have used this workflow and found it useful. If you are reading this and think there is a better approach, critique is welcome. Maybe I will learn something!

## Why This Exists

- Homebrew and MacPorts can both be installed on one Mac.
- Each package manager adds directories to the shell environment.
- `PATH` order determines which copy of an overlapping command runs.
- Manual startup-file edits are easy to mistype or apply inconsistently.
- PackageSwitcher exposes the active state and the exact proposed changes.
- Each package manager has some packages which are unique.

## What It Does

- Targets the current user's `~/.bash_profile`.

- Detects the expected active Homebrew or MacPorts lines.

- Switches between the exact Homebrew and MacPorts profile blocks used by the app.

- Provides Current Profile, Preview After Applying, and Diff views.

- Preserves unrelated `.bash_profile` content.

- Creates a timestamped backup before writing:
  
  ```text
  .bash_profile.PackageSwitcherBackup-yyyyMMdd-HHmmss
  ```

- Writes the updated profile atomically.

- Warns when expected Homebrew or MacPorts installation paths are unavailable.

PackageSwitcher does not use managed block markers and does not modify `.zprofile`, `.zshrc`, or other shell startup files.

## What It Does Not Do

- Install Homebrew
- Install MacPorts
- Uninstall packages
- Migrate packages between package managers
- Merge Homebrew and MacPorts dependency trees
- Make both package managers share a package database
- Automatically configure zsh startup files

## Features

### Switching

- Switch between Homebrew and MacPorts
- Show the currently detected package manager
- Display the exact `.bash_profile` path being edited

### Review

- Current profile view
- Preview before applying
- Row-highlighted diff view
- Horizontal and vertical scrolling for long profile content

### Safety

- Preview and diff before writing
- Timestamped backup created before each switch
- Atomic profile writes
- Unrelated profile content retained

### macOS Experience

- Native SwiftUI interface
- Light and dark mode support
- Localized status, warning, error, success, and accessibility text
- Support link in the app and About window

## Installation

Download the PackageSwitcher app ZIP from [GitHub Releases](https://github.com/BlackRockCity/PackageSwitcher/releases/latest) or choose **Download ZIP** in the update window. Quit PackageSwitcher, unzip the download, and move PackageSwitcher to Applications, replacing the previous copy if prompted.

Alternatively, build PackageSwitcher from source using Xcode.

## Usage

1. Launch PackageSwitcher.
2. Review the detected active package manager and profile path.
3. Select Homebrew or MacPorts.
4. Inspect **Preview After Applying** and **Diff**.
5. Apply the switch.
6. Open a new Terminal window, or restart Terminal, for the environment change to take effect.

## Safety and Recovery

PackageSwitcher edits shell startup configuration. Review the preview and diff before applying a change.

Before writing, the app saves the current `.bash_profile` in the same directory using a timestamped filename. To restore one manually:

```bash
cp ~/.bash_profile.PackageSwitcherBackup-YYYYMMDD-HHMMSS ~/.bash_profile
```

Replace the timestamp with the backup you want to restore. You can also make your own backup before early use:

```bash
cp ~/.bash_profile ~/.bash_profile.backup
```

Back up only the shell profile you actually use. PackageSwitcher itself edits `.bash_profile` only.

## Localization

PackageSwitcher currently ships with these localizations:

|                                                          |                                                                                         |
| -------------------------------------------------------- | --------------------------------------------------------------------------------------- |
| • English<br>• Arabic<br>• French<br>• German<br>• Hindi | • Japanese<br>• Korean<br>• Portuguese<br>• Simplified Chinese (`zh-Hans`)<br>• Spanish |

Arabic includes right-to-left interface support. Shell commands, paths, and environment variables remain left-to-right for readability and accuracy.

The app follows the language selected by macOS. 

## Screenshots

PackageSwitcher shows the current `.bash_profile`, a preview of what will be written, and a diff view so you can verify the exact changes before applying them.

### Current Profile

![PackageSwitcher current profile screenshot](./docs/screenshots/v1/screenshot1.png)

### Preview After Applying

![PackageSwitcher preview after applying screenshot](./docs/screenshots/v1/screenshot2.png)

### Diff View

![PackageSwitcher diff view screenshot](./docs/screenshots/v1/screenshot3.png)

## Troubleshooting

After switching, open a new Terminal window and inspect the effective environment:

```bash
echo $SHELL
echo $PATH | tr ':' '\n'
which brew
which port
brew --prefix
port version
```

PackageSwitcher expects:

- Homebrew at `/opt/homebrew/bin/brew`
- MacPorts directories at `/opt/local/bin` and `/opt/local/sbin`

Homebrew installations under `/usr/local` are not detected by the current switching logic.

## Building From Source

Requirements:

- macOS 14.3 or later
- Xcode with the macOS SDK

Build and run:

1. Open `PackageSwitcher.xcodeproj` in Xcode.
2. Select the **PackageSwitcher** scheme.
3. Select **My Mac** as the run destination.
4. Build and run with **Command-R**.

From the command line:

```bash
xcodebuild \
  -project PackageSwitcher.xcodeproj \
  -scheme PackageSwitcher \
  -configuration Debug \
  build
```

### Publishing Updates

Use a GitHub release tag matching the app version, such as `v1.0.2`. Attach the built app as `PackageSwitcher-1.0.2.zip` and publish the release as the latest stable version. GitHub's automatically generated source archives are not app downloads.

## Support

If PackageSwitcher saves you time or helps you manage a dual Homebrew/MacPorts setup, you can buy me a coffee here:

☕ https://buymeacoffee.com/blackrockcity

## License

PackageSwitcher is licensed under the [GNU General Public License version 3](LICENSE).
