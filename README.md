# Крилл — Party-first multiplayer

Русскоязычная игра на редкие ответы. Стек: Next.js 15, React 19, TypeScript, Supabase Auth, PostgreSQL и Realtime.

## Локальный запуск
1. Node.js 20.9+
2. `npm install`
3. `cp .env.example .env.local`
4. `npm run dev`

Supabase уже подключён к проекту Krill Party RU. В .env.example находятся URL проекта и публичный publishable key. Секрет service-role в клиент не добавлять.

## Текущая функциональность
- Регистрация и вход по email/password.
- Автоматическое создание профиля после регистрации.
- Публичный список комнат с серверным количеством игроков.
- Создание комнаты, код приглашения, вход по коду.
- Lobby с участниками, готовностью и запуском матча.
- Матч с темой раунда (32 встроенные темы), серверным порядком ходов, уникальностью ответов, жизнями, тайм-аутом и победителем.
- Realtime обновления комнат и состояния игры.
- RLS для профилей, комнат, игроков, матчей, ответов и событий.
- Все игровые изменения идут через атомарные RPC, прямые INSERT/UPDATE клиенту закрыты.

## База данных
Проект Supabase: `fyrrjkwkyzpgjeongzjx`.
Таблицы: profiles, rooms, room_players, matches, match_players, answers, game_events.
RPC: create_room, join_room, set_ready, start_match, submit_answer, resolve_timeout, leave_room, list_public_rooms.
SQL baseline: `supabase/migrations/0001_krill_party_core.sql`.

## Тестирование
`npm test` — unit tests доменного движка.
`npm run build` — production build.
Интеграционные SQL-сценарии создания комнаты, входа второго игрока, готовности, запуска матча, приёма ответа, блокировки дубля и штрафа за тайм-аут прогнаны в транзакции с rollback.

## Ограничения текущего MVP
Рейтинг редкости ответа и выдача дополнительной жизни пока остаются отдельным этапом серверной валидации. Не доверяем оценку редкости браузеру. Тайм-аут сейчас обрабатывается вызовом RPC со стороны участников после истечения серверного deadline; для production нужен независимый серверный scheduler/worker и восстановление после reconnect.
