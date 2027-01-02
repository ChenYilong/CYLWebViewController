#!/usr/bin/env bash
# [EN] The one lint command, for this machine and CI. Rules, tools and the gate: docs/Lint.md.
#      Usage: bash scripts/lint.sh [step ...]   steps: js json shell yaml xml markdown python swift kotlin dart android arkts
#      No step: every step this machine has the toolchain for; a step without one is printed as "not run".
#      A step named on the command line must run (exit 2 otherwise).
#      The gate fails only on findings on lines changed since LINT_BASE (default: the merge base with origin/master).
#      Exit 0: no new finding; 1: new findings; 2: a tool could not run.
# [CN] 唯一的 lint 命令，本机与 CI 共用。规则、工具与门禁见 docs/Lint.md。不带参数时运行本机具备工具链的全部步骤，缺少工具链的步骤
#      打印为 "not run"；命令行指定的步骤必须运行（否则退出码 2）。门禁只对自 LINT_BASE（默认与 origin/master 的合并基点）以来修改的行判失败。
# shellcheck disable=SC2329  # the step_ functions are called by name
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
cd "$ROOT" || exit 2
OUT="$ROOT/build/lint"
CACHE="${CYL_LINT_CACHE:-$HOME/.cache/cyl-lint}"
rm -rf "$OUT" && mkdir -p "$OUT" "$CACHE" || exit 2
base="${LINT_BASE:-$(git merge-base origin/master HEAD 2>/dev/null)}"
git cat-file -e "${base:-none}^{commit}" 2>/dev/null || { echo "error: no base commit; set LINT_BASE" >&2; exit 2; }

broken=0
explicit=0
skipped=()
if [[ $# -gt 0 ]]; then explicit=1; steps=("$@"); else steps=(js json shell yaml xml markdown python swift kotlin dart android arkts); fi

error() { echo "error: $1" >&2; broken=1; }
not_run() { skipped+=("$1: $2"); [[ $explicit -eq 0 ]] || error "$1 did not run: $2"; }
# [EN] run <highest exit code that still means "ran"> <command...> [CN] run <仍表示“已运行”的最大退出码> <命令...>
run() {
  local max=$1 rc
  shift
  "$@"
  rc=$?
  [[ $rc -le $max ]] || error "exit $rc: ${1##*/}"
}
# [EN] Files git knows or would add, without the private export in issues/. [CN] git 管理或将添加的文件，不含 issues/。
files=()
list() {
  files=()
  local file
  while IFS= read -r -d '' file; do
    [[ -f "$file" ]] && files+=("$file")
  done < <(git ls-files -co --exclude-standard -z -- "$@" ':!issues')
  [[ ${#files[@]} -gt 0 ]]
}

node_tools() {
  command -v npm >/dev/null || return 1
  local stamp=lint/node_modules/.cyl-lint-package want
  want=$(shasum -a 256 lint/package.json | cut -d ' ' -f 1)
  [[ -f $stamp && "$(cat "$stamp")" == "$want" ]] && return 0
  (cd lint && npm install --no-package-lock --no-audit --no-fund --ignore-scripts >&2) || return 1
  echo "$want" >"$stamp"
}
python_tools() {
  command -v python3 >/dev/null || return 1
  venv="$CACHE/python-ruff0.17.8-yamllint1.38.0"
  if [[ ! -x "$venv/bin/yamllint" || ! -x "$venv/bin/ruff" ]]; then
    python3 -m venv "$venv" && "$venv/bin/pip" install -q ruff==0.17.8 yamllint==1.38.0 >&2 || return 1
  fi
}
java_home() {
  [[ -n "${JAVA_HOME:-}" ]] || { [[ -x /usr/libexec/java_home ]] && JAVA_HOME=$(/usr/libexec/java_home -v 17 2>/dev/null); }
  java="${JAVA_HOME:+$JAVA_HOME/bin/}java"
  "$java" -version >/dev/null 2>&1
}

step_js() {
  node_tools || { not_run js "node and npm are needed"; return; }
  list '*.js' '*.mjs' '*.cjs' '*.ts' '*.tsx' || return
  run 1 lint/node_modules/.bin/eslint -c lint/eslint.config.mjs --no-warn-ignored -f json -o "$OUT/eslint.report" "${files[@]}"
}
step_json() {
  node_tools || { not_run json "node and npm are needed"; return; }
  run 0 node lint/check-json.mjs >"$OUT/json.report"
}
step_shell() {
  local tool
  tool=$(bash lint/lint-tool.sh shellcheck) || { error shellcheck; return; }
  list '*.sh' || return
  run 1 "$tool" -f gcc "${files[@]}" >"$OUT/shellcheck.report"
}
step_yaml() {
  local tool shellcheck
  tool=$(bash lint/lint-tool.sh actionlint) || { error actionlint; return; }
  shellcheck=$(bash lint/lint-tool.sh shellcheck) || { error shellcheck; return; }
  list '.github/workflows/*.yml' '.github/workflows/*.yaml' && run 1 "$tool" -shellcheck="$shellcheck" -oneline "${files[@]}" >"$OUT/actionlint.report"
  python_tools || { not_run yaml "python3 is needed"; return; }
  list '*.yml' '*.yaml' ':!cyl-ajax-hook' && run 1 "$venv/bin/yamllint" -c lint/yamllint.yml -f parsable "${files[@]}" >"$OUT/yamllint.report"
}
step_xml() {
  command -v xmllint >/dev/null || { not_run xml "xmllint is needed"; return; }
  list '*.xml' '*.plist' '*.storyboard' ':!docs' && run 1 xmllint --noout "${files[@]}" 2>"$OUT/xmllint.report"
}
step_markdown() {
  node_tools || { not_run markdown "node and npm are needed"; return; }
  list '*.md' && run 1 lint/node_modules/.bin/markdownlint-cli2 --config lint/markdownlint-cli2.jsonc "${files[@]/#/:}" 2>"$OUT/markdownlint.report" >/dev/null
}
step_python() {
  python_tools || { not_run python "python3 is needed"; return; }
  list '*.py' && run 1 "$venv/bin/ruff" check --no-cache --config lint/ruff.toml --output-format json "${files[@]}" >"$OUT/ruff.report"
}
step_swift() {
  local tool
  case "$(uname -s)-$(uname -m)" in Darwin-*|Linux-x86_64) ;; *) not_run swift "no pinned SwiftLint for this platform"; return ;; esac
  tool=$(bash lint/lint-tool.sh swiftlint) || { error swiftlint; return; }
  # [EN] SwiftLint exits 2 for findings of severity error. [CN] 存在 error 级发现时 SwiftLint 退出码为 2。
  list '*.swift' && run 2 "$tool" lint --config lint/swiftlint.yml --reporter json --quiet --no-cache "${files[@]}" >"$OUT/swiftlint.report"
}
step_kotlin() {
  local tool joined
  java_home || { not_run kotlin "a JDK (17 to 24) is needed"; return; }
  tool=$(bash lint/lint-tool.sh detekt) || { error detekt; return; }
  list '*.kt' '*.kts' || return
  joined=$(IFS=,; echo "${files[*]}")
  run 0 "$java" -jar "$tool" --input "$joined" --config lint/detekt.yml --build-upon-default-config --base-path "$ROOT" \
    --report "xml:$OUT/detekt.report" >"$OUT/detekt.log" 2>&1
}
step_dart() {
  command -v flutter >/dev/null || { not_run dart "flutter is needed"; return; }
  local package rc
  for package in CrossPlatform/cyl_web_view_controller CrossPlatform/cyl_web_view_controller/example; do
    (cd "$package" && flutter pub get >&2) || { error "flutter pub get in $package"; continue; }
    # [EN] 1 to 3: findings of severity info, warning, error. [CN] 1 到 3：info、warning、error 级发现。
    (cd "$package" && dart analyze --format=machine .) >"$OUT/dart-${package##*/}.report"
    rc=$?
    [[ $rc -le 3 ]] || error "dart analyze exit $rc in $package"
  done
}
step_android() {
  local gradle="${GRADLE:-$(command -v gradle)}" module
  java_home && [[ -n "$gradle" && -n "${ANDROID_HOME:-}" ]] || { not_run android "a JDK, ANDROID_HOME and Gradle 9.4.1 (GRADLE or PATH) are needed"; return; }
  rm -f Example-Android/{app,cylwebview}/build/reports/lint-results-debug.xml
  JAVA_HOME="${JAVA_HOME:-}" run 0 "$gradle" -p Example-Android --init-script "$ROOT/lint/android-lint.init.gradle" \
    --console=plain --no-configuration-cache -q :cylwebview:lintDebug :app:lintDebug >&2
  for module in app cylwebview; do
    cp "Example-Android/$module/build/reports/lint-results-debug.xml" "$OUT/androidlint-$module.report" || error "no Android Lint report of $module"
  done
}
# [EN] DevEco's Code Linter is not a public download, so this step runs only where DevEco Studio is installed. It works on a
#      copy, with the pinned sibling libraries checked out into it. [CN] DevEco 的 Code Linter 无法公开下载，只在装有 DevEco Studio
#      的机器上运行；在副本上运行，并在副本中检出固定提交的依赖库。
step_arkts() {
  local deveco="${DEVECO_HOME:-/Applications/DevEco-Studio.app/Contents}" work pattern
  [[ -f "$deveco/plugins/codelinter/run/index.js" ]] || { not_run arkts "DevEco Studio (DEVECO_HOME) is needed"; return; }
  work=$(mktemp -d "${TMPDIR:-/tmp}/cyl-arkts.XXXXXX") || { error mktemp; return; }
  work=$(cd "$work" && pwd -P)
  git ls-files -z CrossPlatform/harmonyos-cylwebview | COPYFILE_DISABLE=1 tar -cf - --null -T - | tar -xf - -C "$work"
  local project="$work/CrossPlatform/harmonyos-cylwebview"
  cp lint/code-linter.json5 "$project/cyl-lint.json5"
  if sh "$project/scripts/sync-sub-repositories.sh" >&2; then
    (cd "$project" && DEVECO_SDK_HOME="$deveco/sdk" PATH="$deveco/tools/node/bin:$PATH" \
      node "$deveco/plugins/codelinter/run/index.js" -c cyl-lint.json5 -f json -o "$work/report.json" . >"$OUT/codelinter.log" 2>&1)
    if [[ -s "$work/report.json" ]] && ! grep -q 'Some error occurred' "$OUT/codelinter.log"; then
      # [EN] The report names files under the copy and the copy's root itself. [CN] 报告中既有副本内的文件，也有副本根目录本身。
      pattern=$(printf '%s' "$project" | sed 's/[][\\.*^$#]/\\&/g')
      sed "s#$pattern\([/\"]\)#CrossPlatform/harmonyos-cylwebview\1#g" "$work/report.json" >"$OUT/codelinter.report"
    else
      error "codelinter did not finish: $OUT/codelinter.log"
    fi
  else
    error "sync-sub-repositories.sh"
  fi
  rm -rf "$work"
}

for step in "${steps[@]}"; do
  declare -F "step_$step" >/dev/null || { error "unknown step $step"; continue; }
  echo "== $step" >&2
  "step_$step"
done

node lint/gate.mjs "$OUT" "$base"
rc=$?
for line in ${skipped[@]+"${skipped[@]}"}; do echo "not run: $line"; done
[[ $broken -eq 0 ]] || exit 2
exit $rc
