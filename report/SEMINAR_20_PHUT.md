# Nội dung trình bày Seminar 11 (20 phút)

| Mốc | Người trình bày | Nội dung cần trình bày |
| --- | --- | --- |
| 00:00–03:00 | VT1 | Mở bằng lần nhân viên thử đặt giá 130000.00. Nêu cách kiểm được lần thử bị từ chối, rồi đặt câu hỏi về phần nhật ký ghi thêm khi bật SELECT. |
| 03:00–07:00 | VT4 | Giải thích luồng từ Database Audit Specification đến Server Audit và tệp. Chỉ ra A và B dùng chung bảng, user, đích FILE. Giải thích `succeeded` ở mức kiểm tra quyền. |
| 07:00–11:00 | VT2 và VT3 | VT2 trình bày lược đồ, dữ liệu và môi trường đã dùng. VT3 trình bày ma trận quyền, bốn lệnh và cách giữ cùng trạng thái đầu mỗi vòng. |
| 11:00–17:00 | VT3, VT4, VT1 | Chạy một vòng demo. VT3 cho thấy lỗi T4 và giá đọc lại. VT4 mở bản ghi và tọa độ tệp. VT1 chiếu bảng thực đo formal, chỉ ra T1/T3 và chênh lệch sự kiện, byte. |
| 17:00–20:00 | VT1 | Trả lời hai câu hỏi từ kết quả chính thức, nêu khi nào cần ghi thêm lượt đọc và giới hạn của số liệu. |

## Demo một vòng

1. VT4 chuẩn bị thư mục demo riêng; VT3 mở sẵn ba kết nối, reset giá về 100000.00 từ kết nối bảo trì.
2. Quản lý đọc giá và đặt 120000.00. Nhân viên đọc 120000.00 rồi thử đặt 130000.00. Chỉ rõ lỗi quyền và lần đọc lại từ kết nối bảo trì.
3. Dừng Audit rồi mở bản ghi T4 bằng truy vấn đã điền đường dẫn của lượt demo. Trỏ đúng `UPDATE`, `NhanVien`, SPID, UTC, `succeeded` và tên tệp/offset. Nếu máy lab có trục trặc, mở cặp ảnh lỗi và bản ghi đã lưu từ pilot đã xác minh.
4. Dùng bảng formal đã đối soát trong [Chương 4](BAO_CAO.md#chương-4-kết-quả-và-kết-luận) để trình bày số liệu. Hai lượt formal được đo ngoài giờ trình bày.

Khi tập chung, bấm thời gian theo bảng và thử mở tệp bằng chứng từ máy trình bày. Nhóm xác nhận buổi tập sau khi các phần VT2–VT4 và kết quả formal sẵn sàng.
