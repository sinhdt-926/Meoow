# Hướng dẫn sử dụng Tileset (Tileset Documentation)

Bộ tileset đã được chuyển đổi từ ảnh gốc sang định dạng PNG chất lượng cao, khử nền trong suốt (transparent alpha) và tinh chỉnh chuẩn hóa kích thước pixel lưới để làm map trong Godot 4.

---

## 1. Danh sách các file trong thư mục `assets/tileset/`

| Tên file | Kích thước | Mô tả & Mục đích sử dụng |
| :--- | :--- | :--- |
| **`tileset_16x16.png`** | $256 \times 128\text{ px}$ | **Atlas chuẩn 16x16 pixel** (Khuyến nghị dùng để vẽ map). Đã căn chỉnh chính xác từng ô tile vào lưới $16\times 16\text{ px}$, nền trong suốt. |
| **`tileset_32x32.png`** | $512 \times 256\text{ px}$ | Phiên bản phóng to $2\times$ (Nearest-Neighbor, pixel cực nét không mờ nhòe) dành cho ai muốn làm map tỉ lệ $32\times 32\text{ px}$. |
| **`tileset_full.png`** | $1024 \times 736\text{ px}$ | Toàn bộ spritesheet gốc đã được tách nền trong suốt (Alpha = 0), bo góc và căn chuẩn kích thước chia hết cho 16. |
| **`tileset_full_opaque.png`** | $1024 \times 736\text{ px}$ | Spritesheet nguyên bản có giữ màu nền tối (`#2a2430`) nếu bạn cần tham khảo cách ghép khối phòng của tác giả. |
| **`tileset.tres`** | Godot Resource | **File tài nguyên TileSet sẵn sàng dùng ngay trong Godot 4**. Đã cấu hình kích thước ô `16x16`, tích hợp sẵn `Physics Layer 0` (Collision Layer 1) cho tất cả các khối gạch/sàn để Mèo và Len va chạm chuẩn xác. |

---

## 2. Sơ đồ các ô Tile trong `tileset_16x16.png`

Lưới gồm **16 cột (0..15)** và **8 hàng (0..7)**:

### Hàng 0 - 2: Nhóm Đá Rêu Xanh (Green Moss Stone)
* **Hàng 0 (Tops & Platforms):**
  * `(0, 0)`: Góc trên-trái (Top-Left Outer Corner)
  * `(1, 0)`: Mép trên (Top-Mid Edge)
  * `(2, 0)`: Góc trên-phải (Top-Right Outer Corner)
  * `(3, 0)`: Đầu bục treo bên trái (Platform Left Cap)
  * `(4, 0)`: Mặt bục treo giữa (Platform Mid)
  * `(5, 0)`: Đầu bục treo bên phải (Platform Right Cap)
  * `(6, 0)`: Khối đơn độc lập (Top half)
  * `(7, 0)`: Đỉnh cột trụ đứng (Vertical Pillar Top)
  * `(8, 0)` - `(9, 0)`: Góc lõm vòm trong (Inner Corners)
  * `(10, 0)` - `(11, 0)`: Bậc thang (Stairs Corners)
* **Hàng 1 (Walls & Inners):**
  * `(0, 1)`: Vách tường đứng trái (Mid-Left Wall)
  * `(1, 1)`: Lõi đá đặc bên trong (Solid Stone Center Fill)
  * `(2, 1)`: Vách tường đứng phải (Mid-Right Wall)
  * `(3, 1)`: Lòng hốc tối (Dark Cavity Fill)
  * `(4, 1)` - `(5, 1)`: Dạ bục treo (Platform Underside)
  * `(6, 1)`: Khối đơn độc lập (Bottom half)
  * `(7, 1)`: Thân cột trụ đứng (Pillar Shaft)
  * `(8, 1)` - `(10, 1)`: Ngã tư & góc trong (Cross & Inner Corners)
* **Hàng 2 (Bottoms & Caps):**
  * `(0, 2)`: Góc đáy-trái (Bottom-Left Outer Corner)
  * `(1, 2)`: Mép đáy dưới (Bottom-Mid Edge)
  * `(2, 2)`: Góc đáy-phải (Bottom-Right Outer Corner)
  * `(3, 2)`: Chân cột trụ (Pillar Bottom)
  * `(4, 2)`: Dạ bục treo trái
  * `(5, 2)` - `(6, 2)`: Góc lõm chân tường
  * `(8, 2)` - `(11, 2)`: Các mẩu bục nhỏ & thạch nhũ đá

### Hàng 3 - 5: Nhóm Đá Bê Tông Xám (Grey Stone Tile)
* Cấu trúc vị trí các ô `(0..11, 3..5)` tương ứng hoàn toàn với nhóm Đá Rêu Xanh, nhưng có bề mặt phẳng màu xám nhạt (phù hợp cho các hầm ngục, công trình nhân tạo).

### Hàng 6 - 7: Nhóm Độc Tố & Nước Hóa Chất (Toxic Hazards)
* **Hàng 6 (Bề mặt sóng độc & Thác nước):**
  * `(0, 6)` đến `(7, 6)`: 8 khung hình gợn sóng bề mặt chất lỏng độc (dùng để làm hoạt ảnh cuộn nước độc).
  * `(8, 6)` đến `(11, 6)`: Đầu dòng chảy / thác hóa chất độc đổ từ trên xuống.
* **Hàng 7 (Lòng chất lỏng độc & Đáy thác):**
  * `(0, 7)` đến `(7, 7)`: Các khối dung dịch đậm đặc phía dưới mặt nước.
  * `(8, 7)` đến `(11, 7)`: Chân thác hóa chất & tia nước bắn tung tóe.

---

## 3. Cách sử dụng để vẽ Map trong Godot 4

1. Mở dự án trong Godot Editor.
2. Trong cây Scene của màn chơi (hoặc tạo một Scene mới `TileMapLayer` / `TileMap`):
   * Thêm node **`TileMapLayer`** (hoặc `TileMap`).
   * Tại Inspector bên phải, mục **Tile Set**, nhấn kéo thả file **`res://assets/tileset/tileset.tres`** vào.
3. Ở bảng điều khiển **TileMap** phía dưới màn hình:
   * Chọn tab **Tiles**, bạn sẽ thấy ngay các ô gạch 16x16 đã được cắt ngay ngắn.
   * Chọn bất kỳ ô gạch nào và dùng công cụ cọ vẽ (Pencil/Bucket/Rectangle) để vẽ map lên khung nhìn 2D.
   * Các khối sàn và tường đã được cài đặt sẵn vùng va chạm vật lý (Physics Layer 0 - Collision Layer 1), nhân vật chú mèo và các quả len sẽ tự động đứng được lên bề mặt này mà không cần cấu hình thêm `CollisionPolygon2D` bằng tay!
