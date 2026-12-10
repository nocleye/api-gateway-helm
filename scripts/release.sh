#!/usr/bin/env bash
# Build, sign and release the Helm chart in charts/api-gateway-chart.
# Usage: ./scripts/release.sh check      lint the chart and validate the rendered objects (kubeconform, through docker if not on PATH)
#        ./scripts/release.sh package    check, then write the .tgz and its GPG signature to dist/<version>/
#        ./scripts/release.sh publish    package, push the chart to Docker Hub (OCI), check the pushed bytes, then create the
#                                        GitHub release <chart>-<version> with the signatures and releases/<version>.md as notes
# The chart version comes from Chart.yaml; a version already in the registry or on GitHub is never published again.
# Needs helm, gpg and gh; publish also needs `helm registry login registry-1.docker.io` and `gh auth login` done once,
# and a clean tree whose commit is already on origin/main (the release tag points at it).
# GPG_KEY picks the signing key (default: the Nocleye release key).
set -euo pipefail

cd "$(dirname "$0")/.."

chart_dir=charts/api-gateway-chart
registry=oci://registry-1.docker.io/nocleye
repo=nocleye/api-gateway-helm
gpg_key="${GPG_KEY:-3DCA08C13DBE12597B6D65BB4973FD1B37BB739C}"
kube_version=1.30.0

name=$(awk '/^name:/ {print $2}' "$chart_dir/Chart.yaml")
version=$(awk '/^version:/ {print $2}' "$chart_dir/Chart.yaml")
tag="$name-$version"
notes="releases/$version.md"
out="dist/$version"
tgz="$name-$version.tgz"

die() {
	echo "error: $*" >&2
	exit 1
}

run_kubeconform() {
	if command -v kubeconform >/dev/null; then
		kubeconform "$@"
	else
		docker run -i --rm ghcr.io/yannh/kubeconform:latest "$@"
	fi
}

check() {
	for values in "$chart_dir"/ci/*-values.yaml; do
		echo "== $values"
		helm lint --strict "$chart_dir" -f "$values"
		helm template check "$chart_dir" -f "$values" --set metrics.enabled=true --set metrics.serviceMonitor.enabled=true |
			run_kubeconform -strict -summary -ignore-missing-schemas -kubernetes-version "$kube_version" -
	done
	if helm template check "$chart_dir" >/dev/null 2>&1; then
		die "the chart renders without a config, it must fail"
	fi
	echo "chart $name $version is valid"
}

sign() {
	gpg --yes --local-user "$gpg_key" --armor --detach-sign --output "$1.asc" "$1"
	gpg --verify "$1.asc" "$1" 2>/dev/null || die "signature check of $1 failed"
}

package() {
	check
	rm -rf "$out"
	mkdir -p "$out"
	helm package "$chart_dir" -d "$out" >/dev/null
	sign "$out/$tgz"
	echo "packaged $out/$tgz"
}

# everything that can stop a release is checked before anything is pushed
preflight() {
	[ -f "$notes" ] || die "write the release notes in $notes first"
	! grep -q '<TODO>' "$notes" || die "$notes still has a <TODO>"
	[ -z "$(git status --porcelain)" ] || die "the working tree is not clean"
	git fetch -q origin main
	git merge-base --is-ancestor HEAD origin/main || die "push this commit to origin/main first"
	if gh release view "$tag" --repo "$repo" >/dev/null 2>&1; then
		die "GitHub release $tag already exists: bump version in $chart_dir/Chart.yaml"
	fi
	local existing
	if existing=$(helm show chart "$registry/$name" --version "$version" 2>&1); then
		die "$name $version is already in the registry: bump version in $chart_dir/Chart.yaml"
	elif ! grep -qiE 'not found|manifest unknown' <<<"$existing"; then
		die "could not ask the registry whether $version exists (run helm registry login registry-1.docker.io): $existing"
	fi
}

publish() {
	preflight
	package

	local push digest pulled
	push=$(helm push "$out/$tgz" "$registry" 2>&1) || die "push failed: $push"
	echo "$push"
	digest=$(awk '/^Digest:/ {print $2}' <<<"$push")
	[ -n "$digest" ] || die "no digest in the push output"

	# users verify the .tgz that helm pull gives them, so it must be the exact file that was signed
	pulled=$(mktemp -d)
	helm pull "$registry/$name" --version "$version" -d "$pulled" >/dev/null
	cmp -s "$pulled/$tgz" "$out/$tgz" || die "the pulled chart differs from the signed one"
	rm -rf "$pulled"

	local digests="$out/$name-$version.digests"
	{
		echo "chart $tgz sha256:$(sha256sum "$out/$tgz" | cut -d' ' -f1)"
		echo "oci ${registry#oci://}/$name:$version@$digest"
	} >"$digests"
	sign "$digests"
	gpg --armor --export "$gpg_key" >"$out/nocleye.asc"

	gh release create "$tag" --repo "$repo" --target "$(git rev-parse HEAD)" --title "$name $version" --notes-file "$notes" \
		"$out/$tgz.asc" "$digests" "$digests.asc" "$out/nocleye.asc"
	echo "released $name $version ($digest)"
}

case "${1:-}" in
check) check ;;
package) package ;;
publish) publish ;;
*)
	echo "usage: $0 check | package | publish" >&2
	exit 2
	;;
esac
