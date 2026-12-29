# ZoneHub - Build an AI (bản thử nghiệm 0.19)

Script tự farm cho game **Build an AI** trên Roblox. Không cần key.

> **Lưu ý:** dùng script là trái luật Roblox, tài khoản có thể bị khóa. Nên dùng acc phụ.
> Ráp máy mới và nâng máy đã chạy được trong game thật nhưng còn mới, có thể còn lỗi.

## Cách chạy

1. Vào game Build an AI, đợi nhà của bạn hiện ra.
2. Dán lệnh này vào executor rồi chạy:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/phathoang004/pull-a-seed/main/BuildAnAI/BuildAnAI.lua"))()
```

3. Ở tab **Home** (hình ngôi nhà), gạt **BẬT FARM**. Chỉ cần gạt một lần, lần sau chạy hub là nó tự farm tiếp.

## Treo máy (mới, phần tự vào lại chưa thử trong game thật)

- Rớt mạng, bị đẩy ra vì đứng yên hoặc server đóng thì hub tự vào lại game và farm tiếp. Executor phải có `queue_on_teleport`.
- Bị game đuổi (kick), bị cấm hoặc tài khoản đang mở ở máy khác thì hub không tự vào lại.
- Muốn dừng hẳn thì tắt **BẬT FARM** hoặc bấm **Tắt hub**.
- Hub hiện tự chơi tới hết Hall 9. Khu sa mạc và trạm vũ trụ chưa làm.

Bấm nút tròn trên đỉnh màn hình hoặc phím Ctrl phải để ẩn/hiện menu.

## Tự làm khi bật FARM

- Huấn luyện đời AI kế tiếp, bật lại cầu dao khi có sự cố lúc thi.
- Bật lại máy đang tắt và cầu dao bị nhảy.
- Cắm dây điện, dây mạng còn hở vào ổ điện và router. Thiếu dây thì mua thêm từng sợi (6 đến 18 đô).
- Mở cửa ban công hoặc cửa garage khi máy sắp làm phòng quá nóng.
- Ký hợp đồng có lời và nhận tiền khi xong.
- Vào xưởng Santa mua máy, nâng máy, trả lời thư, rung chuông, rồi về nhà.
- Làm nhiệm vụ Frost Pass hằng ngày (mới): mở thùng, mua và bán lại linh kiện rẻ, pha cà phê, treo đèn. Có tốn một ít tiền. Tắt ở nút **Tự làm nhiệm vụ**.

## Tự tối ưu tất cả (mới, bật sẵn)

Đi kèm **BẬT FARM**, không cần gạt từng nút. Hub tự mua món còn thiếu, ráp máy, nâng máy, gọi thợ điện, mua ở Frost Shop và chuyển nhà.

> **Chú ý:** hub cũng tự **bán** máy yếu và linh kiện dư để lấy chỗ cho máy mạnh hơn. Đồ giới hạn và đồ đã khóa luôn được giữ.
> Không muốn vậy thì tắt nút **Tự tối ưu tất cả** ở tab Farm, hub chỉ chạy những nút bạn tự bật.

Hub cũng tự tính huấn luyện có đáng không: nếu phải quá 10 giờ mới bù lại số tiền mất đi thì tạm dừng, có thêm máy sẽ chạy tiếp.

Tùy chỉnh thêm nếu muốn (để 0 là không giới hạn):

| Mục | Ở tab |
|---|---|
| Số máy tối đa, Hủy dàn đang ráp | Farm |
| Chỉ huấn luyện nếu hòa vốn trong bao nhiêu giờ | Farm |
| Luôn giữ lại bao nhiêu tiền | Shop |
| Không bán món đắt hơn bao nhiêu | Shop |
| Tự nhập code | Misc |

## Nhà 200 triệu, Hall 9 (mới, phần tủ nước chưa thử trong game thật)

Có 225 triệu thì hub tự chuyển sang Hall 9, để còn tiền gắn làm mát và mua tủ đầu tiên. Ở đó hub tự gọi thợ (làm mát mái, vòng nước, mở thêm khu tủ), mua tủ nước, ráp máy chủ nước rồi cắm điện, mạng và ống nước.

> **Chú ý:** máy thường không còn chỗ cắm ở Hall 9 sẽ bị bán, trừ đồ giới hạn và đồ đã khóa.
> Chưa muốn chuyển thì tắt **Tự tối ưu tất cả** và để **Tự chuyển nhà** tắt, rồi tự bật từng việc khác mà bạn muốn hub làm.

Thùng quà hằng ngày, Frost Pass và chống AFK chạy cả khi FARM tắt.

## Từng nút riêng

Các nút này tắt sẵn. Khi FARM và Tự tối ưu tất cả đang bật thì hub tự làm phần lớn việc ở đây, trừ mua đồ của Santa, tự xếp máy và tự mở thùng.

| Chức năng | Ở tab | Lưu ý |
|---|---|---|
| Tự ráp máy mới (thử nghiệm) | Farm | Chạy cả khi FARM tắt. Tốn nhiều tiền: mua cả dàn linh kiện, ráp, cắm dây rồi bật máy |
| Tự đặt bộ chia điện ở nhà kho (mới) | Farm | Đi kèm Tự cắm dây. Hết ổ thì mua thêm bộ chia 1.200 đô nếu bật Tự mua dây |
| Tự dựng tủ rack và máy chủ Corbel N4 (mới) | Farm | Đi kèm Tự ráp máy mới, từ nhà kho nhỏ. Đặt tủ, ráp máy chủ cho card loại tủ, đẩy lên ray, đi dây và bật máy |
| Tự đặt bộ chia mạng (mới) | Farm | Đi kèm Tự cắm dây. Router sắp hết cổng thì mua bộ chia mạng 60 đô nếu bật Tự mua dây |
| Tự chuyển nhà (mới) | Shop | Đủ tiền là chuyển. Mọi dây bị rút rồi hub cắm lại |
| Tự xếp máy thẳng hàng (mới) | Farm | Chỉ chọn chỗ dây tới được. Máy bị bê sẽ tắt khoảng một phút rồi được cắm lại.; dây không tới thì trả máy về chỗ cũ |
| Tự thay máy cũ (mới) | Farm | Đi kèm Tự ráp máy mới. Khi nhà hết chỗ, hết điện hoặc quá nóng thì bán cả máy yếu, kể cả linh kiện bên trong, để lấy chỗ cho máy chủ N4. Card giới hạn được tháo ra để lại trong nhà. Không bán máy đã khóa |
| Tự mua ở Frost Shop (mới) | Event | Tiêu Frostbytes, không dùng Robux |
| Mua đồ của Santa | Event | Dùng tiền của công ty |
| Tự nâng máy (thử nghiệm) | Shop | Tốn tiền: mua từng món card, RAM, nguồn, quạt rồi lắp vào máy đang có |
| Tự gọi thợ điện | Shop | Tốn tiền |
| Tự bán linh kiện dư (mới) | Shop | Bán là mất đồ. Bán card yếu hơn nửa card mạnh nhất đang lắp và mọi linh kiện thừa, cả món còn trong thùng. Giữ đồ giới hạn, đồ đã khóa, vỏ máy và đủ món để ráp thêm một dàn |
| Tự mở thùng, gấp thùng | Farm | Đồ trong thùng nằm ra sàn |

## Chưa làm được

- Dây điện bị lỏng lúc thi: script thử cắm lại, không được thì đưa bạn tới nơi.
- Máy đặt trên tủ rack ở nhà kho: bạn tự làm.

## Báo lỗi

Gửi kèm tên executor, ảnh menu và các dòng có chữ `[BuildAnAI]` trong console (F9).
