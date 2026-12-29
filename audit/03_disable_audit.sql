-- Stop both lab configurations. Export-AuditManifest.ps1 also checks and reads the closed files.
USE [SupermarketAuditDB];
SET NOCOUNT ON;

IF DB_NAME() <> N'SupermarketAuditDB'
    THROW 51000, 'Select the SupermarketAuditDB database.', 1;
IF ISNULL(IS_SRVROLEMEMBER(N'sysadmin'), 0) <> 1
    THROW 51001, 'Run as a lab sysadmin.', 1;
IF @@TRANCOUNT <> 0 OR (@@OPTIONS & 2) = 2
    THROW 51002, 'Run in autocommit mode with no open transaction.', 1;

DECLARE @LockResult int;
EXEC @LockResult = sys.sp_getapplock
    @Resource = N'Seminar11.AuditAB', @LockMode = 'Exclusive',
    @LockOwner = 'Session', @LockTimeout = 10000, @DbPrincipal = 'public';
IF @LockResult < 0
    THROW 51008, 'Could not acquire the Audit A/B lock.', 1;

BEGIN TRY
    IF EXISTS (SELECT 1 FROM sys.database_audit_specifications WHERE name = N'Spec_Update_SanPham' AND is_state_enabled = 1)
        EXEC sys.sp_executesql N'ALTER DATABASE AUDIT SPECIFICATION [Spec_Update_SanPham] WITH (STATE = OFF);';
    IF EXISTS (SELECT 1 FROM sys.database_audit_specifications WHERE name = N'Spec_SelectUpdate_SanPham' AND is_state_enabled = 1)
        EXEC sys.sp_executesql N'ALTER DATABASE AUDIT SPECIFICATION [Spec_SelectUpdate_SanPham] WITH (STATE = OFF);';

    IF EXISTS (SELECT 1 FROM sys.server_audits WHERE name = N'Audit_Update' AND is_state_enabled = 1)
        EXEC sys.sp_executesql N'USE [master]; ALTER SERVER AUDIT [Audit_Update] WITH (STATE = OFF);';
    IF EXISTS (SELECT 1 FROM sys.server_audits WHERE name = N'Audit_SelectUpdate' AND is_state_enabled = 1)
        EXEC sys.sp_executesql N'USE [master]; ALTER SERVER AUDIT [Audit_SelectUpdate] WITH (STATE = OFF);';

    IF EXISTS (
        SELECT 1 FROM sys.server_audits AS a
        LEFT JOIN sys.dm_server_audit_status AS d ON d.audit_id = a.audit_id
        WHERE a.name IN (N'Audit_Update', N'Audit_SelectUpdate')
          AND (a.is_state_enabled = 1 OR d.status_desc = N'STARTED')
    )
       OR EXISTS (
           SELECT 1 FROM sys.database_audit_specifications
           WHERE name IN (N'Spec_Update_SanPham', N'Spec_SelectUpdate_SanPham') AND is_state_enabled = 1
       )
        THROW 51019, 'At least one Audit configuration is still active.', 1;

    SELECT a.name AS audit_name, a.is_state_enabled AS audit_enabled,
           s.name AS specification_name, s.is_state_enabled AS specification_enabled
    FROM sys.server_audits AS a
    LEFT JOIN sys.database_audit_specifications AS s ON s.audit_guid = a.audit_guid
    WHERE a.name IN (N'Audit_Update', N'Audit_SelectUpdate')
    ORDER BY a.name;
END TRY
BEGIN CATCH
    EXEC sys.sp_releaseapplock @Resource = N'Seminar11.AuditAB', @LockOwner = 'Session', @DbPrincipal = 'public';
    THROW;
END CATCH;

EXEC sys.sp_releaseapplock @Resource = N'Seminar11.AuditAB', @LockOwner = 'Session', @DbPrincipal = 'public';
