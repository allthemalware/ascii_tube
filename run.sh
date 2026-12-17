#!/bin/sh
# Play a video as ASCII in the terminal without installing ascii-tube:
#
#   curl -fsSL https://raw.githubusercontent.com/allthemalware/ascii_tube/main/run.sh | sh -s -- <URL|file> [options]
#
# Fetches ascii_tube.py and keeps it, plus a private Python environment with
# numpy and yt-dlp, under ~/.cache/ascii_tube. ffmpeg must already be installed.
# Remove that folder to undo everything.
set -eu

RAW="${ASCII_TUBE_RAW:-https://raw.githubusercontent.com/allthemalware/ascii_tube/main}"
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/ascii_tube"
VENV="$CACHE/venv"

say() { printf 'ascii-tube: %s\n' "$*" >&2; }
die() { say "$*"; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }

ffmpeg_hint() {
    if have brew; then echo "brew install ffmpeg"
    elif have apt-get; then echo "sudo apt-get install ffmpeg"
    elif have dnf; then echo "sudo dnf install ffmpeg"
    elif have pacman; then echo "sudo pacman -S ffmpeg"
    elif have zypper; then echo "sudo zypper install ffmpeg"
    else echo "install ffmpeg with your package manager"
    fi
}

setup_env() {
    if [ -x "$VENV/bin/python" ] && "$VENV/bin/python" -c 'import numpy' 2>/dev/null; then
        # Refresh yt-dlp about once a week: YouTube changes break old versions.
        if [ -z "$(find "$VENV/.stamp" -mtime -7 2>/dev/null)" ]; then
            say "updating yt-dlp..."
            if have uv; then
                uv pip install -q --python "$VENV/bin/python" -U yt-dlp || true
            else
                "$VENV/bin/python" -m pip install -q -U yt-dlp || true
            fi
            touch "$VENV/.stamp"
        fi
        return
    fi
    say "first run: setting up numpy and yt-dlp in $VENV ..."
    rm -rf "$VENV"
    if have uv; then
        uv venv -q "$VENV"
        uv pip install -q --python "$VENV/bin/python" numpy yt-dlp
    else
        have python3 || die "python3 is required"
        python3 -m venv "$VENV" \
            || die "could not create a virtualenv (on Debian/Ubuntu: sudo apt-get install python3-venv)"
        "$VENV/bin/python" -m pip install -q --disable-pip-version-check numpy yt-dlp
    fi
    touch "$VENV/.stamp"
}

main() {
    if [ $# -eq 0 ]; then
        echo "usage: curl -fsSL $RAW/run.sh | sh -s -- <URL|file> [options]" >&2
        echo "       (pass --help instead of a URL to list the options)" >&2
        exit 2
    fi
    have curl || die "curl is required"
    have ffmpeg && have ffprobe || die "ffmpeg is required: $(ffmpeg_hint)"

    mkdir -p "$CACHE"
    tmp="$CACHE/ascii_tube.py.part"
    if curl -fsSL "$RAW/ascii_tube.py" -o "$tmp"; then
        mv "$tmp" "$CACHE/ascii_tube.py"
    elif [ -f "$CACHE/ascii_tube.py" ]; then
        rm -f "$tmp"
        say "could not fetch the latest ascii_tube.py; using the cached copy"
    else
        die "could not download $RAW/ascii_tube.py"
    fi

    setup_env
    PATH="$VENV/bin:$PATH"
    export PATH

    # Under `curl ... | sh`, stdin is the script itself, not the keyboard.
    # Point it back at the terminal so space / q / arrow keys work.
    if [ ! -t 0 ] && (: </dev/tty) 2>/dev/null; then
        exec "$VENV/bin/python" "$CACHE/ascii_tube.py" "$@" </dev/tty
    fi
    exec "$VENV/bin/python" "$CACHE/ascii_tube.py" "$@"
}

# Everything runs from here, so a download cut off mid-way runs nothing.
main "$@"
