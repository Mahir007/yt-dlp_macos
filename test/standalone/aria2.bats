#!/usr/bin/env bats
# aria2c, which the standalone script installs with --optional.
#
# The code passed to in_script is zsh, expanded by zsh:
# shellcheck disable=SC2016

setup() {
    load helper
    standalone_setup
    publish_ytdlp 2026.10.26
    publish_riedl amd64 9.0.2
    publish_riedl arm64 9.0.2
    publish_evermeet 9.0.1
    publish_plugin 0.1.1
    # As on GitHub: the newest releases have no macOS build.
    publish_aria2 1.37.0 1.36.0 1.35.0:mac 1.34.0
}

teardown() {
    common_teardown
}

@test "without --optional, aria2c isn't installed or looked up" {
    run -0 setup_script
    refute_line --partial aria2c
    assert [ ! -e "$BIN/aria2c" ]
    run -0 calls
    refute_line --partial aria2
}

@test "--optional installs the newest macOS build" {
    run -0 setup_script --optional
    assert_line '  ✓ ffprobe        installed 9.0.2'
    assert_line '  ✓ aria2c         installed 1.35.0'
    run -0 installed_as aria2c
    assert_output 'aria2 version 1.35.0'
    run -0 calls
    assert_line 'curl https://api.github.com/repos/aria2/aria2/releases'
    assert_line 'curl https://github.com/aria2/aria2/releases/download/release-1.35.0/aria2-1.35.0-osx-darwin.tar.bz2'
    # Only the binary goes in.
    run -0 ls "$BIN"
    assert_output 'aria2c
ffmpeg
ffprobe
yt-dlp_macos'
}

@test "the release list can come without indents" {
    ARIA2_COMPACT=1 publish_aria2 1.37.0 1.35.0:mac
    run -0 setup_script --optional
    assert_line '  ✓ aria2c         installed 1.35.0'
}

@test "without GitHub's digest, 1.35.0 is checked against the SHA-256 in the script" {
    publish_aria2 1.37.0 1.35.0:mac:nodigest
    run -1 setup_script --optional
    assert_line '  ✗ aria2c         failed'
    assert_line --partial 'but should be f6d9ab4212a97b4a52cf0ff03aeb24da673b11599e6b9c1a5d6a5f6c94fd39da.'
    assert [ ! -e "$BIN/aria2c" ]
}

@test "a download that doesn't match GitHub's digest isn't installed" {
    local file=$FAKE_WEB/github.com/aria2/aria2/releases/download/release-1.35.0/aria2-1.35.0-osx-darwin.tar.bz2
    echo changed >>"$file"
    run -1 setup_script --optional
    assert_line '  ✗ aria2c         failed'
    assert_line '    aria2c couldn'\''t be installed'
}

@test "it says so when no release has a macOS build" {
    publish_aria2 1.37.0 1.36.0
    run -1 setup_script --optional
    assert_line '  ✗ aria2c         couldn'\''t find the latest version'
    assert_line '    the latest aria2c couldn'\''t be found'
}

@test "run again, it's already installed, and isn't looked up" {
    run -0 setup_script --optional
    : >"$FAKE_STATE/calls"
    run -0 setup_script
    assert_line '  ✓ aria2c         already installed (1.35.0)'
    run -0 calls
    assert_output ''
}

@test "--update checks it once it's installed, without --optional" {
    run -0 setup_script --optional
    run -0 setup_script --update
    assert_line '  ✓ aria2c         up to date (1.35.0)'
    run -0 calls
    assert_line 'curl https://api.github.com/repos/aria2/aria2/releases'
}

@test "--update installs a newer macOS build when a release has one" {
    run -0 setup_script --optional
    publish_aria2 1.38.0:mac 1.37.0 1.36.0 1.35.0:mac
    run -0 setup_script --update
    assert_line '  ✓ aria2c         updated 1.35.0 → 1.38.0'
    run -0 installed_as aria2c
    assert_output 'aria2 version 1.38.0'
}

@test "--update keeps a newer build when the latest release has none" {
    publish_aria2 1.38.0:mac 1.37.0 1.35.0:mac
    run -0 setup_script --optional
    publish_aria2 1.39.0 1.38.0:mac 1.37.0 1.35.0:mac
    run -0 setup_script --update
    assert_line '  ✓ aria2c         up to date (1.38.0)'
}

@test "--update --optional installs it when it's missing" {
    run -0 setup_script
    run -0 setup_script --update --optional
    assert_line '  ✓ aria2c         installed 1.35.0'
}

@test "--update --dry-run shows what it would do" {
    run -0 setup_script --optional
    publish_aria2 1.38.0:mac 1.35.0:mac
    run -0 setup_script --update --dry-run
    assert_line '  – aria2c         would update 1.35.0 → 1.38.0'
    run -0 installed_as aria2c
    assert_output 'aria2 version 1.35.0'
}

@test "an aria2c it didn't install is left alone, and shown only with --optional" {
    fake_aria2c "$BATS_TEST_TMPDIR/aria2c" 1.37.0
    mkdir -p "$BIN"
    ln -s "$BATS_TEST_TMPDIR/aria2c" "$BIN/aria2c"
    run -0 setup_script --update
    refute_line --partial aria2c
    run -0 setup_script --optional
    assert_line '  – aria2c         left alone: this script didn'\''t install it'
    assert [ -L "$BIN/aria2c" ]
}

@test "Apple silicon runs 1.35.0 with Rosetta" {
    apple_silicon
    rosetta
    run -0 setup_script --optional
    assert_line '  ✓ aria2c         installed 1.35.0'
}

@test "without Rosetta, Apple silicon skips 1.35.0 and says how to get Rosetta" {
    apple_silicon
    run -0 setup_script --optional
    assert_line '  ✓ ffmpeg         installed 9.0.2'
    assert_line '  – aria2c         skipped: its build for this macOS needs Rosetta'
    assert_line "  For aria2c, install Rosetta with 'softwareupdate --install-rosetta', then run the script again."
    assert [ ! -e "$BIN/aria2c" ]
    run -0 calls
    refute_line --partial osx-darwin.tar.bz2
}

@test "without Rosetta on macOS 11, the Rosetta line names all three" {
    apple_silicon
    macos 11.7.10
    run -0 setup_script --optional
    assert_line "  For ffmpeg, ffprobe and aria2c, install Rosetta with 'softwareupdate --install-rosetta', then run the script again."
}

@test "a macOS build newer than 1.35.0 isn't taken to need Rosetta" {
    apple_silicon
    publish_aria2 1.38.0:mac 1.35.0:mac
    run -0 setup_script --optional
    assert_line '  ✓ aria2c         installed 1.38.0'
}

@test "Rosetta is needed for aria2c only for builds up to 1.35.0 on Apple silicon" {
    apple_silicon
    run -1 in_script 'preflight; needs_rosetta aria2c'
    run -0 in_script 'preflight; latest[aria2c]=1.35.0; needs_rosetta aria2c'
    run -1 in_script 'preflight; latest[aria2c]=1.35.1; needs_rosetta aria2c'
    rosetta
    run -1 in_script 'preflight; latest[aria2c]=1.35.0; needs_rosetta aria2c'
}

@test "the lookup ignores a digest in the release notes" {
    publish_aria2 1.35.0:mac:nodigest
    run -0 in_script 'preflight; lookup_aria2 && print -r -- $latest_sha[aria2c]'
    assert_line f6d9ab4212a97b4a52cf0ff03aeb24da673b11599e6b9c1a5d6a5f6c94fd39da
}
