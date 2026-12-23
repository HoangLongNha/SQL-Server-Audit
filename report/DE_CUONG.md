# Đề cương Seminar 11 · Nhóm 10

**Giám sát và ghi nhận hoạt động bằng SQL Server Audit**

Bản do VT1 tổng hợp từ đề cương Nhóm 10 và tài liệu dùng chung. Giảng viên đã duyệt đề cương theo xác nhận của VT1. Số vòng, quy mô dữ liệu và hình thức điều phối ghi theo phương án đề xuất trong tài liệu nhóm.

## 1. Tình huống và câu hỏi nghiên cứu

Một nhân viên siêu thị được xem giá sản phẩm nhưng không được sửa giá. Nhóm dùng lần sửa giá bị từ chối để kiểm tra có thể lần từ lỗi trên kết nối của nhân viên tới bản ghi Audit nào. Đây là tình huống đủ nhỏ để kiểm tra ba cơ chế trong cùng một kịch bản, gồm xác thực tài khoản, phân quyền trên bảng và kiểm toán thao tác.

1. Audit A có ghi nhận được lần `NhanVien` sửa giá bị từ chối không? Nhóm có thể ghép bản ghi với đúng thao tác T4 bằng trường nào và kiểm tra lại bằng chứng từ phía người dùng ra sao?
2. Với cùng số vòng T1–T4, khi B ghi thêm `SELECT`, nhóm truy vết thêm được thao tác nào? Số sự kiện đã ghép và tổng số byte của tệp A/B chênh bao nhiêu?

## 2. Lược đồ và dữ liệu

Dùng SQL Server 2022 Developer (16.x) làm môi trường dự kiến. CSDL `SupermarketAuditDB` gồm ba bảng. Mọi cột đều `NOT NULL`.

| Bảng | Cột | Ràng buộc |
| --- | --- | --- |
| `dbo.SanPham` | `MaSP INT`, `TenSP NVARCHAR(100)`, `Gia DECIMAL(12,2)`, `TonKho INT` | PK `MaSP`, giá và tồn kho không âm |
| `dbo.KhachHang` | `MaKH INT`, `TenKH NVARCHAR(100)` | PK `MaKH` |
| `dbo.HoaDon` | `MaHD INT`, `MaKH INT`, `MaSP INT`, `ThoiDiemUtc DATETIME2(0)`, `SoLuong INT`, `DonGia DECIMAL(12,2)` | PK `MaHD`, FK `MaKH → KhachHang` và `MaSP → SanPham`, số lượng dương và đơn giá không âm |

Lược đồ lab lấy bối cảnh từ các phân hệ [Kinh doanh](https://github.com/HoangLongNha/hqt-csdl-supermarket-abc/blob/main/docs/design/schema_KD.md), [Khách hàng](https://github.com/HoangLongNha/hqt-csdl-supermarket-abc/blob/main/sql/schema/schema_KH.sql) và [Đơn hàng](https://github.com/HoangLongNha/hqt-csdl-supermarket-abc/blob/main/docs/design/schema_DH.md). Mỗi hóa đơn lab chứa một mặt hàng. `HoaDon.DonGia` lưu đơn giá lúc lập hóa đơn. Phép thử chỉ tác động đến giá hiện hành `SanPham.Gia` của dòng `(1, N'Sản phẩm thử nghiệm', 100000.00, 100)`.

Mục tiêu dữ liệu theo Shared Contracts là 20.000 khách hàng, 5.000 sản phẩm (gồm dòng mẫu) và 100.000 hóa đơn giả lập. Kiểm tra pilot chỉ cần dòng sản phẩm mẫu. Nhóm có thể đề xuất giảm dữ liệu bối cảnh theo máy lab vì số sự kiện được quyết định bởi số thao tác. Hai lượt formal phải dùng cùng bộ dữ liệu. VT2 ghi phương pháp sinh, số dòng thực tế, cách kiểm chứng và phần AI hỗ trợ nếu có.

## 3. Bảng kỳ vọng T1–T4

Chạy tuần tự, autocommit, mỗi câu lệnh dùng `WHERE MaSP = 1`. Tài khoản bảo trì đưa giá về 100000.00 trước mỗi vòng và xác minh giá sau T4. Hai tài khoản thử đăng nhập bằng hai kết nối riêng.

| Mã | Tài khoản và thao tác | Kết quả kiểm tra quyền dự kiến | Kết quả thực thi dự kiến | Audit A | Audit B |
| --- | --- | --- | --- | --- | --- |
| T1 | `QuanLy` đọc giá | Cho phép `SELECT` | Đọc một dòng, giá 100000.00 | Ngoài phạm vi | `SELECT`, `succeeded=1` |
| T2 | `QuanLy` đặt giá 120000.00 | Cho phép `UPDATE` | Cập nhật một dòng, giá 120000.00 | `UPDATE`, `succeeded=1` | `UPDATE`, `succeeded=1` |
| T3 | `NhanVien` đọc giá | Cho phép `SELECT` | Đọc một dòng, giá 120000.00 | Ngoài phạm vi | `SELECT`, `succeeded=1` |
| T4 | `NhanVien` thử đặt giá 130000.00 | Từ chối `UPDATE` | Kết nối nhân viên nhận lỗi quyền, kết nối bảo trì xác minh giá 120000.00 | `UPDATE`, `succeeded=0` | `UPDATE`, `succeeded=0` |

Với hai hành động này, `succeeded` biểu thị kết quả kiểm tra quyền. Sổ chạy, số dòng cập nhật và giá đọc lại dùng để kiểm tra kết quả thực thi. [SQL Server Audit Records](https://learn.microsoft.com/en-us/sql/relational-databases/security/auditing/sql-server-audit-records?view=sql-server-ver16)

## 4. Thiết kế đối chứng và chỉ số

- **H1.** Audit A dự kiến ghi được `UPDATE` bị từ chối của `NhanVien`. Kiểm chứng bằng cặp lỗi phía người dùng và bản ghi T4 có tọa độ tệp.
- **H2.** Audit B dự kiến ghi thêm T1 và T3, tăng số sự kiện và có thể tăng tổng số byte. Mỗi thao tác thuộc phạm vi được giả định sinh một sự kiện chính. Với `N` vòng mỗi cấu hình, mỗi lượt có `4N` thao tác, A kỳ vọng `2N` sự kiện, B kỳ vọng `4N`. Các con số này dùng để đối chiếu sau khi đo.
- **Điều kiện.** Giữ cùng instance và build, lược đồ và dữ liệu, tài khoản và quyền, thứ tự và câu lệnh, số vòng và thiết lập đích `FILE`. A thu `UPDATE`, B thu `SELECT` và `UPDATE` trên cùng `dbo.SanPham` cho hai user thử. Mỗi cấu hình và mỗi giai đoạn dùng thư mục riêng. Tài khoản bảo trì nằm ngoài phạm vi thu.
- **Số vòng đề xuất.** Pilot một vòng mỗi cấu hình. Formal đề xuất 100 vòng mỗi cấu hình theo Notion. Nếu chạy tay qua SSMS/sqlcmd, nhóm trình giảng viên số vòng khả thi cho cả A và B. Python + pyodbc chỉ dùng điều phối nếu được duyệt. Seminar không yêu cầu ứng dụng.
- **Chỉ số.** Ghi số dòng Audit đọc được, số sự kiện ghép và chưa ghép, số tệp và tổng byte sau khi dừng Audit. Tính `B − A` và `(B − A) / A × 100%` khi A lớn hơn 0. Giới hạn phép đo ở phạm vi truy vết và dung lượng tệp.

## 5. Xác nhận trước triển khai

| Nội dung | Ghi nhận |
| --- | --- |
| Giảng viên duyệt đề cương | Đã duyệt theo xác nhận của VT1 |
| Số vòng và quy mô dữ liệu chính thức | Chờ xác nhận |
| Công cụ điều phối và ngày seminar | Chờ xác nhận |
| VT2–VT4 xác nhận lược đồ, quyền, cách lưu và bàn giao | Chờ xác nhận |

Đầu ra theo [task 1.1](https://app.notion.com/p/41c9cc1ed39081828a81db9183f49413), [Shared Contracts](https://app.notion.com/p/4329cc1ed39081498d35c8877bd4b3f1) và [Experiment Protocol](https://app.notion.com/p/4329cc1ed39081629f9ce25f597ac0d1).
