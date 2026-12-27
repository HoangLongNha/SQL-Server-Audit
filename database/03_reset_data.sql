/*
Phụ trách: VT2 (Quốc) — Task 2.3
Mục đích: Khôi phục đúng 1 dòng sản phẩm thử nghiệm (MaSP = 1) về trạng thái đầu vòng
          (Gia = 100000.00, TonKho = 100) bằng tài khoản bảo trì riêng.
Đầu vào: Database SupermarketAuditDB đã có bảng dbo.SanPham và dòng mẫu MaSP = 1.
Lưu ý: Chỉ chạy bằng kết nối bảo trì (ngoài phạm vi Audit của QuanLy và NhanVien).
*/

USE SupermarketAuditDB;
GO

SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET XACT_ABORT ON;

IF DB_NAME() <> N'SupermarketAuditDB'
    THROW 50030, N'Lỗi bảo vệ: phiên hiện không ở SupermarketAuditDB; dừng reset dữ liệu.', 1;

SELECT
    ORIGINAL_LOGIN() AS MaintenanceOriginalLogin,
    SUSER_SNAME()    AS MaintenanceServerPrincipal,
    USER_NAME()      AS MaintenanceDatabaseUser,
    CONVERT(VARCHAR(30), SYSUTCDATETIME(), 126) + 'Z' AS ResetStartedAtUtc;

SELECT MaSP, TenSP, Gia AS GiaTruocReset, TonKho AS TonKhoTruocReset
FROM dbo.SanPham
WHERE MaSP = 1;

BEGIN TRANSACTION;

    UPDATE dbo.SanPham
    SET Gia    = 100000.00,
        TonKho = 100
    WHERE MaSP = 1;

    IF @@ROWCOUNT <> 1
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50001, N'Lỗi reset: cần cập nhật đúng 1 dòng (MaSP = 1).', 1;
    END;

COMMIT TRANSACTION;

SELECT MaSP, TenSP, Gia AS GiaSauReset, TonKho AS TonKhoSauReset
FROM dbo.SanPham
WHERE MaSP = 1;

PRINT N'[VT2][03_reset_data] Đã khôi phục MaSP = 1 về Gia = 100000.00, TonKho = 100.';
GO
