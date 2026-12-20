# VietWatchNav (iOS → Huawei Watch GT 4)

Ứng dụng dẫn đường **100% miễn phí** cho **iPhone**, đồng bộ mũi tên chỉ đường, khoảng cách, tên đường và giờ đến (ETA) sang đồng hồ **Huawei Watch GT 4** — **không cần máy Mac** để build và **không cần tài khoản Apple Developer trả phí**.

## Tính năng (Giai đoạn 1)

- **Bản đồ & Tìm kiếm miễn phí vĩnh viễn:** Dùng Apple MapKit tích hợp sẵn (không cần API key).
- **Tìm đường Xe máy / Ô tô / Đi bộ (tiếng Việt):** Dùng **Valhalla OSM** (`valhalla1.openstreetmap.de`, miễn phí, không cần API key), có **tự động chuyển sang Apple Maps** nếu Valhalla bận.
- **Nhấn giữ lên bản đồ** để ghim điểm đến bất kỳ.
- **Đồng bộ Huawei Watch GT 4 qua thông báo ANCS (Huawei Health):** Tự động bắn thông báo kèm mũi tên (`↑ ↖ ← ↙ ↗ → ↘ ↺ ⟳ ★`) tại các mốc thông minh **`500m → 250m → 120m → 50m → 20m`**, khi chuyển ngã rẽ, đi lệch tuyến và khi đến nơi (tự xóa thông báo cũ để không spam).
- **Đọc giọng nói tiếng Việt** (chạy nền ngay cả khi khóa màn hình iPhone).
- **Tự phát hiện đi lạc & tìm lại đường (Reroute).**
- **Chế độ Chạy thử (Demo GPS)** & **Khung xem trước mặt đồng hồ tròn GT 4** để test ngay tại bàn.
- **Kiến trúc cắm rời:** Dễ dàng nâng cấp lên Giai đoạn 2 (app HML/JS riêng trên Watch GT 4 + mini-map vector `<canvas>` qua BLE) hoặc thêm `VietmapRoutingProvider` mà không phải sửa lõi điều hướng.

---

## Cách 100% miễn phí để build `.ipa` (KHÔNG CẦN MAC)

### Bước 1: Đẩy mã nguồn lên GitHub
Tạo 1 repo mới trên GitHub (khuyên để **Public** để được **miễn phí không giới hạn** phút build macOS; nếu để **Private** vẫn có ~190 phút macOS miễn phí/tháng). Repo này **không chứa API key nào**.

Mở PowerShell tại thư mục `VietWatchNav` và chạy:

```powershell
git init
git add .
git commit -m "Initial VietWatchNav v1.0"
git branch -M main
git remote add origin https://github.com/<TEN_GITHUB_CUA_BAN>/VietWatchNav.git
git push -u origin main
```

### Bước 2: Tải file `.ipa`
1. Vào tab **Actions** trên repo GitHub của bạn.
2. Chờ workflow **Build iOS IPA (Unsigned)** chạy xong (khoảng 2–4 phút).
3. Kéo xuống mục **Artifacts** → tải **`VietWatchNav-unsigned-ipa`** và giải nén ra file `VietWatchNav-unsigned.ipa`.

### Bước 3: Cài lên iPhone (và gửi cho bạn bè)
Bạn chỉ cần gửi file `.ipa` đó cho bạn bè. Trên Windows:
- **Cách nhanh nhất — Sideloadly (miễn phí):** Cắm cáp iPhone vào PC → mở Sideloadly → kéo file `VietWatchNav-unsigned.ipa` vào → nhập Apple ID thường → bấm **Start**.
- **Cách tiện nhất — SideStore (miễn phí):** Cài qua SideStore để tự gia hạn mỗi 7 ngày ngay trên iPhone qua Wi-Fi mà không cần bật máy tính.
- Sau khi cài xong, trên iPhone vào **Cài đặt → Cài đặt chung → Quản lý VPN & Thiết bị → Tin cậy** Apple ID của bạn.

---

## Cấu hình Huawei Watch GT 4 (3 bước)

1. Mở app **Huawei Health** trên iPhone → **Thiết bị** → chọn **Watch GT 4** → **Thông báo**.
2. Bật công tắc cho ứng dụng **VietWatchNav**.
3. Trong mục Thông báo của Huawei Health, **tắt** tùy chọn *"Tắt tiếng thông báo khi đang sử dụng điện thoại"* nếu muốn đồng hồ rung cả lúc mở sáng màn hình iPhone (khi đi xe ngoài đường, nên khóa màn hình iPhone bỏ túi — app vẫn bám GPS và gửi chỉ đường bình thường).

### Cách test nhanh ngay tại bàn
1. Mở **VietWatchNav** → bấm biểu tượng **Cài đặt (⚙)** → bấm **Gửi thử thông báo lên GT 4 (sau 3 giây)** → khóa màn hình iPhone → chờ 3 giây xem GT 4 rung!
2. Bấm nút **▶** ở góc phải màn hình chính để chạy giả lập tuyến **Chợ Bến Thành → Nhà thờ Đức Bà** và xem mũi tên tự nhảy + đồng hồ tự rung.

---

## Cấu trúc mã nguồn

```text
VietWatchNav/
├── project.yml                         # Cấu hình XcodeGen (không cần chỉnh .pbxproj)
├── .github/workflows/build-ios.yml     # CI tự chạy unit test + build .ipa unsigned
├── VietWatchNav/
│   ├── App/                            # Entry point
│   ├── Core/
│   │   ├── Models/                     # NavigationModels (NavRoute, NavProgress, NavPacket...)
│   │   ├── Utils/                      # PolylineDecoder, GeoMath, Formatters
│   │   └── Engine/                     # NavigationEngine, LocationService, RouteSimulator
│   ├── Providers/                      # ProviderProtocols, AppleSearch, ValhallaRouting, AppleDirections
│   ├── WatchSync/                      # WatchTransport (cắm rời), ANCSNotificationTransport, WatchSyncCoordinator, VoiceGuidanceService
│   └── Features/                       # NavigationViewModel, Map, Home, Search, ActiveNav, Settings
└── VietWatchNavTests/                  # Unit tests (Polyline, GeoMath, WatchSync, NavigationEngine)
```
