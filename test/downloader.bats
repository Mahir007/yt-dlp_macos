#!/usr/bin/env bats
# Saving YouTube Downloader Pro, filled in from src/youtube-downloader-pro.command.
#
# The code passed to in_script is zsh, expanded by zsh:
# shellcheck disable=SC2016

setup() {
    load test_helper/common
    common_setup
    TEMPLATE=$BATS_TEST_DIRNAME/../src/youtube-downloader-pro.command
    CONFIG=$BATS_TEST_DIRNAME/../src/yt-dlp.conf
    SAVED=$HOME/Downloads/yt.command
    CONFIG_SAVED=$HOME/.config/yt-dlp/config
    unset XDG_CONFIG_HOME
    mkdir -p "$HOME/Downloads"
    setup_curl_again
}

# setup_curl_again: a curl that "downloads" the template or yt-dlp's config,
# $TEMPLATE and $CONFIG, and notes the URL it was given for the template.
setup_curl_again() {
    stub curl 'out= url=
while (($#)); do
    case $1 in
        -o) out=$2; shift ;;
        http*) url=$1 ;;
    esac
    shift
done
if [[ $url == */src/yt-dlp.conf ]]; then
    cp "'"$CONFIG"'" "$out"
    exit
fi
echo "$url" >"$HOME/curl-url"
cp "'"$TEMPLATE"'" "$out"'
}

teardown() {
    common_teardown
}

# bash4: print a bash 4 or later, which the saved script needs. On macOS the
# bash running the tests is often /bin/bash 3.2, so try Homebrew's too.
bash4() {
    local candidate
    for candidate in "$BASH" /opt/homebrew/bin/bash /usr/local/bin/bash; do
        # shellcheck disable=SC2016  # expanded by that bash
        if [[ -x $candidate ]] && (($("$candidate" -c 'echo "${BASH_VERSINFO[0]}"') >= 4)); then
            echo "$candidate"
            return 0
        fi
    done
    return 1
}

# use_manager homebrew|macports: the fake manager, with bash in its prefix.
# A bash 4 from this machine stands in for it, or failing that the bash
# running the tests.
use_manager() {
    use_fake "$1"
    PREFIX=$BATS_TEST_TMPDIR/$1
    ln -s "$(bash4 || echo "$BASH")" "$PREFIX/bin/bash"
}

# save MANAGER: save the downloader to $SAVED with MANAGER's values.
save() {
    in_script "ui_init; opts[manager]=$1; pm_init; downloader_save \$HOME/Downloads/yt.command"
}

# answer INPUT CODE: in_script_tty CODE, typing INPUT into the terminal.
answer() {
    # shellcheck disable=SC2059  # INPUT holds escapes such as \n
    printf "$1" | in_script_tty "$2" | tr -d '\r'
}

@test "the template has the values to fill in" {
    run -0 head -1 "$TEMPLATE"
    assert_output '#!@BASH@'
    run -0 grep -E '^(PREFIX|MANAGER)=' "$TEMPLATE"
    assert_output 'PREFIX=@PREFIX@
MANAGER=@MANAGER@'
}

@test "the template comes from main outside a release, from the tag in one, and from the commit in a CI build" {
    run -0 in_script 'downloader_url'
    assert_output https://raw.githubusercontent.com/Mahir007/yt-dlp_macos/main/src/youtube-downloader-pro.command
    sed 's/^typeset -gr SETUP_VERSION=0\.0\.0-dev$/typeset -gr SETUP_VERSION=1.2.3/' "$SCRIPT" >"$BATS_TEST_TMPDIR/release.zsh"
    SCRIPT=$BATS_TEST_TMPDIR/release.zsh run -0 in_script 'downloader_url'
    assert_output https://raw.githubusercontent.com/Mahir007/yt-dlp_macos/v1.2.3/src/youtube-downloader-pro.command
    sed 's/^typeset -gr SETUP_VERSION=0\.0\.0-dev$/typeset -gr SETUP_VERSION=0.0.0-dev+1a2b3c4/' "$SCRIPT" >"$BATS_TEST_TMPDIR/ci.zsh"
    SCRIPT=$BATS_TEST_TMPDIR/ci.zsh run -0 in_script 'downloader_url'
    assert_output https://raw.githubusercontent.com/Mahir007/yt-dlp_macos/1a2b3c4/src/youtube-downloader-pro.command
    # A pre-release's tag is its version without the commit.
    sed 's/^typeset -gr SETUP_VERSION=0\.0\.0-dev$/typeset -gr SETUP_VERSION=1.2.3-beta.4+1a2b3c4/' "$SCRIPT" >"$BATS_TEST_TMPDIR/beta.zsh"
    SCRIPT=$BATS_TEST_TMPDIR/beta.zsh run -0 in_script 'downloader_url'
    assert_output https://raw.githubusercontent.com/Mahir007/yt-dlp_macos/v1.2.3-beta.4/src/youtube-downloader-pro.command
}

@test "Homebrew: the saved script has Homebrew's values" {
    use_manager homebrew
    run -0 save homebrew
    assert_line --regexp '^  ✓ download +downloaded$'
    assert_line --regexp '^  ✓ ~/Downloads/yt\.command +saved$'
    assert [ -x "$SAVED" ]
    run -1 diff "$TEMPLATE" "$SAVED"
    assert_output "1c1
< #!@BASH@
---
> #!$PREFIX/bin/bash
12,13c12,13
< PREFIX=@PREFIX@
< MANAGER=@MANAGER@
---
> PREFIX=$PREFIX
> MANAGER=homebrew"
}

@test "MacPorts: the saved script has MacPorts' values" {
    use_manager macports
    run -0 save macports
    run -0 grep -E '^(#!|PREFIX=|MANAGER=)' "$SAVED"
    assert_output "#!$PREFIX/bin/bash
PREFIX=$PREFIX
MANAGER=macports"
}

@test "a prefix with a quote in it is quoted" {
    use_fake homebrew
    local prefix="$BATS_TEST_TMPDIR/it's"
    mkdir -p "$prefix/bin"
    ln -s "$FAKES/brew" "$BASH" "$prefix/bin/"
    PATH=$prefix/bin:$PATH run -0 save homebrew
    run -0 grep '^PREFIX=' "$SAVED"
    assert_output "PREFIX=$BATS_TEST_TMPDIR/it\\'s"
}

# run_homebrew [YTDLP [EJS]]: save the downloader for Homebrew, with yt-dlp
# 1.0 and yt-dlp-ejs 1.0 installed and YTDLP and EJS the latest, and run it.
# Quits at the menu. With FAIL=NAME, updating NAME fails, and Enter goes on
# to the menu.
run_homebrew() {
    use_manager homebrew
    [[ -z ${FAIL-} ]] || fake_fails "$FAIL"
    fake_installed brew yt-dlp
    fake_installed pip yt-dlp-ejs
    mkdir -p "$FAKE_STATE/brew-latest" "$FAKE_STATE/pip-latest"
    [[ -z ${1-} ]] || echo "$1" >"$FAKE_STATE/brew-latest/yt-dlp"
    [[ -z ${2-} ]] || echo "$2" >"$FAKE_STATE/pip-latest/yt-dlp-ejs"
    # In the prefix, where the saved script's PATH finds it.
    printf '#!/bin/sh\n' >"$PREFIX/bin/yt-dlp"
    chmod +x "$PREFIX/bin/yt-dlp"
    run -0 save homebrew
    local input=$'q\n'
    [[ -z ${FAIL-} ]] || input=$'\n'$input
    run -0 env PATH=/usr/bin:/bin "$SAVED" <<<"$input"
    assert_output --partial 'Goodbye!'
}

@test "the saved script runs and updates yt-dlp with Homebrew" {
    bash4 >/dev/null || skip "needs bash 4 or later to run the saved script"
    run_homebrew 2.0
    assert_output --partial 'Checking for updates'
    assert_output --partial 'Upgraded 1 package:'
    assert_line 'yt-dlp 1.0 -> 2.0'
    # Not brew's own lines.
    refute_output --partial 'outdated'
    refute_output --partial 'up to date'
    run -0 calls
    assert_line 'brew upgrade -q yt-dlp'
    assert_line 'python3 -m pip install --user --break-system-packages -Uq yt-dlp-ejs'
}

@test "with Homebrew, the saved script names yt-dlp-ejs when pip updates it" {
    bash4 >/dev/null || skip "needs bash 4 or later to run the saved script"
    run_homebrew 2.0 1.1
    assert_output --partial 'Upgraded 2 packages:'
    assert_line 'yt-dlp 1.0 -> 2.0'
    assert_line 'yt-dlp-ejs 1.0 -> 1.1'
}

@test "with Homebrew up to date, the saved script says so without a warning" {
    bash4 >/dev/null || skip "needs bash 4 or later to run the saved script"
    run_homebrew
    assert_output --partial 'yt-dlp and yt-dlp-ejs are up to date.'
    refute_output --partial 'already installed'
}

@test "with Homebrew, a failed update shows brew's error" {
    bash4 >/dev/null || skip "needs bash 4 or later to run the saved script"
    FAIL=yt-dlp run_homebrew 2.0
    assert_output --partial "Couldn't update yt-dlp:"
    assert_line 'Error: yt-dlp: Failed to download resource'
    refute_output --partial 'up to date'
    # It waited for Enter. Otherwise the menu would have read it.
    refute_output --partial 'Invalid selection.'
}

# run_macports VERSION [INPUT]: save the downloader for MacPorts, with yt-dlp
# 1.0 and yt-dlp-ejs 1.0 installed, and run it while ports.macports.org
# says yt-dlp's version is VERSION, or is down without one. Types INPUT,
# by default q to quit at the menu.
run_macports() {
    use_manager macports
    fake_installed port yt-dlp
    fake_installed port yt-dlp-ejs
    # In the prefix, where the saved script's PATH finds it.
    printf '#!/bin/sh\n' >"$PREFIX/bin/yt-dlp"
    chmod +x "$PREFIX/bin/yt-dlp"
    run -0 save macports
    if [[ -n $1 ]]; then
        stub curl 'case $* in
    */yt-dlp/*) echo "{\"name\":\"yt-dlp\",\"version\":\"'"$1"'\",\"epoch\":0}" ;;
    *) echo "{\"name\":\"yt-dlp-ejs\",\"version\":\"1.0\",\"epoch\":0}" ;;
esac'
    else
        stub curl 'echo "curl: (6) Could not resolve host: ports.macports.org" >&2; exit 6'
    fi
    : >"$FAKE_STATE/calls"
    run -0 env PATH="$STUBS:/usr/bin:/bin" "$SAVED" <<<"${2:-q}"
    assert_output --partial 'Goodbye!'
}

@test "with MacPorts up to date, the saved script needs no password" {
    bash4 >/dev/null || skip "needs bash 4 or later to run the saved script"
    run_macports 1.0
    assert_output --partial 'yt-dlp and yt-dlp-ejs are up to date.'
    run -1 grep '^sudo' "$FAKE_STATE/calls"
}

@test "with ports.macports.org down, the saved script says so and waits" {
    bash4 >/dev/null || skip "needs bash 4 or later to run the saved script"
    run_macports '' $'\nq'
    assert_output --partial "Couldn't check ports.macports.org for updates."
    # It waited for Enter. Otherwise the menu would have read it.
    refute_output --partial 'Invalid selection.'
    refute_output --partial 'up to date'
}

@test "with a MacPorts update, the saved script updates only what changed" {
    bash4 >/dev/null || skip "needs bash 4 or later to run the saved script"
    run_macports 2.0
    assert_output --partial 'Upgrading 1 package:'
    assert_line 'yt-dlp 1.0 -> 2.0'
    run -0 grep '^sudo' "$FAKE_STATE/calls"
    assert_output 'sudo port -q selfupdate
sudo port -qN upgrade yt-dlp'
}

@test "a failed download saves nothing" {
    use_manager homebrew
    stub curl 'echo "curl: (22) The requested URL returned error: 404" >&2; exit 22'
    run -1 save homebrew
    assert_line --regexp '^  ✗ download +failed$'
    assert_line '    curl: (22) The requested URL returned error: 404'
    assert [ ! -e "$SAVED" ]
    run -0 find "${TMPDIR:-/tmp}" -maxdepth 1 -name 'setup-yt-dlp-*.command'
    assert_output ''
}

@test "a download that isn't the template isn't saved" {
    use_manager homebrew
    stub curl 'while (($#)); do [[ $1 == -o ]] && echo "<html>" >"$2"; shift; done'
    run -1 save homebrew
    assert_line --regexp "^  ✗ ~/Downloads/yt\\.command +not saved: the download isn't the template$"
    assert [ ! -e "$SAVED" ]
}

@test "without bash in the prefix, nothing is downloaded" {
    use_fake homebrew
    run -1 save homebrew
    assert_line --regexp "^  ✗ ~/Downloads/yt\\.command +not saved: .*/homebrew/bin/bash isn't installed$"
    assert [ ! -e "$HOME/curl-url" ]
}

@test "asked after installing, yes saves it where Finder's dialog says" {
    use_manager homebrew
    stub osascript 'echo "$HOME/Downloads/Pro"'
    run -0 answer 'y\n' 'opts[color]=never; ui_init; opts[manager]=homebrew; pm_init; downloader_offer'
    assert_output --partial '✓ download           downloaded'
    assert_line '  ✓ ~/Downloads/Pro.command saved'
    assert_line 'Open ~/Downloads/Pro.command from Finder to start it.'
    assert [ -x "$HOME/Downloads/Pro.command" ]
}

@test "Finder's dialog starts in ~/Downloads" {
    use_manager homebrew
    stub osascript 'shift; printf "%s\n" "$@" >"$HOME/osascript-args"; echo "$HOME/Downloads/x.command"'
    run -0 answer 'y\n' 'opts[color]=never; ui_init; opts[manager]=homebrew; pm_init; downloader_offer'
    run -0 cat "$HOME/osascript-args"
    assert_output "$HOME/Downloads
YouTube Downloader Pro.command"
}

@test "answering no, or cancelling the dialog, saves nothing" {
    use_manager homebrew
    stub osascript 'touch "$HOME/asked"; exit 1'
    run -0 answer '\n' 'opts[color]=never; ui_init; opts[manager]=homebrew; pm_init; downloader_offer'
    assert [ ! -e "$HOME/asked" ]
    run -0 answer 'y\n' 'opts[color]=never; ui_init; opts[manager]=homebrew; pm_init; downloader_offer'
    assert [ -e "$HOME/asked" ]
    assert_line 'Do you want to download the YouTube Downloader Pro script? [y/N] Not saved.'
    assert [ ! -e "$HOME/curl-url" ]
}

@test "with --yes or --dry-run, it isn't offered" {
    use_manager homebrew
    stub osascript 'touch "$HOME/asked"; exit 1'
    local option
    for option in yes dry_run; do
        run -0 answer '' "opts[color]=never; ui_init; opts[manager]=homebrew opts[$option]=1; pm_init; downloader_offer"
        refute_output --partial 'YouTube Downloader Pro'
    done
    assert [ ! -e "$HOME/asked" ]
}

@test "an install on a terminal ends with the question" {
    use_manager homebrew
    stub osascript 'exit 1'
    run -0 answer 'y\n' 'main --no-color'
    assert_output --regexp "Open a new terminal window to start using it\\.

YouTube Downloader Pro comes with the yt-dlp config it's made to use\\.
Do you want to download the YouTube Downloader Pro script\\? \\[y/N\\] Not saved\\.$"
}

@test "--downloader saves it to ~/Downloads and installs nothing" {
    use_manager homebrew
    run -0 setup_script --downloader
    assert_line --regexp '^  ✓ ~/Downloads/YouTube Downloader Pro\.command +saved$'
    assert_line 'Open ~/Downloads/YouTube Downloader Pro.command from Finder to start it.'
    assert [ -x "$HOME/Downloads/YouTube Downloader Pro.command" ]
    run -1 grep -E 'install|upgrade' "$FAKE_STATE/calls"
    assert [ ! -e "$HOME/Library/Application Support/yt-dlp-setup/state" ]
    assert [ ! -e "$HOME/.zshrc" ]
}

@test "--downloader takes a folder or a file" {
    use_manager homebrew
    mkdir "$HOME/Apps"
    run -0 setup_script --downloader "$HOME/Apps"
    assert [ -x "$HOME/Apps/YouTube Downloader Pro.command" ]
    run -0 setup_script -d "$HOME/Apps/yt.command"
    assert [ -x "$HOME/Apps/yt.command" ]
    # .command is added, so Finder opens it in Terminal.
    run -0 setup_script -d "$HOME/Apps/pro"
    assert [ -x "$HOME/Apps/pro.command" ]
    # The shell doesn't expand a ~ after =.
    run -0 setup_script '--downloader=~/Apps/tilde.command'
    assert [ -x "$HOME/Apps/tilde.command" ]
}

@test "--downloader replaces a file only when told to" {
    use_manager homebrew
    echo mine >"$SAVED"
    run -1 --separate-stderr setup_script --downloader "$SAVED"
    assert_stderr "error: ~/Downloads/yt.command exists; run with --yes to replace it"
    run -0 cat "$SAVED"
    assert_output mine
    run -0 answer 'n\n' "main --no-color --downloader $SAVED"
    # shellcheck disable=SC2088  # a ~ the script printed
    assert_output --partial '~/Downloads/yt.command exists. Replace it? [y/N] Not saved.'
    run -0 cat "$SAVED"
    assert_output mine
    run -0 setup_script --downloader "$SAVED" --yes
    run -0 head -1 "$SAVED"
    assert_output "#!$PREFIX/bin/bash"
}

@test "--downloader --dry-run saves nothing" {
    use_manager homebrew
    run -0 setup_script --downloader --dry-run
    assert_line '  – download           would download https://raw.githubusercontent.com/Mahir007/yt-dlp_macos/main/src/youtube-downloader-pro.command'
    assert_line --regexp '^  – ~/Downloads/YouTube Downloader Pro\.command +would be saved$'
    assert [ ! -e "$HOME/curl-url" ]
    assert [ ! -e "$HOME/Downloads/YouTube Downloader Pro.command" ]
}

@test "--downloader with MacPorts fills in MacPorts' values" {
    use_manager macports
    run -0 setup_script --downloader
    run -0 grep '^MANAGER=' "$HOME/Downloads/YouTube Downloader Pro.command"
    assert_output MANAGER=macports
}

@test "yt-dlp's config is saved with it, as it is in the repository" {
    use_manager homebrew
    run -0 setup_script --downloader
    assert_line '▸ yt-dlp config'
    assert_line --regexp '^  ✓ ~/\.config/yt-dlp/config +saved$'
    run -0 cmp "$CONFIG" "$CONFIG_SAVED"
    run -0 grep -x ' --downloader aria2c' "$CONFIG_SAVED"
}

@test "the config goes in XDG_CONFIG_HOME when it's set" {
    use_manager homebrew
    export XDG_CONFIG_HOME=$HOME/xdg
    run -0 setup_script --downloader
    assert [ -f "$HOME/xdg/yt-dlp/config" ]
    assert [ ! -e "$HOME/.config" ]
}

@test "a config yt-dlp already reads is left alone, wherever it is" {
    use_manager homebrew
    local file
    for file in .config/yt-dlp.conf .config/yt-dlp/config .config/yt-dlp/config.txt \
            yt-dlp.conf yt-dlp.conf.txt .yt-dlp/config .yt-dlp/config.txt; do
        mkdir -p "$(dirname "$HOME/$file")"
        echo mine >"$HOME/$file"
        run -0 setup_script --downloader --yes
        # shellcheck disable=SC2088  # a ~ the script printed
        assert_line --regexp "^  – ~/${file//./\\.} +left alone: yt-dlp has a config already$"
        run -0 cat "$HOME/$file"
        assert_output mine
        rm "$HOME/$file"
    done
    assert [ ! -e "$CONFIG_SAVED" ]
}

@test "--downloader --dry-run doesn't save the config" {
    use_manager homebrew
    run -0 setup_script --downloader --dry-run
    assert_line '  – download           would download https://raw.githubusercontent.com/Mahir007/yt-dlp_macos/main/src/yt-dlp.conf'
    assert_line --regexp '^  – ~/\.config/yt-dlp/config +would be saved$'
    assert [ ! -e "$CONFIG_SAVED" ]
}

@test "a download that isn't the config isn't saved" {
    use_manager homebrew
    printf '<html>\n' >"$BATS_TEST_TMPDIR/not-config"
    CONFIG=$BATS_TEST_TMPDIR/not-config
    setup_curl_again
    run -1 setup_script --downloader
    assert_line --regexp "^  ✗ ~/\\.config/yt-dlp/config +not saved: the download isn't yt-dlp's config$"
    assert [ ! -e "$CONFIG_SAVED" ]
}

@test "with a config already there, the question doesn't mention one" {
    use_manager homebrew
    mkdir -p "$HOME/.config/yt-dlp"
    echo mine >"$CONFIG_SAVED"
    run -0 answer '\n' 'opts[color]=never; ui_init; opts[manager]=homebrew; pm_init; downloader_offer'
    refute_output --partial 'yt-dlp config'
}

@test "the saved script's extension is hidden in Finder" {
    use_manager homebrew
    xattr_log
    run -0 setup_script --downloader
    run -0 cat "$HOME/xattr"
    assert_output "-wx com.apple.FinderInfo 0000000000000000001000000000000000000000000000000000000000000000 $HOME/Downloads/YouTube Downloader Pro.command"
}

@test "hiding the extension keeps the other Finder flags" {
    # A file with the Finder's hasCustomIcon flag (0x0400) set.
    run -0 in_script 'xattr() { [[ $1 == -px ]] && print "00 00 00 00 00 00 00 00 04 00 00 00 00 00 00 00
00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00" || print -r -- "$@" }; finder_hide_extension /f'
    assert_output '-wx com.apple.FinderInfo 0000000000000000041000000000000000000000000000000000000000000000 /f'
}
