# Pablo

Gerçek hayattaki alışkanlıkları (adım, uyku, odak, ekran süresi…) takip eden ve bunları bir sanal karakterin gelişimine dönüştüren oyunlaştırılmış uygulama.

| Klasör | İçerik |
|---|---|
| `pablo_app/` | Flutter mobil uygulama (Android öncelikli) |
| `pablo_backend/` | NestJS + Prisma (PostgreSQL) API |

## Backend

```bash
cd pablo_backend
npm install
# .env içine DATABASE_URL ve JWT_SECRET yaz
npx prisma db push
npm run start:dev
```

## Uygulama

```bash
cd pablo_app
flutter pub get
flutter run
```
