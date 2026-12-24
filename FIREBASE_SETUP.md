# Panduan Setup Backend SQLite + Firebase (LIMA CoffeeShop)

Aplikasi **LIMA CoffeeShop** sekarang menggunakan arsitektur backend **Offline-First Hybrid**:

- **Database Lokal (Utama):** SQLite (`sqflite`) di perangkat — cepat, atomik, dan tetap berjalan penuh 100% walaupun perangkat offline atau Firebase belum dihubungkan.
- **Database Cloud:** Cloud Firestore (`cloud_firestore`) + Firebase Authentication (`firebase_auth`) pada **Spark Plan (Gratis / Client-Only)** dengan sinkronisasi otomatis dua arah (`sync_queue` -> push ke Firestore -> pull pembaruan dari Firestore).
- **Media (Foto Produk & Struk Pengeluaran):** Disimpan lokal di direktori dokumen aplikasi (`LocalFileStorage`) agar tidak memerlukan layanan berbayar Firebase Storage.

---

## 1. Akun Bawaan Lokal (Langsung Bisa Dipakai)

Saat aplikasi pertama kali dijalankan secara lokal (sebelum tersambung ke Firebase), database SQLite otomatis men-seed akun awal berikut:

| Role | Email | Kata Sandi |
| --- | --- | --- |
| Owner | `owner@kedai.id` | `secret123` |
| Worker | `worker@kedai.id` | `secret123` |

---

## 2. Menghubungkan ke Firebase Project

### Langkah A — Buat Project di Firebase Console
1. Buka [Firebase Console](https://console.firebase.google.com/) dan buat project baru (misal: `lima-coffeeshop`).
2. Aktifkan **Authentication** -> Sign-in method -> **Email/Password** -> **Enable**.
3. Aktifkan **Cloud Firestore** -> Create database -> pilih lokasi terdekat (misal `asia-southeast2` / Jakarta).

### Langkah B — Hubungkan Aplikasi Flutter
Jalankan perintah berikut di root project (`coffeeshop_mobile`):

```bash
# Login Firebase CLI
npx -y firebase-tools@latest login

# Pilih project Firebase Anda
npx -y firebase-tools@latest use --add

# Install & jalankan FlutterFire CLI (menghasilkan lib/firebase_options.dart,
# android/app/google-services.json, dan ios/Runner/GoogleService-Info.plist)
dart pub global activate flutterfire_cli
flutterfire configure
```

> **Alternatif cepat tanpa `flutterfire configure`:**
> - Android: Unduh `google-services.json` dari Firebase Console -> letakkan di `android/app/google-services.json` dan tambahkan plugin `com.google.gms.google-services` di `android/app/build.gradle.kts`.
> - Atau jalankan dengan `--dart-define`:
>   ```bash
>   flutter run \
>     --dart-define=FIREBASE_API_KEY=... \
>     --dart-define=FIREBASE_APP_ID=... \
>     --dart-define=FIREBASE_MESSAGING_SENDER_ID=... \
>     --dart-define=FIREBASE_PROJECT_ID=...
>   ```

### Langkah C — Deploy Security Rules & Indexes
File `firebase.json`, `firestore.rules`, dan `firestore.indexes.json` sudah disiapkan di root repo:

```bash
npx -y firebase-tools@latest deploy --only firestore:rules,firestore:indexes
```

### Langkah D — Buat Akun Owner Pertama di Firebase
Karena `firestore.rules` melarang pembuatan akun dengan role `owner` dari aplikasi klien (demi keamanan), buat akun Owner pertama langsung di Firebase Console:

1. Di **Authentication -> Users**, klik **Add user** (misal `owner@kedai.id` + kata sandi kuat) lalu salin **User UID**-nya.
2. Di **Cloud Firestore -> Data**, buat koleksi `users` dengan Document ID = **`<User UID>`** tersebut dan field:
   ```json
   {
     "remote_id": "<User UID>",
     "firebase_uid": "<User UID>",
     "name": "Raka Owner",
     "email": "owner@kedai.id",
     "phone": "081100001111",
     "role": "owner",
     "is_active": true,
     "created_at": "2026-01-01T00:00:00.000Z",
     "updated_at": "2026-01-01T00:00:00.000Z"
   }
   ```
3. Setelah itu, login sebagai Owner di aplikasi. Akun Worker baru yang dibuat Owner dari menu **Manajemen Worker** otomatis didaftarkan ke Firebase Auth (memakai secondary `FirebaseApp` agar Owner tidak logout) dan tersinkron ke Firestore!

---

## 3. Struktur Koleksi Firestore & Tabel SQLite

| Modul | Tabel SQLite | Koleksi Cloud Firestore |
| --- | --- | --- |
| Pengguna & Worker | `users` | `users/{uid}` |
| Kategori Produk | `categories` | `categories/{remoteId}` |
| Produk | `products` | `products/{remoteId}` |
| Bahan Baku | `ingredients` | `ingredients/{remoteId}` |
| Resep Produk (BOM/HPP) | `product_recipes` | `product_recipes/{productRemoteId}` |
| Riwayat Mutasi Stok | `stock_movements` | `stock_movements/{remoteId}` |
| Transaksi POS & Item | `transactions`, `transaction_items` | `transactions/{remoteId}` |
| Kategori Pengeluaran | `expense_categories` | `expense_categories/{remoteId}` |
| Pengeluaran | `expenses` | `expenses/{remoteId}` |
| Pengaturan Kedai | `shop_settings` | `shop_settings/default` |
| Activity Log (Audit) | `activity_logs` | `activity_logs/{remoteId}` |
| Notifikasi | `notifications` | `notifications/{remoteId}` |
| Antrean Sinkronisasi | `sync_queue`, `sync_metadata` | *(khusus lokal perangkat)* |
