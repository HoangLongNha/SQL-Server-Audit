# SQL Server Audit

Seminar 11 · Nhóm 10. Thí nghiệm trên `SupermarketAuditDB` đối chiếu Audit A (`UPDATE`) và B (`SELECT`, `UPDATE`) trên `dbo.SanPham`.

## Tài liệu và trạng thái bàn giao

| Nội dung | Tệp | Phụ trách |
| --- | --- | --- |
| Đề cương và bảng kỳ vọng | [DE_CUONG.md](report/DE_CUONG.md) | VT1 |
| Lược đồ, quyền và định dạng bàn giao | [CONTRACTS.md](docs/CONTRACTS.md) | Cả nhóm |
| Quy trình pilot và formal | [EXPERIMENT_PROTOCOL.md](docs/EXPERIMENT_PROTOCOL.md) | Cả nhóm |
| Truy vấn phân tích và đối chiếu | [analyze_audit.sql](experiments/analyze_audit.sql) | VT1 |
| Báo cáo và nội dung trình bày | [BAO_CAO.md](report/BAO_CAO.md), [SEMINAR_20_PHUT.md](report/SEMINAR_20_PHUT.md) | VT1 ghép |
| Dựng, sinh và reset dữ liệu | [Hướng dẫn VT2](database/README.md) | VT2 |
| Tài khoản, quyền, workload và sổ chạy | [Phân quyền](security/README.md), [chạy T1–T4](experiments/README.md) | VT3 |
| Cấu hình Audit, tệp gốc và manifest | [Hướng dẫn formal](docs/FORMAL_READINESS.md), [manifest](results/storage_comparison.csv) | VT4 |

Đề cương đã duyệt theo xác nhận của VT1. Các script dựng CSDL, phân quyền, chạy T1–T4 và thu Audit có trong repo. Hai CSV kết quả giữ header cho đến khi có số đo formal. Tệp gốc `.sqlaudit` lưu ngoài repo, trỏ tới từ manifest và phụ lục.

## Trình tự chạy lại trên instance lab

1. Ghi instance, phiên bản và edition SQL Server, phiên bản SSMS, số vòng đã thống nhất, số dòng và phương pháp sinh dữ liệu. Script `database/01_create_database.sql` dựng sạch và xóa CSDL lab cùng tên nếu đã có. Dùng instance lab riêng, chạy theo [hướng dẫn VT2](database/README.md).
2. VT3 chạy các script `security/` bằng tài khoản quản trị và mở hai kết nối SQL Login riêng cho `QuanLy` và `NhanVien`. Tài khoản bảo trì dùng kết nối thứ ba. Trao đổi thông tin kết nối qua kênh riêng.
3. VT4 bật từng cấu hình trong thư mục pilot riêng theo [hướng dẫn Audit](docs/FORMAL_READINESS.md). VT3 reset giá trước mỗi vòng, chạy T1–T4 theo thứ tự và lưu kết quả T4 cùng giá do phiên bảo trì đọc lại. VT4 dừng Audit, bàn giao các tệp và xác nhận đường dẫn trên máy SQL Server.
4. VT1 đọc tệp pilot theo hướng dẫn bên dưới. Khi cả hai pilot đạt, VT3 và VT4 chạy formal A rồi formal B ở hai thư mục sạch, theo số vòng đã thống nhất và cùng điều kiện. Dừng A trước khi bật B. Mỗi lượt có `4 × số vòng` dòng sổ. VT4 đo số byte sau khi dừng và ghi vào manifest.
5. VT1 chạy phân tích cho từng cấu hình formal, ghép kết quả vào báo cáo, rồi gửi reviewer kiểm tra bằng sổ, tệp và manifest cùng `run_id`.

## Chạy truy vấn VT1 trong SSMS

- Mở [analyze_audit.sql](experiments/analyze_audit.sql). Điền `@RunId`, `@Phase`, `@Config`, `@Rounds` và `@RunLogPath`. Thêm một giá trị vào `@Files` cho mỗi tên tệp đã đóng của cấu hình đang xét. Dùng đường dẫn trên máy SQL Server. Sổ có thể chứa A/B và pilot/formal cùng lúc, script lọc theo tham số.
- Riêng [sổ pilot B lịch sử](results/evidence/vt4/R01/pilot/B/run_log.csv) còn trống giờ bắt đầu T4. Khi có tệp Audit gốc, đặt `@AllowPilotBoundedStart = 1` để đối chiếu trong cửa sổ từ mốc sau T3 cùng SPID và login đến lúc phía người dùng nhận lỗi T4. Cột `started_at_utc` vẫn trống và `match_start_source` cho biết cận dưới lấy từ T3. Dùng giờ bắt đầu đã ghi cho các lượt formal.
- Dùng kết nối quản trị lab có quyền đọc Audit và nhập CSV phía máy chủ. Trên SQL Server 2022, quyền đọc Audit là `VIEW SERVER SECURITY AUDIT`. Kiểm tra danh tính truy cập tệp và quyền nhập dữ liệu nếu SQL Server báo lỗi đường dẫn. [Đọc tệp Audit](https://learn.microsoft.com/en-us/sql/relational-databases/system-functions/sys-fn-get-audit-file-transact-sql?view=sql-server-ver16), [BULK INSERT](https://learn.microsoft.com/en-us/sql/t-sql/statements/bulk-insert-transact-sql?view=sql-server-ver16)
- Kết quả thứ nhất có đúng cột của [audit_summary.csv](results/audit_summary.csv). Bật xuất kèm tên cột trong SSMS, lưu bốn dòng formal A và bốn dòng formal B với một header. Giữ kết quả pilot riêng.
- Kết quả thứ hai đối soát số dòng vật lý, sự kiện đã gộp, đã ghép, chưa ghép và chưa gán bước. Kết quả thứ ba có chi tiết để lần lại bằng `file_name`, `audit_file_offset` và `sequence_number`. Kết quả thứ tư liệt kê tọa độ những bản ghi có nhiều phân đoạn.
- Để xuất mẫu T4, chọn dòng chi tiết của đúng vòng và cấu hình, giữ `run_id/phase/config/iteration/step`, UTC, SPID, principal, câu lệnh, `succeeded`, lỗi và giá từ sổ, tên tệp và offset. Với tệp đã bàn giao, có thể đọc lại bằng `sys.fn_get_audit_file(@File, DEFAULT, DEFAULT)` và lọc theo `audit_file_offset`, thời gian và số thứ tự phân đoạn.
- Đối chiếu [storage_comparison.csv](results/storage_comparison.csv) với các tệp đã đóng. Với mỗi `run_id` và cấu hình, cộng cột `bytes`, đếm số tệp và ghi cả phương pháp đo. Mỗi tệp xuất hiện một lần. Tính `B − A` và tỷ lệ trên A nếu A lớn hơn 0.

## Bàn giao và review

Lưu bằng chứng xuất trong `results/evidence/`. Ví dụ `R01_pilot_A_001_T4_audit.csv` và `R01_pilot_A_001_T4_error.png`. Chuyển task sang **Chờ review** khi có hiện vật và bằng chứng tương ứng. Reviewer đối chiếu tiêu chí trên [Bảng Task](https://app.notion.com/p/41c9cc1ed39081fa9ae9f0fc1cb1372d).
