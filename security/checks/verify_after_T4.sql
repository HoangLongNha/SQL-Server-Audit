USE [SupermarketAuditDB];
IF DB_NAME() <> N'SupermarketAuditDB' OR @@TRANCOUNT <> 0
   OR ORIGINAL_LOGIN() IN (N'QuanLy',N'NhanVien')
    THROW 51008, N'Kiểm tra lại kết nối bảo trì.', 1;
SELECT SYSUTCDATETIME() AS UtcKiemTra, @@SPID AS SPID_BT,
       ORIGINAL_LOGIN() AS BaoTri, MaSP, Gia, TonKho
FROM dbo.SanPham WHERE MaSP = 1;
IF (SELECT COUNT(*) FROM dbo.SanPham WHERE MaSP = 1 AND Gia = 120000 AND TonKho = 100) <> 1
    THROW 51010, N'Sai giá sau T4. Giữ bằng chứng và dừng.', 1;
