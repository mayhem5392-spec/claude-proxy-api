#!/bin/bash
set -e

# Цвета для вывода
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${GREEN}=== Установка Claude Proxy API ===${NC}\n"

# Проверка root
if [ "$EUID" -ne 0 ]; then
    echo -e "${RED}Запустите скрипт с правами root (sudo)${NC}"
    exit 1
fi

# Запрос параметров
read -p "Введите Claude Session Key (из https://claude.ai/): " SESSION_KEY
read -sp "Введите API Secret для прокси (или оставьте пустым для генерации): " API_SECRET
echo

if [ -z "$SESSION_KEY" ]; then
    echo -e "${RED}Session Key обязателен!${NC}"
    exit 1
fi

# Генерация API Secret если не указан
if [ -z "$API_SECRET" ]; then
    API_SECRET=$(openssl rand -base64 32)
    echo -e "${YELLOW}Сгенерирован API Secret: $API_SECRET${NC}"
fi

INSTALL_DIR="/opt/claude-proxy"

echo -e "\n${GREEN}1. Установка зависимостей...${NC}"
apt update
apt install -y python3 python3-venv python3-pip curl

echo -e "${GREEN}2. Установка Claude Code CLI...${NC}"
if ! command -v claude-code &> /dev/null; then
    curl -fsSL https://raw.githubusercontent.com/anthropics/claude-code/main/install.sh | sh
    export PATH="$HOME/.local/bin:$PATH"
else
    echo "Claude Code CLI уже установлен"
fi

echo -e "${GREEN}3. Аутентификация Claude Code...${NC}"
export ANTHROPIC_SESSION_KEY="$SESSION_KEY"
echo "export ANTHROPIC_SESSION_KEY=\"$SESSION_KEY\"" >> ~/.bashrc

# Проверка аутентификации
if ! claude-code --version &> /dev/null; then
    echo -e "${RED}Ошибка аутентификации Claude Code${NC}"
    exit 1
fi

echo -e "${GREEN}4. Создание директории проекта...${NC}"
mkdir -p $INSTALL_DIR
cp app.py $INSTALL_DIR/
cp requirements.txt $INSTALL_DIR/

echo -e "${GREEN}5. Создание виртуального окружения...${NC}"
cd $INSTALL_DIR
python3 -m venv venv
source venv/bin/activate
pip install --upgrade pip
pip install -r requirements.txt

echo -e "${GREEN}6. Создание .env файла...${NC}"
cat > $INSTALL_DIR/.env <<EOF
ANTHROPIC_SESSION_KEY=$SESSION_KEY
API_SECRET=$API_SECRET
FLASK_ENV=production
EOF

chmod 600 $INSTALL_DIR/.env

echo -e "${GREEN}7. Настройка systemd сервиса...${NC}"
cp config/claude-proxy.service /etc/systemd/system/
systemctl daemon-reload
systemctl enable claude-proxy
systemctl start claude-proxy

echo -e "${GREEN}8. Проверка работы...${NC}"
sleep 3
systemctl status claude-proxy --no-pager || true

echo -e "\n${GREEN}=== Установка завершена! ===${NC}"
echo -e "${GREEN}API доступен на: http://localhost:80${NC}"
echo -e "${GREEN}API Secret: $API_SECRET${NC}"
echo -e "\n${YELLOW}Примеры использования:${NC}"
echo -e "# Health check"
echo -e "curl http://localhost:80/health"
echo ""
echo -e "# Simple request"
echo -e "curl -X POST http://localhost:80/api/simple \\"
echo -e "  -H 'Authorization: Bearer $API_SECRET' \\"
echo -e "  -H 'Content-Type: application/json' \\"
echo -e "  -d '{\"message\": \"Hello Claude!\"}'"
echo ""
echo -e "# OpenAI-compatible request"
echo -e "curl -X POST http://localhost:80/v1/chat/completions \\"
echo -e "  -H 'Authorization: Bearer $API_SECRET' \\"
echo -e "  -H 'Content-Type: application/json' \\"
echo -e "  -d '{\"model\": \"claude-sonnet-4\", \"messages\": [{\"role\": \"user\", \"content\": \"Hello!\"}]}'"
echo ""
echo -e "\n${YELLOW}Управление сервисом:${NC}"
echo "sudo systemctl restart claude-proxy  # Перезапуск"
echo "sudo journalctl -u claude-proxy -f   # Логи"
echo "sudo systemctl status claude-proxy   # Статус"
