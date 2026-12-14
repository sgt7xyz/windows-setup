# Windows 11 Setup

Menu-driven PowerShell scripts that automate the post-install setup, debloat, and upkeep of a
Windows 11 Pro workstation.

[![License: PolyForm Small Business 1.0.0](https://img.shields.io/badge/license-PolyForm_Small_Business-blue)](https://polyformproject.org/licenses/small-business/1.0.0)

![Windows logo](images/winlogo.png)

## Overview

This repository turns a fresh Windows 11 install into a developer friendly, privacy conscious
machine. It renames the PC, patches Windows, installs and removes winget packages, installs Chrome,
the Fira Code Nerd Font, Windows Terminal with Oh My Posh and mise, wallpapers, and Git defaults.
An opt-in step removes bloatware and applies privacy and performance tweaks, and another schedules
maintenance tasks that reapply those tweaks after Windows updates. Fork it and edit the list files
to suit your machine.

## Architecture

`win11-setup.ps1` checks for administrator rights, dot-sources `win11-functions.ps1`, and shows a
numbered menu. Each option calls one function. `scripts/win11-maintenance.ps1` is a standalone
copy of the tweak functions that Task Scheduler runs as SYSTEM.

```text
win11-setup.ps1 --> win11-functions.ps1 --> winget, PSWindowsUpdate, registry, services, git
                              |
                              +--> winget_install.txt, winget_uninstall.txt, debloat_list.txt,
                              |    configs/, fonts/, wallpapers/
                              +--> scripts/win11-maintenance.ps1 --> Task Scheduler (weekly, monthly)
```

## Prerequisites

| Requirement                        | Version         |
| :--------------------------------- | :-------------- |
| Windows 11 Pro                     | Current release |
| Windows PowerShell or PowerShell 7 | 5.1 or newer    |
| An administrator account           | Not applicable  |
| Internet access                    | Not applicable  |

## Quick start

1. Clone this repository, or download and extract it.

   ```powershell
   git clone https://github.com/sgt7xyz/windows-setup.git
   cd windows-setup
   ```

1. Double-click `bootstrap.cmd` in the repository folder. It asks for administrator rights (UAC),
   signs the scripts, trusts the signing certificate for this machine, and opens the setup menu.
   Windows shows a security prompt once. Check that its thumbprint matches the one in the bootstrap
   output, then click **Yes**. See [Script signing](#script-signing).

   Later, start the menu with `powershell -ExecutionPolicy AllSigned -NoProfile -File .\win11-setup.ps1`
   from an administrator PowerShell. Run `bootstrap.cmd` again after you edit any script.

## Script signing

The scripts are signed with a self-signed certificate that exists only on this machine. No PKI is
involved. Trust is set machine-wide, and the execution policy is never changed. Scripts run under
`AllSigned` for one process at a time, so unsigned or edited code will not run. The scheduled
maintenance task runs under `AllSigned` as well.

`bootstrap.cmd` does the following, and you only need to run it once per machine:

- Creates a non-exportable code-signing certificate in your user store (the private key cannot be exported).
- Trusts the certificate machine-wide. Windows applies machine-wide trust to every user session and to
  the SYSTEM task. Windows may show a security prompt for this, so check the thumbprint before you
  click **Yes**.
- Signs `win11-setup.ps1`, `win11-functions.ps1`, every file in `scripts\`, and your PowerShell
  profiles, with a timestamp from `timestamp.digicert.com`. The timestamp keeps the signatures valid
  after the certificate expires. If that server is unreachable, the files are signed without it, and
  a warning is logged.
- Installs a git clean filter for `*.ps1`. Commits store the unsigned scripts, so signature blocks never
  reach the repository. The signed copies stay in your working folder.
- Writes a log to `logs\bootstrap.log`.

Notes:

- Run `bootstrap.cmd` again after you edit any script. An edit invalidates the signature, and `AllSigned`
  then refuses to run the file.
- Option 12 checks that the maintenance script is signed and stops with an error if it is not. Run
  `bootstrap.cmd` first.
- `Install-OhMyPosh` (option 8) re-signs your PowerShell profiles after it edits them.
- Each copy of the repository needs its own certificate. Signatures from another machine will not
  verify here, so a fork needs to run `bootstrap.cmd` on its own machine.
- The Oh My Posh line in your profile uses `oh-my-posh init pwsh --eval`. The generated init code is
  returned as text, not written to a file, so `AllSigned` does not block it.
- PSReadLine 2.4.5 failed to load under `AllSigned` in testing, and it printed errors when the profile
  ran. Scripted runs use `-NoProfile`, so they avoid this. The cause is not known yet.

Check a file with:

```powershell
Get-AuthenticodeSignature .\win11-functions.ps1 | Format-List Status, StatusMessage
```

## Configuration

This project reads no environment variables. Behavior is controlled by the files below.

| File or folder                   | Description                                     | Default                         |
| :------------------------------- | :---------------------------------------------- | :------------------------------ |
| `winget_install.txt`             | winget IDs. `[admin]` or `[user]` sets scope    | Browsers, CLI, editors, DevOps  |
| `winget_uninstall.txt`           | winget IDs to uninstall. Same `[admin]`/`[user]` | Same categories as install     |
| `debloat_list.txt`               | Appx package names to remove, wildcards allowed | Xbox, Widgets, consumer apps    |
| `configs/Terminal/settings.json` | Windows Terminal settings                       | Fira Code Nerd Font, Catppuccin |
| `configs/OhMyPosh/`              | Oh My Posh prompt theme                         | Catppuccin Macchiato            |
| `configs/Git/.gitignore_global`  | Global Git ignore file copied to your profile   | Common OS and editor files      |
| `fonts/FiraCode/`                | Offline copy of the Fira Code Nerd Font         | 20 font files                   |
| `wallpapers/`                    | Wallpapers copied to `Pictures\Wallpapers`      | `01.png` set as the desktop     |

## Usage

Run `.\win11-setup.ps1` as administrator and pick a step by number. Option **13** runs steps 1 to 4
and 6 to 10 in order. It skips steps 5, 11, and 12, which you run on their own.

| Option | Group                    | Step                                                 |
| -----: | :----------------------- | :--------------------------------------------------- |
|      1 | System configuration     | Rename the PC                                        |
|      2 | System configuration     | Install winget                                       |
|      3 | System configuration     | Update and patch Windows                             |
|      4 | Package management       | Install winget packages                              |
|      5 | Package management       | Uninstall winget packages                            |
|      6 | Applications and tools   | Install Google Chrome                                |
|      7 | Applications and tools   | Install fonts                                        |
|      8 | Applications and tools   | Install Windows Terminal, Oh My Posh, and mise setup |
|      9 | Applications and tools   | Install wallpapers                                   |
|     10 | Applications and tools   | Configure Git                                        |
|     11 | Cleanup and optimization | Debloat and optimize Windows (asks first)            |
|     12 | Automation               | Schedule weekly and monthly maintenance tasks        |
|     13 | All                      | Execute all setup steps (asks first)                 |
|      0 | Exit                     | Exit                                                 |

Steps 4, 5, and 11 write logs to the `logs/` folder in the repository. Step 3 writes its update log
to `C:\<ComputerName>_<date>_MSUpdates.log`.

### Admin and user packages

Steps 4 and 5 read the `[admin]` and `[user]` headers in `winget_install.txt` and
`winget_uninstall.txt`. Packages under `[admin]`, the default, run in the elevated session. Packages
under `[user]`, such as `astral-sh.uv`, run without elevation for the signed-in user.

Windows cannot drop elevation inside a running process, so for `[user]` packages the script
registers a temporary scheduled task for the signed-in user with a limited token, waits for it to
finish, and removes it. Those packages are installed for the signed-in user, which can differ from
the Administrator account you used to elevate. If nobody is signed in at the console, the
`[user]` packages are skipped and logged as `SKIP`.

### Debloat and optimize

Step 11 asks for confirmation, then removes the apps in `debloat_list.txt` for every user and
de-provisions them so they do not return for new profiles. It also removes News, Weather, consumer
Teams, the Gaming app, and Copilot, uninstalls OneDrive and blocks it by policy, lowers telemetry,
hides Start and lock screen suggestions, disables Recall and Game DVR, turns on file extensions,
hidden files, long paths, and Developer Mode, disables ten optional services, and picks a power
plan based on whether the machine has a battery.

It never touches Windows Defender, Windows Update, the firewall, WMI, the event log, or the print
spooler.

### Scheduled maintenance

Step 12 copies `scripts/win11-maintenance.ps1` to `C:\windows-setup` and registers two tasks under
`\windows-setup\` in Task Scheduler. Both run as SYSTEM.

- **Weekly**, Sunday at 2:00, reapplies the privacy tweaks, service settings, and context menu
  changes.
- **Monthly**, every fourth Sunday at 3:00, does the same and also reapplies the OneDrive block.

Logs go to `C:\windows-setup\logs`. Remove the tasks in Task Scheduler if you no longer want them.

## Project structure

```text
.
├── bootstrap.cmd            # Double-click once: signs, trusts, and opens the menu
├── win11-setup.ps1          # Entry point and menu
├── win11-functions.ps1      # One function per setup step, plus helpers
├── .gitattributes           # Routes *.ps1 through the signature-stripping clean filter
├── scripts/
│   ├── bootstrap.ps1          # Work behind bootstrap.cmd (clean filter, signing, trust, menu)
│   ├── sign-scripts.ps1       # Local code signing for AllSigned (no PKI)
│   ├── strip-signature.sh     # Git clean filter: removes the signature block before commit
│   ├── win11-maintenance.ps1  # Standalone tweaks run by Task Scheduler
│   ├── winget-package.ps1     # Shared winget list parsing and install/uninstall routine
│   └── winget-user.ps1        # Runs [user] winget packages without elevation
├── winget_install.txt       # Packages to install
├── winget_uninstall.txt     # Packages to uninstall
├── debloat_list.txt         # Built-in apps to remove
├── configs/                 # Terminal, Oh My Posh, and Git configs
├── PSScriptAnalyzerSettings.psd1  # Lint rules and 5.1 compatibility checks
├── fonts/FiraCode/          # Offline Nerd Font files
├── wallpapers/              # Desktop wallpapers
├── images/                  # README images
├── FUNCTIONALITY.md         # How the code works
└── LICENSE
```

## Security considerations

- Review every script before running it. The menu needs administrator rights and changes HKLM,
  services, scheduled tasks, and installed apps.
- No execution policy is changed. Scripts run under `AllSigned` for one command, and only signed
  scripts run. Nothing is left set on the machine or your user account.
- Step 11 lowers telemetry and disables tracking services. It leaves every security service alone.
- Step 12 registers tasks that run as SYSTEM. It locks `C:\windows-setup` so only SYSTEM and
  Administrators can write to it. Standard users can read the folder but cannot change the copied
  script.
- The signing certificate's private key is non-exportable and stays in your user store. Anyone who
  can use that key can sign code that the SYSTEM task will run, so protect your user account.
  To revoke the certificate, delete it from `Cert:\CurrentUser\My` and from the `LocalMachine`
  `Root` and `TrustedPublisher` stores (run as administrator).
- No credentials are stored. Set your Git name and email by hand after step 10.

## Testing

There are no automated tests. Lint the scripts with PSScriptAnalyzer and the settings file in this
repository, which also checks that every script stays compatible with Windows PowerShell 5.1.

```powershell
Install-Module PSScriptAnalyzer -Scope CurrentUser
Invoke-ScriptAnalyzer -Path . -Recurse -Settings .\PSScriptAnalyzerSettings.psd1
```

The same command works from PowerShell 7 on macOS or Linux, with `./` in place of `.\`.

Test full runs in a throwaway Windows 11 VM before using them on a real machine.

## Troubleshooting

| Problem                                           | Fix                                                         |
| :------------------------------------------------ | :---------------------------------------------------------- |
| `running scripts is disabled on this system`      | Start the menu with `-ExecutionPolicy AllSigned` as shown in the quick start. |
| A script is `not digitally signed`                | Run `bootstrap.cmd` again after any edit.                    |
| Step 12 says a script is not validly signed       | Run `bootstrap.cmd`, then step 12 again.                     |
| The script says it needs administrator privileges | Reopen PowerShell with **Run as administrator**.            |
| Windows Terminal says it cannot find the font     | Run step 7, then step 8 again.                              |
| The rename does not show up                       | Restart Windows.                                            |
| A package was not installed                       | Check `logs\winget_install.log` for the winget output.      |

## Roadmap

- Install winget itself on machines where it is missing.
- Reapply per user tweaks from the maintenance task for the signed in user, not only SYSTEM.

## License

Released under the [PolyForm Small Business License 1.0.0](LICENSE). It is free for small
businesses, individuals, and nonprofits. Larger organizations need a commercial license from
SGT7 LLC.

## Author

Built by SGT7 LLC.
