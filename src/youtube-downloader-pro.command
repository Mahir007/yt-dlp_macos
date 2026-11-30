#!@BASH@
# shellcheck shell=bash

# YouTube Downloader Pro for macOS
#
# A template: setup-yt-dlp.zsh downloads it, fills in the @NAME@ values for
# the package manager it used, and saves it where you choose. Needs bash 4
# or later.

# Where the package manager keeps its commands, and which manager it is:
# homebrew or macports.
PREFIX=@PREFIX@
MANAGER=@MANAGER@
# Opened from Finder, the PATH may not have the manager's commands, which
# yt-dlp needs to find ffmpeg.
export PATH="$PREFIX/bin:$PATH"

RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
YELLOW='\033[1;33m'
BOLD='\033[1m'
NC='\033[0m'

info()    { echo -e "${BLUE}$*${NC}"; }
success() { echo -e "${GREEN}$*${NC}"; }
error()   { echo -e "${RED}$*${NC}"; }

print_header() {
    local title="$1"
    echo -e "${BLUE}========================================${NC}"
    echo -e "  ${BOLD}${CYAN}${title}${NC}"
    echo -e "${BLUE}========================================${NC}"
    echo ""
}

# Add a new format by adding one line here and one key to FORMAT_KEYS.
declare -A FORMATS=(
    [1]="Audio (MP3)|-f ba/b* -x --audio-format mp3 --convert-thumbnails jpg"
    [2]="Video (MP4)|--sub-langs en.* --convert-subs srt --embed-subs --convert-thumbnails jpg -S vcodec:h264 -f bv*[ext=mp4]+ba[ext=m4a]/b*[ext=mp4]"
    [3]="HD Audio (FLAC)|-f ba/b* -x --audio-format flac --convert-thumbnails png"
    [4]="UHD Video (MKV)|--sub-langs en.* --convert-subs ass --embed-subs --convert-thumbnails png -f bv*+ba/b* --merge-output-format mkv"
    [5]="Thumbnail (PNG)|--write-thumbnail --skip-download --convert-thumbnails png"
)
FORMAT_KEYS=(1 2 3 4 5)

check_dependencies() {
    if ! command -v yt-dlp &> /dev/null; then
        error "Error: yt-dlp is not installed or not on your PATH."
        echo -e "Run ${YELLOW}setup-yt-dlp.zsh${NC} again to install it."
        exit 1
    fi
}

# Print "NAME INSTALLED LATEST" for each of yt-dlp and yt-dlp-ejs whose
# version on ports.macports.org differs from the one installed. Unlike `port
# selfupdate`, this needs no password. Fails if it couldn't find a latest
# version.
macports_outdated() {
    local name installed latest
    local -i rc=0
    for name in yt-dlp yt-dlp-ejs; do
        # "  yt-dlp @2026.10.22_0 (active)"
        installed=$(port -q installed "$name" 2>/dev/null | awk '/\(active\)/ { print $2; exit }')
        installed=${installed#@}
        installed=${installed%%[_+]*}
        [[ -n $installed ]] || continue
        # {"name":"yt-dlp","portdir":"net/youtube-dl","version":"2026.10.26",...
        latest=$(curl -fsSL --max-time 10 "https://ports.macports.org/api/v1/ports/$name/" 2>/dev/null |
            grep -o '"version": *"[^"]*"' | head -1 | cut -d'"' -f4)
        if [[ -z $latest ]]; then
            rc=1
        elif [[ $latest != "$installed" ]]; then
            echo "$name $installed $latest"
        fi
    done
    return $rc
}

# Print the version of yt-dlp from Homebrew, or of yt-dlp-ejs from pip.
homebrew_version() {
    # "yt-dlp 2026.10.26"
    brew list --formula --versions yt-dlp 2>/dev/null | awk '{ print $NF }'
}

pip_version() {
    python3 -m pip show yt-dlp-ejs 2>/dev/null | awk '/^Version:/ { print $2 }'
}

# heading VERB COUNT: print "==> VERB COUNT packages:", as Homebrew does.
heading() {
    local packages="$2 packages"
    (($2 == 1)) && packages="1 package"
    echo -e "${BLUE}==>${NC} ${BOLD}$1 $packages:${NC}"
}

# update_homebrew: upgrade yt-dlp with brew and yt-dlp-ejs with pip, and say
# what changed. Their own output is shown only if they fail, and so is
# this function's status.
update_homebrew() {
    local old_ytdlp old_ejs new_ytdlp new_ejs out
    local -i failed=0
    local -a changes=()
    old_ytdlp=$(homebrew_version)
    old_ejs=$(pip_version)
    if ! out=$(brew upgrade -q yt-dlp 2>&1); then
        error "Couldn't update yt-dlp:"
        echo "$out" | tail -5
        failed=1
    fi
    if ! out=$(python3 -m pip install --user --break-system-packages -Uq yt-dlp-ejs 2>&1); then
        error "Couldn't update yt-dlp-ejs:"
        echo "$out" | tail -5
        failed=1
    fi
    new_ytdlp=$(homebrew_version)
    new_ejs=$(pip_version)
    [[ $new_ytdlp != "$old_ytdlp" ]] && changes+=("yt-dlp ${old_ytdlp:-none} -> $new_ytdlp")
    [[ $new_ejs != "$old_ejs" ]] && changes+=("yt-dlp-ejs ${old_ejs:-none} -> $new_ejs")
    if ((${#changes[@]})); then
        heading Upgraded ${#changes[@]}
        printf '%s\n' "${changes[@]}"
    elif ((!failed)); then
        success "yt-dlp and yt-dlp-ejs are up to date."
    fi
    return $failed
}

# update_macports: upgrade the ports that ports.macports.org has newer
# versions of. Fails if that didn't work.
update_macports() {
    local -a lines names
    local out line name installed latest
    if ! out=$(macports_outdated); then
        error "Couldn't check ports.macports.org for updates."
        return 1
    fi
    [[ -n $out ]] && mapfile -t lines <<< "$out"
    if ((${#lines[@]} == 0)); then
        success "yt-dlp and yt-dlp-ejs are up to date."
        return 0
    fi
    heading Upgrading ${#lines[@]}
    for line in "${lines[@]}"; do
        read -r name installed latest <<< "$line"
        echo "$name $installed -> $latest"
        names+=("$name")
    done
    if ! { sudo port -q selfupdate && sudo port -qN upgrade "${names[@]}"; }; then
        error "Couldn't update ${names[*]}."
        return 1
    fi
}

# update_ytdlp: update yt-dlp, then go on to the menu, or after a failure,
# wait for Enter so the error can be read.
update_ytdlp() {
    clear
    print_header "Checking for updates"
    if update_"$MANAGER"; then
        sleep 1
    else
        echo ""
        read -r -p "Press ENTER to continue."
    fi
}

# Arguments: $1 = label, $2 = space-separated yt-dlp options
download_loop() {
    local label="$1" flags_str="$2"
    local -a opts
    read -ra opts <<< "$flags_str"

    # Drop format for plain titles
    local title="${label%% (*}"

    while true; do
        clear
        echo -e "${BOLD}${CYAN}${title} Downloader${NC}"
        echo ""

        read -r -p "Please enter the YouTube URL: " url

        [[ -z "$url" ]] && break

        echo -e "\n${BLUE}Starting download...${NC}\n"

        if yt-dlp "${opts[@]}" "$url"; then
            success "\nDownload completed successfully!"
        else
            error "\nDownload failed. Please verify the URL and try again."
        fi

        echo -e "\n------------------------------------------"
        echo -e "What would you like to do next?"
        echo ""
        echo -e "  Press ${YELLOW}ENTER${NC} to download another file"
        echo ""
        echo -e "  OR:"
        echo -e "      - Type ${YELLOW}M${NC} to return to the main menu"
        echo -e "      - Type ${YELLOW}Q${NC} to quit"
        echo ""
        echo -e "YouTube Downloader Pro (macOS)"
        echo -e "------------------------------------------"
        read -rsn1 choice
        echo ""

        case "${choice,,}" in
            m) break ;;
            q) clear; success "Goodbye!"; exit 0 ;;
        esac
    done
}

main_menu() {
    while true; do
        clear
        echo -e "${BLUE}========================================${NC}"
        echo -e "          ${BOLD}${CYAN}YouTube Downloader Pro${NC}"
        echo -e "${BLUE}========================================${NC}"

        for key in "${FORMAT_KEYS[@]}"; do
            local label="${FORMATS[$key]%%|*}"
            echo -e "  ${YELLOW}${key}.${NC} ${label} Downloader"
        done
        echo -e "  ${YELLOW}q.${NC} Exit"
        echo -e "${BLUE}========================================${NC}"
        echo ""

        read -r -p "Type the option number and press ENTER: " choice
        choice="${choice,,}"

        if [[ "$choice" == "q" ]]; then
            clear
            success "Goodbye!"
            exit 0
        fi

        # An empty key is an error in bash, not a miss.
        if [[ -n "$choice" && -n "${FORMATS[$choice]:-}" ]]; then
            local entry="${FORMATS[$choice]}"
            download_loop "${entry%%|*}" "${entry#*|}"
        else
            error "Invalid selection."
            sleep 1
        fi
    done
}

# --- Script Start ---
check_dependencies
update_ytdlp
main_menu
