# LIMA Coffee — Mobile App (`coffeeshop_mobile`)

Aplikasi operasional kedai kopi **LIMA Coffee** berbasis **Flutter**, **Riverpod**, dan **GoRouter** dengan gaya desain **Apple iOS 18 Minimalis & Clean**. Backend direncanakan menggunakan **Python (FastAPI)**.

---

## 1. Struktur Folder & Pembagian Modul Tim (4 Anggota)

Setiap anggota hanya membuat/mengubah file di area miliknya untuk mencegah *merge conflict*:

```text
assets/
├── animations/
├── icons/
└── images/

lib/
├── main.dart
├── core/
│   ├── constants/        # AppColors, AppSpacing, AppRadius (Design System)
│   ├── theme/            # AppTypography (Inter + tabularFigures), AppTheme
│   ├── utils/            # formatRupiah, formatStock, formatDateTimeId
│   ├── widgets/          # Komponen reusable + barrel core_widgets.dart
│   ├── router/           # GoRouter & ShellRoute (dikelola Anggota 1)
│   └── network/          # HTTP client FastAPI (dikelola Anggota 1)
└── features/
    ├── auth/             # Anggota 1
    ├── dashboard/        # Anggota 1
    ├── stock/            # Anggota 2 — Stok & Bahan Baku
    ├── products/         # Anggota 2 — Produk, Kategori & Resep HPP
    ├── notifications/    # Anggota 2 — Notifikasi Peringatan Stok
    ├── pos/              # Anggota 3 — Kasir / POS
    ├── transactions/     # Anggota 3 — Riwayat Transaksi
    ├── finance/          # Anggota 3 — Keuangan & Laporan
    ├── more/             # Anggota 4 — Menu Lainnya
    ├── workers/          # Anggota 4 — Manajemen Worker
    ├── store_settings/   # Anggota 4 — Pengaturan Kedai
    ├── activity_log/     # Anggota 4 — Activity Log / Audit
    └── profile/          # Anggota 4 — Profil Akun
```

Setiap folder fitur mengikuti pola berlapis:
`{models, repositories, providers, screens, widgets}`.

---

## 2. Aturan Branch Git

- **`main`**: Branch rilis stabil (hanya menerima merge dari `develop`).
- **`develop`**: Branch integrasi tim. Fondasi Design System (`lib/core/`) di-push ke sini terlebih dahulu agar seluruh tim langsung mendapat komponen yang sama.
- **`feat/<nama-fitur>`**: Branch kerja masing-masing anggota, dibuat dari `develop` terbaru.
  - Contoh Anggota 2: `feat/products-stock-notif`

Alur kerja harian:
```bash
git checkout develop
git pull origin develop
git checkout feat/<nama-fitur>
git merge develop
```
Selalu jalankan `flutter analyze` hingga **0 error & 0 warning** sebelum membuka Pull Request ke `develop`.

---

## 3. Cara Memakai Design System (`core_widgets.dart`)

Gunakan satu import tunggal berikut di seluruh layar fitur—**jangan membuat ulang warna, tipografi, atau tombol duplikat**:

```dart
import 'package:coffeeshop_mobile/core/widgets/core_widgets.dart';
```

### Pasang Tema Global (Anggota 1 di `main.dart`)
```dart
MaterialApp.router(
  title: 'LIMA Coffee',
  theme: AppTheme.light,
  routerConfig: appRouter,
);
```

### Contoh Penggunaan Komponen & Formatter
```dart
AppCard(
  onTap: () {},
  child: Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Aren Latte', style: AppTypography.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(formatRupiah(28000), style: AppTypography.numericMedium),
          Text(formatStock(150, 'ml'), style: AppTypography.numericSmall),
        ],
      ),
      const AppStatusBadge.success(label: 'Tersedia'),
    ],
  ),
);
```

Komponen yang tersedia di `core_widgets.dart`:
- `AppColors`, `AppSpacing`, `AppRadius`, `AppTypography`, `AppTheme`
- `formatRupiah()`, `formatStock()`, `formatDateTimeId()` *(aman tanpa inisialisasi locale eksternal)*
- `AppCard`, `AppPrimaryButton` (`.secondary`, `.destructive`), `AppInputField` (`.search`), `AppSegmentedControl`, `AppStatusBadge` (`.success`, `.warning`, `.danger`, `.neutral`), `AppEmptyState`

---

## 4. Standar Data & Integrasi Backend (FastAPI / Pydantic)

- **Repository Pattern**: Seluruh fitur wajib mendefinisikan `abstract class *Repository` + implementasi lokal `Local*Repository` (*in-memory seed data*) terlebih dahulu agar UI & logika bisnis dapat diuji mandiri sebelum backend siap.
- **Konvensi JSON `snake_case`**: Seluruh method `toMap()` dan `fromMap()` wajib menggunakan key `snake_case` (contoh: `current_stock`, `min_stock`, `cost_per_unit`, `category_id`, `is_active`, `created_at`, `updated_at`) agar langsung kompatibel dengan schema Pydantic FastAPI.
- **Format Waktu ISO-8601**: Seluruh field tanggal/waktu diserialisasi dengan `DateTime.toIso8601String()` dan di-parse secara *null-safe*.

---

## 5. Verifikasi Lokal

```bash
flutter pub get
flutter analyze
```
