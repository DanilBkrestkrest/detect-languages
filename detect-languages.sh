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
# Убираем завершающий слеш, чтобы относительные пути отображались корректно.
while [[ $project != / && $project == */ ]]; do project=${project%/}; done
# Префикс защищает от путей, начинающихся с дефиса.
[[ $project == /* ]] || project=./$project
# Иногда архив распакован в одноимённую папку внутри папки-обёртки.
root_entries=()
while IFS= read -r -d '' entry; do root_entries+=("$entry"); done < <(find "$project" -mindepth 1 -maxdepth 1 -print0)
if (( ${#root_entries[@]} == 1 )) && [[ -d ${root_entries[0]} && ${root_entries[0]##*/} == "${project##*/}" ]]; then
    project=${root_entries[0]}
fi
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
printf '  %s%s●  ЯЗЫКИ ПРОЕКТА%s\n' "$bold" "$cyan" "$reset"
printf '  %s%s%s\n\n' "$dim" "$project" "$reset"
printf '  %s%d%s файлов     %s%d%s распознано     %s%d%s остальных\n\n' \
    "$bold" "$total" "$reset" "$green" "$recognized" "$reset" "$bold" "$unrecognized" "$reset"
if (( recognized == 0 )); then
    printf '  Файлы с известными расширениями не найдены.\n\n'
else
printf '  %sЯзык              Файлы    Доля   Распределение        Расширения%s\n' "$bold" "$reset"
printf '  %s────────────────────────────────────────────────────────────────────────%s\n' "$dim" "$reset"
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
    printf '  %s%-16s%s %6d  %3d.%d%%   %s%s%s%s%s  %s%s%s\n' \
        "$bold" "$lang" "$reset" "$count" "$((tenths / 10))" "$((tenths % 10))" \
        "$cyan" "$bar" "$dim" "$empty" "$reset" "$dim" "$details" "$reset"
done

fi

printf '\n  %s%s●  РАЗМЕР ПРОЕКТА%s\n' "$bold" "$cyan" "$reset"
if ! project_size=$(du -sh -- "$project"); then
    printf '  Не удалось определить размер проекта.\n' >&2
    exit 1
fi
printf '  На диске: %s%s%s\n' "$bold" "${project_size%%$'\t'*}" "$reset"
printf '  %sКрупнейшие папки%s\n' "$bold" "$reset"
shopt -s nullglob dotglob
folders=("$project"/*/)
shopt -u nullglob dotglob
if (( ${#folders[@]} )); then
    du -s -B1 -0 -- "${folders[@]}" | sort -z -nr | head -z -n 5 | while IFS=$'\t' read -r -d '' size path; do
        printf '    %8s  %s\n' "$(numfmt --to=iec-i --suffix=B "$size")" "${path#"$project"/}"
    done
else
    printf '    Нет папок\n'
fi
printf '\n  %sКрупнейшие файлы%s\n' "$bold" "$reset"
find "$project" -type f -printf '%s\t%p\0' | sort -z -nr | head -z -n 5 | while IFS=$'\t' read -r -d '' size path; do
    printf '    %8s  %s\n' "$(numfmt --to=iec-i --suffix=B "$size")" "${path#"$project"/}"
done

printf '\n  %s%s●  КАРТА ПРОЕКТА%s\n' "$bold" "$cyan" "$reset"
printf '  %sПапки верхнего уровня%s\n' "$bold" "$reset"
if (( ${#folders[@]} )); then
    for path in "${folders[@]}"; do
        printf '    ▸ %s\n' "${path#"$project"/}"
    done
else
    printf '    Нет папок\n'
fi
printf '\n  %sОсновные файлы в корне%s\n' "$bold" "$reset"
found=0
shopt -s nullglob dotglob nocaseglob
for file in "$project"/README* "$project"/LICENSE* "$project"/Dockerfile* "$project"/Makefile "$project"/package.json "$project"/pyproject.toml "$project"/requirements.txt "$project"/Cargo.toml "$project"/go.mod "$project"/pom.xml "$project"/build.gradle "$project"/CMakeLists.txt "$project"/docker-compose.y*ml; do
    [[ -f $file ]] || continue
    printf '    • %s\n' "${file##*/}"
    found=1
done
shopt -u nullglob dotglob nocaseglob
(( found )) || printf '    Не найдены\n'
printf '\n'
