/*
VT4 - TRACE T4 A/B FROM PILOT R01
Read-only. Run under a maintenance account permitted to read audit files.
The original .sqlaudit files must remain in the indicated SQL Server paths.
This script does not enable, disable, or modify any Audit configuration.
*/
USE [master];
GO

DECLARE @FileA nvarchar(260) =
N'C:\SQLAudit\R01\pilot\A\Audit_Update_45C55842-81FF-4A54-BDD2-E4F2DB88DFC8_0_134428177974160000.sqlaudit';

DECLARE @FileB nvarchar(260) =
N'C:\SQLAudit\R01\pilot\B\Audit_SelectUpdate_EDF93431-6894-4139-AA06-5CEC080356F2_0_134428218952780000.sqlaudit';

-- A: candidate UPDATE denials by NhanVien in pilot T4.
SELECT
    N'A' AS config,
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
    transaction_id,
    database_transaction_id,
    sequence_group_id,
    sequence_number,
    file_name,
    audit_file_offset
FROM sys.fn_get_audit_file(@FileA, DEFAULT, DEFAULT)
WHERE event_time >= '2026-12-27T04:23:28.4021967'
  AND event_time <= '2026-12-27T04:23:45.5031715'
  AND action_id = 'UP'
  AND succeeded = 0
  AND session_id = 88
  AND database_principal_name = N'NhanVien'
  AND database_name = N'SupermarketAuditDB'
  AND schema_name = N'dbo'
  AND object_name = N'SanPham'
  AND statement = N'UPDATE dbo.SanPham SET Gia = 130000 WHERE MaSP = 1'
ORDER BY event_time, audit_file_offset;

-- B: SELECT and UPDATE permission-check records for T4.
-- T4 client start was not logged. Use the T3 end marker from the same session as the lower bound.
SELECT
    N'B' AS config,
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
    sequence_group_id,
    sequence_number,
    file_name,
    audit_file_offset
FROM sys.fn_get_audit_file(@FileB, DEFAULT, DEFAULT)
WHERE event_time >= '2026-12-27T05:19:37.3771662'
  AND event_time <= '2026-12-27T05:19:47.1317325'
  AND action_id IN ('SL', 'UP')
  AND session_id = 88
  AND database_principal_name = N'NhanVien'
  AND database_name = N'SupermarketAuditDB'
  AND schema_name = N'dbo'
  AND object_name = N'SanPham'
  AND statement = N'UPDATE dbo.SanPham SET Gia = 130000 WHERE MaSP = 1'
ORDER BY event_time, audit_file_offset, action_id;
GO
