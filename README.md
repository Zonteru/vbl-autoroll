# VBL AutoRoll+ — Volleyball Legends

Script Luau satu file buat **Volleyball Legends**: auto roll Style & Ability, daftar style lengkap sesuai tier (tinggal pilih, gak bakal typo), auto-lock slot kalau target kena, auto reroll Daily, auto Season roll, auto farm level, Heaven Fix Lag, redeem code, dan tombol **Hop Server**.

## Cara pakai

Paste satu baris ini di executor (Delta / Xeno / Wave / Solara, mobile atau PC):

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/Zonteru/vbl-autoroll/main/vbl_autoroll.lua"))()
```

Masuk ke Volleyball Legends, tunggu sampai di **lobby**, baru execute. Window **VBL AutoRoll+** langsung muncul.

**Minimize:** klik ikon `—` di pojok kanan atas title bar. Window bakal mengecil jadi tombol kecil **AutoRoll+** di atas layar (bisa digeser) — klik tombol itu buat buka window lagi. Script tetap jalan waktu window di-minimize. Ini sudah dipaksa aktif di semua device (termasuk emulator/PC yang punya keyboard, yang tadinya bikin tombol restore WindUI gak muncul).

## Yang baru

| Fitur | Keterangan |
|---|---|
| **Daftar Style lengkap** | Dropdown isi 48 style langsung dari data game (`RS.Content.Style`), lengkap dengan tier: `Hinto (Common)` … `Encho (Evo)`. Gak perlu ngetik nama style manual lagi. |
| **Daftar Ability lengkap** | 14 ability + tier: `Boom Jump (Rare)`, `Shield Breaker (Secret)`, dst. |
| **Auto Lock Style** | Begitu style target kena, slot aktif langsung di-lock (`StyleService.RF.ToggleLockSlot`). Slot yang lagi ke-lock otomatis di-unlock dulu sebelum roll biar gak nyangkut. Ada juga tombol `Lock Slot Sekarang` / `Unlock Slot Sekarang`. |
| **Hop Server** | Tombol di tab Settings: ambil daftar server publik place ini (`games.roblox.com/v1/games/<placeId>/servers/Public`), pilih acak yang belum penuh, lalu `TeleportToPlaceInstance`. |
| **Rarity di target** | Target manual boleh ditulis `Hinto (Common)` atau `Hinto`, keduanya cocok. Target bisa lebih dari satu, pisah koma: `Hinto, Kyamo (Godly)`. |
| **Target per tier** | Gacha Style/Ability bisa berdasarkan tier: dropdown `Target Tier` sekarang **bisa pilih lebih dari 1 tier** (mis. `Godly` + `Ultra`). Kalau `Tier itu aja` ON → cuma tier yang dipilih; kalau OFF → tiap tier yang dipilih ke atas (pilihan banyak = pakai tier terendah, mis. `Godly`+`Ultra` = `Godly+`). Bisa juga tulis di target manual: `Godly` (hanya Godly), `Godly+` / `>=Godly` / `tier:Godly` (Godly ke atas). Bisa dicampur nama: `Hinto, Secret+`. Auto lock ikut jalan saat hasil cocok target nama maupun tier. |
| **Config (Save / Load / Autoload)** | Di tab Settings ada bagian **Config**: kasih nama config, klik `Save Config` buat nyimpen semua settingan sekarang (termasuk fitur yang lagi ON), pilih dari dropdown buat `Load Config` (settingan langsung dipakai + fitur yang tersimpan ON langsung aktif), atau nyalakan `Autoload Config` biar tiap script dijalankan settingan & fitur dari config tersimpan otomatis aktif. Config tersimpan di `VBLAutoRoll/configs/<nama>.json`, status autoload di `VBLAutoRoll/config_meta.json`. |

## Fitur bawaan

- **Style / Ability tab** — Auto Roll pakai remote `Roll` (`Roll:InvokeServer(lucky)`). Tipe spin Normal / Lucky, target banyak, max roll, delay, auto rollback + rejoin kalau habis roll, auto execute setelah rejoin.
- **Daily tab** — Auto reroll daily task (`DailyRewardService.RF.RerollDailyTask`) buat ngejar reward `MasterySkip` / `Gem` / `Yen`, bisa cek semua 3 slot, skip slot yang udah selesai, dan tombol `Inspect 3 Daily Quests`.
- **Season tab** — Auto Season Roll: baca jumlah token, klik Buy, kalau token naik → rejoin simpan; kalau turun / gak berubah → data back + rejoin.
- **Farm tab** — Auto Farm pakai remote `BallService` (`CreateHitbox`, `Interact`, `UpdateTilt`, `Jump`) sampai target level, lalu balik lobby → redeem code → rejoin → auto roll style. Ada `Return ke Lobby`, `Redeem Semua Kode (auto-update)`, `Update Daftar Kode Sekarang`, `Heaven Fix Lag + FPS`.
- **Redeem code auto-update** — daftar kode diambil otomatis dari internet (utama: `codes.txt` di repo ini + KodeGG; fallback: Beebom bagian NEW, kayak script original). Di-refresh pas script di-load dan sebelum redeem; hasil terakhir di-cache di `VBLAutoRoll/codes_cache.txt` biar tetap jalan kalau lagi offline. Mau update kode tanpa rilis ulang script? Cukup edit [`codes.txt`](codes.txt) di repo ini.
- **Settings tab** — Max rolls (1–25), delay, Auto Rollback + Rejoin, Auto Execute Setelah Rejoin, **Config (Save / Load / Autoload / Hapus)**, **Hop Server**, Data back + Rejoin, Stop & Reset All.

## Setting yang disimpan

Config utama ada di workspace executor: `VBLAutoRoll/config.json`. Kalau `Auto Execute Setelah Rejoin` ON dan auto roll lagi jalan saat rejoin, script lanjut sendiri setelah masuk lobby.

Config simpanan (profile) ada di `VBLAutoRoll/configs/<nama>.json`; `VBLAutoRoll/config_meta.json` nyatet config terakhir yang dipilih + status `Autoload`. Kalau `Autoload Config` ON, pas script dijalankan script otomatis load config terakhir dan langsung menyalakan fitur yang tersimpan ON (Auto Farm / Season / Style / Ability / Daily). Format lama `config.json` (yang masih pakai `tier` tunggal) tetap kebaca dan otomatis dipindah ke pilihan multi-tier.

**Kapan fitur auto-aktif pas script dijalankan:**
- `Autoload Config` **ON** → config tersimpan dimuat dan fitur yang ON langsung jalan.
- `Autoload Config` **OFF** (start manual biasa) → settingan tetap kebaca dari `config.json`, tapi **semua fitur OFF dulu**; gak ada yang auto-aktif sendiri.
- Lanjutan setelah **rejoin/teleport yang dipicu script sendiri** (auto rollback + rejoin, season rejoin, farm selesai level) → script nulis penanda `VBLAutoRoll/resume.flag` tepat sebelum teleport, jadi pas script jalan lagi di server baru fitur yang lagi jalan lanjut otomatis (asal `Auto Execute Setelah Rejoin` ON). Penanda ini sekali pakai dan otomatis diabaikan kalau udah lebih dari 5 menit (biar start manual berikutnya tetap bersih).

> Biar auto-resume setelah rejoin jalan, executor butuh `queue_on_teleport` (atau Delta `AutoExecute`). Kalau executor-mu punya menu **Autoexecute** (Delta: `/sdcard/Delta/Autoexecute/text.txt`), ganti isinya dengan satu baris `loadstring` di atas.

## Catatan teknis

- Style/ability list diambil dari modul game (`Content.Style`, `Content.Ability`) saat riset; kalau game nambah style baru, tambahkan barisnya di `STYLE_LIST` / `ABILITY_LIST` paling atas file.
- Lock slot: `StyleService.RF.ToggleLockSlot(slotIndex)` — slot `1..3` sesuai `Interface.Lobby.Styles.LeftSidePanel.Slot<n>`. Slot yang ke-lock bikin `Roll` jawab `false, "Your current slot is locked."`.
- Auto lock / unlock diverifikasi dengan baca ulang ikon `Lock` di UI slot.
- `Hop Server` butuh akses `HttpService` lewat `game:HttpGet` (executor).
- `Auto Rollback + Rejoin` pakai `SettingsService.RF.UpdateKeybind` dengan keybind aneh (cara yang sama kayak script Auto Roll All yang umum dipakai) — kalau gagal, auto roll berhenti dan kasih notifikasi.

## Struktur

```
vbl_autoroll.lua   — script utama (single file)
README.md
```
