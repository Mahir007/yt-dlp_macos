# yt-dlp_macos

`setup-yt-dlp.zsh` installs [yt-dlp](https://github.com/yt-dlp/yt-dlp) on macOS with Homebrew or MacPorts, along with ffmpeg, deno and the Python packages yt-dlp can use. It can also show what's installed and remove it again.

It needs macOS 11 or later, and Homebrew or MacPorts. Homebrew supports only Apple silicon Macs with macOS 15 or later. On other Macs the script warns before it uses Homebrew, which may have to build packages from source there. For Macs without either, `setup-yt-dlp-standalone.zsh` installs yt-dlp and ffmpeg on their own: see [Without a package manager](#without-a-package-manager).

## Quick start

Download `setup-yt-dlp.tar.xz` from [Releases](https://github.com/Mahir007/yt-dlp_macos/releases), then, from the folder it's in:

```sh
tar -xf setup-yt-dlp.tar.xz
./setup-yt-dlp.zsh
```

When it's done, open a new terminal window to use yt-dlp.

## What it installs

|                 | Homebrew | MacPorts |
| --------------- | -------- | -------- |
| Packages        | bash, ffmpeg, atomicparsley, python3, deno, aria2 | bash, ffmpeg, AtomicParsley, py-pip, deno, aria2 |
| Python packages | websockets, requests, mutagen, pycryptodomex, curl-cffi, yt-dlp-ejs, with pip into your user site-packages | The same, as ports: py-websockets, py-requests, py-mutagen, py-pycryptodomex, py-curl-cffi, yt-dlp-ejs |
| yt-dlp          | yt-dlp | yt-dlp, without its ffmpeg variant |
| Settings        | A marked block in `~/.zshrc` that sets `HOMEBREW_NO_ENV_HINTS=1` and puts pip's user folder on `PATH` | `python`, `python3`, `pip` and `pip3` point at MacPorts' newest Python |

Anything you already have is left as it is. If you keep your zsh files in `$ZDOTDIR`, the block goes in `$ZDOTDIR/.zshrc`.

## Usage

```
./setup-yt-dlp.zsh [options]
```

| Option | |
| ------ | - |
| `-m`, `--manager <name>` | Use `homebrew` or `macports`. Without it, the script uses the one it used before, or the one that's installed, and asks if both are. |
| `-u`, `--uninstall` | Remove what the script installed. |
| `-s`, `--status` | Show what's installed. |
| `-d`, `--downloader [<path>]` | Only save [YouTube Downloader Pro](#youtube-downloader-pro) and yt-dlp's config. YouTube Downloader Pro goes to a folder or a file name; the default is `~/Downloads`. Installs nothing. |
| `-n`, `--dry-run` | Show what would be done without changing anything. |
| `-y`, `--yes` | Don't ask questions. Picks Homebrew when both are installed, or MacPorts if Homebrew doesn't support the Mac. |
| `-v`, `--verbose` | Show the output of brew, port and pip as they run. |
| `--no-color` | Don't use colors. Setting `NO_COLOR` does the same. |
| `-h`, `--help` | Show the options. |
| `-V`, `--version` | Show the version. |

Run again after an install, the script asks whether to repair, uninstall, or quit. Repair reinstalls what the script installed and installs anything that's missing. With `--yes` it repairs.

With MacPorts, the script asks for your password once, when it first needs it.

## YouTube Downloader Pro

YouTube Downloader Pro is a menu for downloading audio (MP3 or FLAC), video (MP4 or MKV) or a thumbnail with yt-dlp. At the end of an install, the script asks whether to download it. If you say yes, a save dialog opens in Downloads. Double-click the saved file to start it.

The script fills it in for the package manager it used. Each time it starts, it updates yt-dlp. With MacPorts, it asks for your password only when there's an update. Its extension is hidden in Finder.

Saving it also saves [yt-dlp's config](src/yt-dlp.conf) as `~/.config/yt-dlp/config`, or in `$XDG_CONFIG_HOME`. yt-dlp then uses it for every download, not only YouTube Downloader Pro's. If yt-dlp already has a config, the script leaves it alone and saves none.

To save it without installing anything, for example to get it again:

```sh
./setup-yt-dlp.zsh --downloader
```

If the file is there already, the script asks before replacing it, or replaces it with `--yes`.

## Uninstalling

```sh
./setup-yt-dlp.zsh --uninstall
```

The script lists what it will remove and asks before it starts. It removes only what it installed: packages you had before stay, and so do dependencies and Python packages that something else needs. It takes its block out of `~/.zshrc`, and deletes the file if it created it and nothing else has been added. With MacPorts, `port select` goes back to what it was. A saved YouTube Downloader Pro and yt-dlp's config are left alone.

What the script installed is recorded in `~/Library/Application Support/yt-dlp-setup/state`. If that file is deleted, `--uninstall` has nothing to remove.

## Without a package manager

`setup-yt-dlp-standalone.zsh` downloads yt-dlp_macos, ffmpeg and ffprobe into `/usr/local/bin`, and the yt-dlp-apple-webkit-jsi plugin into yt-dlp's plugins folder. It updates them with `--update`. It needs macOS 10.15 or later.

Download `setup-yt-dlp-standalone.tar.xz` from [Releases](https://github.com/Mahir007/yt-dlp_macos/releases), then, from the folder it's in:

```sh
tar -xf setup-yt-dlp-standalone.tar.xz
./setup-yt-dlp-standalone.zsh
```

yt-dlp is then the `yt-dlp_macos` command.

| | From |
| - | - |
| yt-dlp_macos | [yt-dlp's releases](https://github.com/yt-dlp/yt-dlp/releases/latest) |
| ffmpeg, ffprobe | [martin-riedl.de](https://ffmpeg.martin-riedl.de) on macOS 12 or later. On macOS 10.15 or 11, [evermeet.cx](https://evermeet.cx/ffmpeg/). Its builds are for Intel, so on Apple silicon they need Rosetta. Without it, the script skips them and says how to install Rosetta. |
| [yt-dlp-apple-webkit-jsi](https://github.com/grqz/yt-dlp-apple-webkit-jsi) | [Its releases](https://github.com/grqz/yt-dlp-apple-webkit-jsi/releases/latest), unzipped into `${XDG_CONFIG_HOME:-~/.config}/yt-dlp/plugins/yt-dlp-apple-webkit-jsi`. It solves YouTube's JavaScript challenges with macOS's WebKit, so yt-dlp doesn't need a JavaScript runtime. It needs macOS 11, so the script skips it on 10.15. |
| aria2c | With `--optional`. The newest release with a macOS build in [aria2's releases](https://github.com/aria2/aria2/releases), which is 1.35.0. That build is for Intel, so on Apple silicon it needs Rosetta, as above. |

Downloads are checked against the SHA-256 their site publishes. evermeet.cx and the plugin's releases don't publish a checksum file. aria2 doesn't either, so the script checks 1.35.0 against a SHA-256 it has, and a newer build against the one GitHub shows for the file. Each new binary is run once before it replaces the old one.

An ffmpeg or ffprobe the script didn't install, such as Homebrew's, is left alone, and so is a symlink at aria2c or at the plugin's folder. If the script can't write to `/usr/local/bin`, it asks for your password.

`--update` replaces the plugin's whole folder, so don't keep your own files in it.

| Option | |
| ------ | - |
| `-U`, `--update` | Also update what's installed to the latest versions. Without it, the script only installs what's missing. |
| `--optional` | Also install aria2c. Once it's installed, `--update` updates it without `--optional`. |
| `-d`, `--downloader [<path>]` | Only save YouTube Downloader Pro and yt-dlp's config. YouTube Downloader Pro goes to a folder or a file name; the default is `~/Downloads`. Installs nothing. |
| `-n`, `--dry-run` | Show what would be done without changing anything. |
| `-y`, `--yes` | Don't ask questions. |
| `-v`, `--verbose` | Show the output of the downloads. |
| `--no-color` | Don't use colors. Setting `NO_COLOR` does the same. |
| `-h`, `--help` | Show the options. |
| `-V`, `--version` | Show the version. |

At the end of an install, it offers YouTube Downloader Pro and yt-dlp's config, as `setup-yt-dlp.zsh` does. If aria2c isn't installed, the config's `--downloader aria2c` line is commented out. This version runs on macOS's own bash and uses `yt-dlp_macos`. Each time it starts, it runs `yt-dlp_macos -U`. That needs write access to `/usr/local/bin`; if it fails, run the script with `--update` instead.

The script writes nothing outside `/usr/local/bin` and the plugin's folder, except YouTube Downloader Pro and yt-dlp's config when you choose to save them. If something fails, it keeps a log in the temporary folder and shows its path.

## Troubleshooting

### "neither Homebrew nor MacPorts is installed"

Install Apple's command line tools with `xcode-select --install`, then Homebrew from its [releases](https://github.com/Homebrew/brew/releases/latest), or the MacPorts release for your version of macOS from [its releases](https://github.com/macports/macports-base/releases/latest). Then run the script again.

### A package failed

The summary at the end lists what failed. Installing and uninstalling write a log to `~/Library/Logs/yt-dlp-setup/` with the full output of every command; `--verbose` shows it as it happens. Run the script again and choose Repair to retry.

### "yt-dlp was set up with Homebrew; run with --uninstall first to switch to MacPorts"

The script works with one package manager at a time. To switch, uninstall, then run it with `--manager macports` (or `homebrew`).

### macOS won't run the script

A browser marks what it downloads as quarantined, and `tar` passes that on to the script it extracts. If macOS refuses to run the script, remove the mark, then run it again:

```sh
xattr -d com.apple.quarantine setup-yt-dlp.zsh
```

For the standalone script, use `setup-yt-dlp-standalone.zsh`.

### yt-dlp isn't found after installing

Open a new terminal window. `--status` shows whether anything is missing.

## License

BSD 3-Clause. See [LICENSE](LICENSE).
