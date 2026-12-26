# VT3 · Tài khoản, ma trận và kiểm thử quyền

[Ma trận 3.1](../docs/VT3_ma_tran_quyen.md) · [Chạy và ghi sổ 3.1b–3.3b](../experiments/README.md) · [Bản thảo 3.4](../report/muc_3_2_3_3_VT3.md)

## Ba kết nối trên cùng lab

| Phiên | Xác thực và vai trò | Phạm vi |
| --- | --- | --- |
| BT | Tài khoản bảo trì được phân công, nằm ngoài hai danh tính thử | Quản lý login, user, role, quyền, reset, kiểm tra và đọc trạng thái nếu có quyền |
| QL | SQL Server Authentication với `QuanLy`, user `QuanLy`, role `rl_QuanLy` | T1 đọc, T2 cập nhật |
| NV | SQL Server Authentication với `NhanVien`, user `NhanVien`, role `rl_NhanVien` | T3 đọc, T4 thử cập nhật |

Dùng lab riêng được phép. BT cần đủ quyền cho đúng bước, bao gồm quyền tạo login khi cần. QL và NV chỉ giữ role nghiệp vụ tương ứng cùng vai trò mặc định. Không dùng `EXECUTE AS` để thay hai kết nối.

## Dựng quyền trước lượt 3.2

1. Xác nhận VT2 đã bàn giao bảng và dòng mẫu. [PR #2 của VT2](https://github.com/HoangLongNha/SQL-Server-Audit/pull/2) có mã dựng lại và dữ liệu. **Script 01 của VT2 xóa CSDL cùng tên, 02 nạp lại dữ liệu.** Không chạy chúng trên CSDL cần giữ. Tệp khung trên `main` chưa tạo được dữ liệu.
2. BT chạy [00_preflight.sql](checks/00_preflight.sql) và [00_check_product.sql](checks/00_check_product.sql) trong SSMS. Lưu máy, build, edition, kết quả Mixed Mode (`ChiWindows=0`), SPID và UTC. Nếu sai instance, tên trùng chưa rõ nguồn, thiếu quyền hoặc Windows-only thì dừng. Chỉ quản trị viên lab quyết định [cấu hình xác thực và khởi động lại dịch vụ](https://learn.microsoft.com/en-us/sql/database-engine/configure-windows/change-server-authentication-mode?view=sql-server-ver16).
3. Nếu là lab mới, mở **Object Explorer → Security → Logins → New Login** hai lần. Chọn SQL Server authentication. Dùng hai mật khẩu riêng do quản trị viên cấp, giữ chính sách mật khẩu, database mặc định master, không thêm Server Roles, chưa tích User Mapping. Đổi mật khẩu ở lần đăng nhập đầu nếu được yêu cầu. Nếu đã có hai login dành riêng cho lab, kiểm tra trước khi tái sử dụng. Một cách khác là dùng hai biến cục bộ trong [01_create_users.sql](01_create_users.sql) theo chú thích đầu tệp chỉ khi chưa có login. Không lưu bí mật trên đĩa hay trong ảnh.
4. BT chạy [01_create_users.sql](01_create_users.sql) một lần. Script tạo hai user và role trong transaction, từ chối tên trùng và quyền rộng. Nếu user/role đã có, rà ánh xạ trước, không xóa để chạy lại.
5. BT chạy [02_grant_permissions.sql](02_grant_permissions.sql). Lưu hai lưới membership và quyền. Phải thấy đúng hai cặp và bốn thiết lập cấp bảng. Rà quyền cấp cột, đặc biệt UPDATE của NV, theo [DENY trên đối tượng](https://learn.microsoft.com/en-us/sql/t-sql/statements/deny-object-permissions-transact-sql?view=sql-server-ver16).
6. Mở hai kết nối thật đến cùng máy bằng QL và NV. Chạy [03_test_permissions.sql](03_test_permissions.sql) trên từng phiên. So `LoginGoc`, `LoginHienTai` và `TenUser`. So ba SPID khác nhau. QL dự kiến `DuocDoc/DuocSua/SuaGia=1/1/1`. NV dự kiến `1/0/0` và không có cột nào được UPDATE. `NULL` hoặc lỗi là chưa xác minh. Phải giải quyết trước khi chạy tiếp.
7. VT4 xác nhận hai Audit chưa thu bằng [verify_audits.sql](checks/verify_audits.sql). Chạy **đúng một vòng** theo [lượt 3.2](../experiments/README.md#thu-quyen), lưu ngoài pilot/formal. Nếu reconnect khi chạy Python thì lưu `sessions.csv` của chính lần chạy đó.
8. BT có thể đối chiếu bộ seed của PR #2 bằng [compare_vt2.sql](checks/compare_vt2.sql) sau reset, trước formal. Kiểm số dòng, dấu kiểm và ràng buộc. Chỉ báo số thực của chính lab chạy thử.

## Bàn giao VT4

Ảnh hoặc bản xuất membership, quyền hai phiên, sổ bốn hàng, lỗi T4, lần đọc giá bằng BT và thông tin môi trường. Giữ bản gốc riêng. Che mật khẩu, tên máy nội bộ và định danh cá nhân trong bản chia sẻ. Không đính kèm sổ minh họa làm kết quả 3.2.
