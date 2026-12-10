# SQL Server Audit

Seminar 11 · Nhóm 10.

Khung repository theo [Repository Structure · Vị trí lưu và bàn giao](https://app.notion.com/p/4329cc1ed390816ca6f7f704c98cedc2).

Các tệp SQL hiện là khung có TODO, chưa triển khai nghiệp vụ và chưa sẵn sàng chạy thử nghiệm. CSV chỉ có tiêu đề, chưa có số liệu đo.

## Cấu trúc và người phụ trách

| Đường dẫn | Nội dung | Phụ trách |
| --- | --- | --- |
| `database/` | Tạo database, dữ liệu mẫu, reset | VT2 |
| `security/` | User/role, cấp quyền, kiểm quyền | VT3 |
| `audit/` | Audit A, audit B, tắt audit | VT4 |
| `experiments/` | Workload A/B, phân tích audit, sổ chạy | VT1 và VT3 |
| `results/` | Kết quả đối chiếu, dung lượng, bằng chứng | VT1 và VT4 |
| `docs/` | Hợp đồng dữ liệu và quy trình thử nghiệm | Cả nhóm |
| `report/` | Các phần báo cáo và bản ghép | VT1 ghép, các vai trò viết |

## Cấu hình trước khi chạy

Nhóm cần chốt và cập nhật các mục sau trước lần pilot:

| Mục | Giá trị |
| --- | --- |
| SQL Server version / edition / build | TODO |
| Server / instance và cách kết nối | TODO |
| Tên database, schema và đối tượng | TODO |
| Tài khoản bảo trì, tài khoản thử nghiệm và role | TODO |
| Tham số thư mục xuất / đọc audit trên máy SQL Server | TODO |
| Cách truyền tham số: SQLCMD hoặc biến cục bộ | TODO |
| Nơi lưu tệp audit gốc dùng chung | TODO |

Mật khẩu thử nghiệm được trao đổi qua kênh riêng hoặc lấy từ biến cục bộ. Không ghi mật khẩu vào script hay commit cấu hình riêng của máy. Khi triển khai script, ghi tên tham số và ví dụ kết nối thực tế tại đây.

## Thứ tự chạy

1. Tài khoản bảo trì chạy `database/01_create_database.sql`, rồi `database/02_seed_data.sql`. Chuẩn bị `database/03_reset_data.sql` để đưa dữ liệu về trạng thái ban đầu.
2. Chạy `security/01_create_users.sql`, `security/02_grant_permissions.sql` và `security/03_test_permissions.sql`; xác nhận quyền trước khi chạy workload.
3. Thực hiện pilot, rồi formal A, rồi formal B theo [quy trình thử nghiệm](docs/EXPERIMENT_PROTOCOL.md). Dùng `audit/01_audit_A.sql` hoặc `audit/02_audit_B.sql` cho cấu hình tương ứng.
4. Chạy `experiments/run_A.sql` và `experiments/run_B.sql` trên kết nối đúng tài khoản. Hai workload phải dùng cùng bộ thao tác và cùng trạng thái dữ liệu ban đầu.
5. Kết thúc cấu hình bằng `audit/03_disable_audit.sql`. Chốt tệp audit trước khi ghi số byte.
6. Dùng `experiments/analyze_audit.sql` để đối chiếu sự kiện; cập nhật `results/audit_summary.csv` và `results/storage_comparison.csv`.

VT3 ghi sổ `experiments/run_log.csv`. VT4 bàn giao tệp audit, đường dẫn đọc và số byte. VT1 ghép kết quả theo `run_id`. Chi tiết trường dữ liệu ở [CONTRACTS.md](docs/CONTRACTS.md).

## Bàn giao

- Lưu script đúng thư mục; ghi đầu vào, tài khoản, thứ tự chạy và kết quả đã kiểm.
- Đặt bằng chứng trong `results/evidence/`, ví dụ `R01_A_007_T4_error.png`.
- Tệp `.sqlaudit` gốc có thể lưu ở thư mục chia sẻ của nhóm. Repo lưu manifest `results/storage_comparison.csv` với cấu hình, đường dẫn tệp và kích thước.
- Dán URL PR và bằng chứng vào task trên Notion rồi chuyển sang **Chờ review**.
- Reviewer chạy lại phần có thể tái hiện, mở bằng chứng và kiểm tiêu chí **Xong khi**. Khi đạt, cập nhật **Xong**.
