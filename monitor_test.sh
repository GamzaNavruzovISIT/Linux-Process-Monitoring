#!/usr/bin/env bash
#
# monitor_test.sh
# Проверяет процесс "test", стучится по HTTPS и логирует рестарты/ошибки.
#

set -uo pipefail

# Конфигурация
PROCESS_NAME="test"
MONITOR_URL="https://test.com/monitoring/test/api"
STATE_DIR="/var/lib/monitoring"
STATE_FILE="$STATE_DIR/test.pid"
LOG_FILE="/var/log/monitoring.log"
LOCK_FILE="/var/lock/monitor_test.lock"
CURL_TIMEOUT=10

timestamp() {
  date +"%Y-%m-%d %H:%M:%S"
}

log() {
  # Записываем в лог с временной меткой
  echo "$(timestamp) $*" >> "$LOG_FILE"
}

mkdir -p "$STATE_DIR"
touch "$LOG_FILE"
# Если нужен другой владелец/права — настройте через systemd unit или вручную.

# Блокировка, чтобы не запускаться параллельно
exec 200>"$LOCK_FILE"
if ! flock -n 200; then
  # Уже запущено — аккуратно выйти
  exit 0
fi

# Получаем список текущих PID процессов с точным именем
# pgrep -x вернёт пустую строку/не ноль если не найден
mapfile -t CURRENT_PIDS < <(pgrep -x -- "$PROCESS_NAME" || true)

if [ "${#CURRENT_PIDS[@]}" -eq 0 ]; then
  # Процесс не запущен — ничего не делаем, но удаляем состояние (чтобы не считать "старый PID" вечным)
  # Комментарий: если вы предпочтёте сохранять прошлый PID, можно убрать удаление.
  [ -f "$STATE_FILE" ] && rm -f "$STATE_FILE"
  exit 0
fi

# Берём один PID для отслеживания (если несколько — берём первый)
CURRENT_PID="${CURRENT_PIDS[0]}"

# Читаем предыдущий PID (если есть)
PREV_PID=""
if [ -f "$STATE_FILE" ]; then
  PREV_PID="$(<"$STATE_FILE")"
  PREV_PID="${PREV_PID//[[:space:]]/}"  # trim
fi

# Если был предыдущий PID и он отличается от текущего -> считаем, что процесс перезапущен
if [ -n "$PREV_PID" ] && [ "$PREV_PID" != "$CURRENT_PID" ]; then
  log "PROCESS RESTART: '$PROCESS_NAME' restarted (old PID=$PREV_PID -> new PID=$CURRENT_PID)"
fi

# Обновляем сохранённый PID (даже если прежнего не было)
echo "$CURRENT_PID" > "$STATE_FILE"

# Выполняем HTTPS запрос к серверу мониторинга
# curl: --fail вернёт ненулевой код при 4xx/5xx, --max-time ограничит время ожидания
HTTP_CODE=""
CURL_OUTPUT=""
if ! CURL_OUTPUT=$(curl -sS -o /dev/null -w "%{http_code}" --max-time "$CURL_TIMEOUT" --fail "$MONITOR_URL") ; then
  # curl вернул код ошибки (timeout / DNS / сетевые проблемы)
  log "MONITORING UNREACHABLE: curl failed when contacting $MONITOR_URL (pid=$CURRENT_PID)"
else
  HTTP_CODE="$CURL_OUTPUT"
  # Проверяем, что код HTTP — 2xx
  if [[ ! "$HTTP_CODE" =~ ^2[0-9][0-9]$ ]]; then
    log "MONITORING ERROR: $MONITOR_URL returned HTTP $HTTP_CODE (pid=$CURRENT_PID)"
  fi
fi

# release lock automatically on script exit
exit 0
