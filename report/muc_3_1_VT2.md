# Mục 3.1. Môi trường và dữ liệu siêu thị (Bản nháp VT2 — Task `2.4b`)

*(Tệp riêng của VT2 để VT1 ghép vào `report/BAO_CAO.md` sau khi merge PR #1 và PR VT2 — tránh xung đột trực tiếp.)*

## 3.1.1. Môi trường thực thi và giới hạn lab

| Thành phần | Giá trị thực tế (từ `SERVERPROPERTY`) | Ghi chú so với hợp đồng dự kiến |
| --- | --- | --- |
| Máy / Instance | `TuanThan\SQLEXPRESS` | Instance lab cục bộ chạy Windows |
| Phiên bản SQL Server | `Microsoft SQL Server 2022 (RTM)` | Build `16.0.1000.6` |
| Edition | **Express Edition (64-bit)** | Hợp đồng `CONTRACTS.md` dự kiến `Developer Edition (16.x)`; các lệnh DDL, seed và reset hoạt động tương đương |
| Tài khoản bảo trì | Windows Authentication (`dbo`, ẩn định danh cá nhân) | Tách riêng khỏi hai tài khoản thử `QuanLy` / `NhanVien` |
| Công cụ thực thi | `sqlcmd` (ODBC 17, cờ `-I -b -f 65001`) / SSMS | UTF-8, dừng ngay khi gặp lỗi |

**Giới hạn môi trường lab:** SQL Server Express giới hạn tài nguyên bộ nhớ trên mỗi instance; để tránh treo cấp phát bộ nhớ (`RESOURCE_SEMAPHORE`) khi nối khóa ngoại nạp 100.000 hóa đơn, script `02_seed_data.sql` chia thành **10 lô × 10.000 dòng** và dùng gợi ý `OPTION (MAXDOP 1, LOOP JOIN)` đặt chung trong **một transaction nguyên tử** (`SET XACT_ABORT ON`, bao trọn bước xóa dữ liệu cũ, nạp và kiểm tra số dòng trước khi `COMMIT`). Nhờ đó lần nạp lạnh hoàn tất trong `27.431 ms` (`~27,4 s`) và lần dựng lại trong bộ đệm ấm mất `3.548 ms` (`~3,5 s`).

## 3.1.2. Lược đồ ba bảng và dòng dữ liệu mẫu

CSDL `SupermarketAuditDB` gồm 3 bảng trong schema `dbo`, giữ đúng mô hình giả lập **một mặt hàng trên mỗi hóa đơn** theo `Shared Contracts`:

| Bảng | Cột và kiểu dữ liệu | Ràng buộc toàn vẹn | Số dòng mục tiêu | Số dòng thực tế | `CHECKSUM_AGG` xác định |
| --- | --- | --- | ---: | ---: | ---: |
| `dbo.SanPham` | `MaSP INT`, `TenSP NVARCHAR(100)`, `Gia DECIMAL(12,2)`, `TonKho INT` | `PK_SanPham(MaSP)`, `NOT NULL`, `CK_SanPham_Gia (Gia >= 0)`, `CK_SanPham_TonKho (TonKho >= 0)` | `5.000` | **`5.000`** | `-1021493169` |
| `dbo.KhachHang` | `MaKH INT`, `TenKH NVARCHAR(100)` | `PK_KhachHang(MaKH)`, `NOT NULL` | `20.000` | **`20.000`** | `451072` |
| `dbo.HoaDon` | `MaHD INT`, `MaKH INT`, `MaSP INT`, `ThoiDiemUtc DATETIME2(0)`, `SoLuong INT`, `DonGia DECIMAL(12,2)` | `PK_HoaDon(MaHD)`, `FK_HoaDon_KhachHang`, `FK_HoaDon_SanPham`, `CK_HoaDon_SoLuong (SoLuong > 0)`, `CK_HoaDon_DonGia (DonGia >= 0)` | `100.000` | **`100.000`** | `-776968279` |

- **Dòng mẫu cho kịch bản T1–T4:** `(MaSP = 1, TenSP = N'Sản phẩm thử nghiệm', Gia = 100000.00, TonKho = 100)`. Dòng này được tính vào tổng `5.000` sản phẩm.
- **`HoaDon.DonGia`** lưu đơn giá tại thời điểm lập hóa đơn; toàn bộ thao tác T1–T4 chỉ đọc/sửa giá hiện hành trên **`dbo.SanPham.Gia`** của `MaSP = 1`.
- **Kiểm chứng ràng buộc:** Script `database/verify_constraints.sql` đã xác nhận chèn hợp lệ thành công (trong transaction tự rollback) và cả **6/6 ràng buộc** (`2 FK + 4 CHECK`) đều từ chối dữ liệu vi phạm với mã lỗi SQL **`547` nêu đúng tên ràng buộc** (dữ liệu nền đặt ngoài `TRY`, tự rollback sạch và `THROW` lỗi khác 0 nếu sai kỳ vọng; xem [VT2_01_ddl_constraints.log](../results/evidence/VT2_01_ddl_constraints.log)). Cả 4 script VT2 đều có chốt kiểm tra `IF DB_NAME() <> N'SupermarketAuditDB' THROW ...` để chặn chạy nhầm vào `master`. Toàn bộ bảng sau nạp cũng vượt qua `DBCC CHECKCONSTRAINTS WITH ALL_CONSTRAINTS` không có vi phạm.

## 3.1.3. Nguồn dữ liệu, phương pháp sinh xác định và lý do quy mô

- **Nguồn dữ liệu:** 100% dữ liệu tổng hợp giả lập (không dùng dữ liệu cá nhân thật của khách hàng hay doanh nghiệp).
- **Phương pháp sinh xác định (deterministic):** Dùng Tally CTE (`E1 → E2 → E4 → E5`) và phép toán đồng dư trên số nguyên (`BIGINT` cho `HoaDon` để tránh tràn số `INT` ở `n * 104729`):
  - `SanPham (MaSP = 2..5000)`: `Gia = 10000 + ((n * 137) % 490) * 1000`, `TonKho = 10 + ((n * 29) % 491)`.
  - `KhachHang (MaKH = 1..20000)`: `TenKH = N'Khách hàng ' + 5 chữ số`.
  - `HoaDon (MaHD = 1..100000)`: `MaKH = ((n * 7919) % 20000) + 1`, `MaSP = ((n * 104729) % 5000) + 1`, `ThoiDiemUtc = DATEADD(SECOND, (n * 317) % 31536000, '2026-01-01T00:00:00')`, `SoLuong = ((n * 13) % 5) + 1`, `DonGia = sp.Gia`.
  - Script **không** sử dụng `RAND()`, `NEWID()` hay `GETDATE()` nên hai lần chạy độc lập sinh ra bộ dữ liệu giống hệt nhau từng byte (đã đối chiếu trùng khớp cả 3 giá trị `CHECKSUM_AGG` giữa [VT2_02_seed_counts.log](../results/evidence/VT2_02_seed_counts.log) và [VT2_04_rebuild_verification.log](../results/evidence/VT2_04_rebuild_verification.log)).
- **Lý do chọn quy mô `5.000 / 20.000 / 100.000`:** Phản ánh bối cảnh CSDL siêu thị cỡ vừa thực tế (`125.000` dòng tổng hợp), đủ lớn để kiểm tra tính toàn vẹn FK và khả năng vận hành của SQL Server 2022 trên dữ liệu thực tế; trong khi đó số sự kiện Audit cần đối chiếu vẫn được quyết định chặt chẽ bởi kịch bản T1–T4 và số vòng thử.
- **Minh bạch sử dụng AI:** Nhóm có sử dụng trợ lý AI (**Antigravity**) hỗ trợ soạn thảo script T-SQL (`01_create_database.sql`, `02_seed_data.sql`, `03_reset_data.sql`, `verify_constraints.sql`) và định dạng tài liệu kiểm chứng theo `Shared Contracts`. Mọi script đều đã được thực thi trực tiếp trên instance SQL Server 2022 Express thật của nhóm để thu thập số dòng, mã lỗi `547`, thời gian chạy và `CHECKSUM_AGG` (không sử dụng số liệu ước đoán).

## 3.1.4. Bảo đảm A và B dùng cùng bộ dữ liệu

1. Trước cả hai lượt (pilot và formal A/B), dữ liệu được dựng bằng cùng `01_create_database.sql` và `02_seed_data.sql` xác định.
2. Trước mỗi vòng thử, tài khoản bảo trì riêng chạy `03_reset_data.sql` để khôi phục đúng dòng `MaSP = 1` về `Gia = 100000.00, TonKho = 100` (kiểm tra `@@ROWCOUNT = 1` trong transaction). Đã kiểm chứng hai lần khôi phục liên tiếp từ `120000.00` và `135000.00` tại [VT2_03_reset_twice.log](../results/evidence/VT2_03_reset_twice.log).
