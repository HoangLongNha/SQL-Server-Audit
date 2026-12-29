# Quy trình thử nghiệm

Đề cương đã duyệt theo xác nhận của VT1. Mỗi cấu hình chạy một vòng pilot. Formal đề xuất 100 vòng/cấu hình theo Notion. Dùng số vòng nhóm đã xác nhận khi thực thi và ghi cùng số cho A/B. Phép thử chỉ thay đổi phạm vi Audit. [Experiment Protocol](https://app.notion.com/p/4329cc1ed39081629f9ce25f597ac0d1)

## Chuẩn bị và pilot

1. VT2 dựng dữ liệu và thử reset giá `MaSP = 1` về 100000.00. VT3 xác minh quyền từ hai kết nối thật. VT4 kiểm thư mục và trạng thái Audit. Ghi môi trường theo [CONTRACTS.md](CONTRACTS.md).
2. VT4 bật A ở thư mục pilot. VT3 reset và chạy T1–T4 theo thứ tự, autocommit, với `WHERE MaSP = 1`. Lưu UTC, SPID, kết quả và lỗi. Kết nối bảo trì đọc lại giá sau T4.
3. VT4 dừng A, giữ tệp đã đóng và bàn giao mẫu T4 cùng lỗi/sổ. VT1 rà khớp bản ghi. Lặp một vòng cho B ở thư mục riêng, kiểm riêng hai lượt `SELECT` và thao tác bảo trì nằm ngoài phạm vi.
4. Chỉ chạy formal khi đã đối chiếu được T4 trong pilot và kiểm được việc tách dữ liệu pilot khỏi formal.

## Thu formal A và B

Các lệnh bật, dừng, kiểm đọc và lập manifest nằm trong [hướng dẫn VT4](FORMAL_READINESS.md).

1. Giữ cùng instance, build, dữ liệu, quyền, số vòng, câu lệnh, thứ tự và tùy chọn FILE. Cấp cùng `run_id` cho cặp A/B. Tắt cả hai cấu hình khi chuẩn bị và kiểm thư mục formal sạch.
2. Bật riêng A. VT3 lặp N vòng, reset từ kết nối bảo trì trước mỗi vòng, chạy bốn lệnh tuần tự, lưu sổ và giá sau T4. Giữ lỗi quyền T4 làm bằng chứng. Lỗi bất ngờ phải được ghi và rà soát trước khi dùng lượt đó.
3. VT4 dừng A, kiểm tệp đọc được, đo dung lượng sau khi chốt và bàn giao tệp, UTC, số byte. Xác nhận A đã đóng trước khi bật B. Lặp đúng quy trình cho B.
4. Với lượt chạy lại, lưu sự cố riêng và dùng thư mục mới. Chỉ dùng cặp formal có cùng điều kiện và đủ `4N` dòng sổ cho mỗi cấu hình.

## Ghép và đếm

1. VT1 chạy [analyze_audit.sql](../experiments/analyze_audit.sql) cho từng cấu hình formal. Đọc đúng danh sách tệp, giữ bản ghi trong khoảng UTC của lượt, lọc đối tượng và tài khoản thử. Gộp phân đoạn theo `sequence_group_id` và `sequence_number`.
2. Ghép tag với SPID, UTC, principal, đối tượng và hành động. Khi câu lệnh không có tag, dùng các trường còn lại trong cửa sổ UTC của thao tác. Nhiều ứng viên ưu tiên ngang nhau thì để chưa xác định. Kiểm kết quả quyền và kết quả thực thi riêng.
3. Sổ phải giúp tìm lại một T4 bằng lỗi phía nhân viên, giá xác minh, `file_name` và `audit_file_offset`. Kết quả quyền `succeeded=0` không tự cung cấp giá sau thử. [SQL Server Audit Records](https://learn.microsoft.com/en-us/sql/relational-databases/security/auditing/sql-server-audit-records?view=sql-server-ver16)
4. Báo cáo riêng số dòng Audit đọc được, sự kiện đã ghép, chưa ghép và số không gán được bước. Sự kiện kỳ vọng là `2N` cho A và `4N` cho B. Giải thích theo bằng chứng từng trường hợp thiếu, thừa hoặc mơ hồ.
5. VT4 lấy thuộc tính `Length` của mỗi tệp đã đóng (byte). VT1 cộng byte theo cấu hình, kiểm số tệp và tính `B − A`, `(B − A) / A × 100%` nếu A lớn hơn 0. Không gộp số pilot vào formal.
