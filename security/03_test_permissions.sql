-- VT3 · Chạy trên từng kết nối SQL Login thật. Lưu ba lưới và Messages.
-- QuanLy kỳ vọng SELECT/UPDATE/Gia = 1/1/1, NhanVien = 1/0/0.
USE [SupermarketAuditDB];
SET IMPLICIT_TRANSACTIONS OFF;
SET NOCOUNT OFF;
IF @@TRANCOUNT <> 0 THROW 51007, N'Vẫn còn giao dịch mở.', 1;
SELECT SERVERPROPERTY('ServerName') AS MayChu, DB_NAME() AS CSDL,
       ORIGINAL_LOGIN() AS LoginGoc, SUSER_SNAME() AS LoginHienTai,
       USER_NAME() AS TenUser, @@SPID AS SPID, @@TRANCOUNT AS GiaoDich,
       IS_SRVROLEMEMBER('sysadmin') AS LaSysadmin,
       IS_MEMBER('db_owner') AS LaDbOwner,
       IS_MEMBER('rl_QuanLy') AS LaQL, IS_MEMBER('rl_NhanVien') AS LaNV,
       HAS_PERMS_BY_NAME('dbo.SanPham','OBJECT','SELECT') AS DuocDoc,
       HAS_PERMS_BY_NAME('dbo.SanPham','OBJECT','UPDATE') AS DuocSua,
       HAS_PERMS_BY_NAME('dbo.SanPham','OBJECT','UPDATE','Gia','COLUMN') AS SuaGia,
       SYSUTCDATETIME() AS UtcServer;
SELECT name AS Cot,
       HAS_PERMS_BY_NAME('dbo.SanPham','OBJECT','UPDATE',name,'COLUMN') AS SuaCot
FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.SanPham');
SELECT name, type, usage FROM sys.user_token WHERE type = 'ROLE';

DECLARE @who sysname=ORIGINAL_LOGIN();
DECLARE @canEdit int=CASE WHEN @who=N'QuanLy' THEN 1 ELSE 0 END;
IF @who NOT IN (N'QuanLy',N'NhanVien') OR SUSER_SNAME()<>@who OR USER_NAME()<>@who
    OR ISNULL(IS_SRVROLEMEMBER('sysadmin'),1)<>0 OR ISNULL(IS_MEMBER('db_owner'),1)<>0
    OR ISNULL(IS_MEMBER('rl_QuanLy'),-1)<>@canEdit
    OR ISNULL(IS_MEMBER('rl_NhanVien'),-1)<>1-@canEdit
    OR EXISTS (SELECT 1 FROM sys.user_token WHERE type='ROLE'
               AND name NOT IN (N'public',CONCAT(N'rl_',@who)))
    THROW 51014,N'Sai danh tính hoặc vai trò. Dừng trước khi thử quyền.',1;
IF ISNULL(HAS_PERMS_BY_NAME('dbo.SanPham','OBJECT','SELECT'),0)<>1
    OR ISNULL(HAS_PERMS_BY_NAME('dbo.SanPham','OBJECT','UPDATE'),-1)<>@canEdit
    OR ISNULL(HAS_PERMS_BY_NAME('dbo.SanPham','OBJECT','UPDATE','Gia','COLUMN'),-1)<>@canEdit
    OR (@canEdit=0 AND EXISTS (SELECT 1 FROM sys.columns
        WHERE object_id=OBJECT_ID(N'dbo.SanPham') AND
          ISNULL(HAS_PERMS_BY_NAME('dbo.SanPham','OBJECT','UPDATE',name,'COLUMN'),-1)<>0))
    THROW 51015,N'Quyền bảng hoặc cột không khớp. Không chạy T1 đến T4.',1;
PRINT N'Đúng ma trận cho phiên hiện tại. Kiểm tra phiên còn lại và xác nhận Audit tắt trước lượt 3.2.';
