/*
============================================================
VT4 - AUDIT A
============================================================
Database       : SupermarketAuditDB
Table          : dbo.SanPham
Server Audit   : Audit_Update
Database Spec  : Spec_Update_SanPham
Audit actions  : UPDATE
Principals     : QuanLy, NhanVien
FILEPATH       : C:\SQLAudit\R01\pilot\A\
MAXSIZE        : 64 MB
MAX_ROLLOVER   : UNLIMITED
QUEUE_DELAY    : 1000
ON_FAILURE     : FAIL_OPERATION

Luu y:
- Chay bang Windows Authentication voi tai khoan sysadmin.
- Audit B phai OFF trong pilot A.
- Chua chay T1-T4 trong buoc cau hinh nay.
============================================================
*/

------------------------------------------------------------
-- 1. KIEM TRA MOI TRUONG VA TRANG THAI BAN DAU
------------------------------------------------------------
USE [master];
GO

SET NOCOUNT ON;

IF DB_ID(N'SupermarketAuditDB') IS NULL
    THROW 51001, N'Khong tim thay database SupermarketAuditDB.', 1;

IF ISNULL(IS_SRVROLEMEMBER(N'sysadmin'), 0) <> 1
    THROW 51002, N'Can chay script bang tai khoan sysadmin.', 1;

IF EXISTS (
    SELECT 1
    FROM sys.server_audits
    WHERE name = N'Audit_Update'
)
    THROW 51003, N'Audit_Update da ton tai. Dung lai de kiem tra.', 1;

IF EXISTS (
    SELECT 1
    FROM sys.server_audits
    WHERE name = N'Audit_SelectUpdate'
      AND is_state_enabled = 1
)
    THROW 51004, N'Audit B dang bat. Khong the chay pilot A.', 1;
GO

------------------------------------------------------------
-- 2. KIEM TRA DATABASE, TABLE VA DATABASE PRINCIPALS
------------------------------------------------------------
USE [SupermarketAuditDB];
GO

IF OBJECT_ID(N'dbo.SanPham', N'U') IS NULL
    THROW 51005, N'Khong tim thay bang dbo.SanPham.', 1;

IF USER_ID(N'QuanLy') IS NULL
    THROW 51006, N'Khong tim thay database user QuanLy.', 1;

IF USER_ID(N'NhanVien') IS NULL
    THROW 51007, N'Khong tim thay database user NhanVien.', 1;

IF EXISTS (
    SELECT 1
    FROM sys.database_audit_specifications
    WHERE name = N'Spec_Update_SanPham'
)
    THROW 51008, N'Spec_Update_SanPham da ton tai. Dung lai de kiem tra.', 1;

IF EXISTS (
    SELECT 1
    FROM sys.database_audit_specifications
    WHERE name = N'Spec_SelectUpdate_SanPham'
      AND is_state_enabled = 1
)
    THROW 51009, N'Specification B dang bat. Khong the chay pilot A.', 1;
GO

------------------------------------------------------------
-- 3. TAO SERVER AUDIT A
------------------------------------------------------------
USE [master];
GO

CREATE SERVER AUDIT [Audit_Update]
TO FILE
(
    FILEPATH = N'C:\SQLAudit\R01\pilot\A\',
    MAXSIZE = 64 MB,
    MAX_ROLLOVER_FILES = UNLIMITED,
    RESERVE_DISK_SPACE = OFF
)
WITH
(
    QUEUE_DELAY = 1000,
    ON_FAILURE = FAIL_OPERATION
);
GO

------------------------------------------------------------
-- 4. TAO DATABASE AUDIT SPECIFICATION A
------------------------------------------------------------
USE [SupermarketAuditDB];
GO

CREATE DATABASE AUDIT SPECIFICATION [Spec_Update_SanPham]
FOR SERVER AUDIT [Audit_Update]
ADD
(
    UPDATE ON OBJECT::[dbo].[SanPham]
    BY [QuanLy], [NhanVien]
)
WITH (STATE = OFF);
GO

------------------------------------------------------------
-- 5. BAT SERVER AUDIT A
------------------------------------------------------------
USE [master];
GO

ALTER SERVER AUDIT [Audit_Update]
WITH (STATE = ON);
GO

------------------------------------------------------------
-- 6. BAT DATABASE AUDIT SPECIFICATION A
------------------------------------------------------------
USE [SupermarketAuditDB];
GO

ALTER DATABASE AUDIT SPECIFICATION [Spec_Update_SanPham]
WITH (STATE = ON);
GO

------------------------------------------------------------
-- 7. KIEM TRA SERVER AUDIT A
------------------------------------------------------------
USE [master];
GO

SELECT
    a.name,
    a.type_desc,
    a.is_state_enabled,
    a.queue_delay,
    a.on_failure_desc,
    f.log_file_path,
    f.max_file_size,
    f.max_rollover_files,
    f.reserve_disk_space
FROM sys.server_audits AS a
LEFT JOIN sys.server_file_audits AS f
    ON a.audit_id = f.audit_id
WHERE a.name = N'Audit_Update';
GO

------------------------------------------------------------
-- 8. KIEM TRA DATABASE AUDIT SPECIFICATION A
------------------------------------------------------------
USE [SupermarketAuditDB];
GO

SELECT
    s.name AS SpecificationName,
    s.is_state_enabled,
    d.audit_action_name,
    d.class_desc,
    OBJECT_SCHEMA_NAME(d.major_id) AS SchemaName,
    OBJECT_NAME(d.major_id) AS ObjectName,
    USER_NAME(d.audited_principal_id) AS DatabasePrincipal,
    d.audited_result
FROM sys.database_audit_specifications AS s
JOIN sys.database_audit_specification_details AS d
    ON s.database_specification_id = d.database_specification_id
WHERE s.name = N'Spec_Update_SanPham'
ORDER BY DatabasePrincipal;
GO