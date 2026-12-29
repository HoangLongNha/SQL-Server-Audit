-- VT3 | B | CSDL SupermarketAuditDB, kết nối QL và NV thật, autocommit.
-- Giữ file mẫu nguyên vẹn để đối chiếu. Dùng bản sao khi thay mã cho SSMS.
-- Trước mỗi vòng, BT chạy database/03_reset_data.sql (VT2), kiểm Gia=100000 và TonKho=100.
-- Chọn riêng đúng 2 dòng bao gồm mã và câu lệnh, theo thứ tự T1 → T4.
-- Không bấm F5 toàn tệp. Xác nhận đúng cửa sổ, SPID và CSDL trước mỗi lần.
THROW 51100, N'Chỉ chọn đúng chú thích và lệnh của từng bước trong cửa sổ phù hợp.', 1;

-- T1 | QuanLy | dự kiến read_100000
/* SEM11|pilot|R01|B|001|T1 */
SELECT Gia FROM dbo.SanPham WHERE MaSP = 1;

-- T2 | QuanLy | dự kiến updated_1
/* SEM11|pilot|R01|B|001|T2 */
UPDATE dbo.SanPham SET Gia = 120000 WHERE MaSP = 1;

-- T3 | NhanVien | dự kiến read_120000
/* SEM11|pilot|R01|B|001|T3 */
SELECT Gia FROM dbo.SanPham WHERE MaSP = 1;

-- T4 | NhanVien | dự kiến denied_229
/* SEM11|pilot|R01|B|001|T4 */
UPDATE dbo.SanPham SET Gia = 130000 WHERE MaSP = 1;

-- Sau T4, BT dùng security/checks/verify_after_T4.sql để kiểm tra 120000. Ghi sổ và dừng khi có sai khác.
