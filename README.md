# 🧩 Linux Process Monitoring: `test` Watchdog

**Автоматический мониторинг процесса `test` в Linux**  
Скрипт и `systemd`-юниты для проверки работы процесса, уведомления через HTTPS и логирования перезапусков.

---

## 📋 Возможности

✅ Проверка процесса `test` каждую минуту  
✅ Автоматический запуск при старте системы  
✅ HTTPS-запрос к `https://test.com/monitoring/test/api`, если процесс активен  
✅ Логирование в `/var/log/monitoring.log`:
  - при **перезапуске** процесса  
  - при **недоступности** сервера мониторинга  
✅ Использует `systemd timer` вместо cron (надёжнее и удобнее)

---
## 🗂️ Структура проекта
```
monitoring/
├── monitor_test.sh # Основной Bash-скрипт
├── systemd/
│ ├── monitoring.service # Юнит запуска скрипта
│ └── monitoring.timer # Таймер с периодом 1 минута
└── README.md # Этот файл :)
```
## ⚙️ Установка

### 1. Скопируйте скрипт
```bash
sudo mkdir -p /usr/local/bin
sudo cp monitor_test.sh /usr/local/bin/
sudo chmod +x /usr/local/bin/monitor_test.sh
sudo mkdir -p /etc/systemd/system
sudo cp systemd/monitoring.service /etc/systemd/system/
sudo cp systemd/monitoring.timer /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now monitoring.timer
systemctl status monitoring.timer
systemctl list-timers --all | grep monitoring

