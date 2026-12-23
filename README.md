# Крилл — Party-first multiplayer

Русскоязычная игра на редкие ответы. Стек: Next.js 15, React 19, TypeScript, Supabase Auth, PostgreSQL и Realtime.

## Локальный запуск
1. Node.js 20.9+
2. `npm install`
3. `cp .env.example .env.local`
4. `npm run dev`

Supabase подключён к проекту Krill Party RU. В .env.example находятся URL проекта и публичный publishable key. Секрет service-role в клиент не добавлять.

## Текущая функциональность
- Регистрация и вход по email/password.
- Автоматическое создание профиля после регистрации.
- Публичный список комнат с серверным количеством игроков.
- Создание комнаты, код приглашения, вход по коду.
- Lobby с участниками, готовностью и запуском матча.
- Матч с темой раунда (32 встроенные темы), серверным порядком ходов, уникальностью ответов, жизнями и определением победителя.
- Независимая от браузера обработка тайм-аутов через Supabase Cron: worker запускается каждые 2 секунды и обрабатывает просроченные ходы на сервере.
- Восстановление членства при повторном входе в комнату или матч через защищённую RPC.
- Realtime обновления комнат и состояния игры.
- RLS на всех таблицах публичной схемы.
- Все игровые изменения идут через атомарные RPC, прямые INSERT/UPDATE клиенту закрыты.

## База данных
Проект Supabase: `fyrrjkwkyzpgjeongzjx`.
Таблицы: profiles, rooms, room_players, matches, match_players, answers, game_events, game_topics.
Основные RPC: create_room, join_room, set_ready, start_match, submit_answer, resolve_timeout, leave_room, reconnect_room, list_public_rooms.
Внутренний cron worker: `private.process_due_turns()`.
Миграции:
- `supabase/migrations/0001_krill_party_core.sql`
- `supabase/migrations/0002_server_timeout_scheduler_and_reconnect.sql`

## Проверки
- `npm test` — unit tests доменного движка.
- `npm run build` — production build.
- CI blocks high and critical npm advisories; Next.js, Vitest and Zod are pinned to patched releases.
- SQL integration scenarios were exercised transactionally with rollback.
- Supabase Cron job `krill-party-timeouts` was verified active; recent executions returned `succeeded`.
- All eight public tables have RLS enabled.

## Оставшиеся продуктовые задачи
- Rarity scoring и дополнительная жизнь требуют точного игрового алгоритма и источника данных о распространённости ответов. Не оцениваем редкость на клиенте и не выдаём бонус без серверной валидации.
- Нужен полноценный end-to-end тест с двумя реальными аккаунтами и разными устройствами/браузерами.
- Перед публичным запуском необходимо закрыть high/critical advisories из npm audit и закрепить lockfile.
