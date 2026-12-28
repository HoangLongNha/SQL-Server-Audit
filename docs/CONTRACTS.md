# Hợp đồng dữ liệu và bàn giao

Đề cương đã duyệt theo xác nhận của VT1. VT2–VT4 điền thông tin môi trường thực tế và xác nhận phần của mình trước pilot. Quy ước chi tiết theo [Shared Contracts](https://app.notion.com/p/4329cc1ed39081498d35c8877bd4b3f1).

## Môi trường và lược đồ

| Thành phần | Quy ước |
| --- | --- |
| SQL Server | SQL Server 2022 Developer (16.x) dự kiến, dùng SSMS và T-SQL. Bàn giao instance, build, edition, phiên bản SSMS và định danh bảo trì thực tế. |
| CSDL/bảng thử | `SupermarketAuditDB`, `dbo.SanPham` |
| Sản phẩm mẫu | `(1, N'Sản phẩm thử nghiệm', 100000.00, 100)` |
| Lược đồ | `SanPham(MaSP, TenSP, Gia, TonKho)`, `KhachHang(MaKH, TenKH)`, `HoaDon(MaHD, MaKH, MaSP, ThoiDiemUtc, SoLuong, DonGia)`. Kiểu dữ liệu và ràng buộc ở [đề cương](../report/DE_CUONG.md). |
| Hai tài khoản thử | SQL Login và user cùng tên `QuanLy`, `NhanVien`; xác nhận Mixed Mode, dùng kết nối thật riêng. |
| Quyền | `rl_QuanLy` được `SELECT` và `UPDATE`; `rl_NhanVien` được `SELECT` và bị `DENY UPDATE` trên bảng. Hai login thử không dùng quyền rộng và `NhanVien` không được cấp UPDATE ở cấp cột. |
| Bảo trì | Dùng kết nối quản trị thứ ba để reset và đọc xác minh giá, ngoài phạm vi hai user trong Audit. |
| Audit A | `Audit_Update` → `Spec_Update_SanPham`; `UPDATE` trên `dbo.SanPham` cho hai user thử. |
| Audit B | `Audit_SelectUpdate` → `Spec_SelectUpdate_SanPham`; `SELECT` và `UPDATE` trên cùng bảng cho hai user thử. |
| Thiết lập chung | Đích `FILE`, `QUEUE_DELAY = 1000`, `MAXSIZE = 64 MB`, `MAX_ROLLOVER_FILES = UNLIMITED`, `RESERVE_DISK_SPACE = OFF`, `ON_FAILURE = FAIL_OPERATION`. Tách bốn thư mục pilot/formal × A/B. |

VT4 xác minh nơi ghi/đọc tệp trên máy chủ và định danh dịch vụ của Database Engine. Không lưu thông tin đăng nhập trong repo. VT2 ghi số dòng thực tế và phương pháp sinh dữ liệu trong mục 3.1. Bảng kỳ vọng đầy đủ T1–T4 nằm ở [đề cương](../report/DE_CUONG.md).

## Sổ chạy VT3

```csv
run_id,phase,config,iteration,step,command_tag,started_at_utc,ended_at_utc,session_id,login_name,expected_client_result,actual_client_result,error_number,error_message,observed_price,affected_rows,evidence_path
```

- Sổ UTF-8, dùng dấu phẩy và trích dẫn các trường chứa dấu phẩy, dấu nháy kép hoặc xuống dòng theo quy ước CSV. `phase` là `pilot` hoặc `formal`. A và B của một cặp dùng cùng `run_id` và số vòng, một dòng mỗi `run_id/phase/config/iteration/step`.
- `iteration` bắt đầu tại `001`. Đặt tag ở đầu batch theo mẫu `/* SEM11|formal|R01|A|007|T4 */`. Ghi SQL Login và `@@SPID` của kết nối đã chạy bước đó.
- Mốc bắt đầu và kết thúc là ISO 8601 UTC có hậu tố `Z`. Dùng đồng hồ nhất quán với máy chủ cho cả hai mốc. T4 cần lưu lỗi phía nhân viên và giá do kết nối bảo trì xác minh sau thao tác.
- Sổ và manifest phải ghi rõ lượt, cấu hình và bằng chứng. Lượt thử lại tách đường dẫn và mã lượt để dữ liệu có thể truy ngược.

## CSV kết quả

```csv
run_id,config,step,expected_matches,matched_events,unmatched_events,notes
```

Trong `results/audit_summary.csv`, `expected_matches` là số sự kiện chính suy từ phạm vi và số vòng. `matched_events` đếm sự kiện ghép được với đúng một bước, gồm cả sự kiện có kết quả quyền khác dự kiến và được cảnh báo trong `notes`. `unmatched_events` đếm các sự kiện liên quan chưa ghép được nhưng quy được về cửa sổ của một bước duy nhất. Truy vấn xuất riêng các sự kiện chưa quy được về bước trong tổng lượt. Bước thiếu sự kiện được ghi ở `notes`.

```csv
run_id,config,file_name,bytes,finalized_at_utc
```

Trong `results/storage_comparison.csv`, VT4 ghi mỗi tệp formal đã đóng một dòng. `file_name` là đường dẫn đọc thực tế trên máy SQL Server. `bytes` là số byte của tệp sau khi dừng. Giữ manifest pilot riêng để tránh lẫn với lượt chính thức.
