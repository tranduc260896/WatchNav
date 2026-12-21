# Hướng dẫn Build, Ký & Cài `VietWatchNav.bin` Mini-Map lên Huawei Watch GT 4

Tất cả đều **100% miễn phí, không cần Mac, không cần cài Java/DevEco Studio** — chỉ dùng PowerShell (có sẵn OpenSSL từ Git for Windows) và **GitHub Actions**.

> **Lưu ý bảo mật (quan trọng):** Repo GitHub đang để **Public**, **TUYỆT ĐỐI KHÔNG** commit file `.p12`, `.cer`, `.p7b`, `password.txt` hay UDID vào Git. Đã thêm hết vào `.gitignore`, và khi ký trên GitHub Actions thì lưu vào **GitHub Secrets** (được mã hóa riêng).

---

## Bước 1: Tạo khóa EC P-256 & CSR ngay trên Windows (2 giây)
Mở PowerShell tại thư mục dự án và chạy:

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\generate-watch-key.ps1
```

Script sẽ tạo trong thư mục `signing/` (đã gitignore):
- `signing/mykey.p12` (khóa ký của bạn)
- `signing/mykey.csr` (upload lên Huawei)
- `signing/password.txt` (mật khẩu keystore)

---

## Bước 2: Lấy 2 file `.cer` và `.p7b` trên AppGallery Connect (miễn phí)
Vào `https://developer.huawei.com` → **AppGallery Connect**:
1. **Certificates, App ID and Profiles → Certificates → New**:
   - Loại: **Debug**
   - Upload file `signing/mykey.csr`
   - Tải về file `.cer` → lưu thành `signing/mykey-debug.cer`.
2. **Devices → Add**:
   - Loại: **Sports watch** *(lite wearable)*
   - Dán mã **UDID của Watch GT 4**.
3. **My projects → Create project → Add app**:
   - Nền tảng: **HarmonyOS**
   - Thiết bị: **Sports watch**
   - Package name (bắt buộc đúng chính xác): **`com.vietwatchnav.watch`**
   - Không cần tích quyền đặc biệt nào.
4. **Profiles → Add**:
   - Chọn app `com.vietwatchnav.watch`
   - Loại: **Debug**
   - Chọn certificate vừa tạo + chọn chiếc GT 4 vừa thêm
   - Tải file `.p7b` → lưu thành `signing/profiles/com.vietwatchnav.watch.p7b`.

*(Mỗi người bạn muốn cài chung chỉ cần thêm UDID đồng hồ của họ vào bước 2 rồi tải lại file `.p7b`.)*

---

## Bước 3: Lưu 4 GitHub Secrets để GitHub Actions tự ký `VietWatchNav.bin`
Chạy 3 lệnh sau trong PowerShell để copy chuỗi Base64 của 3 file (không lo lộ ra ngoài):

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("signing\mykey.p12")) | Set-Clipboard
# Vào GitHub Repo -> Settings -> Secrets and variables -> Actions -> New repository secret
# Tạo: HW_KEYSTORE_B64  (dán clipboard)

[Convert]::ToBase64String([IO.File]::ReadAllBytes("signing\mykey-debug.cer")) | Set-Clipboard
# Tạo: HW_CERT_B64  (dán clipboard)

[Convert]::ToBase64String([IO.File]::ReadAllBytes("signing\profiles\com.vietwatchnav.watch.p7b")) | Set-Clipboard
# Tạo: HW_PROFILE_B64  (dán clipboard)

Get-Content "signing\password.txt" -Raw | Set-Clipboard
# Tạo: HW_SIGN_PASSWORD  (dán clipboard)
```

Sau đó vào tab **Actions** trên GitHub:
1. Chạy **`Build GT 4 Watch App (.bin)`** → tải **`VietWatchNav.bin`**.
2. Chạy **`Build GT 4 BLE Mini-Map IPA (VietWatchNav + HuaSideload)`** → tải **`VietWatchNav-GT4-BLE-unsigned.ipa`**.

---

## Bước 4: Cài lên iPhone & nạp lên Watch GT 4
1. Cài **`VietWatchNav-GT4-BLE-unsigned.ipa`** lên iPhone bằng **Sideloadly / SideStore**.
2. Mở app trên iPhone → kết nối Bluetooth (pair) với **Huawei Watch GT 4** *(để tắt "Send setup after pairing" nếu đồng hồ đang dùng chung với Huawei Health!)*.
3. Copy file **`VietWatchNav.bin`** vào iPhone → vào tab **Install → Watch apps → Install from Files (.bin)…** → chọn `VietWatchNav.bin`.
4. Kiểm tra **Bundle ID app** hiển thị trong mục **VietWatchNav** trên iPhone: nếu Sideloadly/SideStore có thêm hậu tố Team ID (ví dụ `com.vietwatchnav.app.XXXXXX`), hãy chạy lại workflow `Build GT 4 Watch App (.bin)` và nhập đúng Bundle ID đó vào ô `phone_bundle_id` để 2 chiều đồng hồ ↔ iPhone nhận nhau.
5. Mở app **VietWatchNav** trên GT 4 → bấm **Gửi Mini-Map mẫu lên GT 4** trên iPhone → xem Mini-Map hiện trực tiếp trên mặt đồng hồ tròn! Sau đó bấm **Mở Bản Đồ & Dẫn Đường** để đi đường thật.
