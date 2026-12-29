# Task 3.1 · Ma trận quyền của hai tài khoản

**Nhóm 10 · Seminar 11**  |  VT3 thực hiện  |  VT4 review

> Theo [đề cương VT1](https://github.com/HoangLongNha/SQL-Server-Audit/blob/8819977252b4ba0555547cedc3329490fea20733/report/DE_CUONG.md). Thiết kế phục vụ chạy thử và mục 3.2 của báo cáo. Kết quả thực tế sẽ được kiểm tra ở task 3.2.

## 1. Quyền trên `SupermarketAuditDB.dbo.SanPham`

Cả hai tài khoản được xem giá. Chỉ quản lý được sửa giá. Quyền cấp qua role ở cấp bảng, giữ nguyên cho hai cấu hình Audit A và B.

| SQL Login / user | Role trong CSDL | SELECT | UPDATE |
| --- | --- | --- | --- |
| QuanLy | rl_QuanLy | GRANT | GRANT |
| NhanVien | rl_NhanVien | GRANT | DENY |

MaSP = 1 là dòng thử để kiểm tra cột Gia. Quyền trong bảng trên áp dụng cho toàn bộ dbo.SanPham.

## 2. Kết quả dự kiến và tiêu chí kiểm chứng

Thực hiện theo thứ tự T1 → T2 → T3 → T4 trên `MaSP = 1`.

| Bước | Yêu cầu | Kết quả dự kiến | Cách kiểm chứng |
| --- | --- | --- | --- |
| T1 | QuanLy · SELECT Gia | Đọc được một dòng có giá 100000.00. | Trong Results, đối chiếu đúng một dòng với giá gốc sau khi bảo trì đặt lại giá. |
| T2 | QuanLy · UPDATE Gia | Cập nhật được một dòng lên 120000.00. | Kiểm tra Messages báo một dòng bị tác động. Sau khi lệnh tự commit, đối chiếu với T3. |
| T3 | NhanVien · SELECT Gia | Đọc được một dòng có giá 120000.00. | Kiểm tra Results từ phiên NhanVien. Giá phải khớp với giá QuanLy vừa cập nhật ở T2. |
| T4 | NhanVien · UPDATE Gia | Thử đặt 130000.00. SQL Server từ chối quyền UPDATE. | Đối chiếu lỗi quyền trên dbo.SanPham (dự kiến Msg 229). Phiên bảo trì đọc lại giá 120000.00 trước khi reset. |

## 3. Điều kiện kiểm tra

- **Kết nối.** Dùng hai kết nối SQL Server Authentication riêng trên cùng instance hỗ trợ Mixed Mode. Mỗi SQL Login ánh xạ tới một database user cùng tên. Đối chiếu ORIGINAL_LOGIN(), USER_NAME() và hai mã phiên @@SPID khác nhau.
- **Quyền hiệu lực.** Kiểm tra đúng thành viên role. Cả hai tài khoản không thuộc sysadmin, db_owner hay nhóm quyền rộng. NhanVien không được cấp UPDATE riêng trên cột nào, kể cả Gia.
- **Bảo trì.** Kết nối quản trị thứ ba nằm ngoài phạm vi Audit của hai user thử. Trước T1, đặt lại giá 100000.00. Sau T4, xác minh giá trước khi bắt đầu vòng mới.

Căn cứ theo [Shared Contracts](https://app.notion.com/p/Shared-Contracts-M-i-tr-ng-v-l-c-4329cc1ed39081498d35c8877bd4b3f1?pvs=24) và [thẻ 3.1 trên Notion](https://app.notion.com/p/41c9cc1ed39081fa9ae9f0fc1cb1372d?v=41c9cc1ed3908182b888000c1d3dfa66&p=41c9cc1ed39081369e71e35a430a292c&pm=s). AI hỗ trợ biên soạn tài liệu.
