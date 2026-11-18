# Meoow (Đồ án 1) — Thẻ ngữ cảnh cho AI

> Đọc file này trước mọi việc liên quan tới game. Tạo ngày 2026-11-17 từ `Game Design Document.docx`. Mục để trống = GDD chưa nói.

## Tóm tắt
| Mục | Giá trị |
|---|---|
| Thể loại | Puzzle-platformer 2D, khám phá nhẹ (metroidbrainia) — GDD 1 |
| Engine | Godot 4 (GDScript) — GDD 6 |
| Hồ sơ nền tảng | B Godot (`_ai/05-platform-profiles.md`) — phần Action RPG của hồ sơ B không áp dụng |
| Thiết bị chính | PC — GDD 1 |
| Đối tượng người chơi | *(chưa có)* |
| Nhóm, thời hạn | Đồ án 1 — *(chưa có số người, hạn nộp)* |
| Trạng thái | concept → greybox |
| Mô hình kiếm tiền | Không |

## High concept (1–2 câu)
"No-Jump Platformer": mèo Mướp không có phím nhảy. Mọi chuyển động dọc và vượt hố đến từ việc đặt cuộn len dưới chân và kích nổ nó. Lấy cảm hứng core gameplay từ Öoo.

## Design pillars
*(GDD chưa nêu thành pillar. Rút ra từ GDD, cần nhóm xác nhận)* **[Giả định]**
1. Không nhảy — mọi độ cao đều phải "mua" bằng len.
2. Xác định (deterministic) — cùng thao tác, cùng kết quả.
3. Áp lực từ câu đố, không từ hình phạt.

## Core loop (tóm tắt)
Quan sát → đặt len → kích nổ → bị hất đi / mở đường → tới cửa ra. (GDD 2)

## Phạm vi hiện tại
| Bắt buộc | Nên có | Ngoài phạm vi |
|---|---|---|
| Khu 1, 6 phòng, 10–15 phút; 1 slot len, slot 2 mở sau Phòng 6; Chuột thợ; len ướt + điện | Âm thanh theo GDD 5.3 | Khu 2, Khu 3; Double Air Jump; cửa hẹn giờ; công tắc |

## Hướng nghệ thuật
Pixel art 16 px, tông tối ẩm ướt, nền lạnh để Mướp/len/vật thể tương tác nổi bật; gai tương phản mạnh (GDD 5.1). Chưa có palette/design system.

## Nguồn sự thật
| Chủ đề | File | Ghi chú |
|---|---|---|
| Thiết kế tổng | `Game Design Document.docx` | Bản gốc của nhóm; đang nằm ở gốc thư mục game |
| Level Khu 1 | `01_Docs/ldd-khu-1-cong-nuoc-thai.md` | v0.1, chưa chạy thử trong engine |
| Lưới 6 phòng | `01_Docs/levels/maps.json`, `P1.png`…`P6.png` | Sinh từ LDD v0.1 |

## Thuật ngữ riêng
| Thuật ngữ | Nghĩa |
|---|---|
| BombJump / BombDash / Dive | Bị hất lên / ngang / xuống bởi vụ nổ len |
| FIFO | Cuộn đặt trước nổ trước |
| Len ướt (WET) | Len đã chạm nước, dẫn điện |
| Khe nối, Xung điện, Bệ phóng, Cửa sập | Vật thể/luật **[Đề xuất]** trong LDD mục 3 (L1–L8) |

## Ràng buộc riêng của game
- Chỉ gai gây sát thương. Không máu, không mạng.
- Số thập phân dùng dấu phẩy (`0,8 s`).

## Câu hỏi mở / Rủi ro
- Chưa có số đo BombJump, BombDash, air steering → xem LDD mục 2 và 9.
- 4 mâu thuẫn trong GDD (M1–M4) → LDD mục 9.
- Thư mục game và file GDD chưa theo cấu trúc chuẩn (`01_Docs/`), chưa đổi vì cần hỏi.
