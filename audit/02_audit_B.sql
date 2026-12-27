
/*
============================================================
VT4 - AUDIT B
============================================================
Database       : SupermarketAuditDB
Table          : dbo.SanPham
Server Audit   : Audit_SelectUpdate
Database Spec  : Spec_SelectUpdate_SanPham
Audit actions  : SELECT, UPDATE
Principals     : QuanLy, NhanVien
FILEPATH       : C:\SQLAudit\R01\pilot\B\
MAXSIZE        : 64 MB
MAX_ROLLOVER   : UNLIMITED
QUEUE_DELAY    : 1000
ON_FAILURE     : FAIL_OPERATION

Trang thai hien tai:
- Audit_Update: OFF
- Spec_Update_SanPham: OFF
- Audit_SelectUpdate: da ton tai, OFF
- Spec_SelectUpdate_SanPham: chua tao

Script se tai su dung Server Audit B hien co.
Khong DROP hoac tao trung Server Audit.
============================================================
*/

------------------------------------------------------------
-- 1. PREFLIGHT VA KIEM TRA SERVER AUDIT A/B
------------------------------------------------------------
USE [master];
GO

SET NOCOUNT ON;

IF DB_ID(N'SupermarketAuditDB') IS NULL
    THROW 52001, N'Khong tim thay SupermarketAuditDB.', 1;

IF ISNULL(IS_SRVROLEMEMBER(N'sysadmin'), 0) <> 1
    THROW 52002, N'Can chay bang Windows Authentication va sysadmin.', 1;

IF @@TRANCOUNT <> 0
    THROW 52003, N'Khong chay khi dang co giao dich mo.', 1;

-- A bat thi khong duoc bat B.
IF EXISTS (
    SELECT 1
    FROM sys.server_audits
    WHERE name = N'Audit_Update'
      AND is_state_enabled = 1
)
    THROW 52004, N'Audit A dang bat. Phai tat A truoc khi bat B.', 1;

-- Audit B phai ton tai va dang OFF.
-- Kiem tra dung FILEPATH va cac tham so da chot.
IF NOT EXISTS (
    SELECT 1
    FROM sys.server_audits AS a
    JOIN sys.server_file_audits AS f
        ON a.audit_id = f.audit_id
    WHERE a.name = N'Audit_SelectUpdate'
      AND a.type_desc = N'FILE'
      AND a.is_state_enabled = 0
      AND a.queue_delay = 1000
      AND a.on_failure_desc = N'FAIL OPERATION'
      AND f.log_file_path = N'C:\SQLAudit\R01\pilot\B\'
      AND f.max_file_size = 64
      AND f.max_rollover_files = 2147483647
      AND f.reserve_disk_space = 0
)
    THROW 52005, N'Audit B khong ton tai hoac thong so khong dung. Dung lai de kiem tra.', 1;

PRINT N'[PASS] Server Audit B da ton tai, OFF va dung thong so.';
GO

------------------------------------------------------------
-- 2. KIEM TRA DATABASE OBJECT VA PRINCIPALS
------------------------------------------------------------
USE [SupermarketAuditDB];
GO

IF OBJECT_ID(N'dbo.SanPham', N'U') IS NULL
    THROW 52006, N'Khong tim thay dbo.SanPham.', 1;

IF USER_ID(N'QuanLy') IS NULL
    THROW 52007, N'Khong tim thay database user QuanLy.', 1;

IF USER_ID(N'NhanVien') IS NULL
    THROW 52008, N'Khong tim thay database user NhanVien.', 1;

-- A phai OFF.
IF EXISTS (
    SELECT 1
    FROM sys.database_audit_specifications
    WHERE name = N'Spec_Update_SanPham'
      AND is_state_enabled = 1
)
    THROW 52009, N'Specification A dang bat. Khong the bat B.', 1;

PRINT N'[PASS] Database, table, principal va trang thai A hop le.';
GO

------------------------------------------------------------
-- 3. TAO SPECIFICATION B NEU CHUA TON TAI
------------------------------------------------------------
USE [SupermarketAuditDB];
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.database_audit_specifications
    WHERE name = N'Spec_SelectUpdate_SanPham'
)
BEGIN
    EXEC sys.sp_executesql N'
        CREATE DATABASE AUDIT SPECIFICATION
            [Spec_SelectUpdate_SanPham]
        FOR SERVER AUDIT [Audit_SelectUpdate]
        ADD
        (
            SELECT, UPDATE
            ON OBJECT::[dbo].[SanPham]
            BY [QuanLy], [NhanVien]
        )
        WITH (STATE = OFF);
    ';

    PRINT N'[PASS] Da tao Spec_SelectUpdate_SanPham.';
END
ELSE
BEGIN
    PRINT N'[INFO] Specification B da ton tai. Chuyen sang kiem tra.';
END;
GO

------------------------------------------------------------
-- 4. KIEM TRA SPECIFICATION B VA NOI DUNG AUDIT
------------------------------------------------------------
USE [SupermarketAuditDB];
GO

-- Specification phai gan voi dung Server Audit B.
IF NOT EXISTS (
    SELECT 1
    FROM sys.database_audit_specifications AS s
    JOIN sys.server_audits AS a
        ON a.audit_guid = s.audit_guid
    WHERE s.name = N'Spec_SelectUpdate_SanPham'
      AND a.name = N'Audit_SelectUpdate'
      AND s.is_state_enabled = 0
)
    THROW 52010, N'Specification B khong gan dung Audit B hoac chua OFF.', 1;

-- Phai co dung 4 dong action/principal:
-- SELECT + UPDATE cho QuanLy va NhanVien.
IF (
    SELECT COUNT(*)
    FROM sys.database_audit_specifications AS s
    JOIN sys.database_audit_specification_details AS d
        ON s.database_specification_id = d.database_specification_id
    WHERE s.name = N'Spec_SelectUpdate_SanPham'
      AND d.major_id = OBJECT_ID(N'dbo.SanPham')
      AND d.audited_principal_id IN (
          USER_ID(N'QuanLy'),
          USER_ID(N'NhanVien')
      )
      AND d.audit_action_name IN (N'SELECT', N'UPDATE')
) <> 4
    THROW 52011, N'Specification B khong co du 4 action/principal mong doi.', 1;

-- Kiem tra tung cap action va principal.
IF NOT EXISTS (
    SELECT 1 FROM sys.database_audit_specification_details AS d
    JOIN sys.database_audit_specifications AS s
      ON s.database_specification_id = d.database_specification_id
    WHERE s.name = N'Spec_SelectUpdate_SanPham'
      AND d.audit_action_name = N'SELECT'
      AND d.major_id = OBJECT_ID(N'dbo.SanPham')
      AND d.audited_principal_id = USER_ID(N'QuanLy')
)
OR NOT EXISTS (
    SELECT 1 FROM sys.database_audit_specification_details AS d
    JOIN sys.database_audit_specifications AS s
      ON s.database_specification_id = d.database_specification_id
    WHERE s.name = N'Spec_SelectUpdate_SanPham'
      AND d.audit_action_name = N'UPDATE'
      AND d.major_id = OBJECT_ID(N'dbo.SanPham')
      AND d.audited_principal_id = USER_ID(N'QuanLy')
)
OR NOT EXISTS (
    SELECT 1 FROM sys.database_audit_specification_details AS d
    JOIN sys.database_audit_specifications AS s
      ON s.database_specification_id = d.database_specification_id
    WHERE s.name = N'Spec_SelectUpdate_SanPham'
      AND d.audit_action_name = N'SELECT'
      AND d.major_id = OBJECT_ID(N'dbo.SanPham')
      AND d.audited_principal_id = USER_ID(N'NhanVien')
)
OR NOT EXISTS (
    SELECT 1 FROM sys.database_audit_specification_details AS d
    JOIN sys.database_audit_specifications AS s
      ON s.database_specification_id = d.database_specification_id
    WHERE s.name = N'Spec_SelectUpdate_SanPham'
      AND d.audit_action_name = N'UPDATE'
      AND d.major_id = OBJECT_ID(N'dbo.SanPham')
      AND d.audited_principal_id = USER_ID(N'NhanVien')
)
    THROW 52012, N'Thieu action SELECT/UPDATE cua QuanLy hoac NhanVien.', 1;

PRINT N'[PASS] Specification B co du 4 action/principal.';
GO

------------------------------------------------------------
-- 5. BAT SERVER AUDIT B
------------------------------------------------------------
USE [master];
GO

ALTER SERVER AUDIT [Audit_SelectUpdate]
WITH (STATE = ON);
GO

------------------------------------------------------------
-- 6. BAT DATABASE AUDIT SPECIFICATION B
------------------------------------------------------------
USE [SupermarketAuditDB];
GO

ALTER DATABASE AUDIT SPECIFICATION [Spec_SelectUpdate_SanPham]
WITH (STATE = ON);
GO

------------------------------------------------------------
-- 7. KIEM TRA SERVER AUDIT A/B
------------------------------------------------------------
USE [master];
GO

SELECT
    a.name,
    a.type_desc,
    a.is_state_enabled,
    s.status_desc,
    f.log_file_path,
    a.queue_delay,
    a.on_failure_desc,
    f.max_file_size,
    f.max_rollover_files,
    f.reserve_disk_space
FROM sys.server_audits AS a
LEFT JOIN sys.server_file_audits AS f
    ON a.audit_id = f.audit_id
LEFT JOIN sys.dm_server_audit_status AS s
    ON a.audit_id = s.audit_id
WHERE a.name IN (
    N'Audit_Update',
    N'Audit_SelectUpdate'
)
ORDER BY a.name;
GO

------------------------------------------------------------
-- 8. KIEM TRA DATABASE AUDIT SPECIFICATION A/B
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
WHERE s.name IN (
    N'Spec_Update_SanPham',
    N'Spec_SelectUpdate_SanPham'
)
ORDER BY s.name, DatabasePrincipal, d.audit_action_name;
GO
