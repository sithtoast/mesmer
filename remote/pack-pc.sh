#!/bin/zsh
# Packs out/mesmer-pc.zip from out/server.exe and out/mouse.dll. Refuses a server that was built from another commit.
set -e
cd "${0:A:h}"
[[ -z "$(git status --porcelain -- .)" ]] || { echo "Commit first: the zip should match a commit" >&2; exit 1; }
B="$(git rev-list --count HEAD), $(git rev-parse --short=7 HEAD)"
LC_ALL=C grep -aqF "$B" out/server.exe || { echo "out/server.exe isn't build $B" >&2; exit 1; }
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
mkdir "$T/mesmer"; cp out/server.exe out/mouse.dll README.md "$T/mesmer/"
rm -f out/mesmer-pc.zip; (cd "$T" && zip -qr - mesmer) > out/mesmer-pc.zip
echo "Packed out/mesmer-pc.zip, build $B"
