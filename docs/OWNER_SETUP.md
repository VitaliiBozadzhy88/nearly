# Что нужно от владельца

Секреты не отправляйте в чат.

## 1. Сборка приложения (сейчас)
1. Установите Xcode 27 из Mac App Store и запустите его один раз.
2. В терминале Mac:
   ```sh
   cd ~/projects/NEARLY
   npx supabase@3.8.0 start
   cp ios/Config/Local.example.xcconfig ios/Config/Local.xcconfig
   ```
   Docker должен быть запущен. Вставьте publishable key из вывода первой команды в `Local.xcconfig`.
3. `scripts/test_app.sh`

## 2. Apple Developer (до TestFlight)
1. Вступить в Apple Developer Program.
2. Выбрать bundle ID. `com.nearly.app` — заглушка; проверьте, что имя и товарный знак NEARLY свободны.
3. Создать App ID с Sign in with Apple и вписать `APP_BUNDLE_ID` и `DEVELOPMENT_TEAM` в `Local.xcconfig`.

## 3. Supabase staging
1. Создать проект (регион ЕС).
2. `npx supabase@3.8.0 link` и `npx supabase@3.8.0 db push`. **Без** `--include-seed`: seed только для локальной базы.
3. Auth → Email templates: в Magic link и Confirm sign up вставить `supabase/templates/code.html`.
4. Auth → Email: длина кода 6, срок 600 секунд; подключить свой SMTP.
5. Auth → Apple: включить, добавить bundle ID в Client IDs.
6. API → Exposed schemas: только `public`.

## 4. Юридическое
1. Terms, Privacy Policy, Community Guidelines на реальных https-адресах.
2. Опубликовать строки в `legal_documents` с `is_current = true`. До этого регистрация закрыта намеренно.
3. Решение по ADR 0005 (ориентация — особая категория данных GDPR) и DPIA.
4. Email поддержки → `SUPPORT_EMAIL`.
