USE [SupermarketAuditDB];
IF DB_NAME() <> N'SupermarketAuditDB' THROW 51001, N'Sai CSDL.', 1;
SELECT MaSP, TenSP, Gia, TonKho FROM dbo.SanPham WHERE MaSP = 1;
SELECT name, TYPE_NAME(user_type_id) AS Kieu, max_length AS SoByte,
       precision, scale, is_nullable
FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.SanPham')
ORDER BY column_id;
SELECT name, type_desc FROM sys.database_principals
WHERE name IN (N'QuanLy',N'NhanVien',N'rl_QuanLy',N'rl_NhanVien');
IF (SELECT COUNT(*) FROM dbo.SanPham WHERE MaSP = 1) <> 1
    THROW 51002, N'Cần đúng một sản phẩm MaSP = 1.', 1;
