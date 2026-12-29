-- Included by 01_audit_A.sql and 02_audit_B.sql. Keep all checks and changes in one batch.
USE [SupermarketAuditDB];
SET NOCOUNT ON;

IF DB_NAME() <> N'SupermarketAuditDB'
    THROW 51000, 'Select the SupermarketAuditDB database.', 1;
IF ISNULL(IS_SRVROLEMEMBER(N'sysadmin'), 0) <> 1
    THROW 51001, 'Run as a lab sysadmin.', 1;
IF @@TRANCOUNT <> 0 OR (@@OPTIONS & 2) = 2
    THROW 51002, 'Run in autocommit mode with no open transaction.', 1;

DECLARE @Config char(1) = '$(AuditConfig)';
DECLARE @Path nvarchar(4000) = N'$(AuditPath)';
IF @Config NOT IN ('A', 'B') OR @Config IS NULL
    THROW 51003, 'AuditConfig must be A or B.', 1;
IF @Path IS NULL OR NOT (@Path LIKE N'[A-Za-z]:\%' OR @Path LIKE N'\\%')
    OR CHARINDEX(N'*', @Path) > 0 OR CHARINDEX(N'?', @Path) > 0
    THROW 51004, 'AuditPath must be an absolute Windows path without wildcards.', 1;
IF RIGHT(@Path, 1) <> N'\'
    SET @Path += N'\';
IF LEN(@Path) > 259
    THROW 51005, 'AuditPath is too long.', 1;

DECLARE @TableId int = OBJECT_ID(N'dbo.SanPham', N'U');
DECLARE @Manager int = USER_ID(N'QuanLy'), @Employee int = USER_ID(N'NhanVien');
IF @TableId IS NULL
    THROW 51006, 'dbo.SanPham was not found in SupermarketAuditDB.', 1;
IF (
    SELECT COUNT(*)
    FROM sys.database_principals AS u
    JOIN sys.server_principals AS l ON l.sid = u.sid AND l.name = u.name
    WHERE u.principal_id IN (@Manager, @Employee)
      AND u.type = 'S' AND u.authentication_type = 1
      AND l.type = 'S' AND l.is_disabled = 0
) <> 2
    THROW 51007, 'QuanLy and NhanVien must be mapped to their enabled SQL logins.', 1;

DECLARE @Audit sysname = CASE @Config WHEN 'A' THEN N'Audit_Update' ELSE N'Audit_SelectUpdate' END;
DECLARE @Spec sysname = CASE @Config WHEN 'A' THEN N'Spec_Update_SanPham' ELSE N'Spec_SelectUpdate_SanPham' END;
DECLARE @OtherAudit sysname = CASE @Config WHEN 'A' THEN N'Audit_SelectUpdate' ELSE N'Audit_Update' END;
DECLARE @OtherSpec sysname = CASE @Config WHEN 'A' THEN N'Spec_SelectUpdate_SanPham' ELSE N'Spec_Update_SanPham' END;
DECLARE @ServerDdl nvarchar(max) = N'USE [master]; ALTER SERVER AUDIT ' + QUOTENAME(@Audit);
DECLARE @SpecDdl nvarchar(max) = N'ALTER DATABASE AUDIT SPECIFICATION ' + QUOTENAME(@Spec);
DECLARE @FileOptions nvarchar(max) = N' TO FILE (FILEPATH = '
    + N'N''' + REPLACE(@Path, N'''', N'''''') + N''', MAXSIZE = 64 MB, '
    + N'MAX_ROLLOVER_FILES = UNLIMITED, RESERVE_DISK_SPACE = OFF)';
DECLARE @Actions nvarchar(20) = CASE @Config WHEN 'A' THEN N'UPDATE' ELSE N'SELECT, UPDATE' END;
DECLARE @Sql nvarchar(max), @LockResult int;
DECLARE @ServerEnabledHere bit = 0, @SpecEnabledHere bit = 0;

EXEC @LockResult = sys.sp_getapplock
    @Resource = N'Seminar11.AuditAB', @LockMode = 'Exclusive',
    @LockOwner = 'Session', @LockTimeout = 10000, @DbPrincipal = 'public';
IF @LockResult < 0
    THROW 51008, 'Could not acquire the Audit A/B lock.', 1;

BEGIN TRY
    -- The opposite configuration may not be active even if only one half is enabled.
    IF EXISTS (SELECT 1 FROM sys.server_audits WHERE name = @OtherAudit AND is_state_enabled = 1)
       OR EXISTS (SELECT 1 FROM sys.database_audit_specifications WHERE name = @OtherSpec AND is_state_enabled = 1)
        THROW 51009, 'The other Audit configuration is enabled. Stop it before proceeding.', 1;
    IF EXISTS (
        SELECT 1 FROM sys.server_file_audits
        WHERE name = @OtherAudit AND log_file_path COLLATE Latin1_General_100_CI_AS = @Path
    )
        THROW 51010, 'A and B must use separate Audit directories.', 1;

    IF NOT EXISTS (SELECT 1 FROM sys.server_audits WHERE name = @Audit)
    BEGIN
        SET @Sql = N'USE [master]; CREATE SERVER AUDIT ' + QUOTENAME(@Audit) + @FileOptions
            + N' WITH (QUEUE_DELAY = 1000, ON_FAILURE = FAIL_OPERATION);';
        EXEC sys.sp_executesql @Sql;
    END;

    DECLARE @AuditGuid uniqueidentifier, @AuditId int, @AuditOn bit, @ExistingPath nvarchar(260);
    SELECT @AuditGuid = audit_guid, @AuditId = audit_id, @AuditOn = is_state_enabled,
           @ExistingPath = log_file_path
    FROM sys.server_file_audits
    WHERE name = @Audit AND type = 'FL' AND on_failure = 2 AND queue_delay = 1000
        AND predicate IS NULL AND max_file_size = 64 AND max_rollover_files = 2147483647
        AND max_files = 0 AND reserve_disk_space = 0;
    IF @AuditGuid IS NULL
        THROW 51011, 'Existing Server Audit options differ from the lab contract.', 1;
    IF EXISTS (
        SELECT 1 FROM sys.server_audit_specifications
        WHERE audit_guid = @AuditGuid AND is_state_enabled = 1
    )
        THROW 51012, 'The Server Audit also has an enabled server-level specification.', 1;

    IF NOT EXISTS (SELECT 1 FROM sys.database_audit_specifications WHERE name = @Spec)
    BEGIN
        IF @AuditOn = 1
            THROW 51013, 'Server Audit is already enabled without the expected database specification.', 1;
        SET @Sql = N'CREATE DATABASE AUDIT SPECIFICATION ' + QUOTENAME(@Spec)
            + N' FOR SERVER AUDIT ' + QUOTENAME(@Audit)
            + N' ADD (' + @Actions + N' ON OBJECT::[dbo].[SanPham] BY [QuanLy], [NhanVien]) WITH (STATE = OFF);';
        EXEC sys.sp_executesql @Sql;
    END;

    DECLARE @SpecId int, @SpecOn bit;
    SELECT @SpecId = database_specification_id, @SpecOn = is_state_enabled
    FROM sys.database_audit_specifications
    WHERE name = @Spec AND audit_guid = @AuditGuid;
    IF @SpecId IS NULL
        THROW 51014, 'The database specification is linked to a different Server Audit.', 1;

    DECLARE @Expected TABLE (action_name sysname, principal_id int, PRIMARY KEY (action_name, principal_id));
    INSERT @Expected VALUES (N'UPDATE', @Manager), (N'UPDATE', @Employee);
    IF @Config = 'B'
        INSERT @Expected VALUES (N'SELECT', @Manager), (N'SELECT', @Employee);

    IF (SELECT COUNT(*) FROM sys.database_audit_specification_details WHERE database_specification_id = @SpecId)
          <> (SELECT COUNT(*) FROM @Expected)
       OR EXISTS (
           SELECT action_name, principal_id FROM @Expected
           EXCEPT
           SELECT audit_action_name, audited_principal_id
           FROM sys.database_audit_specification_details
           WHERE database_specification_id = @SpecId AND class = 1 AND major_id = @TableId
               AND minor_id = 0 AND is_group = 0 AND audited_result = N'SUCCESS AND FAILURE'
       )
        THROW 51015, 'The database specification has unexpected actions, principals, results or scope.', 1;

    IF @AuditOn <> @SpecOn
        THROW 51016, 'The Audit configuration is partially enabled. Stop it before retrying.', 1;

    IF @ExistingPath COLLATE Latin1_General_100_CI_AS <> @Path
    BEGIN
        IF @AuditOn = 1
            THROW 51017, 'Stop the current Audit before changing its file path.', 1;
        SET @Sql = @ServerDdl + @FileOptions + N';';
        EXEC sys.sp_executesql @Sql;
    END;

    IF @AuditOn = 0
    BEGIN
        SET @ServerEnabledHere = 1;
        SET @Sql = @ServerDdl + N' WITH (STATE = ON);';
        EXEC sys.sp_executesql @Sql;
    END;
    IF NOT EXISTS (
        SELECT 1 FROM sys.dm_server_audit_status
        WHERE audit_id = @AuditId AND status_desc = N'STARTED' AND audit_file_path IS NOT NULL
    )
        THROW 51018, 'The Server Audit did not open a file.', 1;

    IF @SpecOn = 0
    BEGIN
        SET @SpecEnabledHere = 1;
        SET @Sql = @SpecDdl + N' WITH (STATE = ON);';
        EXEC sys.sp_executesql @Sql;
    END;

    SELECT @Config AS config, a.name AS audit_name, s.name AS specification_name,
           a.is_state_enabled AS audit_enabled, s.is_state_enabled AS specification_enabled,
           d.status_desc, d.audit_file_path
    FROM sys.server_audits AS a
    JOIN sys.dm_server_audit_status AS d ON d.audit_id = a.audit_id
    JOIN sys.database_audit_specifications AS s ON s.audit_guid = a.audit_guid
    WHERE a.audit_id = @AuditId AND s.database_specification_id = @SpecId;
END TRY
BEGIN CATCH
    BEGIN TRY
        IF @SpecEnabledHere = 1 AND EXISTS (
            SELECT 1 FROM sys.database_audit_specifications WHERE name = @Spec AND is_state_enabled = 1
        )
        BEGIN
            SET @Sql = @SpecDdl + N' WITH (STATE = OFF);';
            EXEC sys.sp_executesql @Sql;
        END;
        IF @ServerEnabledHere = 1 AND EXISTS (
            SELECT 1 FROM sys.server_audits WHERE name = @Audit AND is_state_enabled = 1
        )
        BEGIN
            SET @Sql = @ServerDdl + N' WITH (STATE = OFF);';
            EXEC sys.sp_executesql @Sql;
        END;
    END TRY
    BEGIN CATCH
        EXEC sys.sp_releaseapplock @Resource = N'Seminar11.AuditAB', @LockOwner = 'Session', @DbPrincipal = 'public';
        THROW;
    END CATCH;
    EXEC sys.sp_releaseapplock @Resource = N'Seminar11.AuditAB', @LockOwner = 'Session', @DbPrincipal = 'public';
    THROW;
END CATCH;

EXEC sys.sp_releaseapplock @Resource = N'Seminar11.AuditAB', @LockOwner = 'Session', @DbPrincipal = 'public';
