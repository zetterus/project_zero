# Project SECTOR ZERO — Правила работы

## Git-процесс
- Коммитить изменения сразу после завершения задачи (Conventional Commits).
- Не пушить сразу после коммита: выполнять `git push` в начале следующего запроса пользователя, если этот запрос не содержит исправлений к предыдущим изменениям.
- Не пушить в удалённый репозиторий при наличии незавершённых исправлений; сначала внести и закоммитить фиксы.

## Версионирование и документация
- Поддерживать `CHANGELOG.md` в формате Keep a Changelog + SemVer (`[Unreleased]`, далее нумерованные версии).
- Синхронизировать `config/version` в `game/project.godot` при выпуске новой версии.
- Держать `docs/` (`02_GDD.md`, `03_TECHNICAL_DESIGN.md`, `04_ART_AND_AUDIO_DIRECTION.md`, `05_PRODUCTION_ROADMAP.md`, `MANUAL.md`) в актуальном состоянии как единый источник правды.

## Горячие клавиши и Web-совместимость
- Весь игровой ввод пропускать только через `InputConfig` (`game/src/core/input_config.gd`) и `InputConfig.normalize_event_key(event)`.
- Использовать `event.physical_keycode` (не `event.keycode`) для буквенных клавиш — иначе ломается кириллическая раскладка в Web.
- Различать Numpad и верхний ряд цифр через `event.physical_keycode` (`KEY_KP_0..KEY_KP_9`) и битмаску `KEY_MASK_KPAD` (в Godot 4 нет `KEY_LOCATION_NUMPAD`).
- Применять `Theme` напрямую к корневым `Control` каждого `CanvasLayer` (а не только к `get_tree().root.theme`), чтобы стили кнопок и панелей работали на всех экранах.
- Ставить `focus_mode = Control.FOCUS_NONE` на кнопках HUD/`SkillBar`/`DebugPanel`, чтобы UI не перехватывал `Space`, `Enter`, `Tab` и стрелки.
- Захват клавиши в режиме ребинда обрабатывать в `_input(event)`.

## Сборка и публикация
- Web-экспорт и деплой на GitHub Pages выполняются через `python tools/publish_web.py` (по умолчанию `default_target: "github"`).
