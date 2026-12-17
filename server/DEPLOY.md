# Деплой сервера таблицы рекордов на VPS (Ubuntu)

Сервер — это один файл `main.py` (FastAPI + SQLite). Никакой базы ставить не
нужно: `scores.db` создастся сама рядом со скриптом.

## 1. Скопировать файлы на сервер

Локально (замените user на своего пользователя, а 203.0.113.10 на IP вашего VPS):

```bash
scp -r server/ user@203.0.113.10:~/terminal-rogue/
```

## 2. Установить зависимости

На VPS:

```bash
sudo apt update && sudo apt install -y python3-pip python3-venv
cd ~/terminal-rogue
python3 -m venv venv
./venv/bin/pip install -r requirements.txt
```

## 3. Запустить и проверить

Быстрый запуск (работает, пока жив SSH-сессия):

```bash
./venv/bin/python main.py
# в другом окне:
curl http://127.0.0.1:8000/        # → {"ok": true, ...}
```

Постоянный запуск через systemd (рекомендуется):

```bash
sudo tee /etc/systemd/system/rogue-leaderboard.service > /dev/null <<'EOF'
[Unit]
Description=Terminal Rogue leaderboard
After=network.target

[Service]
User=user
WorkingDirectory=/home/user/terminal-rogue
ExecStart=/home/user/terminal-rogue/venv/bin/python main.py
Restart=always

[Install]
WantedBy=multi-user.target
EOF
# поправьте User и пути под свои, затем:
sudo systemctl daemon-reload
sudo systemctl enable --now rogue-leaderboard
sudo systemctl status rogue-leaderboard
```

## 4. Открыть порт 8000

```bash
sudo ufw allow 8000/tcp
```

Если у VPS есть облачный firewall (панель хостинга) — откройте 8000 и там.

## 5. Какой адрес вводить в игре

Простой вариант — просто IP-адрес с портом, домен не обязателен:

```
http://203.0.113.10:8000
```

Прописать его можно двумя способами:

- В коде: в `scripts/net/leaderboard_client.gd` сменить константу
  `DEFAULT_SERVER_URL := "http://203.0.113.10:8000"` (надёжно для релизных
  сборок).
- Локально на устройстве: файл `user://leaderboard.cfg`:

```
[net]

server_url="http://203.0.113.10:8000"
```

Проверка из игры: откройте menu_statistics — если сервер доступен, будет топ,
если нет — строка OFFLINE.

## 6. Если хотите 80-й порт и домен

IP без домена работает и так. Домен нужен только если хочется
`http://mygame.ru` вместо IP: повесьте CNAME/A-запись на VPS и поставьте
nginx как reverse-proxy с 80 → 8000 (тогда в игре пишется просто
`http://mygame.ru`). HTTPS обязателен только для веб-экспорта игры
(Godot-экспорт в HTML5 требует защищённые запросы), для десктопа/мобилок
достаточно http.

## Важно про безопасность

SQLite-файл `scores.db` бэкапится обычным `cp`. Эндпоинты открытые
(только запись очков/ника), накрутка частично отсечена лимитом прыжка счёта
(MAX_STEP_PER_SUBMIT в main.py).
