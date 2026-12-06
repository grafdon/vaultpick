#!/bin/sh
# Tests for tools/release, in a throwaway git repository with a stand-in for
# gpg. Nothing outside a temporary directory is touched.
set -u
root=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
failed=0 total=0

is() { # description, actual, expected
	total=$((total + 1))
	if [ "$2" != "$3" ]; then
		failed=$((failed + 1))
		printf '  FAIL %s\n       got:      %s\n       expected: %s\n' "$1" "$2" "$3" >&2
	fi
}
contains() { # description, text, needle
	total=$((total + 1))
	case "$2" in *"$3"*) ;; *)
		failed=$((failed + 1))
		printf '  FAIL %s\n       missing %s in:\n%s\n' "$1" "$3" "$2" >&2
		;;
	esac
}

# A git that ignores the user's configuration, and a gpg that "signs" anything
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 RELEASE_CHECK=true
cat >"$tmp/gpg" <<'GPG'
#!/bin/sh
cat >/dev/null
printf '\n[GNUPG:] SIG_CREATED D 1 8 00 0 0\n' >&2
printf -- '-----BEGIN PGP SIGNATURE-----\n\nstub\n-----END PGP SIGNATURE-----\n'
GPG
chmod +x "$tmp/gpg"

# repo VERSION: a repository with vaultpick at VERSION, tagged vVERSION
repo() {
	dir="$tmp/repo-$1"
	mkdir -p "$dir/tools"
	cp "$root/tools/release" "$dir/tools/"
	printf '#!/bin/sh\nversion=%s\n' "$1" >"$dir/vaultpick"
	(
		cd "$dir" && git init -q -b main && git config user.name Test && git config user.email test@example.com &&
			git config gpg.program "$tmp/gpg" && git add . && git commit -q -m "chore(release): $1" && git tag -a -m "vaultpick $1" "v$1"
	)
	cd "$dir" || exit 1
}
commit() { git commit -q --allow-empty -m "$1"; }
next() { tools/release | sed -n 's/^Next version: \([^ ]*\).*/\1/p'; }

repo 0.2.0
contains 'nothing to release without a change' "$(tools/release)" 'Nothing to release since v0.2.0'
commit 'docs: a better README'
commit 'ci: faster tests'
contains 'docs and ci make no release' "$(tools/release)" 'Nothing to release'
commit 'fix(clipboard): clear it again'
is 'fix: patch' "$(next)" 0.2.1
commit 'perf: start faster'
is 'perf: patch' "$(next)" 0.2.1
commit 'feat(list): a new column'
is 'feat: minor' "$(next)" 0.3.0
commit 'feat!: a new default'
is 'breaking before 1.0: minor' "$(next)" 0.3.0
notes=$(tools/release)
contains 'notes: breaking changes first' "$notes" '## Changed

- A new default'
contains 'notes: features' "$notes" '## New

- A new column'
contains 'notes: fixes and performance' "$notes" '## Fixed

- Clear it again
- Start faster'
case "$notes" in *'better README'*) is 'notes: no docs' docs listed ;; esac

out=$(tools/release --apply)
contains 'apply: says what to push' "$out" 'git push origin main v0.3.0'
is 'apply: release commit' "$(git log -1 --format=%s)" 'chore(release): 0.3.0'
is 'apply: version in the script' "$(sed -n 's/^version=//p' vaultpick)" 0.3.0
is 'apply: tag on the release commit' "$(git rev-parse 'v0.3.0^{commit}')" "$(git rev-parse HEAD)"
is 'apply: the tag is signed' "$(git cat-file -p v0.3.0 | grep -c 'BEGIN PGP SIGNATURE')" 1
contains 'after a release: nothing to release' "$(tools/release)" 'Nothing to release since v0.3.0'

repo 1.4.2
commit 'fix: one'
commit 'refactor: two

BREAKING CHANGE: the old option is gone'
is 'a BREAKING CHANGE footer: major' "$(next)" 2.0.0
contains 'the footer is in the notes' "$(tools/release)" '- Two. the old option is gone'
repo 1.0.0
commit 'feat(themes)!: new names'
is 'breaking after 1.0: major' "$(next)" 2.0.0

repo 0.5.0
sed 's/0.5.0/0.4.9/' vaultpick >v && cat v >vaultpick && rm v && git commit -q -am 'fix: x'
out=$(tools/release 2>&1)
is 'a version that does not match the tag is refused' "$?" 1
contains 'with a clear message' "$out" 'vaultpick says 0.4.9, but the last tag is v0.5.0'
commit 'fix: y'
printf 'dirty\n' >>vaultpick
sed -i.bak 's/0.4.9/0.5.0/' vaultpick && rm vaultpick.bak
out=$(tools/release --apply 2>&1)
contains 'apply refuses a dirty working tree' "$out" 'the working tree has changes'

# --- tools/check-commits ---
cp "$root/tools/check-commits" tools/
base=$(git rev-parse HEAD)
commit 'feat(list): fine'
commit 'fix!: also fine'
tools/check-commits "$base..HEAD" 2>/dev/null
is 'check: conventional commits pass' "$?" 0
commit 'Add something'
out=$(tools/check-commits "$base..HEAD" 2>&1)
is 'check: a plain subject fails' "$?" 1
contains 'check: and is named' "$out" 'not <type>(<scope>): <summary>: Add something'
base=$(git rev-parse HEAD)
commit 'feat: this summary is far too long to be read at a glance in git log --oneline'
contains 'check: too long' "$(tools/check-commits "$base..HEAD" 2>&1)" 'longer than 72 characters'
base=$(git rev-parse HEAD)
commit 'feature: wrong type'
contains 'check: unknown type' "$(tools/check-commits "$base..HEAD" 2>&1)" 'feature: wrong type'

printf '%s release checks, %s failed\n' "$total" "$failed"
[ "$failed" -eq 0 ]
