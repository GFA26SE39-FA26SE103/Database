# Manager · kịch bản kiểm thử Recommendation

**Chỉ dùng Initial cho DB demo được phép xóa toàn bộ dữ liệu.** Chọn đúng DB trong SSMS và chạy toàn bộ Demo/FA26SE103_Database_Initial_Schema.sql trong cùng cửa sổ. Không cần SQLCMD. File này đã gồm Manager top-up và V34, không phải chạy thêm file nào. Mặc định @ManagerDemo = 1 lấy ngày Việt Nam lúc reset. Đổi về 0 để dùng lại kịch bản 13/12/2026. DB cần giữ dữ liệu chỉ chạy V29 trên nền V28.

## Luồng chính

1. Đăng nhập Manager. Heatmap → Zone × Hour → Checkout 1, 18h. Chọn từ 6 ngày trước ngày reset đến hết ngày reset.
2. Mở Recommendations → Analyze, nguồn Events, LIVE. Cần cấu hình model trên backend. Dữ liệu giả lập được gắn fixture manager-demo trong metadata và mô phỏng luồng LIVE. Có 6 lần lúc 18h10 và 2 lần lúc 18h45.
3. Kiểm tra 8 mẫu bắt đầu sự kiện. Có 7 mẫu khớp Checkout 3 vì 1 giờ bị khuyết. Hàng đợi trung bình của các mẫu khớp là 8 so với 1. Một người có lịch và có chấm công. Hai quầy được bật trong cấu hình. Cần kiểm tra quầy có phục vụ trước khi điều hướng khách.
4. Checkout 1 → Accept → Schedule Floor Staff → chọn ngày trong tuần sau, Evening Shift → 1 người. Duyệt nhu cầu chưa tạo phân công.
5. Schedule → Suggest assignments → lưu nháp. Nếu chưa ai chỉnh lịch thì 140 lượt cơ bản và 1 lượt bổ sung. Kiểm tra Floor Staff tại Checkout 1 đúng ngày, đúng ca. Publish riêng thứ Tư dự kiến 21 lượt. Các ngày khác vẫn là nháp. Tuân thủ quy tắc báo trước 24h.
6. Phân biệt rõ đã duyệt, đã công bố và có chấm công. Chỉ dùng khoảng đã có check-in/out và phân khu hợp lệ làm bằng chứng chấm công. Chưa chứng minh nhân viên có mặt liên tục ở quầy hay giải pháp làm giảm ùn tắc.

## Đối chứng

- Beverage Aisle có một sự kiện nghiêm trọng. Kiểm tra đề xuất phòng ngừa, không mở xếp ca do thiếu lặp lại.
- Checkout 4 (17h) và Checkout 3 (13h, tuần trước) đông khi không có ai ở quầy dù có xếp ca: đề xuất kiểm tra quầy. Checkout 2 có người nhưng đông hơn Checkout 3: đề xuất hướng khách sang.
- Frozen Foods: lần trước đã Accept "Check the area more often", hôm reset là ngày xem lại, 6 → 7 báo cáo nên hiện "Still happening" và có đề xuất mới là bảo trì.
- General Merchandise có ùn tắc kéo dài. Household Aisle có báo cáo lặp lại và một báo cáo bị bác phải loại.
- Chọn khoảng 30–29 ngày trước reset để kiểm tra màn trống.
- Initial tạo một camera lịch sử không hoạt động. Các camera, ROI, tài khoản tạo thủ công và kết nối mobile cũ phải cấu hình lại sau reset.
- Seed sẵn 2 đề xuất đã Accept (Checkout 1, Frozen Foods). AI chỉ viết câu chữ; AI lỗi thì vẫn có đề xuất với câu chữ chuẩn. Không dùng dữ liệu này để đánh giá hiệu quả thực tế.
