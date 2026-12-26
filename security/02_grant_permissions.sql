USE [SupermarketAuditDB];
IF DB_NAME() <> N'SupermarketAuditDB' OR @@TRANCOUNT <> 0
    THROW 51003, N'Sai CSDL hoặc còn giao dịch mở.', 1;
SET IMPLICIT_TRANSACTIONS OFF;
-- Không cấp quyền nếu role hoặc thành viên bị thay đổi giữa hai script.
IF OBJECT_ID(N'dbo.SanPham',N'U') IS NULL OR
   NOT EXISTS (SELECT 1 FROM dbo.SanPham WHERE MaSP=1 AND TenSP=N'Sản phẩm thử nghiệm')
    THROW 51011,N'Sai bảng hoặc thiếu dòng thử của VT2.',1;
DECLARE @expected TABLE (u sysname, r sysname);
INSERT @expected VALUES (N'QuanLy',N'rl_QuanLy'),(N'NhanVien',N'rl_NhanVien');
IF (SELECT COUNT(*) FROM @expected e
    JOIN sys.database_principals u ON u.name=e.u AND u.sid=SUSER_SID(e.u) AND u.type='S'
    JOIN sys.database_principals r ON r.name=e.r AND r.type='R'
    JOIN sys.database_role_members m ON m.member_principal_id=u.principal_id AND m.role_principal_id=r.principal_id)<>2
    OR (SELECT COUNT(*) FROM sys.database_role_members
        WHERE USER_NAME(member_principal_id) IN (N'QuanLy',N'NhanVien',N'rl_QuanLy',N'rl_NhanVien')
        OR USER_NAME(role_principal_id) IN (N'rl_QuanLy',N'rl_NhanVien'))<>2
    THROW 51012,N'Sai login, user hoặc membership. Không thay đổi quyền.',1;
IF EXISTS (SELECT 1 FROM sys.database_permissions
    WHERE class=1 AND major_id=OBJECT_ID(N'dbo.SanPham') AND minor_id>0
    AND permission_name=N'UPDATE' AND state IN ('G','W')
    AND USER_NAME(grantee_principal_id) IN (N'NhanVien',N'rl_NhanVien',N'public'))
    THROW 51013,N'Có GRANT UPDATE cấp cột. Kiểm tra trước khi cấp quyền.',1;
SET XACT_ABORT ON;
BEGIN TRY
    BEGIN TRANSACTION;
    GRANT SELECT, UPDATE ON OBJECT::dbo.SanPham TO [rl_QuanLy];
    GRANT SELECT ON OBJECT::dbo.SanPham TO [rl_NhanVien];
    DENY UPDATE ON OBJECT::dbo.SanPham TO [rl_NhanVien];
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

-- Ai thuộc role nào? Login và user phải trùng tên.
SELECT SUSER_SNAME(u.sid) AS TenLogin, u.name AS TenUser, r.name AS TenRole
FROM sys.database_role_members AS m
JOIN sys.database_principals AS u ON u.principal_id = m.member_principal_id
JOIN sys.database_principals AS r ON r.principal_id = m.role_principal_id
WHERE u.name IN (N'QuanLy', N'NhanVien')
   OR r.name IN (N'rl_QuanLy', N'rl_NhanVien');

-- Xem cả các GRANT cấp cột. minor_id = 0 nghĩa là cấp đối tượng.
SELECT USER_NAME(p.grantee_principal_id) AS NguoiNhan, p.permission_name,
       p.state_desc, p.minor_id, COL_NAME(p.major_id, p.minor_id) AS TenCot
FROM sys.database_permissions AS p
WHERE p.class = 1 AND p.major_id = OBJECT_ID(N'dbo.SanPham')
ORDER BY NguoiNhan, p.minor_id, p.permission_name;
