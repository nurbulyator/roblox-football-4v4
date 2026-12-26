# Футбол 4×4 для Roblox Studio

## Как поставить (без Rojo, копипастом)
Создай пустой Baseplate (можно удалить Baseplate и SpawnLocation) и добавь 4 скрипта:

| Файл | Тип в Studio | Куда |
|---|---|---|
| `src/ReplicatedStorage/Config.lua` | **ModuleScript**, имя `Config` | ReplicatedStorage |
| `src/ServerScriptService/StatsService.lua` | **ModuleScript**, имя `StatsService` | ServerScriptService |
| `src/ServerScriptService/GameServer.server.lua` | **Script**, имя `GameServer` | ServerScriptService |
| `src/StarterPlayerScripts/FootballClient.client.lua` | **LocalScript**, имя `FootballClient` | StarterPlayer → StarterPlayerScripts |

Или с Rojo: `rojo serve` в этой папке (есть `default.project.json`).

Для сохранения статистики: Game Settings → Security → **Enable Studio Access to API Services**.
Для теста матча: Test → Clients and Servers → 2 игрока (нужны люди в обеих командах).

## Управление
- **ЛКМ (держать)** — удар, чем дольше держишь, тем сильнее
- **E** — подкат (нападающий) / прыжок (вратарь) в сторону движения
- **M** — меню, **T** — статистика

## Правила
- Команда = 1 вратарь + 3 нападающих (4 игрока), в матче 2 клуба.
- Голы, ассисты (предыдущий пас своей команды ≤ 8 сек), сейвы (вратарь касается мяча после удара в створ), подкаты (засчитываются, только если у соперника мяч).
- Матч 5 минут или до 10 голов, потом 10 сек пауза и новый матч.
- Карьерная статистика (голы, ассисты, сейвы, подкаты, победы, матчи) хранится в DataStore.

Клубы, цвета, длительность матча и скорости меняются в `Config.lua`.
