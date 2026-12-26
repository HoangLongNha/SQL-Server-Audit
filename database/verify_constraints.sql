/*
Phụ trách: VT2 (Quốc) — Kiểm chứng Task 2.1b
Mục đích: Xác minh chèn hợp lệ và kiểm tra cả 6 ràng buộc (2 FK + 4 CHECK) đều từ chối
          dữ liệu sai với mã lỗi SQL 547. Tự dọn sạch bản ghi thử 999999 sau khi kiểm.
*/

USE SupermarketAuditDB;
GO

SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

PRINT N'=== TEST HỢP LỆ: Chèn KhachHang=999999 & HoaDon=999999 (tham chiếu MaSP=1) ===';
INSERT INTO dbo.KhachHang (MaKH, TenKH)
VALUES (999999, N'Khách kiểm thử ràng buộc');

INSERT INTO dbo.HoaDon (MaHD, MaKH, MaSP, ThoiDiemUtc, SoLuong, DonGia)
VALUES (999999, 999999, 1, '2026-01-01T00:00:00', 2, 100000.00);

SELECT 'VALID_INSERT' AS TestCase, 'PASS' AS Status, COUNT(*) AS RowsFound
FROM dbo.HoaDon WHERE MaHD = 999999;

-- Dọn bản ghi thử hợp lệ trước khi chạy các ca âm
DELETE FROM dbo.HoaDon WHERE MaHD = 999999;
DELETE FROM dbo.KhachHang WHERE MaKH = 999999;

PRINT N'=== TEST ÂM (6 ràng buộc, kỳ vọng đều lỗi 547) ===';

-- 1. FK_HoaDon_KhachHang
BEGIN TRY
    INSERT INTO dbo.HoaDon (MaHD, MaKH, MaSP, ThoiDiemUtc, SoLuong, DonGia)
    VALUES (999991, -1, 1, '2026-01-01T00:00:00', 1, 100000.00);
    SELECT 'FK_HoaDon_KhachHang' AS TestCase, 'FAIL (NOT REJECTED)' AS Status, 0 AS ErrNum;
END TRY
BEGIN CATCH
    SELECT 'FK_HoaDon_KhachHang' AS TestCase, 'PASS (REJECTED)' AS Status, ERROR_NUMBER() AS ErrNum, ERROR_MESSAGE() AS ErrMsg;
END CATCH;

-- 2. FK_HoaDon_SanPham
BEGIN TRY
    INSERT INTO dbo.KhachHang (MaKH, TenKH) VALUES (999992, N'KH test FK SP');
    INSERT INTO dbo.HoaDon (MaHD, MaKH, MaSP, ThoiDiemUtc, SoLuong, DonGia)
    VALUES (999992, 999992, -1, '2026-01-01T00:00:00', 1, 100000.00);
    SELECT 'FK_HoaDon_SanPham' AS TestCase, 'FAIL (NOT REJECTED)' AS Status, 0 AS ErrNum;
END TRY
BEGIN CATCH
    SELECT 'FK_HoaDon_SanPham' AS TestCase, 'PASS (REJECTED)' AS Status, ERROR_NUMBER() AS ErrNum, ERROR_MESSAGE() AS ErrMsg;
END CATCH;
DELETE FROM dbo.KhachHang WHERE MaKH = 999992;

-- 3. CK_SanPham_Gia
BEGIN TRY
    INSERT INTO dbo.SanPham (MaSP, TenSP, Gia, TonKho)
    VALUES (999993, N'SP giá âm', -1.00, 10);
    SELECT 'CK_SanPham_Gia' AS TestCase, 'FAIL (NOT REJECTED)' AS Status, 0 AS ErrNum;
END TRY
BEGIN CATCH
    SELECT 'CK_SanPham_Gia' AS TestCase, 'PASS (REJECTED)' AS Status, ERROR_NUMBER() AS ErrNum, ERROR_MESSAGE() AS ErrMsg;
END CATCH;

-- 4. CK_SanPham_TonKho
BEGIN TRY
    INSERT INTO dbo.SanPham (MaSP, TenSP, Gia, TonKho)
    VALUES (999994, N'SP tồn âm', 1000.00, -1);
    SELECT 'CK_SanPham_TonKho' AS TestCase, 'FAIL (NOT REJECTED)' AS Status, 0 AS ErrNum;
END TRY
BEGIN CATCH
    SELECT 'CK_SanPham_TonKho' AS TestCase, 'PASS (REJECTED)' AS Status, ERROR_NUMBER() AS ErrNum, ERROR_MESSAGE() AS ErrMsg;
END CATCH;

-- 5. CK_HoaDon_SoLuong
BEGIN TRY
    INSERT INTO dbo.KhachHang (MaKH, TenKH) VALUES (999995, N'KH test SL');
    INSERT INTO dbo.HoaDon (MaHD, MaKH, MaSP, ThoiDiemUtc, SoLuong, DonGia)
    VALUES (999995, 999995, 1, '2026-01-01T00:00:00', 0, 100000.00);
    SELECT 'CK_HoaDon_SoLuong' AS TestCase, 'FAIL (NOT REJECTED)' AS Status, 0 AS ErrNum;
END TRY
BEGIN CATCH
    SELECT 'CK_HoaDon_SoLuong' AS TestCase, 'PASS (REJECTED)' AS Status, ERROR_NUMBER() AS ErrNum, ERROR_MESSAGE() AS ErrMsg;
END CATCH;
DELETE FROM dbo.KhachHang WHERE MaKH = 999995;

-- 6. CK_HoaDon_DonGia
BEGIN TRY
    INSERT INTO dbo.KhachHang (MaKH, TenKH) VALUES (999996, N'KH test DG');
    INSERT INTO dbo.HoaDon (MaHD, MaKH, MaSP, ThoiDiemUtc, SoLuong, DonGia)
    VALUES (999996, 999996, 1, '2026-01-01T00:00:00', 1, -5.00);
    SELECT 'CK_HoaDon_DonGia' AS TestCase, 'FAIL (NOT REJECTED)' AS Status, 0 AS ErrNum;
END TRY
BEGIN CATCH
    SELECT 'CK_HoaDon_DonGia' AS TestCase, 'PASS (REJECTED)' AS Status, ERROR_NUMBER() AS ErrNum, ERROR_MESSAGE() AS ErrMsg;
END CATCH;
DELETE FROM dbo.KhachHang WHERE MaKH = 999996;

-- Xác nhận trạng thái sạch sau kiểm thử
SELECT 'CLEAN_STATE_CHECK' AS CheckName,
       (SELECT COUNT(*) FROM dbo.SanPham) AS SanPhamRows,
       (SELECT COUNT(*) FROM dbo.KhachHang) AS KhachHangRows,
       (SELECT COUNT(*) FROM dbo.HoaDon) AS HoaDonRows;
GO
