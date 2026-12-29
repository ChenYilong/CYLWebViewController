#!/usr/bin/env bash
# [EN] Prints the path of a pinned lint tool, downloading it on first use (after CYLDeallocBlockExecutor's Tests/lint-tool.sh).
#      The download is checked against a SHA-256, and the binary, cached or new, against its own SHA-256 on every run.
#      To move to another version change the version and both digests.
# [CN] 打印固定版本 lint 工具的路径，首次使用时下载（参照 CYLDeallocBlockExecutor 的 Tests/lint-tool.sh）。
#      下载文件与二进制（无论缓存与否）每次都校验 SHA-256。升级时同时修改版本号与两个摘要。
# Usage: bash lint/lint-tool.sh {shellcheck|actionlint|swiftlint|detekt}
# Cache: CYL_LINT_CACHE, default ~/.cache/cyl-lint.
set -euo pipefail

tool=${1:?usage: $0 shellcheck|actionlint|swiftlint|detekt}
platform="$(uname -s)-$(uname -m)"
case "$tool" in
  shellcheck)
    version=0.12.0
    case "$platform" in
      Darwin-arm64) asset=shellcheck-v$version.darwin.aarch64.tar.gz sha=c014f7e5f766d68c9ce6f2cd322f8c2b7e531dc7ad7f008b30ec76b6d606a307
        bin=ef0bab89fa35e41211ebbca73777ccfec91031cd117dab0b3749d0bef922d034 ;;
      Darwin-x86_64) asset=shellcheck-v$version.darwin.x86_64.tar.gz sha=5d7d970bb3b1f4bbc085bb832931732628969873df9e13678cd0204ab540fc65
        bin=9db3d4aed426b000700145de91045c77ec277696074f83a7489709c8397d0c4b ;;
      Linux-x86_64) asset=shellcheck-v$version.linux.x86_64.tar.gz sha=11b3672390576d2dc9d7172d52d51a90f917100b07e0f840a1a96bcc6bc9294e
        bin=2e1c33d3178d2638978618a20bdb9d0dc099899d2570d91a6f5cc37224aece46 ;;
      *) echo "error: no pinned shellcheck for $platform" >&2; exit 2 ;;
    esac
    url="https://github.com/koalaman/shellcheck/releases/download/v$version/$asset"
    binary=shellcheck-v$version/shellcheck ;;
  actionlint)
    version=1.7.12
    case "$platform" in
      Darwin-arm64) asset=actionlint_${version}_darwin_arm64.tar.gz sha=aba9ced2dee8d27fecca3dc7feb1a7f9a52caefa1eb46f3271ea66b6e0e6953f
        bin=8db11704dc296f096216db4db65d86cd7f0ebfdf4c38453a1da276b137b88388 ;;
      Darwin-x86_64) asset=actionlint_${version}_darwin_amd64.tar.gz sha=5b44c3bc2255115c9b69e30efc0fecdf498fdb63c5d58e17084fd5f16324c644
        bin=d1f7cee75ae2873609bd9567b4600bebc5315a5e733e73202987a44fafdd53b2 ;;
      Linux-x86_64) asset=actionlint_${version}_linux_amd64.tar.gz sha=8aca8db96f1b94770f1b0d72b6dddcb1ebb8123cb3712530b08cc387b349a3d8
        bin=c872d6db8c6bf83a8eaa704fc93999f027d55dffbc63b8a6abdccb47df5f4cd4 ;;
      *) echo "error: no pinned actionlint for $platform" >&2; exit 2 ;;
    esac
    url="https://github.com/rhysd/actionlint/releases/download/v$version/$asset"
    binary=actionlint ;;
  swiftlint)
    version=0.65.1
    case "$platform" in
      Darwin-*) asset=portable_swiftlint.zip sha=c1e429b0599cf1b516f369a2d9ec04eaf0e436f3c12b637df8851fa52ff694d0
        bin=52112ece2dfa99c2442a1367f9a365d43784714cf224c3675bf8bc2f18ebd7c8 binary=swiftlint ;;
      # [EN] The static binary needs no Swift toolchain; it skips the rules that need SourceKit. [CN] 静态二进制无需 Swift 工具链；跳过需要 SourceKit 的规则。
      Linux-x86_64) asset=swiftlint_linux_amd64.zip sha=caeed6f4a679c35539ffaf124f6c4ab4a8416917f7d8796279dc52b74026059d
        bin=ad74a829e43f6842e20556c9dab0b536bf53a524c4412f826cd42785c30a2b29 binary=swiftlint-static ;;
      *) echo "error: no pinned swiftlint for $platform" >&2; exit 2 ;;
    esac
    url="https://github.com/realm/SwiftLint/releases/download/$version/$asset" ;;
  detekt)
    # [EN] The release publishes no checksum: the digest is the one computed on 2026-12-26. [CN] 该发布未公布校验值：摘要为 2026-12-26 计算所得。
    version=1.23.8
    platform=any
    asset=detekt-cli-$version-all.jar
    sha=2ce2ff952e150baf28a29cda70a363b0340b3e81a55f43e51ec5edffc3d066c1
    bin=$sha
    url="https://github.com/detekt/detekt/releases/download/v$version/$asset"
    binary=$asset ;;
  *) echo "usage: $0 shellcheck|actionlint|swiftlint|detekt" >&2; exit 2 ;;
esac

cache="${CYL_LINT_CACHE:-$HOME/.cache/cyl-lint}/$tool-$version-$platform"
digest() {
  shasum -a 256 "$1" | cut -d ' ' -f 1
}
if [[ ! -f "$cache/$binary" || "$(digest "$cache/$binary")" != "$bin" ]]; then
  mkdir -p "$(dirname "$cache")"
  work=$(mktemp -d "$(dirname "$cache")/download.XXXXXX")
  trap 'rm -rf "$work"' EXIT
  curl -fsSL --proto '=https' --proto-redir '=https' --retry 4 --retry-all-errors --connect-timeout 10 -o "$work/$asset" "$url"
  got=$(digest "$work/$asset")
  [[ "$got" == "$sha" ]] || { echo "error: $asset has SHA-256 $got, expected $sha" >&2; exit 2; }
  mkdir "$work/out"
  case "$asset" in
    *.zip) unzip -q "$work/$asset" -d "$work/out" ;;
    *.jar) cp "$work/$asset" "$work/out/" ;;
    *) tar -xzf "$work/$asset" -C "$work/out" ;;
  esac
  got=$(digest "$work/out/$binary")
  [[ "$got" == "$bin" ]] || { echo "error: $binary of $asset has SHA-256 $got, expected $bin" >&2; exit 2; }
  rm -rf "$cache"
  mv "$work/out" "$cache"
fi
echo "$cache/$binary"
