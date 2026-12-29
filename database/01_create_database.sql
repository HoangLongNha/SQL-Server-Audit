/*
Phụ trách: VT2 (Quốc) — Task 2.1 & 2.1b
Mục đích: Tạo CSDL SupermarketAuditDB, ba bảng dbo.SanPham, dbo.KhachHang, dbo.HoaDon
          cùng đầy đủ ràng buộc PK/FK/CHECK và đúng 1 dòng sản phẩm mẫu (MaSP = 1).
Đầu vào: Kết nối tài khoản bảo trì có quyền tạo/xóa database.
Lưu ý:
- Script chạy sạch từ đầu (drop & recreate SupermarketAuditDB).
- Nên chạy bằng sqlcmd có cờ -b (dừng ngay khi có lỗi) hoặc bật SQLCMD Mode (:on error exit) trong SSMS.
- Mọi batch ghi DDL/dữ liệu và kiểm tra đều kiểm DB_NAME() = N'SupermarketAuditDB' để tuyệt đối
  không tạo nhầm bảng trong master nếu CREATE DATABASE hoặc USE thất bại.
*/

SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

USE master;
GO

IF DB_ID(N'SupermarketAuditDB') IS NOT NULL
BEGIN
    ALTER DATABASE SupermarketAuditDB SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE SupermarketAuditDB;
END;
GO

CREATE DATABASE SupermarketAuditDB;
GO

USE SupermarketAuditDB;
GO

SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET XACT_ABORT ON;

IF DB_NAME() <> N'SupermarketAuditDB'
    THROW 50010, N'Lỗi bảo vệ: phiên hiện không ở SupermarketAuditDB; dừng tạo bảng để tránh ghi vào master.', 1;

IF @@TRANCOUNT > 0
    THROW 50011, N'Không chạy 01_create_database.sql bên trong transaction bao ngoài.', 1;

BEGIN TRY
    BEGIN TRANSACTION;

    -- 1. Bảng dbo.SanPham (Task 2.1)
    CREATE TABLE dbo.SanPham (
        MaSP   INT            NOT NULL,
        TenSP  NVARCHAR(100)  NOT NULL,
        Gia    DECIMAL(12, 2) NOT NULL,
        TonKho INT            NOT NULL,
        CONSTRAINT PK_SanPham PRIMARY KEY CLUSTERED (MaSP),
        CONSTRAINT CK_SanPham_Gia CHECK (Gia >= 0),
        CONSTRAINT CK_SanPham_TonKho CHECK (TonKho >= 0)
    );

    -- 2. Bảng dbo.KhachHang (Task 2.1b)
    CREATE TABLE dbo.KhachHang (
        MaKH  INT           NOT NULL,
        TenKH NVARCHAR(100) NOT NULL,
        CONSTRAINT PK_KhachHang PRIMARY KEY CLUSTERED (MaKH)
    );

    -- 3. Bảng dbo.HoaDon (Task 2.1b — mô hình giả lập 1 mặt hàng/hóa đơn)
    CREATE TABLE dbo.HoaDon (
        MaHD        INT            NOT NULL,
        MaKH        INT            NOT NULL,
        MaSP        INT            NOT NULL,
        ThoiDiemUtc DATETIME2(0)   NOT NULL,
        SoLuong     INT            NOT NULL,
        DonGia      DECIMAL(12, 2) NOT NULL,
        CONSTRAINT PK_HoaDon PRIMARY KEY CLUSTERED (MaHD),
        CONSTRAINT FK_HoaDon_KhachHang FOREIGN KEY (MaKH) REFERENCES dbo.KhachHang (MaKH),
        CONSTRAINT FK_HoaDon_SanPham   FOREIGN KEY (MaSP) REFERENCES dbo.SanPham (MaSP),
        CONSTRAINT CK_HoaDon_SoLuong   CHECK (SoLuong > 0),
        CONSTRAINT CK_HoaDon_DonGia    CHECK (DonGia >= 0)
    );

    -- Đúng 1 dòng sản phẩm mẫu phục vụ kịch bản T1–T4
    INSERT INTO dbo.SanPham (MaSP, TenSP, Gia, TonKho)
    VALUES (1, N'Sản phẩm thử nghiệm', 100000.00, 100);

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

IF DB_NAME() <> N'SupermarketAuditDB'
    THROW 50010, N'Lỗi bảo vệ: phiên hiện không ở SupermarketAuditDB; dừng kiểm tra sau tạo bảng.', 1;

-- Kiểm tra môi trường, bảng, ràng buộc và dòng mẫu sau khi dựng
SELECT
    CAST(SERVERPROPERTY('MachineName') AS NVARCHAR(128))    AS MachineName,
    CAST(SERVERPROPERTY('ServerName') AS NVARCHAR(128))     AS ServerName,
    CAST(SERVERPROPERTY('Edition') AS NVARCHAR(128))        AS Edition,
    CAST(SERVERPROPERTY('ProductVersion') AS NVARCHAR(128)) AS ProductVersion,
    CAST(SERVERPROPERTY('ProductLevel') AS NVARCHAR(128))   AS ProductLevel,
    DB_NAME()                                               AS CurrentDatabase,
    ORIGINAL_LOGIN()                                        AS MaintenanceLogin;

SELECT s.name AS SchemaName, t.name AS TableName
FROM sys.tables t
JOIN sys.schemas s ON s.schema_id = t.schema_id
ORDER BY t.name;

SELECT
    tc.TABLE_NAME,
    tc.CONSTRAINT_NAME,
    tc.CONSTRAINT_TYPE
FROM INFORMATION_SCHEMA.TABLE_CONSTRAINTS tc
ORDER BY tc.TABLE_NAME, tc.CONSTRAINT_TYPE, tc.CONSTRAINT_NAME;

SELECT MaSP, TenSP, Gia, TonKho
FROM dbo.SanPham
WHERE MaSP = 1;

PRINT N'[VT2][01_create_database] Hoàn tất tạo SupermarketAuditDB (3 bảng + dòng mẫu MaSP=1).';
GO
