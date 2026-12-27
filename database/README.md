# Hướng dẫn dựng, nạp dữ liệu & reset — VT2 (`SupermarketAuditDB`)

Phụ trách: **VT2 (Quốc)** · Phạm vi: **Task `2.1`, `2.1b`, `2.2`, `2.3`, `2.4`**  
*(Đặt riêng tại `database/README.md` để không xung đột với PR #1 của VT1 trên `README.md` gốc.)*

## 1. Môi trường đã kiểm chứng

| Thành phần | Giá trị thực tế |
| --- | --- |
| SQL Server Edition | **Express Edition (64-bit)** *(lưu ý: hợp đồng dự kiến `Developer`, máy lab dùng `Express`)* |
| Product Version / Level | `16.0.1000.6` (`RTM`) |
| Instance lab | `.\SQLEXPRESS` (`TuanThan\SQLEXPRESS`) |
| Tài khoản bảo trì | Windows Authentication (`sqlcmd -E`, `dbo` / ngoài phạm vi `QuanLy` & `NhanVien`) |
| Database / Bảng mục tiêu | `SupermarketAuditDB` · `dbo.SanPham`, `dbo.KhachHang`, `dbo.HoaDon` |
| Dòng mẫu T1–T4 | `(1, N'Sản phẩm thử nghiệm', 100000.00, 100)` |

## 2. Thứ tự chạy lại từ đầu

Khuyến nghị dùng `sqlcmd` (cờ `-I` bật `QUOTED_IDENTIFIER ON`, `-b` **dừng ngay khi có lỗi**, `-f 65001` đọc/ghi UTF-8). Nếu chạy trực tiếp trong SSMS, hãy bật **Query → SQLCMD Mode** (hoặc thêm `:on error exit` ở đầu phiên). Mọi batch ghi DDL, seed, reset và kiểm tra ràng buộc trong cả 4 script đều tự kiểm `IF DB_NAME() <> N'SupermarketAuditDB' THROW ...` để tuyệt đối không tạo bảng hay ghi dữ liệu nhầm vào `master`.

```powershell
$sqlcmd = 'C:\Program Files\Microsoft SQL Server\Client SDK\ODBC\170\Tools\Binn\SQLCMD.EXE'
# 1. Tạo CSDL, 3 bảng (PK/FK/CHECK) và 1 dòng mẫu MaSP = 1
& $sqlcmd -S '.\SQLEXPRESS' -E -I -b -f 65001 -i database/01_create_database.sql

# 2. (Tùy chọn) Kiểm chứng chèn hợp lệ & 6 ràng buộc từ chối lỗi 547
& $sqlcmd -S '.\SQLEXPRESS' -E -I -b -f 65001 -i database/verify_constraints.sql

# 3. Nạp dữ liệu giả lập xác định (5.000 SP / 20.000 KH / 100.000 HĐ)
& $sqlcmd -S '.\SQLEXPRESS' -E -I -b -f 65001 -i database/02_seed_data.sql

# 4. Reset giá MaSP = 1 về 100000.00 trước mỗi vòng thử của VT3/VT4
& $sqlcmd -S '.\SQLEXPRESS' -E -I -b -f 65001 -i database/03_reset_data.sql
```

## 3. Kết quả kỳ vọng (dùng để VT3/VT4 đối chiếu)

| Bảng | Số dòng | `CHECKSUM_AGG(BINARY_CHECKSUM(...))` xác định |
| --- | ---: | ---: |
| `dbo.SanPham` | `5.000` | `-1021493169` |
| `dbo.KhachHang` | `20.000` | `451072` |
| `dbo.HoaDon` | `100.000` | `-776968279` |

- `MaSP = 1` sau `02_seed_data.sql` và sau mỗi lần `03_reset_data.sql` luôn là `Gia = 100000.00`, `TonKho = 100`.
- `DBCC CHECKCONSTRAINTS WITH ALL_CONSTRAINTS` không báo vi phạm.
- `02_seed_data.sql` có thể chạy lại an toàn: xóa dữ liệu cũ theo thứ tự FK rồi nạp lại cùng bộ số xác định (không dùng `RAND()`, `NEWID()`, `GETDATE()`).

## 4. Hướng dẫn dùng `03_reset_data.sql` cho VT3 và VT4

- Chạy `database/03_reset_data.sql` **bằng kết nối bảo trì riêng** (thứ ba), tuyệt đối không dùng login `QuanLy` hoặc `NhanVien`.
- Script kiểm tra `@@ROWCOUNT = 1` bên trong transaction (`BEGIN TRAN ... COMMIT`) và `THROW 50001` nếu không tìm thấy đúng 1 dòng `MaSP = 1`.
- Trong **pilot B** (`4.2b`), VT4 đối chiếu log bảo trì để chứng minh bước reset không làm nhiễu số sự kiện nghiệp vụ của `QuanLy` / `NhanVien`.

## 5. Ghi chú bàn giao cho VT3 (Diễn) — nghiệm thu Task `2.4`

VT3 vui lòng chạy lại bước `1 → 3 → sửa giá thử → 4` trên máy/instance của VT3 và xác nhận:
1. Đủ `5.000 / 20.000 / 100.000` dòng và khớp 3 giá trị `CHECKSUM_AGG` ở mục 3.
2. Sau `03_reset_data.sql`, `MaSP = 1` trở về `100000.00`.
3. Hai tài khoản `QuanLy` / `NhanVien` (ở `security/`) truy cập đúng bảng `dbo.SanPham` (`MaSP = 1`).
