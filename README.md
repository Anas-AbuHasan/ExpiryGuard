# ExpiryGuard

ExpiryGuard is an Arabic RTL Flutter application for monitoring product expiry dates.

## Supabase setup

1. Open Supabase SQL Editor.
2. Run `supabase/migration.sql`.
3. Confirm the `product-images` Storage bucket exists.
4. Run:

```powershell
flutter pub get
flutter run -d chrome --web-port 8081
```

The project URL and publishable key are configured as default values in `lib/main.dart`.
