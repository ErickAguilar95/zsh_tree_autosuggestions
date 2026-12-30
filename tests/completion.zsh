#!/usr/bin/env zsh
# Run with: zsh tests/completion.zsh
emulate -L zsh
setopt pipe_fail

plugin="${0:A:h:h}/tree_autosuggestions.plugin.zsh"
test_dir="$(mktemp -d "${${TMPDIR:-/tmp}%/}/tree-autosuggest.XXXXXX")" || exit 1
trap 'rm -rf -- "$test_dir"' EXIT
export ZSH_TREE_AUTOSUGGEST_SETTINGS_FILE="$test_dir/settings.json"
export ZSH_TREE_AUTOSUGGEST_REJECTED_COMMANDS_FILE="$test_dir/rejected"
printf '%s\n' '{"enableUpdateCheck":false}' > "$ZSH_TREE_AUTOSUGGEST_SETTINGS_FILE"
source "$plugin"

fail() { print -u2 -r -- "FAIL: $*"; exit 1; }
contains() {
  local expected="$1" value
  shift
  for value in "$@"; do
    [[ "$value" == "$expected" ]] && return 0
  done
  fail "missing [$expected], got: $*"
}
not_contains() {
  local unexpected="$1" value
  shift
  for value in "$@"; do
    [[ "$value" == "$unexpected" ]] && fail "unexpected [$unexpected]"
  done
  return 0
}
files_for() {
  BUFFER="$1" LBUFFER="$1" RBUFFER=''
  _ZSH_TREE_AUTOSUGGEST_MAIN_ITEMS=()
  _zsh_tree_autosuggest_collect_files
}
tab_for() {
  BUFFER="$1" LBUFFER="$1" RBUFFER=''
  _ZSH_TREE_AUTOSUGGEST_MAIN_ITEMS=()
  _zsh_tree_autosuggest_collect_tab
}

mkdir -p "$test_dir/Proyectos/carpeta" "$test_dir/Proyectos/Otra Carpeta" \
  "$test_dir/carpeta" "$test_dir/otraCarpeta" "$test_dir/carpeta\$(touch PWNED)"
touch "$test_dir/UnArchivo.TXT" "$test_dir/carpeta.txt"
cd "$test_dir" || exit 1

files_for 'cd peta'
contains 'cd carpeta/' "${_ZSH_TREE_AUTOSUGGEST_MAIN_ITEMS[@]}"
contains 'cd otraCarpeta/' "${_ZSH_TREE_AUTOSUGGEST_MAIN_ITEMS[@]}"
not_contains 'cd carpeta.txt' "${_ZSH_TREE_AUTOSUGGEST_MAIN_ITEMS[@]}"
files_for 'cd PROY/peta'
contains 'cd Proyectos/carpeta/' "${_ZSH_TREE_AUTOSUGGEST_MAIN_ITEMS[@]}"
contains 'cd Proyectos/Otra\ Carpeta/' "${_ZSH_TREE_AUTOSUGGEST_MAIN_ITEMS[@]}"
files_for 'cd proy/'
contains 'cd Proyectos/carpeta/' "${_ZSH_TREE_AUTOSUGGEST_MAIN_ITEMS[@]}"
files_for 'cd Proyectos/Otra\ C'
contains 'cd Proyectos/Otra\ Carpeta/' "${_ZSH_TREE_AUTOSUGGEST_MAIN_ITEMS[@]}"
files_for 'cd "Proyectos/Otra C'
contains 'cd Proyectos/Otra\ Carpeta/' "${_ZSH_TREE_AUTOSUGGEST_MAIN_ITEMS[@]}"
files_for "cd $test_dir/proy/peta"
contains "cd $test_dir/Proyectos/carpeta/" "${_ZSH_TREE_AUTOSUGGEST_MAIN_ITEMS[@]}"
files_for 'cat aRcHiVo'
contains 'cat UnArchivo.TXT' "${_ZSH_TREE_AUTOSUGGEST_MAIN_ITEMS[@]}"
# Tilde expands only when it was unquoted in the input.
HOME="$test_dir"
mkdir -p "$test_dir/HomeProject" "$test_dir/~/Literal"
files_for 'cd ~/HomeP'
contains 'cd ~/HomeProject/' "${_ZSH_TREE_AUTOSUGGEST_MAIN_ITEMS[@]}"
files_for 'cd \~/Lit'
contains 'cd \~/Literal/' "${_ZSH_TREE_AUTOSUGGEST_MAIN_ITEMS[@]}"
BUFFER='cd \~/Literal' LBUFFER="$BUFFER" RBUFFER=''
_zsh_tree_autosuggest_collect_cd_tree
contains 'cd \~/Literal/' "${_ZSH_TREE_AUTOSUGGEST_LS_TREE_VALUES[@]}"
files_for 'cd Proyectos//peta'
contains 'cd Proyectos/carpeta/' "${_ZSH_TREE_AUTOSUGGEST_MAIN_ITEMS[@]}"
mkdir -p "$test_dir/Plan[1]"
files_for 'cd ['
contains 'cd Plan\[1\]/' "${_ZSH_TREE_AUTOSUGGEST_MAIN_ITEMS[@]}"
mkdir -p "$test_dir/Project" "$test_dir/ProjectExtra"
files_for 'cd PROJECT'
[[ "${_ZSH_TREE_AUTOSUGGEST_MAIN_ITEMS[1]}" == 'cd Project/' ]] || fail 'case-insensitive exact match was not prioritized'
files_for 'cd no-such-name'
(( ${#_ZSH_TREE_AUTOSUGGEST_MAIN_ITEMS} == 0 )) || fail 'unexpected result for missing name'

# Evaluate generated quoting only against a known fixture and verify no substitution ran.
files_for 'cd touch'
(( ${#_ZSH_TREE_AUTOSUGGEST_MAIN_ITEMS} == 1 )) || fail 'special-character path was not found'
command_line="${_ZSH_TREE_AUTOSUGGEST_MAIN_ITEMS[1]}"
( eval "$command_line" ) || fail 'escaped path does not resolve'
[[ ! -e "$test_dir/PWNED" ]] || fail 'path triggered command substitution'

# A case-sensitive filesystem can hold distinct names; both must remain selectable.
mkdir -p "$test_dir/CaseName" "$test_dir/casename"
if [[ "$test_dir/CaseName" -ef "$test_dir/casename" ]]; then
  print -r -- 'SKIP: distinct case names on case-insensitive filesystem'
else
  files_for 'cd casename'
  contains 'cd CaseName/' "${_ZSH_TREE_AUTOSUGGEST_MAIN_ITEMS[@]}"
  contains 'cd casename/' "${_ZSH_TREE_AUTOSUGGEST_MAIN_ITEMS[@]}"
fi

BUFFER='cd Proyectos' LBUFFER="$BUFFER" RBUFFER=''
_zsh_tree_autosuggest_collect_main
_zsh_tree_autosuggest_build_entries
count=0
for value in "${_ZSH_TREE_AUTOSUGGEST_ENTRY_VALUE[@]}"; do
  [[ "$value" == 'cd Proyectos/' ]] && (( count++ ))
done
(( count == 1 )) || fail 'tree and regular suggestions contain duplicate paths'

tab_for 'cd proy/peta'
contains 'cd Proyectos/carpeta/' "${_ZSH_TREE_AUTOSUGGEST_TAB_ITEMS[@]}"
function TreeTestCommand() { :; }
tab_for 'treetestc'
contains 'TreeTestCommand' "${_ZSH_TREE_AUTOSUGGEST_TAB_ITEMS[@]}"

_ZSH_TREE_AUTOSUGGEST_CUSTOM_SNIPPET_TRIGGERS=( 'MyTrigger' )
_ZSH_TREE_AUTOSUGGEST_CUSTOM_SNIPPET_COMMANDS=( 'echo snippet' )
BUFFER='mytrigger'
_zsh_tree_autosuggest_collect_snippets
contains 'echo snippet' "${_ZSH_TREE_AUTOSUGGEST_SNIPPET_ITEMS[@]}"

# Mock fc only; the collector still validates the actual command and stop prefixes.
function fc() { print -r -- 'echo MyHistory'; }
BUFFER='ECHO myh'
_ZSH_TREE_AUTOSUGGEST_MAIN_ITEMS=()
_zsh_tree_autosuggest_collect_history
contains 'echo MyHistory' "${_ZSH_TREE_AUTOSUGGEST_MAIN_ITEMS[@]}"
_zsh_tree_autosuggest_history_candidate 'GIT COMM' 'git commit -m "secret"' || fail 'protected history prefix'
[[ "$REPLY" == 'git commit -m "' ]] || fail 'protected history text leaked'
if _zsh_tree_autosuggest_history_candidate 'GIT COMMIT -M "' 'git commit -m "secret"'; then
  [[ "$REPLY" != *secret* ]] || fail 'protected history text leaked at stop prefix'
fi

if (( $+commands[git] )); then
  git init -q "$test_dir/repo" || fail 'git init'
  git -C "$test_dir/repo" -c user.name=Test -c user.email=test@example.invalid commit -q --allow-empty -m init || fail 'git commit'
  git -C "$test_dir/repo" branch FeatureCase || fail 'git branch'
  git -C "$test_dir/repo" branch 'Feature;danger' || fail 'special branch'
  cd "$test_dir/repo" || exit 1
  tab_for 'git checkout featurec'
  contains 'git checkout FeatureCase' "${_ZSH_TREE_AUTOSUGGEST_TAB_ITEMS[@]}"
  tab_for 'git checkout feature'
  contains 'git checkout Feature\;danger' "${_ZSH_TREE_AUTOSUGGEST_TAB_ITEMS[@]}"
fi

# Test the state transition without a live ZLE; a PTY check covers the real widget.
function _zsh_tree_autosuggest_clear() { _ZSH_TREE_AUTOSUGGEST_VISIBLE=0; }
BUFFER='cd peta' CURSOR=7
_ZSH_TREE_AUTOSUGGEST_VISIBLE=1 _ZSH_TREE_AUTOSUGGEST_SELECTED=1
_ZSH_TREE_AUTOSUGGEST_ENTRY_SELECTABLE=( 1 )
_ZSH_TREE_AUTOSUGGEST_ENTRY_VALUE=( 'cd carpeta/' )
_zsh_tree_autosuggest_accept_next_word || fail 'accept non-prefix suggestion'
[[ "$BUFFER" == 'cd carpeta/' ]] || fail 'accept did not replace partial path'

function _zsh_tree_autosuggest_collect_main() { :; }
function _zsh_tree_autosuggest_draw() { :; }
BUFFER='ECHO my' CURSOR=7
_ZSH_TREE_AUTOSUGGEST_VISIBLE=1 _ZSH_TREE_AUTOSUGGEST_SELECTED=1
_ZSH_TREE_AUTOSUGGEST_ENTRY_SELECTABLE=( 1 )
_ZSH_TREE_AUTOSUGGEST_ENTRY_VALUE=( 'echo MyHistory more' )
_zsh_tree_autosuggest_accept_next_word || fail 'accept case-insensitive prefix'
[[ "$BUFFER" == 'echo MyHistory ' ]] || fail 'word acceptance did not preserve remaining words'
BUFFER='ECHO' CURSOR=4
_ZSH_TREE_AUTOSUGGEST_VISIBLE=1 _ZSH_TREE_AUTOSUGGEST_SELECTED=1
_ZSH_TREE_AUTOSUGGEST_ENTRY_SELECTABLE=( 1 )
_ZSH_TREE_AUTOSUGGEST_ENTRY_VALUE=( 'echo' )
_zsh_tree_autosuggest_accept_next_word || fail 'accept case-only suggestion'
[[ "$BUFFER" == 'echo' ]] || fail 'case-only acceptance failed'

print -r -- 'All completion tests passed.'
