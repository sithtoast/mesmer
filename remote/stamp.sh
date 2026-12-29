#!/bin/zsh
# stamp.sh FOLDER: copy the source there with the build number filled in, ready to build. Prints the version.
# The number counts the commits, and "changed" means that something wasn't committed.
set -e
to="${1:?Which folder?}"; mkdir -p "$to"; to="${to:A}"
cd "${0:A:h}"
[[ -z "$(ls -A "$to")" ]] || { echo "$to isn't empty" >&2; exit 1; }
build="$(git rev-list --count HEAD), $(git rev-parse --short=7 HEAD)"
[[ -z "$(git status --porcelain -- .)" ]] || build="$build, changed"
git ls-files -co --exclude-standard | rsync -a --files-from=- ./ "$to/"
perl -pi -e "s/^const BUILD: str = \".*\"/const BUILD: str = \"$build\"/" "$to/core/version.blood"
# Such as "angiogram 0.3.1, ferritin 0.3.4". Packages from elsewhere are in the lock file, with their versions.
libraries=""
[[ ! -f package.lock ]] || libraries="$(perl -0777 -ne 'print join ", ", map { "$_->[0] $_->[1]" } sort { $a->[0] cmp $b->[0] } do { my @l; push @l, [$1, $2] while /name: "([^"]+)".*?version: "([^"]+)"/sg; @l }' package.lock)"
blood="Blood $(blood --version | cut -d' ' -f2)"
perl -pi -e "s/^const BLOOD: str = \".*\"/const BLOOD: str = \"$blood\"/; s/^const LIBRARIES: str = \".*\"/const LIBRARIES: str = \"$libraries\"/" "$to/core/version.blood"
grep -q "\"$build\"" "$to/core/version.blood" || { echo "Couldn't fill in the build number" >&2; exit 1; }
echo "$(sed -n 's/^pub const RELEASE: str = "\(.*\)"/\1/p' core/version.blood) ($build)"
