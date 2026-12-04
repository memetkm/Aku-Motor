# Identifikasi Risiko Keamanan — Aku Motor

Dokumen ini mencatat identifikasi risiko keamanan pada aplikasi **Aku Motor** berdasarkan analisis kode sumber di repositori `memetkm/Aku-Motor`.

---

## Ringkasan Risiko Terpilih

| Aspek | Keterangan |
|---|---|
| **Kategori Risiko** | **Penyimpanan Sensitif** (*Sensitive Data Storage*) |
| **Judul Risiko** | Penyimpanan kata sandi dan data sesi pengguna secara *plaintext* di `SharedPreferences` serta kredensial demo *hardcoded* |
| **Issue Terkait** | [Issue #3 — Registered account passwords are stored in plain text on the phone](https://github.com/memetkm/Aku-Motor/issues/3) |

---

## Rincian Identifikasi

### 1. Fitur
- **Autentikasi, Registrasi Akun, dan Manajemen Sesi/Profil Pengguna**
  - Penyedia state autentikasi (`authRepositoryProvider`, `authStateProvider`, `AuthNotifier`) di [`apps/web/lib/features/auth/application/auth_providers.dart`](../apps/web/lib/features/auth/application/auth_providers.dart#L77-L97) yang menerima `SharedPreferences` dari [`apps/web/lib/main.dart`](../apps/web/lib/main.dart#L14-L45).
  - Implementasi repositori penyimpanan lokal pada `SharedPreferencesAuthRepository` di [`apps/web/lib/features/auth/data/shared_preferences_auth_repository.dart`](../apps/web/lib/features/auth/data/shared_preferences_auth_repository.dart#L9-L177).

### 2. Pemicu
1. **Pendaftaran akun baru (`register`):**  
   Saat pengguna mendaftarkan akun melalui `SharedPreferencesAuthRepository.register` (baris 79–116), kata sandi dimasukkan langsung tanpa *hashing* atau enkripsi melalui `record['password'] = password.trim()` (baris 110) lalu disimpan sebagai JSON *plaintext* ke `SharedPreferences` pada key `aku_motor.auth_users.v1` (`usersDbKey`, baris 14 & 113).
2. **Login dan pembaruan profil (`login`, `loginAsGuest`, `updateProfile`):**  
   Method `_saveSession` (baris 174–176) menulis JSON profil pengguna (`user.toJson()`) secara *plaintext* ke `SharedPreferences` pada key `aku_motor.auth_session.v1` (`sessionKey`, baris 13). Selain itu, `login` (baris 47) menyimpan kredensial demo *hardcoded* (`budi@akumotor.id` / `password123`) dan mencocokkan kata sandi tersimpan secara langsung (`u?['password'] == cleanPassword`, baris 63).
3. **Skenario paparan:** Terjadi ketika penyimpanan lokal aplikasi (`shared_prefs` XML pada Android atau `localStorage` pada Web) dibaca oleh pihak tidak berwenang—misalnya pada perangkat yang di-*root*, melalui pencadangan (*backup*) sistem/ADB, malware dengan eskalasi hak akses, atau perangkat bersama—maupun melalui dekompilasi/inspeksi kode klien untuk kredensial *hardcoded*.

### 3. Data atau Akses yang Terpapar
- **Data yang terpapar:**
  - **Kredensial autentikasi:** Kata sandi akun pengguna terdaftar dalam bentuk teks terang (`password`), serta kredensial akun demo (`budi@akumotor.id` / `password123`).
  - **Data identitas pribadi (PII) & sesi:** `id`, `name`, `email`, `phoneNumber`, `photoUrl`, dan `createdAt` yang diserialisasi oleh `User.toJson()` pada [`apps/web/lib/features/auth/domain/user.dart`](../apps/web/lib/features/auth/domain/user.dart#L40-L48) untuk seluruh daftar akun terdaftar dan sesi aktif.
- **Akses yang terpapar:**
  - **Pengambilalihan akun (*account takeover*):** Pihak yang membaca isi `aku_motor.auth_users.v1` atau `aku_motor.auth_session.v1` dapat login sebagai pengguna terkait atau memanipulasi sesi aktif.
  - **Risiko *credential stuffing*:** Jika pengguna memakai kata sandi yang sama di layanan lain, paparan *plaintext* tersebut membahayakan akun eksternal milik pengguna.

---

## Rekomendasi Mitigasi
1. Pindahkan verifikasi kata sandi dan manajemen pengguna ke backend (`apps/api`) dengan *password hashing* yang aman (misalnya Argon2 atau bcrypt + salt), bukan membandingkan kata sandi di klien.
2. Jangan menyimpan kata sandi pengguna di `SharedPreferences`; simpan hanya token sesi/autentikasi jangka pendek di *platform secure storage* (misalnya `flutter_secure_storage` yang memakai Android Keystore / iOS Keychain).
3. Hapus atau pisahkan kredensial demo *hardcoded* agar tidak aktif pada build rilis produksi.
