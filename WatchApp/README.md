# VietWatchNav Watch App (Huawei Watch GT 4 — Mini-Map Vector)

Đây là mã nguồn ứng dụng chạy trực tiếp trên **Huawei Watch GT 4 (HarmonyOS / OpenHarmony Lite Wearable, màn hình tròn 466×466px)**, nhận gói tin JSON `NavPacket` (`pts`, `tn`, mũi tên, khoảng cách, tên đường, ETA, rung) từ iPhone và vẽ **Mini-Map Vector xoay theo hướng chạy** trên `<canvas>`.

## Thiết kế tối ưu riêng cho LiteOS trên GT 4
- **Trang Splash (`pages/index`) → `pages/nav`:** tránh treo đồng hồ khi khởi tạo Wear Engine ngay lúc cold launch.
- **Tải `requireModule('@system.wearengine')` trong `try/catch`:** tránh lỗi màn hình đen do trình biên dịch OpenHarmony Lite.
- **2 thẻ `<canvas>` luân phiên (`canvasA` / `canvasB`):** vì `<canvas>` trên LiteOS không có `clearRect()`, việc luân phiên giúp xóa sạch đường cũ mà không bị tràn RAM (OOM).
- **Chữ dùng `<text>` nổi trên `<canvas>`:** vì `fillText` trên LiteOS không hiện chữ nếu thiếu font custom.
- **Gói JSON < 450 bytes:** đạt chuẩn giới hạn `< 1 KB` cho mỗi khung tin Bluetooth P2P.

## Điều kiện bắt buộc của Huawei để cài `.bin` lên Watch GT 4 thật
1. **Tài khoản Huawei Developer cá nhân (miễn phí 100%)** tại `developer.huawei.com`.
2. **Mã `UDID` của chiếc Watch GT 4** (lấy bằng app mã nguồn mở [HuaSideload](https://github.com/burak4arslan/huawei-watch-sideload-ios) trên iPhone — không cần máy Android) để tạo **Debug Profile `.p7b`** trong AppGallery Connect.
3. **Đóng gói & ký `.bin`** bằng OpenHarmony SDK (`hap-sign-tool.jar`) + nạp qua **HuaSideload** hoặc **DevEco Studio** (chạy trực tiếp trên Windows).

*(Lưu ý: Trên iPhone, để bắn trực tiếp JSON P2P `0x34` sang app này mà không cần tài khoản Huawei Enterprise, bạn có thể tích hợp kênh BLE P2P kiểu HuaSideload — lưu ý HuaSideload dùng giấy phép AGPL-3.0.)*
