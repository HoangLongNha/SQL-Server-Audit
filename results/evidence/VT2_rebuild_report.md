# Biên bản kiểm chứng & dựng lại CSDL — VT2 (`2.1`, `2.1b`, `2.2`, `2.3`, `2.4`)

- **Người thực hiện:** VT2 (Quốc)
- **Ngày kiểm chứng:** `2026-12-27` (chạy lại sau khi xử lý review PR #2)
- **Môi trường:** `<MAINTENANCE_USER>\SQLEXPRESS` · `Microsoft SQL Server 2022 Express Edition (64-bit)` · `16.0.1000.6` (`RTM`)
- **Tài khoản bảo trì:** Windows Authentication (`dbo`, đã ẩn email cá nhân thành `<MAINTENANCE_WINDOWS_LOGIN>` trong log public)

## 1. Kết quả kiểm chứng theo từng task

| Task | Script | Log bằng chứng | Kết quả thực đo | Trạng thái |
| :---: | --- | --- | --- | :---: |
| `2.1` | `database/01_create_database.sql` | [VT2_01_ddl_constraints.log](VT2_01_ddl_constraints.log) | Tạo sạch `SupermarketAuditDB` trong transaction có chốt `DB_NAME() = N'SupermarketAuditDB'` (`THROW 50010`), `dbo.SanPham`, đúng 1 dòng mẫu `(1, N'Sản phẩm thử nghiệm', 100000.00, 100)` | PASS |
| `2.1b` | `database/01_create_database.sql` + `database/verify_constraints.sql` | [VT2_01_ddl_constraints.log](VT2_01_ddl_constraints.log) | Tạo `dbo.KhachHang`, `dbo.HoaDon`; `VALID_INSERT` chạy trong transaction tự rollback `PASS`; **6/6 ràng buộc âm** bị từ chối với **mã lỗi SQL `547` nêu đúng tên ràng buộc** (dữ liệu nền ngoài `TRY`, `THROW 50041..50046` nếu sai kỳ vọng); sau test giữ nguyên `1 / 0 / 0`, `OpenTransactions = 0` | PASS |
| `2.2` | `database/02_seed_data.sql` | [VT2_02_seed_counts.log](VT2_02_seed_counts.log) | Lần 1 nạp nguyên tử (`BEGIN TRAN ... COMMIT`) mất `27.431 ms` (cold cache); `DBCC CHECKCONSTRAINTS` 0 lỗi; đếm đúng `5.000 / 20.000 / 100.000` dòng; `MaSP = 1` giữ nguyên `100000.00 / 100` | PASS |
| `2.3` | `database/03_reset_data.sql` | [VT2_03_reset_twice.log](VT2_03_reset_twice.log) | Thử 2 lần (có chốt `DB_NAME()` `THROW 50030`): `120000.00 → 100000.00` (Reset #1) và `135000.00 → 100000.00` (Reset #2); đúng 1 dòng mục tiêu | PASS |
| `2.4` | Chạy sạch `01 → 02 → mutate → 03` | [VT2_04_rebuild_verification.log](VT2_04_rebuild_verification.log) | Lần 2 nạp `3.548 ms` (warm cache); **3/3 bảng khớp 100% số dòng và `CHECKSUM_AGG` với Lần 1**; reset từ `150000.00` trả đúng `100000.00` | PASS (chờ VT3 ký xác nhận chéo) |

## 1b. Kiểm thử bơm lỗi (sau review PR #2)

| Ca bơm lỗi | Cách thử trên `.\SQLEXPRESS` | Kết quả thực đo | Trạng thái |
| --- | --- | --- | :---: |
| **Fault A (`[P1]`)** Chặn tạo bảng trong `master` | Chạy thẳng batch DDL của `01_create_database.sql` khi phiên đang ở `master` | `sqlcmd -b` thoát mã `1` (`Msg 50010`); `OBJECT_ID(N'master.dbo.SanPham', N'U') IS NULL` | PASS |
| **Fault B (`[P2]`)** Rollback seed khi lỗi lô 4 | Thêm tạm `CHECK (MaHD <> 30001)` trên `dbo.HoaDon` (đang có `100.000` dòng), chạy `02_seed_data.sql` | `sqlcmd -b` thoát mã `1` (`Msg 547` ở `CK_Temp_FailBatch4`); `dbo.HoaDon` còn nguyên **`100.000` dòng**, checksum **`-776968279`** | PASS |
| **Fault C (`[P2]`)** Thiếu ràng buộc khi verify | Tạm xóa `CK_SanPham_Gia`, chạy `verify_constraints.sql` với `sqlcmd -b` | `sqlcmd -b` thoát mã `1` (`Msg 50043` `FAIL [CK_SanPham_Gia]`); `0` dòng `Gia < 0` bị sót; khôi phục xong chạy lại thoát mã `0` | PASS |

## 2. Đối chiếu tái hiện giữa Lần 1 (`2.2`) và Dựng lại sạch Lần 2 (`2.4`)

| Bảng | Lần 1 (dòng) | Lần 2 (dòng) | `CHECKSUM_AGG` Lần 1 | `CHECKSUM_AGG` Lần 2 | Khớp |
| --- | ---: | ---: | ---: | ---: | :---: |
| `dbo.SanPham` | `5.000` | `5.000` | `-1021493169` | `-1021493169` | YES |
| `dbo.KhachHang` | `20.000` | `20.000` | `451072` | `451072` | YES |
| `dbo.HoaDon` | `100.000` | `100.000` | `-776968279` | `-776968279` | YES |

## 3. Lưu ý kỹ thuật phát hiện & xử lý khi xây script

1. **Tránh tràn số `INT` trong công thức sinh hóa đơn:** Biểu thức `n * 104729` ở `n = 100.000` cho `10.472.900.000` vượt `INT` (`2.147.483.647`), nên đã ép `BIGINT` trong Tally CTE của `dbo.HoaDon`.
2. **Tránh treo `RESOURCE_SEMAPHORE` trên SQL Server Express RAM thấp:** Nạp `100.000` dòng `dbo.HoaDon` theo **10 lô × 10.000 dòng** kèm `OPTION (MAXDOP 1, LOOP JOIN)`.
3. **Khác biệt edition so với hợp đồng dự kiến:** Máy lab hiện tại chạy **Express Edition (64-bit) `16.0.1000.6`**, trong khi `docs/CONTRACTS.md` ghi dự kiến `Developer Edition (16.x)`. Cả 3 script VT2 chạy tương thích hoàn toàn trên cả `Express` lẫn `Developer` 2022.

## 4. Checklist dành cho VT3 (Diễn) nghiệm thu chéo Task `2.4`

- [ ] Chạy `database/01_create_database.sql` và `database/02_seed_data.sql` trên máy/instance lab của VT3.
- [ ] Đối chiếu `COUNT(*)` đạt `5.000 / 20.000 / 100.000` và 3 giá trị `CHECKSUM_AGG` khớp bảng mục 2.
- [ ] Đổi giá `MaSP = 1` thành giá khác rồi chạy `database/03_reset_data.sql` xác nhận về `100000.00`.
- [ ] Ghi xác nhận reviewer trên PR và chuyển Task `2.1`–`2.4b` từ `Chờ review` sang `Xong`.
