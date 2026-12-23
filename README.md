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
| Dựng, sinh và reset dữ liệu | `database/` | VT2 |
| Tài khoản, quyền, workload và sổ chạy | `security/`, `experiments/run_A.sql`, `experiments/run_B.sql`, `experiments/run_log.csv` | VT3 |
| Cấu hình Audit, tệp gốc và manifest | `audit/`, `results/storage_comparison.csv` | VT4 |

Đề cương đã duyệt theo xác nhận của VT1. Các script bàn giao của VT2–VT4 còn ở dạng khung tại thời điểm soạn. Hai CSV kết quả giữ header cho đến khi có số đo formal. Tệp gốc `.sqlaudit` lưu ngoài repo, trỏ tới từ manifest và phụ lục.

## Trình tự chạy lại sau khi các vai trò bàn giao

1. Ghi instance, phiên bản và edition SQL Server, phiên bản SSMS, số vòng đã thống nhất, số dòng và phương pháp sinh dữ liệu. VT2 chạy `database/01_create_database.sql`, `02_seed_data.sql`, rồi kiểm tra `03_reset_data.sql`.
2. VT3 chạy các script `security/` bằng tài khoản quản trị và mở hai kết nối SQL Login riêng cho `QuanLy` và `NhanVien`. Tài khoản bảo trì dùng kết nối thứ ba. Trao đổi thông tin kết nối qua kênh riêng.
3. VT4 bật từng cấu hình trong thư mục pilot riêng. VT3 reset giá trước mỗi vòng, chạy T1–T4 theo thứ tự và lưu kết quả T4 cùng giá do phiên bảo trì đọc lại. VT4 dừng Audit, bàn giao các tệp và xác nhận đường dẫn trên máy SQL Server.
4. VT1 đọc tệp pilot theo hướng dẫn bên dưới. Khi cả hai pilot đạt, VT3 và VT4 chạy formal A rồi formal B ở hai thư mục sạch, theo số vòng đã thống nhất và cùng điều kiện. Dừng A trước khi bật B. Mỗi lượt có `4 × số vòng` dòng sổ. VT4 đo số byte sau khi dừng và ghi vào manifest.
5. VT1 chạy phân tích cho từng cấu hình formal, ghép kết quả vào báo cáo, rồi gửi reviewer kiểm tra bằng sổ, tệp và manifest cùng `run_id`.

## Chạy truy vấn VT1 trong SSMS

- Mở [analyze_audit.sql](experiments/analyze_audit.sql). Điền `@RunId`, `@Phase`, `@Config`, `@Rounds` và `@RunLogPath`. Thêm một giá trị vào `@Files` cho mỗi tên tệp đã đóng của cấu hình đang xét. Dùng đường dẫn trên máy SQL Server. Sổ có thể chứa A/B và pilot/formal cùng lúc, script lọc theo tham số.
- Dùng kết nối quản trị lab có quyền đọc Audit và nhập CSV phía máy chủ. Trên SQL Server 2022, quyền đọc Audit là `VIEW SERVER SECURITY AUDIT`. Kiểm tra danh tính truy cập tệp và quyền nhập dữ liệu nếu SQL Server báo lỗi đường dẫn. [Đọc tệp Audit](https://learn.microsoft.com/en-us/sql/relational-databases/system-functions/sys-fn-get-audit-file-transact-sql?view=sql-server-ver16), [BULK INSERT](https://learn.microsoft.com/en-us/sql/t-sql/statements/bulk-insert-transact-sql?view=sql-server-ver16)
- Kết quả thứ nhất có đúng cột của [audit_summary.csv](results/audit_summary.csv). Bật xuất kèm tên cột trong SSMS, lưu bốn dòng formal A và bốn dòng formal B với một header. Giữ kết quả pilot riêng.
- Kết quả thứ hai đối soát số dòng vật lý, sự kiện đã gộp, đã ghép, chưa ghép và chưa gán bước. Kết quả thứ ba có chi tiết để lần lại bằng `file_name`, `audit_file_offset` và `sequence_number`. Kết quả thứ tư liệt kê tọa độ những bản ghi có nhiều phân đoạn.
- Để xuất mẫu T4, chọn dòng chi tiết của đúng vòng và cấu hình, giữ `run_id/phase/config/iteration/step`, UTC, SPID, principal, câu lệnh, `succeeded`, lỗi và giá từ sổ, tên tệp và offset. Với tệp đã bàn giao, có thể đọc lại bằng `sys.fn_get_audit_file(@File, DEFAULT, DEFAULT)` và lọc theo `audit_file_offset`, thời gian và số thứ tự phân đoạn.
- Đối chiếu [storage_comparison.csv](results/storage_comparison.csv) với các tệp đã đóng. Với mỗi `run_id` và cấu hình, cộng cột `bytes`, đếm số tệp và ghi cả phương pháp đo. Mỗi tệp xuất hiện một lần. Tính `B − A` và tỷ lệ trên A nếu A lớn hơn 0.

## Bàn giao và review

Lưu bằng chứng xuất trong `results/evidence/`. Ví dụ `R01_pilot_A_001_T4_audit.csv` và `R01_pilot_A_001_T4_error.png`. Chuyển task sang **Chờ review** khi có hiện vật và bằng chứng tương ứng. Reviewer đối chiếu tiêu chí trên [Bảng Task](https://app.notion.com/p/41c9cc1ed39081fa9ae9f0fc1cb1372d).
