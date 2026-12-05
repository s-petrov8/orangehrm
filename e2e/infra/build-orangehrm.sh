#!/usr/bin/env bash
# Builds a local OrangeHRM image from a commit of this repository, following the upstream
# build workflow. The commit defaults to HEAD, so the image holds the committed app under
# test, not uncommitted changes. The image carries the repository URL and the commit as
# OCI source and revision labels.
# Usage: build-orangehrm.sh <image-tag> [git-ref] [repo-url]
set -euo pipefail

image="$1"
ref="${2:-HEAD}"
repo="${3:-}"

repo_root="$(git -C "$(dirname "$0")" rev-parse --show-toplevel)"

# The URL is labelled and uploaded as evidence, so it must be a public GitHub repository
# URL without credentials.
if [[ -n "$repo" && ! "$repo" =~ ^https://github\.com/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]]; then
    echo "The repository URL must have the form https://github.com/<owner>/<repository>." >&2
    exit 1
fi
if [[ "$ref" == -* ]]; then
    echo "The git ref must not start with '-'." >&2
    exit 1
fi

sha="$(git -C "$repo_root" rev-parse --verify --quiet "$ref^{commit}")" || {
    echo "$ref is not a commit of $repo_root." >&2
    exit 1
}
echo "Building OrangeHRM from $ref ($sha)"

# A clean export of the commit, without the suite, its workflows or the agent files.
source_dir="$(mktemp -d)"
trap 'rm -rf "$source_dir"' EXIT
git -C "$repo_root" archive --format=tar "$sha" | tar -x -C "$source_dir"
rm -rf "$source_dir/e2e" "$source_dir/.github" "$source_dir/.agents"

# The PHP extensions live in the base image, not on the runner.
composer install --working-dir="$source_dir/src" --no-dev --ignore-platform-reqs --no-interaction --quiet
composer dump-autoload --working-dir="$source_dir/src" --optimize --no-dev --classmap-authoritative --ignore-platform-reqs --quiet

for client in src/client installer/client; do
    (cd "$source_dir/$client" && corepack yarn install && corepack yarn build)
done

labels=(--label org.opencontainers.image.revision="$sha")
if [[ -n "$repo" ]]; then
    labels+=(--label org.opencontainers.image.source="$repo")
fi

docker build --quiet --tag "$image" "${labels[@]}" \
    --file "$(dirname "$0")/source-build.Dockerfile" "$source_dir"
