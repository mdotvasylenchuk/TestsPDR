# Render Free + Neon Free

Підготовлено для існуючого Rails 8.1 / PostgreSQL застосунку. Node.js, Neon Auth,
Functions та окремий Neon SDK не потрібні: Active Record використовує gem `pg`.

## Ресурси

- Neon: проєкт `PDR`, ID `summer-smoke-66543795`, гілка `production`,
  ID `br-weathered-truth-bh0pjeq7`, Frankfurt, Free.
- Render: один Docker Web Service `moi-pdr`, Frankfurt, **Free**.
- Додаткові БД Render, платні диски, воркери й cron не створюються.

## Підключення

1. У Neon → Connect → Postgres вимкнути **Connection pooling** для цієї URL.
   Для двох користувачів достатньо прямих з’єднань із пулом Rails на 3 потоки.
   Пряме підключення також підтримує session advisory locks міграцій Rails.
2. У Render задати `DATABASE_URL` цією прямою URL з `sslmode=require`.
   URL має вказувати на `neondb`; пароль не додавати до репозиторію.
3. `SECRET_KEY_BASE` згенерує Render через `render.yaml`. Зберігати його
   незмінним між деплоями, щоб підписані сесії лишалися чинними.
4. `WEB_CONCURRENCY=0`, `RAILS_MAX_THREADS=3`: один процес для 512 МБ RAM.

Локальний `.env` і локальна база не замінюються. `.env.production.example`
містить лише шаблон. Секрети вводяться в Environment у Render.

## Деплой

Код має бути в приватному GitHub-репозиторії, підключеному до Render.
`render.yaml` задає автоматичний деплой після push. Не надавати Render доступ
до всіх робочих репозиторіїв: достатньо цього особистого репозиторію.

Для першої публікації з локального термінала (папка зараз не є Git-репозиторієм):

```bash
cd /Users/mykhailo/Desktop/projects/TestsPDR
gh auth login --hostname github.com --git-protocol https --web
gh auth setup-git
git init -b main
git add .
git commit -m "Prepare PDR app for Render and Neon"
gh repo create mdotvasylenchuk/TestsPDR --private --source=. --remote=origin --push
```

`.env`, ключі, логи, локальні файли БД й початкові PDF виключені через
`.gitignore`. Код і нормалізований банк питань включені.

Docker збирає assets. При старті `bin/render-start` виконує `db:migrate`,
імпортує відсутню ревізію банку питань і запускає Rails на `0.0.0.0:$PORT`.
Перед стартом вебсервера також виконується
`APPLY=1 bin/rails pdr:correct_official_answers`: офіційні корекції застосовуються
і до вже імпортованої бази. Задача транзакційна та повторювана, перевіряє редакцію,
контрольну суму й незмінність питань; при невідповідності деплой зупиниться.
Очікуваний перший результат цього оновлення: `Змін: 126 / 126`, наступні старти:
`Змін: 0 / 126`. Правильний варіант `62-6` стає `4`; для `17-3` та `53-39`
залишаються позначки перевірки. Історичні результати не перераховуються.
Наявні профілі й історія не скидаються. Ілюстрації включені в image з
`data/pdr_anki_deck`; оригінальні PDF для запуску не потрібні.

Це створює нову production-базу. Попередні локальні профілі й відповіді
автоматично не копіюються; їх перенесення потребуватиме окремого експорту.
Не запускати тести або `db:reset` із production `DATABASE_URL`.

## Поточна перевірка

`RAILS_ENV=production SECRET_KEY_BASE_DUMMY=1 bin/rails assets:precompile`
успішно завершено локально 28.11.2026. Production boot: true; PostgreSQL adapter:
postgresql; TLS: require. Ruby unit: 34 runs, 248 assertions, 0 failures, 0 errors.
JavaScript: 7 pass, 0 fail. `pdr:verify`: 2332 питання, 7512 варіантів, 1168 зображень.

Це перевірки без мережевого підключення до production-БД. Повний запуск і перевірка
Neon потребують опублікованого коду й підключеного Render-сервісу. Жодного платного
ресурсу під час підготовки не створено. Render уже бачить GitHub користувача,
але `TestsPDR` серед доступних репозиторіїв ще немає. Локальна авторизація `gh`
недійсна; потрібні вхід і перший push із термінала користувача.
