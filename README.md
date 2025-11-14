# Claude Proxy API

OpenAI-compatible HTTP API proxy для Claude Code CLI. Позволяет использовать Claude через REST API с авторизацией.

## Возможности

- OpenAI-совместимый endpoint `/v1/chat/completions`
- Простой endpoint `/api/simple` для быстрого тестирования
- Bearer токен аутентификация
- Автоматическая установка через install скрипт
- Systemd сервис для автозапуска
- Логирование через journald

## Требования

- Ubuntu 20.04+ (или Debian-based дистрибутив)
- Root доступ
- Claude Code session key (получить на https://claude.ai/)

## Быстрая установка

```bash
# Клонируем репозиторий
git clone https://github.com/YOUR_USERNAME/claude-proxy-api.git
cd claude-proxy-api

# Запускаем установку
sudo ./install.sh
```

Скрипт попросит ввести:
- **Claude Session Key**: получить на https://claude.ai/ → Account Settings → Session Key
- **API Secret**: пароль для доступа к API (или оставить пустым для автогенерации)

## Использование

### Health Check

```bash
curl http://localhost:80/health
```

### Simple Endpoint

```bash
curl -X POST http://localhost:80/api/simple \
  -H 'Authorization: Bearer YOUR_API_SECRET' \
  -H 'Content-Type: application/json' \
  -d '{
    "message": "Привет, как дела?",
    "model": "claude-sonnet-4"
  }'
```

### OpenAI-compatible Endpoint

```bash
curl -X POST http://localhost:80/v1/chat/completions \
  -H 'Authorization: Bearer YOUR_API_SECRET' \
  -H 'Content-Type: application/json' \
  -d '{
    "model": "claude-sonnet-4",
    "messages": [
      {"role": "system", "content": "You are a helpful assistant."},
      {"role": "user", "content": "Hello!"}
    ],
    "temperature": 1.0,
    "max_tokens": 4096
  }'
```

### Python Example

```python
import requests

API_URL = "http://localhost:80/v1/chat/completions"
API_SECRET = "YOUR_API_SECRET"

headers = {
    "Authorization": f"Bearer {API_SECRET}",
    "Content-Type": "application/json"
}

data = {
    "model": "claude-sonnet-4",
    "messages": [
        {"role": "user", "content": "Привет! Как дела?"}
    ]
}

response = requests.post(API_URL, headers=headers, json=data)
print(response.json())
```

## Управление сервисом

```bash
# Перезапуск
sudo systemctl restart claude-proxy

# Просмотр логов
sudo journalctl -u claude-proxy -f

# Статус
sudo systemctl status claude-proxy

# Остановка
sudo systemctl stop claude-proxy

# Запуск
sudo systemctl start claude-proxy
```

## Конфигурация

### .env файл

Файл `/opt/claude-proxy/.env`:

```env
ANTHROPIC_SESSION_KEY=your_session_key_here
API_SECRET=your_secure_api_key_here
FLASK_ENV=production
```

### Изменение порта

По умолчанию API работает на порту 80. Для изменения отредактируйте `app.py`:

```python
if __name__ == "__main__":
    uvicorn.run(app, host="0.0.0.0", port=8080)  # Измените порт здесь
```

После изменения перезапустите сервис:
```bash
sudo systemctl restart claude-proxy
```

## Структура проекта

```
claude-proxy-api/
├── app.py                  # Основное приложение FastAPI
├── requirements.txt        # Python зависимости
├── .env.example           # Пример конфигурации
├── install.sh             # Скрипт автоматической установки
├── README.md              # Документация
└── config/
    └── claude-proxy.service  # Systemd сервис
```

## Безопасность

- API Secret хранится в `.env` файле с правами 600
- Используйте сильный API Secret (32+ символа)
- Рекомендуется использовать HTTPS через Nginx reverse proxy
- Не делитесь Session Key и API Secret

## Ошибки и решения

### "Authentication failed"
- Проверьте что Session Key корректен
- Убедитесь что Claude Code CLI установлен: `claude-code --version`

### "Port 80 already in use"
- Измените порт в `app.py` или остановите другой сервис на порту 80
- Используйте `sudo lsof -i :80` для проверки

### Сервис не запускается
- Проверьте логи: `sudo journalctl -u claude-proxy -n 50`
- Убедитесь что Python зависимости установлены: `source /opt/claude-proxy/venv/bin/activate && pip list`

## Производительность

- **Startup time**: ~2 секунды
- **Memory usage**: ~50-70MB RAM
- **Response time**: зависит от сложности запроса (обычно 2-10 секунд)

## Обновление

```bash
cd claude-proxy-api
git pull
sudo cp app.py /opt/claude-proxy/
sudo systemctl restart claude-proxy
```

## Удаление

```bash
sudo systemctl stop claude-proxy
sudo systemctl disable claude-proxy
sudo rm /etc/systemd/system/claude-proxy.service
sudo rm -rf /opt/claude-proxy
```

## Лицензия

MIT

## Автор

Created with Claude Code

---

**Примечание**: Этот проект использует Claude Code CLI для взаимодействия с Claude. Убедитесь что у вас есть активная подписка Claude.
