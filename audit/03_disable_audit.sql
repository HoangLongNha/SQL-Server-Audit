
/*
============================================================
VT4 - DISABLE AUDIT A/B
============================================================
Muc dich:
- Tat Database Audit Specification A va B neu ton tai.
- Tat Server Audit A va B neu dang bat.
- Kiem tra trang thai sau khi tat.
- Doc file .sqlaudit cua vong da dong.

Run bang Windows Authentication voi tai khoan sysadmin.

QUAN TRONG:
- Chon dung @AuditFilePattern truoc khi chay.
- Pilot A: C:\SQLAudit\R01\pilot\A\*.sqlaudit
- Pilot B: C:\SQLAudit\R01\pilot\B\*.sqlaudit
- Formal A: C:\SQLAudit\R01\formal\A\*.sqlaudit
- Formal B: C:\SQLAudit\R01\formal\B\*.sqlaudit
============================================================
*/

SET NOCOUNT ON;

IF DB_ID(N'SupermarketAuditDB') IS NULL
    THROW 51001, N'Khong tim thay SupermarketAuditDB.', 1;

IF ISNULL(IS_SRVROLEMEMBER(N'sysadmin'), 0) <> 1
    THROW 51002, N'Can chay bang tai khoan sysadmin.', 1;

IF @@TRANCOUNT <> 0
    THROW 51003, N'Khong chay khi dang co giao dich mo.', 1;
GO

------------------------------------------------------------
-- 1. TAT DATABASE AUDIT SPECIFICATION A/B
------------------------------------------------------------
USE [SupermarketAuditDB];
GO

SET NOCOUNT ON;

IF EXISTS (
    SELECT 1
    FROM sys.database_audit_specifications
    WHERE name = N'Spec_Update_SanPham'
      AND is_state_enabled = 1
)
BEGIN
    ALTER DATABASE AUDIT SPECIFICATION [Spec_Update_SanPham]
    WITH (STATE = OFF);
END;

IF EXISTS (
    SELECT 1
    FROM sys.database_audit_specifications
    WHERE name = N'Spec_SelectUpdate_SanPham'
      AND is_state_enabled = 1
)
BEGIN
    ALTER DATABASE AUDIT SPECIFICATION [Spec_SelectUpdate_SanPham]
    WITH (STATE = OFF);
END;
GO

------------------------------------------------------------
-- 2. TAT SERVER AUDIT A/B
------------------------------------------------------------
USE [master];
GO

SET NOCOUNT ON;

IF EXISTS (
    SELECT 1
    FROM sys.server_audits
    WHERE name = N'Audit_Update'
      AND is_state_enabled = 1
)
BEGIN
    ALTER SERVER AUDIT [Audit_Update]
    WITH (STATE = OFF);
END;

IF EXISTS (
    SELECT 1
    FROM sys.server_audits
    WHERE name = N'Audit_SelectUpdate'
      AND is_state_enabled = 1
)
BEGIN
    ALTER SERVER AUDIT [Audit_SelectUpdate]
    WITH (STATE = OFF);
END;
GO

------------------------------------------------------------
-- 3. KIEM TRA SERVER AUDIT DA TAT
------------------------------------------------------------
SELECT
    a.name AS AuditName,
    a.is_state_enabled,
    s.status_desc,
    s.audit_file_path,
    s.audit_file_size
FROM sys.server_audits AS a
LEFT JOIN sys.dm_server_audit_status AS s
    ON a.audit_id = s.audit_id
WHERE a.name IN (
    N'Audit_Update',
    N'Audit_SelectUpdate'
)
ORDER BY a.name;

IF EXISTS (
    SELECT 1
    FROM sys.server_audits
    WHERE name IN (N'Audit_Update', N'Audit_SelectUpdate')
      AND is_state_enabled = 1
)
    THROW 51004, N'Van con Server Audit dang bat.', 1;
GO

------------------------------------------------------------
-- 4. KIEM TRA DATABASE AUDIT SPECIFICATION DA TAT
------------------------------------------------------------
USE [SupermarketAuditDB];
GO

SELECT
    name AS SpecificationName,
    is_state_enabled
FROM sys.database_audit_specifications
WHERE name IN (
    N'Spec_Update_SanPham',
    N'Spec_SelectUpdate_SanPham'
)
ORDER BY name;

IF EXISTS (
    SELECT 1
    FROM sys.database_audit_specifications
    WHERE name IN (
        N'Spec_Update_SanPham',
        N'Spec_SelectUpdate_SanPham'
    )
    AND is_state_enabled = 1
)
    THROW 51005, N'Van con Database Audit Specification dang bat.', 1;
GO

------------------------------------------------------------
-- 5. DOC FILE AUDIT CUA VONG VUA DONG
------------------------------------------------------------
USE [master];
GO

-- SUA DUONG DAN NAY THEO VONG CAN DOC.
DECLARE @AuditFilePattern nvarchar(260) =
    N'C:\SQLAudit\R01\pilot\B\*.sqlaudit';

SELECT
    event_time,
    action_id,
    succeeded,
    session_id,
    session_server_principal_name,
    server_principal_name,
    database_principal_name,
    database_name,
    schema_name,
    object_name,
    statement,
    file_name,
    audit_file_offset,
    sequence_group_id,
    sequence_number
FROM sys.fn_get_audit_file(
    @AuditFilePattern,
    DEFAULT,
    DEFAULT
)
ORDER BY
    event_time,
    file_name,
    audit_file_offset,
    sequence_number;
GO
