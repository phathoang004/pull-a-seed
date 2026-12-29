# ZoneHub - Pull a Seed (bản thử nghiệm 1.7.2)

Script tự farm cho game **Pull a Seed** trên Roblox. Không cần key.

> **Lưu ý:** dùng script là trái luật Roblox, tài khoản có thể bị khóa. Nên dùng acc phụ.

## Cách chạy

1. Vào game Pull a Seed, đợi vườn hiện ra.
2. Dán lệnh này vào executor rồi chạy:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/phathoang004/pull-a-seed/main/PullASeed/PullASeed.lua"))()
```

3. Ở tab **Tổng quan** (hình ngôi nhà), gạt **BẬT FARM**.

Bấm nút tròn trên đỉnh màn hình hoặc phím Ctrl phải để ẩn/hiện menu.

## Tự làm khi bật FARM

- Mua hạt, trồng, tưới, nhổ. Giữ cây ra nhiều tiền, bán cây còn lại.
- Mở thêm hố, ô vườn và nâng xô nước bằng xu trong game, không dùng Robux.
- Tự chỉnh thông số theo độ giàu của vườn.
- Ra bãi cỏ làm sự kiện thời tiết để lấy trái (công tắc **Sự kiện thời tiết**).

Quà hằng ngày, Bloom Pass và chống AFK chạy cả khi FARM tắt.

## Tắt sẵn, tự bật nếu cần

| Chức năng | Ở tab | Lưu ý |
|---|---|---|
| Cho cây ăn trái | Sự kiện | Cho ăn là mất trái |
| Trồng / dọn hạt Gen | Trồng cây | Trồng là mất hạt |
| Bán cả túi mỗi phút | Trồng cây | Bán mọi cây chưa khóa. Game chỉ tự giữ Mythic, Secret, Prismatic |
| Mua và ấp trứng, bán pet rác | Trứng, pet | |
| Uống thuốc | Tiện ích | |
| Nhiệm vụ Zeph | Tổng quan | Chưa thử trong game thật |

## Chưa chắc chắn

- Mới thử trên executor Volt.
- Mới gặp 4 loại sự kiện: Gale, Fireflies, Sunflare, Frost. Loại khác có thể không làm được, khi đó hub tự bỏ qua.

## Báo lỗi

Gửi kèm tên executor, ảnh menu và các dòng có chữ `[PullASeed]` trong console (F9).
