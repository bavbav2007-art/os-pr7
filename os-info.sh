#!/usr/bin/env bash
# Практическая работа №7
set -o pipefail

help_text() {
    cat <<'EOF'
Использование: ./os-info.sh [параметры]
  -u, --users          пользователи и домашние каталоги
  -p, --processes      процессы по возрастанию PID
  -h, --help           показать справку и завершить работу
  -l, --log PATH       записать результат в файл
  -e, --errors PATH    записать ошибки в файл
EOF
}

error() {
    printf 'Ошибка: %s\n' "$1" >&2
}

users() {
    getent passwd | cut -d: -f1,6 | LC_ALL=C sort -t: -k1,1 | tr ':' '\t'
}

processes() {
    ps -e -o pid=,comm= --sort=pid
}

check_path() {
    local path=$1 dir
    if [[ -z $path || $path == */ || -d $path ]]; then
        error "нужен путь к файлу: $path"
        return 1
    fi
    if [[ $path -ef $0 ]]; then
        error "нельзя перезаписать сам скрипт"
        return 1
    fi
    dir=$(dirname -- "$path") || return 1
    if [[ ! -d $dir ]]; then
        error "каталог не найден: $dir"
        return 1
    fi
    if [[ -e $path || -L $path ]]; then
        if [[ ! -f $path || ! -w $path ]]; then
            error "нет доступа для записи: $path"
            return 1
        fi
    elif [[ ! -w $dir || ! -x $dir ]]; then
        error "нет доступа для записи в каталог: $dir"
        return 1
    fi
}

redirect_errors() {
    check_path "$1" || return 1
    { exec 2>"$1"; } || { error "не удалось открыть $1"; return 1; }
}

redirect_log() {
    check_path "$1" || return 1
    { exec >"$1"; } 2>/dev/null || { error "не удалось открыть $1"; return 1; }
}

unset log err
show_users=0
show_processes=0
show_help=0
bad=0
parsed=$(getopt -q -o uphl:e: -l users,processes,help,log:,errors: -- "$@") || bad=1
# GNU getopt заключает аргументы в кавычки, в том числе пути с пробелами.
eval set -- "$parsed"
while (( $# )); do
    case "$1" in
        -u|--users)     show_users=1 ;;
        -p|--processes) show_processes=1 ;;
        -h|--help)      show_help=1 ;;
        -l|--log)       log=$2; shift ;;
        -e|--errors)    err=$2; shift ;;
        --) shift; break ;;
        *) bad=1; break ;;
    esac
    shift
done

if [[ -v err && -v log && -n $err ]] && [[ $err -ef $log || $(realpath -m -- "$err" 2>/dev/null) == "$(realpath -m -- "$log" 2>/dev/null)" ]]; then
    error "для результата и ошибок нужны разные файлы"
    exit 1
fi
if [[ -v err ]]; then
    redirect_errors "$err" || exit 1
fi
if (( bad || $# )); then
    error "проверьте параметры и пути к файлам (см. --help)"
    exit 2
fi
if (( !show_help && !show_users && !show_processes )); then
    error "укажите -u, -p или -h"
    exit 2
fi
if [[ -v log ]]; then
    redirect_log "$log" || exit 1
fi
if (( show_help )); then
    help_text || exit 1
    exit 0
fi
if (( show_users )); then
    users 2>/dev/null || { error "не удалось вывести пользователей"; exit 1; }
fi
if (( show_processes )); then
    processes 2>/dev/null || { error "не удалось вывести процессы"; exit 1; }
fi
