#!/bin/zsh
# stamp.sh FOLDER [server | linux]: copy the source there with the build number filled in, ready to build. Prints the version.
# With "server" (for Windows) or "linux", the viewers and the other server stay out. Windows needs no package from elsewhere, so the PC has nothing to fetch.
# The number counts the commits, and "changed" means that something wasn't committed.
set -e
to="${1:?Which folder?}"; mkdir -p "$to"; to="${to:A}"
cd "${0:A:h}"
[[ -z "$2" || "$2" == server || "$2" == linux ]] || { echo "Only \"server\" or \"linux\" can come after the folder" >&2; exit 1; }
[[ -z "$(ls -A "$to")" ]] || { echo "$to isn't empty" >&2; exit 1; }
build="$(git rev-list --count HEAD), $(git rev-parse --short=7 HEAD)"
[[ -z "$(git status --porcelain -- .)" ]] || build="$build, changed"
other=linux; [[ "$2" != linux ]] || other=server
leave=(); [[ -z "$2" ]] || leave=(':!viewer' ':!linux-viewer' ':!icon' ":!$other")
[[ "$2" != server ]] || leave+=(':!package.lock')
git ls-files -co --exclude-standard -- . $leave | rsync -a --files-from=- ./ "$to/"
[[ -z "$2" ]] || perl -pi -e 's/, "(viewer|linux-viewer|linux-viewer\/stand-in|icon|'$other')"//g' "$to/workspace.blood"
perl -pi -e "s/^const BUILD: str = \".*\"/const BUILD: str = \"$build\"/" "$to/core/version.blood"
# Such as "angiogram 0.3.1, ferritin 0.3.4". Packages from elsewhere are in the lock file, with their versions.
libraries=""
[[ ! -f "$to/package.lock" ]] || libraries="$(perl -0777 -ne 'print join ", ", map { "$_->[0] $_->[1]" } sort { $a->[0] cmp $b->[0] } do { my @l; push @l, [$1, $2] while /name: "([^"]+)".*?version: "([^"]+)"/sg; @l }' "$to/package.lock")"
blood="Blood $(blood --version | cut -d' ' -f2)"
perl -pi -e "s/^const BLOOD: str = \".*\"/const BLOOD: str = \"$blood\"/; s/^const LIBRARIES: str = \".*\"/const LIBRARIES: str = \"$libraries\"/" "$to/core/version.blood"
grep -q "\"$build\"" "$to/core/version.blood" || { echo "Couldn't fill in the build number" >&2; exit 1; }
echo "$(sed -n 's/^pub const RELEASE: str = "\(.*\)"/\1/p' core/version.blood) ($build)"
