# LDD — Khu 1 "Cống Nước Thải & Trạm Lọc Cũ"

| Game | Phiên bản | Ngày | Tác giả | Nguồn tham chiếu |
|---|---|---|---|---|
| Meoow (Đồ án 1) | v0.1 — greybox trên giấy | 2026-11-17 | Claude (Level Design) | `Game Design Document.docx` (GDD) mục 1, 2, 3, 4.3, 4.4, 6 |

> **Cách đọc.** Số có ghi *(GDD x.y)* là trích từ GDD. Số gắn **[Giả định]** là số GDD chưa có, tôi tạm đặt để vẽ được màn. Mục gắn **[Đề xuất]** là thiết kế mới của LDD này. Sáu sơ đồ phòng **chưa được chạy thử trong Godot** — chúng đúng theo bảng metrics ở mục 2; metrics đổi thì phải chỉnh lại khoảng cách.

## 1. Mục tiêu

- Phủ đúng phạm vi MVP: Khu 1, **6 phòng nối liền**, mỗi phòng ~32 × 18 ô, tổng thời lượng 10–15 phút *(GDD 1, 4.3)*.
- Dạy toàn bộ Tầng 1 bằng không gian, không dùng bảng hướng dẫn chữ: Đặt len → Kích nổ → BombJump → BombDash → Len ướt/hoàn mạch → Chuột thợ → luật FIFO.
- Giữ lời hứa "áp lực đến từ câu đố, không đến từ hình phạt" *(GDD 2)*: mỗi cơ chế xuất hiện lần đầu ở chỗ **không chết được**; gai chỉ đến sau khi người chơi đã hiểu cơ chế.
- Không softlock: mọi hố không gai đều leo ra được bằng 1 len; len dùng làm cầu điện luôn thu hồi được bằng kích nổ từ xa.

## 2. Metrics người chơi

Đo lại toàn bộ bảng này trong một phòng test trước khi dựng tilemap. Đây là hợp đồng giữa code và level.

| Đại lượng | Giá trị | Nguồn |
|---|---|---|
| Kích thước ô | 16 px | GDD 5.1 |
| Kích thước phòng | 32 × 18 ô (512 × 288 px) | GDD 4.3 |
| Tốc độ đi bộ / air steering | 72 px/s = 4,5 ô/s | GDD 3.2, 4.2 |
| Đi hết bề ngang 1 phòng | 32 ÷ 4,5 ≈ 7,1 s | tính từ trên |
| Đặt len | nâng Mướp 1 ô | GDD 2 |
| Cooldown slot | 0,8 s | GDD 3.3 |
| Tốc độ đẩy len | 85% × 72 = 61,2 px/s ≈ 3,8 ô/s | GDD 3.2 |
| Hitbox Mướp | ≤ 1 × 1 ô | **[Giả định]** |
| Viewport | 320 × 180 px = 20 × 11,25 ô (phòng = 1,6 màn hình ngang) | **[Giả định]** — khớp "1,5–2 màn hình" của GDD 4.3 |
| BombJump: độ cao đỉnh `J` | 3 ô tính từ nóc len → bậc cao nhất leo được từ sàn = 1 + J = **4 ô** | **[Giả định]** |
| Air steering trong 1 cú BombJump | lệch ngang tối đa 3 ô | **[Giả định]** |
| BombDash: tầm bay ngang `D` | 5 ô trên mặt phẳng → hố rộng nhất vượt được = **4 ô** | **[Giả định]** |
| Len chịu trọng lực | có; len bị đẩy khỏi mép thì rơi thẳng | **[Giả định]** |
| Nước nông | Mướp và Chuột đi xuyên qua, không cản | **[Giả định]** |
| Chuột thợ: tốc độ tuần | 48 px/s = 3 ô/s | **[Đề xuất]** |
| Chuột thợ: thời gian Stunned `T_stun` | 5 s | **[Đề xuất]** |

Quy ước thiết kế rút ra từ bảng:

| Tình huống | Đường chính (critical path) | "Sát nút" (chỉ dùng ở P2 cuối, P6) |
|---|---|---|
| Bậc leo bằng BombJump | 2–3 ô | 4 ô (không dùng trong Khu 1) |
| Hố vượt bằng BombDash | 3 ô | 4 ô |
| Lệch ngang khi BombJump | ≤ 2 ô | 3 ô (không dùng) |
| Cửa sổ thời gian sau khi giật Chuột | cần ≤ 2,5 s trong 5 s | — |

## 3. Luật màn chơi bổ sung [Đề xuất]

GDD mới nêu tên các vật thể; để vẽ được phòng cần chốt cách chúng hoạt động. Tất cả đều cần nhóm duyệt.

| # | Vật thể / luật | Mô tả | Lý do |
|---|---|---|---|
| L1 | **Khe nối (song sắt)** — hiện thực hoá "khe dây điện bị cắn đứt" | Một ô sàn dạng song sắt thưa. Với Mướp và Chuột: là sàn, đi qua bình thường. Với len: không đặc, len lăn tới thì lọt xuống, nằm **chìm ngang mặt sàn** và bị giữ lại. Len WET nằm trong khe = mạch kín. Len khô nằm trong khe = không có gì, chỉ "tịt" một tia lửa nhỏ. | Len dừng đúng chỗ, xác định 100%. Len không chắn lối đi. Mướp không rơi vào hố. Trong Godot: tile riêng, có collision với layer Player, không có với layer Yarn. |
| L2 | **Xung điện** | Mạch kín phát **một xung** tại thời điểm `CircuitClosed`, lan theo Flood Fill trên vùng nước liên thông *(GDD 6.4)*. Chuột đứng trong vùng đó → Stunned `T_stun`. Sau xung, nước an toàn. Muốn giật lần nữa phải mở mạch (kích nổ len) rồi đóng lại. | Khớp mô hình sự kiện R5 → R6 của GDD 6.2. Tránh câu hỏi "Mướp lội nước có điện thì sao" (GDD: chỉ gai gây sát thương). |
| L3 | **Cửa điện** | Mở khi mạch của nó kín, đóng ngay khi mạch hở. Không hẹn giờ (cửa hẹn giờ là Tầng 3, khu sau). | Dạy "len đang làm cầu điện thì không làm việc khác được" — xung đột cốt lõi của 1 slot. |
| L4 | **Chuột thợ chặn đường** | Chuột là vật cản đặc. Chạm Chuột: Mướp bị đẩy lùi 1 ô, không sát thương. Chuột Stunned: mất va chạm, Mướp đi xuyên qua. Chuột không rời vùng tuần. | GDD 4.2 chỉ nói "đứng im để Mướp đi qua". Giữ đúng luật "chỉ gai gây sát thương". |
| L5 | **Ống chui (trần thấp)** | Hành lang cao 2 ô (P2, P4, P5) hoặc 1 ô (P6). BombJump trong đó vô dụng; không vượt qua đầu Chuột được. | Công cụ ép người chơi dùng BombDash / dùng điện thay vì nhảy qua. |
| L6 | **Bệ phóng** (chỉ P6) | Một hốc sâu 1 ô, rộng 1 ô. Đặt len trong hốc thì nóc len ngang mặt sàn → Mướp rời đi rồi **quay lại đứng lên được**. | Mướp không tự leo lên nóc len cao 1 ô. Bệ phóng cho phép "đặt trước, dùng sau" — điều kiện cần cho câu đố FIFO. |
| L7 | **Cửa sập** (chỉ P6) | Cửa điện nằm ngang, chắn miệng ống thoát. Luật như L3. | Biến thể của L3, không thêm luật mới. |
| L8 | **Checkpoint** | Nắp cống ở **đầu mỗi phòng** (cũng là cuối phòng trước). Thêm 1 nắp giữa phòng ở P5 và P6, đặt ngay trước đoạn khó nhất. Nhặt Cá Khô Vàng cũng lưu checkpoint. | Dung hoà GDD 3.5 ("đầu phòng") và GDD 4.4 ("cuối phòng"). Chết ở đoạn khó không phải chơi lại đoạn dễ. |

## 4. Cấu trúc Khu 1

Kiểu cấu trúc: **tuyến tính, có khoá bằng kiến thức**. Sáu phòng nối tiếp trong một scene *(GDD 4.3)*; cửa ra phòng N trùng cao độ cửa vào phòng N+1.

```
[P1] ──► [P2] ──► [P3] ──► [P4] ──► [P5] ──► [P6] ──► (ống thoát lên Khu 2)
 đặt/nổ   dash     len ướt   chuột    kết hợp   cao trào
 Jump     + gai    + cửa     + xung   + gai     + Cá Khô Vàng + slot 2 + FIFO
└── Làm quen ──┘  └── Vận dụng ──┘   └── Thử thách cao trào ──┘     (3 giai đoạn, GDD 4.1)
```

![Toàn cảnh 6 phòng](levels/overview.png)

### 4.1. Thứ tự dạy cơ chế

Mỗi cơ chế đi qua bốn bước: Giới thiệu (an toàn) → Phát triển → Biến tấu → Kết.

| Cơ chế | Giới thiệu (không chết được) | Phát triển | Biến tấu | Kết |
|---|---|---|---|---|
| Đi, rơi, air steering | P1 nhịp 0–1 | P2 | P5-A | P6 |
| Đặt len (+1 ô) | P1 nhịp 2 | — | P4 nhịp 2 (đặt trong vũng của Chuột) | P6 bệ phóng |
| Kích nổ để thu hồi slot | P1 nhịp 3 | P3 (thu hồi len sau cửa) | P5-B (thu hồi khi đang chạy) | P6 |
| BombJump | P1 nhịp 3 (bậc 2 ô) | P1 nhịp 4 (bậc 3 ô) | P5-A (nhảy lệch qua gai) | P6 tháp cá, ống thoát |
| BombDash | P2 nhịp 1 (mương khô) | P2 nhịp 2 (hố gai 3 ô) | P2 nhịp 3 (hố 4 ô), P5-B | P6 hố 4 ô |
| Len ướt + đẩy len + Khe nối | P3 nhịp 1 | P3 nhịp 2 (đẩy len rơi tầng) | P4 nhịp 2 (đẩy ngược chiều) | P6 |
| Chuột thợ + xung điện | P4 nhịp 1 (Chuột luôn ở trong nước) | P4 nhịp 2 | P5-B (Chuột + gai + thời gian) | P6 |
| Slot 2 + FIFO | P6 đoạn kết (không gai) | Khu 2 **[Ngoài phạm vi]** | — | — |

### 4.2. Đường cong cường độ

Thang 1–5. Thời lượng là ước tính cho người chơi lần đầu **[Giả định]**, cần đo khi playtest.

| Phòng | Nhịp | Loại | Cường độ | Thời lượng | Vì sao ở đây |
|---|---|---|---|---|---|
| P1 | Rơi xuống cống, leo bậc | Dạy | 1 → 2 | ~1,5 phút | Mở đầu, chưa có gai |
| P2 | Mương khô → hố gai 3 ô → hố 4 ô → leo | Kỹ năng | 2 → 3 → 2 | ~2 phút | Đỉnh nhỏ đầu tiên, lần đầu có thể chết |
| P3 | Hai câu đố mạch điện | Câu đố | 2 | ~2 phút | Thung lũng: không gai, đổi nhịp sang suy nghĩ |
| P4 | Hai con Chuột | Câu đố + canh nhịp | 3 | ~2 phút | "Phòng tập" với Chuột, chưa có gai |
| P5 | A: gai + nhảy lệch · checkpoint · B: Chuột + hố gai | Kết hợp | 3 → 2 → 4 | ~2,5 phút | Đỉnh thứ hai; checkpoint là nhịp nghỉ |
| P6 | Hố 4 ô → Chuột → tháp cá (nghỉ, thưởng) → câu đố FIFO → bay lên | Cao trào | 4 → 4 → 2 → 5 | ~3–4 phút | Thưởng đặt **sau** đỉnh; kết thúc ở đỉnh cao nhất |
| | | | **Tổng** | **~13–14 phút** | Trong khoảng 10–15 phút của GDD |

## 5. Ký hiệu sơ đồ

Toạ độ `(x, y)`: x từ 0 (trái) tới 31, y từ 0 (trên) tới 17. "Đứng ở hàng 13" nghĩa là Mướp chiếm ô hàng 13, sàn đặc ở hàng 14.

| Ký hiệu | Nghĩa | Ký hiệu | Nghĩa |
|---|---|---|---|
| `#` | Tường / sàn đặc | `x` | Khe nối (song sắt) — L1 |
| `.` | Trống | `=` | Sàn có dây điện chạy qua (trang trí + chỉ đường) |
| `^` | Gai | `D` | Cửa điện — L3 |
| `~` | Nước nông | `H` | Cửa sập — L7 |
| `S` | Cửa vào | `R` | Chuột thợ (vị trí xuất phát) |
| `>` | Cửa ra | `F` | Cá Khô Vàng |
| `C` | Checkpoint (nắp cống) | `u` | Bệ phóng — L6 |

File ảnh màu từng phòng nằm trong `01_Docs/levels/` (`P1.png` … `P6.png`); dữ liệu lưới dạng máy đọc ở `levels/maps.json`.

## 6. Thiết kế từng phòng

Mỗi phòng theo mẫu của GDD 4.3.

### P1 — Miệng Cống *(Làm quen)*

```
     01234567890123456789012345678901
  0  ##..############################
  1  #.S............................#
  2  #..............................#
  3  #..............................#
  4  #..............................#
  5  #..............................#
  6  #..............................#
  7  #...............................
  8  #...............................
  9  #..............................>
 10  #........................#######
 11  #........................#######
 12  #........................#######
 13  #...C....#####.....#############
 14  ##############.....#############
 15  ################################
 16  ################################
 17  ################################
```

| Mục | Nội dung |
|---|---|
| Kỹ năng dạy | Đi, rơi, air steering, Đặt len, Kích nổ để thu hồi slot, BombJump |
| Kỹ năng kiểm tra | BombJump lên bậc 3 ô |
| Chướng ngại | Chỉ có bậc và một hố khô. **Không gai** |
| Kẻ địch / Vật phẩm | Không |
| Checkpoint | `(4,13)` — nơi Mướp rơi xuống |
| Cửa ra | `(31,9)` → P2 |

Đường đi dự kiến:

| Nhịp | Vị trí | Việc xảy ra | Người chơi học được |
|---|---|---|---|
| 0 | `(2,1)` → `(2,13)` | Mướp bị nước cuốn, rơi 12 ô từ miệng ống xuống sàn | Rơi không đau; trái/phải vẫn điều khiển được khi rơi |
| 1 | x 1–8 | Đi phải, gặp bậc cao 1 ô ở x = 9 | Mướp không nhảy được |
| 2 | x = 8 | Đặt len → được nâng 1 ô → bước lên bậc | Đặt len = "bậc thang" |
| 3 | x 14–18 | Rơi vào hố khô sâu 2 ô. Thử đặt len: không được, slot đang PLACED. Kích nổ → cuộn ở x = 8 nổ ngoài tầm, 0,8 s sau slot hồi. Đặt len, đứng trên, kích nổ → BombJump ra khỏi hố | Một slot = một cuộn; kích nổ để lấy lại; nổ dưới chân thì bay lên |
| 4 | x = 24 → x 25–30 | Tường 3 ô. BombJump rồi lái sang phải 1 ô | BombJump + air steering |

Lời giải thay thế: ở nhịp 2, người chơi có thể kích nổ ngay khi đang đứng trên len → BombJump sớm, vẫn lên được bậc. Chấp nhận — đó là khám phá, không phải lỗi.

Dẫn đường: ánh sáng hắt từ cửa ra góc trên phải thấy được ngay khi rơi xuống. Dòng nước rỉ trên nền chảy về bên phải.

### P2 — Hố Gai *(Làm quen)*

```
     01234567890123456789012345678901
  0  ################################
  1  #..########....................#
  2  #..########....................#
  3  #..########....................#
  4  #..########.....................
  5  #..########.....................
  6  #..########....................>
  7  ...########..................###
  8  .............................###
  9  SC...........................###
 10  ######...#####...#####....######
 11  ######...#####^^^#####^^^^######
 12  ################################
 13  ################################
 14  ################################
 15  ################################
 16  ################################
 17  ################################
```

| Mục | Nội dung |
|---|---|
| Kỹ năng dạy | BombDash; gai |
| Kỹ năng kiểm tra | Đặt len đúng khoảng cách tới mép hố; BombDash tầm tối đa |
| Chướng ngại | Ống chui trần thấp x 3–10; mương khô x 6–8; hố gai x 14–16 (3 ô); hố gai x 22–25 (4 ô); tường 3 ô ở x = 29 |
| Kẻ địch / Vật phẩm | Không |
| Checkpoint | `(1,9)` |
| Cửa ra | `(31,6)` → P3 |

| Nhịp | Vị trí | Việc xảy ra | Người chơi học được |
|---|---|---|---|
| 1 | x 3–10 | Mương khô 3 ô nằm dưới trần thấp. Đặt len rồi nổ thì đụng trần. Phải: đặt len ở x = 4, **bước xuống bên phải** sang x = 5, kích nổ → bị hất ngang, đáp ở x = 10 | Đứng cạnh len thì bị hất ngang. Rơi xuống mương không chết, BombJump ra được (thành mương cao 2 ô) |
| 2 | x 12–18 | Hố gai 3 ô. Len ở x = 12, Mướp ở x = 13 → đáp x = 18 | Dùng BombDash khi có rủi ro thật |
| 3 | x 20–26 | Hố gai 4 ô. Len phải ở đúng x = 20, Mướp ở mép x = 21 → đáp x = 26 | Vị trí đặt len quyết định điểm rơi |
| 4 | x = 28 → x 29–31 | BombJump lên bậc 3 ô | Ôn lại, hạ nhịp trước khi sang phòng |

Lời giải thay thế: nhịp 2 có thể dư 1–2 ô (đặt len xa mép hơn vẫn qua). Nhịp 3 thì không — đó là bài kiểm tra.

Dẫn đường: hình vẽ nguệch ngoạc trên tường ở x = 2 (mèo đứng cạnh cuộn len, mũi tên ngang) — gợi ý duy nhất bằng hình, không chữ. Gai dùng màu tương phản mạnh nhất phòng *(GDD 5.1)*.

Rủi ro: nhịp 3 đang dùng đúng tầm tối đa `D − 1 = 4 ô`. Nếu playtest thấy người chơi chết > 3 lần ở đây, thu hố còn 3 ô và chuyển bài kiểm tra 4 ô sang P6.

### P3 — Bể Lắng *(Vận dụng)*

```
     01234567890123456789012345678901
  0  ################################
  1  #.............#...............##
  2  #.............#...............##
  3  #.............#...............##
  4  ..............#...............##
  5  ..............#...............##
  6  SC............#...............##
  7  ####..........#...............##
  8  ####..........#...............##
  9  ####..........#...............##
 10  ####..........#.....~~~.......##
 11  ####..........D....######.....D.
 12  ####..........D...............D.
 13  ####.~~~~.....D...............D>
 14  ###########x==##############x=##
 15  ################################
 16  ################################
 17  ################################
```

| Mục | Nội dung |
|---|---|
| Kỹ năng dạy | Len ướt; đẩy len; Khe nối; Cửa điện |
| Kỹ năng kiểm tra | Đưa len ướt từ tầng trên xuống tầng dưới |
| Chướng ngại | Vũng nước x 5–8; Khe nối `(11,14)`; Cửa điện 1 ở x = 14; sàn treo x 19–24 có khay nước x 20–22; Khe nối `(28,14)`; Cửa điện 2 ở x = 30. **Không gai** |
| Kẻ địch / Vật phẩm | Không |
| Checkpoint | `(1,6)` |
| Cửa ra | `(31,13)` → P4 |

| Nhịp | Vị trí | Việc xảy ra | Người chơi học được |
|---|---|---|---|
| 1 | x 4–14 | Rơi xuống bể. Cửa 1 đóng; dây điện trên sàn dẫn từ cửa về một ô song sắt. Đặt len trong vũng → len đổi màu, nhỏ giọt. Bước xuống bên trái, đi phải húc len → len trượt, lọt vào Khe nối → tia điện chạy theo dây → cửa mở. Đi qua cửa | Nước làm len ướt; len ướt nối mạch; len đẩy được |
| 1b | x 15–18 | Cần len để leo tiếp → kích nổ từ xa → cửa 1 đóng lại sau lưng | Mạch chỉ kín khi len còn đó; len luôn lấy lại được |
| 2 | x 18–30 | Cửa 2 đóng, Khe nối 2 ở tầng dưới, nhưng nước chỉ có trên sàn treo. BombJump từ x = 18 lên sàn treo. Đặt len trong khay nước, bước xuống trái, đẩy len sang phải → len rơi khỏi mép xuống `(25,13)`. Mướp nhảy xuống theo, bước xuống bên trái len (vào gầm sàn treo), đẩy tiếp → len lọt Khe nối 2 → cửa 2 mở | Len ướt giữ trạng thái ướt cho tới khi nổ; len rơi theo trọng lực |

Lời giải thay thế nhịp 1: đặt len khô ngoài vũng rồi đẩy xuyên qua vũng — len vẫn ướt theo R4. Hợp lệ.

Đường tắt bị chặn: len ướt từ vũng của nhịp 1 không mang sang nhịp 2 được, vì đẩy tới sẽ lọt vào Khe nối 1.

Thử sai an toàn: đẩy len khô vào khe → "tịt". Kích nổ trước khi qua cửa → cửa đóng, làm lại. Không có trạng thái kẹt.

### P4 — Hành Lang Chuột *(Vận dụng)*

```
     01234567890123456789012345678901
  0  ################################
  1  #......########....#########...#
  2  #......########....#########...#
  3  #......########....#########...#
  4  #......########....#########...#
  5  #......########....#########...#
  6  #......########....#########...#
  7  #......########....#########...#
  8  #......########....#########....
  9  #......########....#########....
 10  #......########....#########...>
 11  .......########....#########.###
 12  .............................###
 13  SC~~....~~R~~~......~~~~R~~..###
 14  #####x==########x===############
 15  ################################
 16  ################################
 17  ################################
```

| Mục | Nội dung |
|---|---|
| Kỹ năng dạy | Chuột thợ chặn đường; xung điện làm Chuột Stunned; chạy qua trong `T_stun` |
| Kỹ năng kiểm tra | Canh nhịp tuần của Chuột; đặt len ngay trong vũng của Chuột |
| Chướng ngại | Hai ống chui trần thấp (x 7–14 và x 19–27); tường 3 ô ở x = 29. **Không gai** |
| Kẻ địch | Chuột 1: tuần x 8–13 (luôn trong nước). Chuột 2: tuần x 20–26 (luôn trong nước) |
| Vật phẩm | Không |
| Checkpoint | `(1,13)` |
| Cửa ra | `(31,10)` → P5 |

| Nhịp | Vị trí | Việc xảy ra | Người chơi học được |
|---|---|---|---|
| 1 | x 1–15 | Lần đầu vào phòng: Chuột 1 chạy tới đầu ống, **Gnaw** đứt dây (hoạt cảnh ngắn, tia lửa), rồi tuần tiếp. Mướp đi vào thì bị húc lùi. Vũng nhỏ x 2–3 → đặt len (ướt) ở x = 3, bước xuống trái, đẩy vào Khe nối `(5,14)` → xung điện → Chuột 1 choáng → chạy xuyên qua | Chuột không giết, chỉ chặn. Điện + nước = Chuột choáng |
| 2 | x 15–28 | Không có vũng riêng. Nước duy nhất là vũng của Chuột 2. Chờ Chuột đi xa → vào mép vũng x = 20, đặt len, bước xuống **bên phải** (x = 21), đẩy len **sang trái** → len trượt qua x 19–17, lọt Khe nối `(16,14)` → xung → chạy qua | Phải vào vùng nguy hiểm để lấy thứ mình cần; đẩy len được cả hai chiều |
| 3 | x = 28 → x 29–31 | Kích nổ từ xa thu hồi len, BombJump lên bậc 3 ô | Ôn lại |

Kiểm tra thời gian (với `T_stun` = 5 s):

| Nhịp | Quãng chạy sau xung | Thời gian cần | Dư |
|---|---|---|---|
| 1 | x = 4 → x = 15: 11 ô | 11 ÷ 4,5 ≈ 2,4 s | ~2,6 s |
| 2 | x = 17 → x = 28: 11 ô | ≈ 2,4 s | ~2,6 s |

Lời giải thay thế: không có đường vòng qua Chuột (trần thấp). Nhịp 2 có thể đặt len ở bất kỳ ô nào trong vũng miễn kịp đẩy ra trước khi Chuột quay lại.

Thất bại: bị Chuột húc khi đang đặt len → lùi 1 ô, làm lại. Không chết được trong phòng này.

### P5 — Trạm Lọc *(Thử thách cao trào)*

```
     01234567890123456789012345678901
  0  ################################
  1  #...................#####......#
  2  #...................#####......#
  3  #...................#####......#
  4  #...................#####......#
  5  #...................#####......#
  6  #...................#####......#
  7  #............C......#####......#
  8  ...........#####....#####......#
  9  ...........#####....#####......#
 10  SC.........#####....#####......#
 11  ####...###.#####....#####.......
 12  ####...###.#####................
 13  ####^^^###^#####~~..~~R~~......>
 14  ###################x=######...##
 15  ###########################^^^##
 16  ################################
 17  ################################
```

| Mục | Nội dung |
|---|---|
| Kỹ năng kiểm tra | A: BombDash đáp lên trụ hẹp; BombJump lệch ngang qua gai. B: giật Chuột → thu hồi len khi đang chạy → BombDash qua hố gai trước khi Chuột tỉnh |
| Chướng ngại | Hố gai x 4–6; trụ x 7–9; khe gai x = 10; bậc 3 ô; ống chui x 20–24; hố gai x 27–29 |
| Kẻ địch | Chuột: tuần x 20–26 (x 25–26 là sàn khô — đứng đó thì xung không trúng) |
| Vật phẩm | Không |
| Checkpoint | `(1,10)` và **giữa phòng `(13,7)`** — ngay trước phần B |
| Cửa ra | `(31,13)` → P6 |

Phần A — x 0–15:

| Nhịp | Việc xảy ra |
|---|---|
| A1 | Len ở x = 2, Mướp ở x = 3, BombDash → đáp x = 8 trên trụ rộng 3 ô |
| A2 | Đứng mép phải trụ (x = 9), đặt len, BombJump: đỉnh ở hàng 6, lái phải 2 ô → đáp `(11,7)` |
| — | Chạm checkpoint giữa phòng. Nhịp nghỉ: từ trên cao nhìn thấy toàn bộ phần B bên dưới |

Phần B — x 16–31 (Biến tấu):

| Bước | Việc xảy ra | Thời điểm |
|---|---|---|
| B1 | Nhảy xuống, rơi vào vũng x 16–17. Đặt len ở x = 17 (ướt), bước xuống trái, đẩy vào Khe nối `(19,14)` **khi Chuột đang ở trong nước** | t = 0 (xung) |
| B2 | Chạy xuyên ống chui qua Chuột đang choáng. **Vừa chạy vừa kích nổ** để thu hồi len | nổ trước t ≈ 0,7 s |
| B3 | Tới x = 25: đặt len. Bước sang x = 26. Kích nổ → BombDash qua hố gai x 27–29, đáp x ≥ 30 | t ≈ 1,6 → 2,5 s |
| — | Nếu chậm: Chuột tỉnh ở t = 5 s, đi tới và húc Mướp — có thể xuống hố gai | |

Đây là lần đầu Chuột gây chết gián tiếp. Điều này hợp lệ vì người chơi đã gặp Chuột hai lần trong P4 mà không có gai.

Lời giải thay thế: (1) sau khi qua ống, đứng yên ở x 25–26 chờ Chuột tỉnh rồi mới làm là sai — Chuột sẽ tới húc; nhưng người chơi có thể quay lại đầu ống giật lần hai. (2) Đứng ngay cạnh Khe nối rồi kích nổ để BombDash bằng chính cuộn len trong khe — phụ thuộc vào cách vùng nổ tương tác với len nằm chìm; cần quyết định (mục 9).

### P6 — Buồng Bơm Chính *(Thử thách cao trào — phòng kết)*

```
     01234567890123456789012345678901
  0  #############>##################
  1  #...........#.#................#
  2  #...........#.#................#
  3  #...........#.#................#
  4  #...........#.#................#
  5  #...........#.#................#
  6  #...........#.#................#
  7  #...........#.#................#
  8  #...........#H#................#
  9  #...........#..................#
 10  #...........#....~~.........F..#
 11  .............u=x#####....#######
 12  .............########....#######
 13  SC......C~~...~~R~~~.....#######
 14  ####....####x=##################
 15  ####^^^^########################
 16  ################################
 17  ################################
```

| Mục | Nội dung |
|---|---|
| Kỹ năng kiểm tra | Toàn bộ Tầng 1, rồi **luật FIFO với 2 slot** |
| Chướng ngại | Hố gai 4 ô x 4–7; ống chui cao 1 ô x 13–20; tháp cá cao 3 ô; sàn trên x 13–20 có vũng, Khe nối, Bệ phóng, Cửa sập |
| Kẻ địch | Chuột: tuần x 13–20 (x = 13 và x = 20 khô) |
| Vật phẩm | **Cá Khô Vàng** `(28,10)` → mở vĩnh viễn slot 2 *(GDD 2, 4.4)* |
| Checkpoint | `(1,13)`; giữa phòng `(8,13)`; khi nhặt Cá |
| Cửa ra | Ống thoát `(13,0)` — bay lên qua Cửa sập `(13,8)` |
| Âm nhạc | Bật lớp nhạc căng khi qua cửa vào *(GDD 5.3)*; tắt lớp căng khi nhặt Cá; nổi lại khi Cửa sập mở |

Đoạn 1 — với 1 slot:

| Bước | Việc xảy ra |
|---|---|
| 1 | BombDash qua hố gai 4 ô: len ở x = 2, Mướp ở x = 3 → đáp x = 8, chạm checkpoint |
| 2 | Vũng x 9–10: đặt len ở x = 10, bước xuống trái, đẩy vào Khe nối `(12,14)` khi Chuột trong nước → xung |
| 3 | Chạy xuyên ống chui x 13–20 tới x = 21: 10 ô ≈ 2,2 s (trong 5 s) |
| 4 | Kích nổ từ xa, BombJump từ x 21–24 lên tháp cá (bậc 3 ô) |
| 5 | Nhặt Cá Khô Vàng. Nhạc dịu, UI hiện slot thứ hai. **Nhịp nghỉ + phần thưởng sau đỉnh** |

Đoạn 2 — câu đố FIFO với 2 slot (không gai):

Tình huống: ống thoát bị Cửa sập chắn. Mở Cửa sập cần một cuộn len ướt nằm trong Khe nối `(15,11)`. Bay lên ống cần một cuộn len nổ dưới chân tại Bệ phóng `(13,11)`. Hai việc phải xảy ra **cùng lúc** → cần 2 cuộn → và cuộn đặt trước nổ trước.

| Bước | Việc xảy ra |
|---|---|
| 6 | Từ tháp cá sang sàn trên: BombDash sang trái (len x = 26, Mướp x = 25 → đáp x = 20). Hoặc dễ hơn: nhảy xuống, BombJump từ x = 21 rồi lái trái 1 ô |
| 7 | Đi tới Bệ phóng, rơi vào hốc, **đặt len #1** → nóc len ngang mặt sàn |
| 8 | Quay lại vũng x 17–18, **đặt len #2** (ướt) ở x = 17, bước xuống phải, đẩy sang trái → lọt Khe nối → Cửa sập mở |
| 9 | Đi về đứng trên len #1, kích nổ → #1 nổ trước (FIFO) → BombJump xuyên Cửa sập đang mở → vào ống thoát → **hết Khu 1** |

Làm sai thứ tự (len ướt trước, len bệ phóng sau): kích nổ → len ướt nổ trước → Cửa sập đóng sầm → cú nổ thứ hai đập Mướp vào cửa đóng. Không chết, không kẹt, và người chơi thấy tận mắt luật FIFO. Nhãn #1/#2 trên len và trên UI *(GDD 5.2)* là gợi ý.

Vì sao 1 slot không giải được: cùng một cuộn len không thể vừa nằm trong Khe nối vừa nổ dưới chân. Người chơi có thể lên sàn trên từ trước khi lấy Cá (bằng BombJump từ x = 21), thấy Cửa sập và Bệ phóng, chưa giải được — rồi quay lại khi có slot 2. Đây là khoảnh khắc "metroidbrainia" nhỏ của bản MVP.

Kiểm tra hình học cú bay cuối: Mướp đứng ở hàng 10 trên nóc len #1; đỉnh = 10 − 3 = hàng 7; Cửa sập ở hàng 8 → vượt qua 1 ô. Sát. Nếu `J` đo thực tế < 3 thì hạ Cửa sập xuống 1 hàng.

## 7. Ảnh hưởng tới hệ thống khác

| Hệ thống | Việc phát sinh |
|---|---|
| Tileset *(GDD 5.2)* | Thêm: Khe nối song sắt, sàn có dây điện, Cửa điện (đóng/mở), Cửa sập, Bệ phóng (viền sọc cảnh báo), khay nước trên sàn treo, hình vẽ tường gợi ý BombDash |
| Hệ luật *(GDD 6.2)* | R5 cần nói rõ "len WET **nằm trong** Khe nối". R6 phát theo xung (L2). Thêm luật Cửa điện/Cửa sập nghe `CircuitClosed` và sự kiện mạch hở (GDD 6.3 chưa có `CircuitOpened`) |
| Chuột thợ *(GDD 6.1)* | Thêm va chạm đẩy lùi; mất va chạm khi Stunned; vùng tuần theo từng phòng; Gnaw ở P4 là hoạt cảnh một lần |
| YarnManager | Phòng 6 mở slot 2 qua `ItemCollected`; nhãn #1/#2 phải rõ ở đoạn kết |
| RoomManager | Checkpoint giữa phòng (P5, P6); checkpoint khi nhặt Cá; camera cần cuộn dọc nếu viewport cao 11,25 ô |
| Công cụ State Space Search *(GDD 6.5)* | `levels/maps.json` có thể làm đầu vào. Trạng thái cần thêm: len trong khe, cửa mở/đóng, đồng hồ Stunned |

## 8. Thứ tự dựng & playtest

1. Dựng phòng test metrics, đo `J`, `D`, độ lệch air steering. Sửa bảng mục 2.
2. Greybox P1 → P2 bằng tile một màu. Tự chơi 3 lượt.
3. Code Khe nối + Cửa điện, greybox P3. Rồi Chuột, greybox P4.
4. Greybox P5, P6. Một người chưa biết game chơi thử, **không gợi ý**. Ghi: chỗ chết, chỗ đứng lại > 20 s, chỗ làm sai luật.
5. Chỉ vẽ art sau khi 6 phòng qua được bước 4.

Tiêu chí đạt cho bản greybox:

| Tiêu chí | Ngưỡng |
|---|---|
| Người chơi mới hoàn thành Khu 1 | 10–15 phút |
| Số lần chết trung bình mỗi phòng | P2 ≤ 3, P5 ≤ 5, P6 ≤ 4; P1, P3, P4 = 0 |
| Tự phát hiện BombDash ở P2 nhịp 1 | ≤ 60 s, không cần ai nhắc |
| Giải câu đố FIFO ở P6 | ≤ 3 phút |
| Trạng thái kẹt (phải thoát game) | 0 |

## 9. Câu hỏi mở / Rủi ro

Mâu thuẫn trong GDD cần nhóm chốt:

| # | Mâu thuẫn | LDD này đang theo |
|---|---|---|
| M1 | Cá Khô Vàng: "phòng 5 hoặc 6" (GDD 4.4) ↔ "Phòng 6" (GDD 1, 2, 4.2) | Phòng 6 |
| M2 | Checkpoint: "đầu phòng" (GDD 3.5) ↔ "cuối mỗi phòng" (GDD 4.4) | Nắp cống ở ranh giới hai phòng + 2 nắp giữa phòng (L8) |
| M3 | Kích thước phòng: "2–3 màn hình" (GDD 3.5) ↔ "1,5–2 màn hình, ~32 × 18 ô" (GDD 4.3) | 32 × 18 ô |
| M4 | "Camera2D cuộn ngang" (GDD 3.5) ↔ phòng cao 18 ô | Giả định viewport 20 × 11,25 ô, camera cuộn cả dọc trong giới hạn phòng |

Câu hỏi mở:

1. **Metrics `J`, `D`, air steering chưa có số thật.** Đây là rủi ro lớn nhất: mọi khoảng cách trong 6 sơ đồ dựa vào chúng.
2. Luật L1–L8 đều là đề xuất. Quan trọng nhất là L1 (Khe nối song sắt) và L2 (điện theo xung) — toàn bộ P3–P6 dựa vào đó.
3. Len nằm chìm trong Khe nối có hất được Mướp đứng cạnh không? (ảnh hưởng lời giải thay thế ở P5-B)
4. Đặt len khi đang đứng trên ô Khe nối trống thì sao? Đề xuất: len lọt luôn xuống khe.
5. Đặt len dưới trần thấp không đủ chỗ thì bị từ chối hay Mướp bị ép? Đề xuất: từ chối, có âm báo.
6. Hitbox Mướp có vừa ống chui cao 1 ô ở P6 không? Nếu không, đổi tấm sàn P6 thành dày 1 ô và ống cao 2 ô.
7. Dive (bị hất xuống) không được dùng trong Khu 1 — với 1 slot gần như không dựng được tình huống. Có cần một chỗ giới thiệu không, hay để Khu 2?
8. GDD 2 nhắc "phá được vật cản" nhưng chưa có vật thể nào phá được. LDD này không dùng. Có muốn thêm vào Khu 1 không?
9. P2 nhịp 3 và P6 bước 1 dùng tầm BombDash tối đa. Nếu vật lý có sai số theo khung hình, phải nới 1 ô.

**[Ngoài phạm vi]** — ghi lại để dùng sau:

- Double Air Jump (chồng 2 len, nổ #1 rồi nổ #2 trên không) làm bí mật trong ống thoát P6, dẫn sang Khu 2.
- Quay lại P1–P5 với 2 slot để lấy vật phẩm ẩn.
- Cửa hẹn giờ, công tắc, len trượt kích công tắc (Tầng 3).
