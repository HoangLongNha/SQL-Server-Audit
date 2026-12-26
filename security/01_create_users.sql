-- VT3 · 3.2 · Chạy từ phiên quản trị trên lab. Mở security/README.md trước.
-- Cách 1: tạo trước cả hai SQL Login mới bằng SSMS rồi chạy nguyên tệp.
-- Cách 2: trên bản sao 01_create_users.local.sql, nhập 2 bí mật cục bộ
-- thay NULL trong bộ nhớ SSMS. Không lưu, commit, chụp hình hoặc in mật khẩu.
-- Không tái sử dụng tài khoản có sẵn nếu chưa xác nhận dành riêng cho bài.
USE [SupermarketAuditDB];
SET IMPLICIT_TRANSACTIONS OFF;
IF DB_NAME()<>N'SupermarketAuditDB' OR @@TRANCOUNT<>0
    THROW 51003,N'Sai CSDL hoặc còn giao dịch mở.',1;
IF ISNULL(CONVERT(int,SERVERPROPERTY('IsIntegratedSecurityOnly')),1)<>0
    THROW 51004,N'Cần lab Mixed Mode cho hai SQL Login thật.',1;
IF OBJECT_ID(N'dbo.SanPham',N'U') IS NULL OR NOT EXISTS (
    SELECT 1 FROM dbo.SanPham WHERE MaSP=1 AND TenSP=N'Sản phẩm thử nghiệm')
    THROW 51005,N'Chưa tìm được sản phẩm mẫu VT2.',1;
IF EXISTS (SELECT 1 FROM sys.database_principals
    WHERE name IN (N'QuanLy',N'NhanVien',N'rl_QuanLy',N'rl_NhanVien')
       OR sid IN (SUSER_SID(N'QuanLy'),SUSER_SID(N'NhanVien')))
    THROW 51006,N'Tên hoặc ánh xạ đã có. Kiểm tra trước khi chạy lại. Không ghi đè.',1;
DECLARE @pQL nvarchar(4000)=NULL, @pNV nvarchar(4000)=NULL;
DECLARE @sql nvarchar(max);
SET XACT_ABORT ON;
BEGIN TRY
    BEGIN TRANSACTION;
    IF @pQL IS NOT NULL OR @pNV IS NOT NULL
    BEGIN
        IF @pQL IS NULL OR @pNV IS NULL OR @pQL=@pNV
            OR DATALENGTH(@pQL) NOT BETWEEN 2 AND 256 OR DATALENGTH(@pNV) NOT BETWEEN 2 AND 256
            THROW 51007,N'Cần hai mật khẩu khác nhau, tối đa 128 ký tự.',1;
        IF EXISTS (SELECT 1 FROM sys.server_principals WHERE name IN (N'QuanLy',N'NhanVien'))
            THROW 51008,N'Login đã có. Dừng, không thay đổi mật khẩu.',1;
        SET @sql=N'CREATE LOGIN [QuanLy] WITH PASSWORD=N'+QUOTENAME(@pQL,'''')+
            N', CHECK_POLICY=ON, DEFAULT_DATABASE=[master];';
        EXEC sys.sp_executesql @sql;
        SET @sql=N'CREATE LOGIN [NhanVien] WITH PASSWORD=N'+QUOTENAME(@pNV,'''')+
            N', CHECK_POLICY=ON, DEFAULT_DATABASE=[master];';
        EXEC sys.sp_executesql @sql;
        SELECT @sql=NULL,@pQL=NULL,@pNV=NULL;
    END;
    IF (SELECT COUNT(*) FROM sys.server_principals
        WHERE name IN (N'QuanLy',N'NhanVien') AND type='S' AND is_disabled=0)<>2
        THROW 51009,N'Cần hai SQL Login riêng đang hoạt động. Xem security/README.md.',1;
    IF EXISTS (SELECT 1 FROM sys.server_role_members m
        JOIN sys.server_principals p ON p.principal_id=m.member_principal_id
        WHERE p.name IN (N'QuanLy',N'NhanVien'))
        OR EXISTS (SELECT 1 FROM sys.server_permissions p
        WHERE SUSER_NAME(p.grantee_principal_id) IN (N'QuanLy',N'NhanVien')
          AND p.state IN ('G','W') AND p.permission_name<>N'CONNECT SQL')
        OR EXISTS (SELECT 1 FROM sys.databases
        WHERE database_id=DB_ID() AND owner_sid IN (SUSER_SID(N'QuanLy'),SUSER_SID(N'NhanVien')))
        THROW 51010,N'Tài khoản có quyền bổ sung hoặc sở hữu database. Dừng để kiểm tra.',1;
    CREATE USER [QuanLy] FOR LOGIN [QuanLy] WITH DEFAULT_SCHEMA=dbo;
    CREATE USER [NhanVien] FOR LOGIN [NhanVien] WITH DEFAULT_SCHEMA=dbo;
    CREATE ROLE [rl_QuanLy] AUTHORIZATION [dbo];
    CREATE ROLE [rl_NhanVien] AUTHORIZATION [dbo];
    ALTER ROLE [rl_QuanLy] ADD MEMBER [QuanLy];
    ALTER ROLE [rl_NhanVien] ADD MEMBER [NhanVien];
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE()<>0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
