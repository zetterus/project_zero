# Tools

Вспомогательные скрипты вне движка Godot:
- `serve_web.py` — локальный HTTP-сервер для тестирования Web-сборок (`game/export/web/`).
- `publish_web.py` — автоматический headless-экспорт Web-версии через Godot и публикация на **GitHub Pages**, **itch.io** или обе площадки сразу.
- `publish_config.json` — настройки публикации (по умолчанию `default_target: "github"`).

## Локальный тест Web-сборки
```bash
python tools/serve_web.py
```

## Публикация новой версии
По умолчанию (берёт `default_target` из `publish_config.json`, сейчас `"github"`):
```bash
python tools/publish_web.py
```

Явный выбор площадки:
```bash
python tools/publish_web.py --target github
python tools/publish_web.py --target itch
python tools/publish_web.py --target both
```

Дополнительные флаги:
- `--skip-export` — не пересобирать в Godot, опубликовать текущую папку `game/export/web/`.
- `--dry-run` — показать команды без выполнения.
