/*
Phụ trách: VT2 (Quốc) — Kiểm chứng Task 2.1b
Mục đích: Xác minh chèn hợp lệ và kiểm tra cả 6 ràng buộc (2 FK + 4 CHECK) đều từ chối
          dữ liệu sai với đúng mã lỗi SQL 547 và đúng tên ràng buộc. Mọi ca thử (kể cả
          ca hợp lệ lẫn ca thiếu ràng buộc) đều chạy trong transaction riêng và ROLLBACK
          để không để lại bất kỳ dữ liệu thử nào; khi lệch kỳ vọng sẽ THROW lỗi để sqlcmd -b
          trả mã thoát khác 0.
*/

USE SupermarketAuditDB;
GO

SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET XACT_ABORT OFF;

IF DB_NAME() <> N'SupermarketAuditDB'
    THROW 50040, N'Lỗi bảo vệ: phiên hiện không ở SupermarketAuditDB; dừng kiểm tra ràng buộc.', 1;

IF @@TRANCOUNT > 0
    THROW 50047, N'Không chạy verify_constraints.sql bên trong transaction bao ngoài.', 1;

DECLARE @InitSP INT = (SELECT COUNT(*) FROM dbo.SanPham),
        @InitKH INT = (SELECT COUNT(*) FROM dbo.KhachHang),
        @InitHD INT = (SELECT COUNT(*) FROM dbo.HoaDon),
        @BaseSP INT = ISNULL((SELECT MAX(MaSP) FROM dbo.SanPham), 0) + 1000000,
        @BaseKH INT = ISNULL((SELECT MAX(MaKH) FROM dbo.KhachHang), 0) + 1000000,
        @BaseHD INT = ISNULL((SELECT MAX(MaHD) FROM dbo.HoaDon), 0) + 1000000,
        @Rejected BIT,
        @ErrNum INT,
        @ErrMsg NVARCHAR(4000);

PRINT N'=== TEST HỢP LỆ: Chèn thử KhachHang & HoaDon tham chiếu MaSP=1 (tự rollback) ===';
BEGIN TRANSACTION;
    INSERT INTO dbo.KhachHang (MaKH, TenKH)
    VALUES (@BaseKH, N'Khách kiểm thử ràng buộc');

    INSERT INTO dbo.HoaDon (MaHD, MaKH, MaSP, ThoiDiemUtc, SoLuong, DonGia)
    VALUES (@BaseHD, @BaseKH, 1, '2026-01-01T00:00:00', 2, 100000.00);

    IF NOT EXISTS (SELECT 1 FROM dbo.HoaDon WHERE MaHD = @BaseHD)
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50048, N'FAIL [VALID_INSERT]: không tìm thấy bản ghi hợp lệ vừa chèn.', 1;
    END;

    SELECT 'VALID_INSERT' AS TestCase, 'PASS' AS Status, COUNT(*) AS RowsFound
    FROM dbo.HoaDon WHERE MaHD = @BaseHD;
ROLLBACK TRANSACTION;

PRINT N'=== TEST ÂM (6 ràng buộc, yêu cầu đúng lỗi 547 và đúng tên ràng buộc) ===';

-- 1. FK_HoaDon_KhachHang
SET @Rejected = 0; SET @ErrNum = 0; SET @ErrMsg = N'';
BEGIN TRANSACTION;
    BEGIN TRY
        INSERT INTO dbo.HoaDon (MaHD, MaKH, MaSP, ThoiDiemUtc, SoLuong, DonGia)
        VALUES (@BaseHD + 1, -1, 1, '2026-01-01T00:00:00', 1, 100000.00);
    END TRY
    BEGIN CATCH
        SET @Rejected = 1;
        SET @ErrNum = ERROR_NUMBER();
        SET @ErrMsg = ERROR_MESSAGE();
    END CATCH;
IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
IF @Rejected = 1 AND @ErrNum = 547 AND CHARINDEX(N'FK_HoaDon_KhachHang', @ErrMsg) > 0
    SELECT 'FK_HoaDon_KhachHang' AS TestCase, 'PASS (REJECTED)' AS Status, @ErrNum AS ErrNum, @ErrMsg AS ErrMsg;
ELSE
BEGIN
    SELECT 'FK_HoaDon_KhachHang' AS TestCase, 'FAIL' AS Status, @ErrNum AS ErrNum, @ErrMsg AS ErrMsg;
    THROW 50041, N'FAIL [FK_HoaDon_KhachHang]: kỳ vọng lỗi 547 nêu đúng tên ràng buộc FK_HoaDon_KhachHang.', 1;
END;

-- 2. FK_HoaDon_SanPham (bản ghi KhachHang nền tạo NGOÀI TRY để lỗi trùng khóa không bao giờ thành PASS giả)
SET @Rejected = 0; SET @ErrNum = 0; SET @ErrMsg = N'';
BEGIN TRANSACTION;
    INSERT INTO dbo.KhachHang (MaKH, TenKH) VALUES (@BaseKH + 2, N'KH test FK SP');
    BEGIN TRY
        INSERT INTO dbo.HoaDon (MaHD, MaKH, MaSP, ThoiDiemUtc, SoLuong, DonGia)
        VALUES (@BaseHD + 2, @BaseKH + 2, -1, '2026-01-01T00:00:00', 1, 100000.00);
    END TRY
    BEGIN CATCH
        SET @Rejected = 1;
        SET @ErrNum = ERROR_NUMBER();
        SET @ErrMsg = ERROR_MESSAGE();
    END CATCH;
IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
IF @Rejected = 1 AND @ErrNum = 547 AND CHARINDEX(N'FK_HoaDon_SanPham', @ErrMsg) > 0
    SELECT 'FK_HoaDon_SanPham' AS TestCase, 'PASS (REJECTED)' AS Status, @ErrNum AS ErrNum, @ErrMsg AS ErrMsg;
ELSE
BEGIN
    SELECT 'FK_HoaDon_SanPham' AS TestCase, 'FAIL' AS Status, @ErrNum AS ErrNum, @ErrMsg AS ErrMsg;
    THROW 50042, N'FAIL [FK_HoaDon_SanPham]: kỳ vọng lỗi 547 nêu đúng tên ràng buộc FK_HoaDon_SanPham.', 1;
END;

-- 3. CK_SanPham_Gia
SET @Rejected = 0; SET @ErrNum = 0; SET @ErrMsg = N'';
BEGIN TRANSACTION;
    BEGIN TRY
        INSERT INTO dbo.SanPham (MaSP, TenSP, Gia, TonKho)
        VALUES (@BaseSP + 3, N'SP giá âm', -1.00, 10);
    END TRY
    BEGIN CATCH
        SET @Rejected = 1;
        SET @ErrNum = ERROR_NUMBER();
        SET @ErrMsg = ERROR_MESSAGE();
    END CATCH;
IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
IF @Rejected = 1 AND @ErrNum = 547 AND CHARINDEX(N'CK_SanPham_Gia', @ErrMsg) > 0
    SELECT 'CK_SanPham_Gia' AS TestCase, 'PASS (REJECTED)' AS Status, @ErrNum AS ErrNum, @ErrMsg AS ErrMsg;
ELSE
BEGIN
    SELECT 'CK_SanPham_Gia' AS TestCase, 'FAIL' AS Status, @ErrNum AS ErrNum, @ErrMsg AS ErrMsg;
    THROW 50043, N'FAIL [CK_SanPham_Gia]: kỳ vọng lỗi 547 nêu đúng tên ràng buộc CK_SanPham_Gia.', 1;
END;

-- 4. CK_SanPham_TonKho
SET @Rejected = 0; SET @ErrNum = 0; SET @ErrMsg = N'';
BEGIN TRANSACTION;
    BEGIN TRY
        INSERT INTO dbo.SanPham (MaSP, TenSP, Gia, TonKho)
        VALUES (@BaseSP + 4, N'SP tồn âm', 1000.00, -1);
    END TRY
    BEGIN CATCH
        SET @Rejected = 1;
        SET @ErrNum = ERROR_NUMBER();
        SET @ErrMsg = ERROR_MESSAGE();
    END CATCH;
IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
IF @Rejected = 1 AND @ErrNum = 547 AND CHARINDEX(N'CK_SanPham_TonKho', @ErrMsg) > 0
    SELECT 'CK_SanPham_TonKho' AS TestCase, 'PASS (REJECTED)' AS Status, @ErrNum AS ErrNum, @ErrMsg AS ErrMsg;
ELSE
BEGIN
    SELECT 'CK_SanPham_TonKho' AS TestCase, 'FAIL' AS Status, @ErrNum AS ErrNum, @ErrMsg AS ErrMsg;
    THROW 50044, N'FAIL [CK_SanPham_TonKho]: kỳ vọng lỗi 547 nêu đúng tên ràng buộc CK_SanPham_TonKho.', 1;
END;

-- 5. CK_HoaDon_SoLuong (bản ghi KhachHang nền tạo NGOÀI TRY)
SET @Rejected = 0; SET @ErrNum = 0; SET @ErrMsg = N'';
BEGIN TRANSACTION;
    INSERT INTO dbo.KhachHang (MaKH, TenKH) VALUES (@BaseKH + 5, N'KH test SL');
    BEGIN TRY
        INSERT INTO dbo.HoaDon (MaHD, MaKH, MaSP, ThoiDiemUtc, SoLuong, DonGia)
        VALUES (@BaseHD + 5, @BaseKH + 5, 1, '2026-01-01T00:00:00', 0, 100000.00);
    END TRY
    BEGIN CATCH
        SET @Rejected = 1;
        SET @ErrNum = ERROR_NUMBER();
        SET @ErrMsg = ERROR_MESSAGE();
    END CATCH;
IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
IF @Rejected = 1 AND @ErrNum = 547 AND CHARINDEX(N'CK_HoaDon_SoLuong', @ErrMsg) > 0
    SELECT 'CK_HoaDon_SoLuong' AS TestCase, 'PASS (REJECTED)' AS Status, @ErrNum AS ErrNum, @ErrMsg AS ErrMsg;
ELSE
BEGIN
    SELECT 'CK_HoaDon_SoLuong' AS TestCase, 'FAIL' AS Status, @ErrNum AS ErrNum, @ErrMsg AS ErrMsg;
    THROW 50045, N'FAIL [CK_HoaDon_SoLuong]: kỳ vọng lỗi 547 nêu đúng tên ràng buộc CK_HoaDon_SoLuong.', 1;
END;

-- 6. CK_HoaDon_DonGia (bản ghi KhachHang nền tạo NGOÀI TRY)
SET @Rejected = 0; SET @ErrNum = 0; SET @ErrMsg = N'';
BEGIN TRANSACTION;
    INSERT INTO dbo.KhachHang (MaKH, TenKH) VALUES (@BaseKH + 6, N'KH test DG');
    BEGIN TRY
        INSERT INTO dbo.HoaDon (MaHD, MaKH, MaSP, ThoiDiemUtc, SoLuong, DonGia)
        VALUES (@BaseHD + 6, @BaseKH + 6, 1, '2026-01-01T00:00:00', 1, -5.00);
    END TRY
    BEGIN CATCH
        SET @Rejected = 1;
        SET @ErrNum = ERROR_NUMBER();
        SET @ErrMsg = ERROR_MESSAGE();
    END CATCH;
IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
IF @Rejected = 1 AND @ErrNum = 547 AND CHARINDEX(N'CK_HoaDon_DonGia', @ErrMsg) > 0
    SELECT 'CK_HoaDon_DonGia' AS TestCase, 'PASS (REJECTED)' AS Status, @ErrNum AS ErrNum, @ErrMsg AS ErrMsg;
ELSE
BEGIN
    SELECT 'CK_HoaDon_DonGia' AS TestCase, 'FAIL' AS Status, @ErrNum AS ErrNum, @ErrMsg AS ErrMsg;
    THROW 50046, N'FAIL [CK_HoaDon_DonGia]: kỳ vọng lỗi 547 nêu đúng tên ràng buộc CK_HoaDon_DonGia.', 1;
END;

-- Xác nhận trạng thái sạch (khớp đúng số dòng ban đầu, không còn dữ liệu thử)
IF (SELECT COUNT(*) FROM dbo.SanPham) <> @InitSP
    OR (SELECT COUNT(*) FROM dbo.KhachHang) <> @InitKH
    OR (SELECT COUNT(*) FROM dbo.HoaDon) <> @InitHD
    OR @@TRANCOUNT <> 0
    THROW 50049, N'FAIL [CLEAN_STATE_CHECK]: số dòng sau kiểm thử lệch ban đầu hoặc còn transaction mở.', 1;

SELECT 'CLEAN_STATE_CHECK' AS CheckName,
       (SELECT COUNT(*) FROM dbo.SanPham) AS SanPhamRows,
       (SELECT COUNT(*) FROM dbo.KhachHang) AS KhachHangRows,
       (SELECT COUNT(*) FROM dbo.HoaDon) AS HoaDonRows,
       @@TRANCOUNT AS OpenTransactions;
GO
