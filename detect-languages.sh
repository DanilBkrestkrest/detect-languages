#!/usr/bin/env bash
# Определение языков по расширениям файлов; Bash 4+.
set -u

usage() {
    printf 'Использование: bash detect-languages.sh [путь_к_проекту]\n'
    printf 'По умолчанию проверяется текущая папка.\n'
}

if (( $# > 1 )); then usage >&2; exit 2; fi
if [[ ${1-} == --help || ${1-} == -h ]]; then usage; exit 0; fi
project=${1:-.}
if [[ ! -d $project ]]; then
    printf 'Ошибка: папка не найдена: %s\n' "$project" >&2
    exit 1
fi
# Префикс защищает от путей, начинающихся с дефиса.
[[ $project == /* ]] || project=./$project
list=$(mktemp) || exit 1
trap 'rm -f -- "$list"' EXIT
if ! find "$project" -type d \( -name .git -o -name .svn -o -name .hg -o -name node_modules -o -name vendor -o -name .venv -o -name venv -o -name __pycache__ -o -name build -o -name dist -o -name target \) -prune -o -type f -print0 > "$list"; then
    printf 'Ошибка при обходе проекта; результат может быть неполным.\n' >&2
    exit 1
fi

declare -A counts=() extensions=()
total=0
unrecognized=0
while IFS= read -r -d '' file; do
    name=${file##*/}
    total=$((total + 1))
    # Расширения .C и .H иногда используются для C++.
    case $name in
        *.C|*.H) lang='C++'; ext=${name##*.} ;;
        *.*)
            ext=${name##*.}
            ext=${ext,,}
            case $ext in
                c|h) lang='C' ;;
                cc|cpp|cxx|hpp|hh|hxx) lang='C++' ;;
                py|pyw) lang='Python' ;;
                js|mjs|cjs|jsx) lang='JavaScript' ;;
                ts|tsx|mts|cts) lang='TypeScript' ;;
                java) lang='Java' ;;
                kt|kts) lang='Kotlin' ;;
                cs) lang='C#' ;;
                go) lang='Go' ;;
                rs) lang='Rust' ;;
                rb) lang='Ruby' ;;
                php) lang='PHP' ;;
                sh|bash) lang='Shell' ;;
                ps1|psm1) lang='PowerShell' ;;
                swift) lang='Swift' ;;
                m|mm) lang='Objective-C' ;;
                scala|sc) lang='Scala' ;;
                dart) lang='Dart' ;;
                lua) lang='Lua' ;;
                pl|pm) lang='Perl' ;;
                r) lang='R' ;;
                sql) lang='SQL' ;;
                html|htm) lang='HTML' ;;
                css) lang='CSS' ;;
                scss) lang='SCSS' ;;
                vue) lang='Vue' ;;
                svelte) lang='Svelte' ;;
                ex|exs) lang='Elixir' ;;
                erl|hrl) lang='Erlang' ;;
                hs) lang='Haskell' ;;
                clj|cljs|cljc) lang='Clojure' ;;
                fs|fsx|fsi) lang='F#' ;;
                vb) lang='Visual Basic' ;;
                pas) lang='Pascal' ;;
                f|f90|f95|f03|f08) lang='Fortran' ;;
                asm|s) lang='Assembly' ;;
                *) unrecognized=$((unrecognized + 1)); continue ;;
            esac ;;
        *) unrecognized=$((unrecognized + 1)); continue ;;
    esac
    extensions["$lang|$ext"]=$(( ${extensions["$lang|$ext"]:-0} + 1 ))
    counts["$lang"]=$(( ${counts["$lang"]:-0} + 1 ))
done < "$list"

recognized=$((total - unrecognized))
bold='' dim='' cyan='' green='' reset=''
if [[ -t 1 && -z ${NO_COLOR+x} && ${TERM:-} != dumb ]]; then
    bold=$'\033[1m'; dim=$'\033[2m'; cyan=$'\033[36m'
    green=$'\033[32m'; reset=$'\033[0m'
fi
printf '\n  %s%s●  ЯЗЫКИ ПРОЕКТА%s\n' "$bold" "$cyan" "$reset"
printf '  %s%s%s\n\n' "$dim" "$project" "$reset"
printf '  %s%d%s файлов     %s%d%s распознано     %s%d%s остальных\n\n' \
    "$bold" "$total" "$reset" "$green" "$recognized" "$reset" "$bold" "$unrecognized" "$reset"
if (( recognized == 0 )); then
    printf '  Файлы с известными расширениями не найдены.\n\n'
    exit 0
fi
printf '  %s────────────────────────────────────────────────────────────────────────%s\n\n' "$dim" "$reset"
for lang in "${!counts[@]}"; do
    printf '%d\t%s\n' "${counts[$lang]}" "$lang"
done | LC_ALL=C sort -t "$(printf '\t')" -k1,1nr -k2,2 | while IFS=$'\t' read -r count lang; do
    tenths=$(( (count * 1000 + recognized / 2) / recognized ))
    filled=$(( (count * 20 + recognized / 2) / recognized ))
    (( filled == 0 )) && filled=1
    bar=''; empty=''
    for ((i=0; i<filled; i++)); do bar+='━'; done
    for ((i=filled; i<20; i++)); do empty+='─'; done
    details=''
    while IFS=$'\t' read -r ext_count ext; do
        [[ -z $details ]] || details+='  ·  '
        details+=".$ext $ext_count"
    done < <(
        for key in "${!extensions[@]}"; do
            [[ $key == "$lang|"* ]] || continue
            printf '%d\t%s\n' "${extensions[$key]}" "${key#*|}"
        done | LC_ALL=C sort -t "$(printf '\t')" -k1,1nr -k2,2
    )
    printf '  %s%-16s%s %6d  %5d.%d%%   %s%s%s%s%s%s\n' \
        "$bold" "$lang" "$reset" "$count" "$((tenths / 10))" "$((tenths % 10))" \
        "$cyan" "$bar" "$dim" "$empty" "$reset" ''
    printf '  %s%s%s\n\n' "$dim" "$details" "$reset"
done
