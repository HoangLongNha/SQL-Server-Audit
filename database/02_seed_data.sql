/*
Phụ trách: VT2 (Quốc) — Task 2.2
Mục đích: Nạp bộ dữ liệu giả lập TÁI HIỆN 100% (deterministic, KHÔNG dùng RAND/NEWID/GETDATE):
          - dbo.SanPham:    5.000 dòng (tính cả dòng mẫu MaSP = 1, Gia = 100000.00, TonKho = 100)
          - dbo.KhachHang: 20.000 dòng
          - dbo.HoaDon:   100.000 dòng (nạp 10 lô x 10.000 kèm OPTION (MAXDOP 1, LOOP JOIN)
                                        để tránh treo RESOURCE_SEMAPHORE trên máy RAM thấp)
Đầu vào: Database SupermarketAuditDB đã tạo từ 01_create_database.sql.
Chạy lại an toàn: Toàn bộ xóa dữ liệu cũ, nạp theo lô và kiểm tra số dòng nằm trong MỘT
                  transaction nguyên tử (SET XACT_ABORT ON) để rollback sạch nếu có lỗi giữa chừng.
*/

USE SupermarketAuditDB;
GO

SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET XACT_ABORT ON;

IF DB_NAME() <> N'SupermarketAuditDB'
    THROW 50020, N'Lỗi bảo vệ: phiên hiện không ở SupermarketAuditDB; dừng seed dữ liệu.', 1;

IF @@TRANCOUNT > 0
    THROW 50021, N'Không chạy 02_seed_data.sql bên trong transaction bao ngoài.', 1;

DECLARE @StartTime DATETIME2(3) = SYSUTCDATETIME();
PRINT N'[VT2][02_seed_data] Bắt đầu nạp dữ liệu xác định (deterministic, atomic transaction)...';

BEGIN TRY
    BEGIN TRANSACTION;

    -- Làm sạch theo đúng thứ tự ràng buộc khóa ngoại (giữ khả năng chạy lại)
    DELETE FROM dbo.HoaDon;
    DELETE FROM dbo.KhachHang;
    DELETE FROM dbo.SanPham WHERE MaSP <> 1;

    -- Bảo đảm dòng mẫu MaSP = 1 đúng hợp đồng Shared Contracts
    IF EXISTS (SELECT 1 FROM dbo.SanPham WHERE MaSP = 1)
    BEGIN
        UPDATE dbo.SanPham
        SET TenSP  = N'Sản phẩm thử nghiệm',
            Gia    = 100000.00,
            TonKho = 100
        WHERE MaSP = 1;
    END
    ELSE
    BEGIN
        INSERT INTO dbo.SanPham (MaSP, TenSP, Gia, TonKho)
        VALUES (1, N'Sản phẩm thử nghiệm', 100000.00, 100);
    END;

    -- 1. Sinh 4.999 sản phẩm còn lại (MaSP = 2..5000 -> tổng 5.000 dòng)
    ;WITH E1(N) AS (SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1),
          E2(N) AS (SELECT 1 FROM E1 a CROSS JOIN E1 b),
          E4(N) AS (SELECT 1 FROM E2 a CROSS JOIN E2 b),
          Tally(n) AS (SELECT TOP (4999) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) + 1 FROM E4)
    INSERT INTO dbo.SanPham (MaSP, TenSP, Gia, TonKho)
    SELECT
        CAST(n AS INT),
        CONCAT(N'Sản phẩm ', RIGHT(CONCAT(N'0000', CAST(n AS NVARCHAR(10))), 4)),
        CAST(10000 + ((n * 137) % 490) * 1000 AS DECIMAL(12, 2)),
        CAST(10 + ((n * 29) % 491) AS INT)
    FROM Tally
    OPTION (MAXDOP 1);

    -- 2. Sinh 20.000 khách hàng giả lập (MaKH = 1..20000)
    ;WITH E1(N) AS (SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1),
          E2(N) AS (SELECT 1 FROM E1 a CROSS JOIN E1 b),
          E4(N) AS (SELECT 1 FROM E2 a CROSS JOIN E2 b),
          E5(N) AS (SELECT 1 FROM E4 a CROSS JOIN (VALUES (1), (2)) b(v)),
          Tally(n) AS (SELECT TOP (20000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) FROM E5)
    INSERT INTO dbo.KhachHang (MaKH, TenKH)
    SELECT
        CAST(n AS INT),
        CONCAT(N'Khách hàng ', RIGHT(CONCAT(N'00000', CAST(n AS NVARCHAR(10))), 5))
    FROM Tally
    OPTION (MAXDOP 1);

    -- 3. Sinh 100.000 hóa đơn theo 10 lô x 10.000 dòng (dùng BIGINT tránh tràn số INT)
    DECLARE @BatchStart INT = 1;
    DECLARE @BatchSize  INT = 10000;
    DECLARE @TotalInv   INT = 100000;

    WHILE @BatchStart <= @TotalInv
    BEGIN
        ;WITH E1(N) AS (SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1 UNION ALL SELECT 1),
              E2(N) AS (SELECT 1 FROM E1 a CROSS JOIN E1 b),
              E4(N) AS (SELECT 1 FROM E2 a CROSS JOIN E2 b),
              Tally(n) AS (
                  SELECT TOP (@BatchSize)
                      CAST(@BatchStart - 1 + ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS BIGINT)
                  FROM E4
              )
        INSERT INTO dbo.HoaDon (MaHD, MaKH, MaSP, ThoiDiemUtc, SoLuong, DonGia)
        SELECT
            CAST(t.n AS INT),
            CAST(((t.n * 7919) % 20000) + 1 AS INT),
            CAST(((t.n * 104729) % 5000) + 1 AS INT),
            DATEADD(SECOND, CAST((t.n * 317) % 31536000 AS INT), CAST('2026-01-01T00:00:00' AS DATETIME2(0))),
            CAST(((t.n * 13) % 5) + 1 AS INT),
            sp.Gia
        FROM Tally t
        INNER JOIN dbo.SanPham sp
            ON sp.MaSP = CAST(((t.n * 104729) % 5000) + 1 AS INT)
        OPTION (MAXDOP 1, LOOP JOIN);

        SET @BatchStart += @BatchSize;
    END;

    -- 4. Kiểm tra số dòng và dòng mẫu ngay bên trong transaction trước khi COMMIT
    IF (SELECT COUNT(*) FROM dbo.SanPham) <> 5000
        OR (SELECT COUNT(*) FROM dbo.KhachHang) <> 20000
        OR (SELECT COUNT(*) FROM dbo.HoaDon) <> 100000
        OR NOT EXISTS (
            SELECT 1
            FROM dbo.SanPham
            WHERE MaSP = 1
              AND TenSP = N'Sản phẩm thử nghiệm'
              AND Gia = 100000.00
              AND TonKho = 100
        )
    BEGIN
        THROW 50022, N'Lỗi seed: số dòng hoặc dòng mẫu MaSP = 1 không khớp kỳ vọng; rollback toàn bộ.', 1;
    END;

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

DECLARE @ElapsedMs INT = DATEDIFF(MILLISECOND, @StartTime, SYSUTCDATETIME());
PRINT CONCAT(N'[VT2][02_seed_data] Nạp xong (atomic) trong ', @ElapsedMs, N' ms.');

-- Kiểm tra toàn vẹn ràng buộc toàn CSDL
DBCC CHECKCONSTRAINTS WITH ALL_CONSTRAINTS;

-- Bảng đếm số dòng và Checksum xác định (để chứng minh tái hiện giống hệt giữa các lần chạy)
SELECT
    'dbo.SanPham' AS TableName,
    COUNT(*)      AS ActualRows,
    5000          AS TargetRows,
    CHECKSUM_AGG(BINARY_CHECKSUM(MaSP, TenSP, Gia, TonKho)) AS DeterministicChecksum
FROM dbo.SanPham
UNION ALL
SELECT
    'dbo.KhachHang',
    COUNT(*),
    20000,
    CHECKSUM_AGG(BINARY_CHECKSUM(MaKH, TenKH))
FROM dbo.KhachHang
UNION ALL
SELECT
    'dbo.HoaDon',
    COUNT(*),
    100000,
    CHECKSUM_AGG(BINARY_CHECKSUM(MaHD, MaKH, MaSP, ThoiDiemUtc, SoLuong, DonGia))
FROM dbo.HoaDon;

-- Xác nhận lại dòng mẫu MaSP = 1
SELECT MaSP, TenSP, Gia, TonKho
FROM dbo.SanPham
WHERE MaSP = 1;

-- Kiểm tra môi trường chạy seed
SELECT
    CAST(SERVERPROPERTY('MachineName') AS NVARCHAR(128))    AS MachineName,
    CAST(SERVERPROPERTY('ServerName') AS NVARCHAR(128))     AS ServerName,
    CAST(SERVERPROPERTY('Edition') AS NVARCHAR(128))        AS Edition,
    CAST(SERVERPROPERTY('ProductVersion') AS NVARCHAR(128)) AS ProductVersion,
    CAST(SERVERPROPERTY('ProductLevel') AS NVARCHAR(128))   AS ProductLevel,
    @ElapsedMs                                              AS ElapsedMs;
GO
