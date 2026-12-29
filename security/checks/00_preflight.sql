USE master;
SELECT SERVERPROPERTY('ServerName') AS MayChu,
       SERVERPROPERTY('Edition') AS Edition,
       SERVERPROPERTY('ProductVersion') AS Build,
       SERVERPROPERTY('IsIntegratedSecurityOnly') AS ChiWindows,
       DB_ID(N'SupermarketAuditDB') AS MaCSDL,
       ORIGINAL_LOGIN() AS BaoTri, @@SPID AS SPID,
       SYSUTCDATETIME() AS UtcServer;
SELECT name, type_desc, is_disabled, default_database_name
FROM sys.server_principals
WHERE name IN (N'QuanLy', N'NhanVien');

IF CONVERT(int,SERVERPROPERTY('IsIntegratedSecurityOnly'))<>0
    THROW 51001,N'Lab đang chỉ dùng Windows. Báo quản trị viên trước bước tạo login.',1;
IF DB_ID(N'SupermarketAuditDB') IS NULL
    THROW 51002,N'Chưa tìm được CSDL do VT2 bàn giao.',1;
