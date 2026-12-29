USE [SupermarketAuditDB];
SELECT SYSUTCDATETIME() AS UtcKiemTra, a.name, a.is_state_enabled,
       s.status_desc, a.log_file_path, s.audit_file_path,
       a.queue_delay, a.max_file_size, a.max_rollover_files,
       a.reserve_disk_space, a.on_failure_desc
FROM sys.server_file_audits AS a
LEFT JOIN sys.dm_server_audit_status AS s ON a.audit_id = s.audit_id
WHERE a.name IN (N'Audit_Update',N'Audit_SelectUpdate');

SELECT a.name AS TenAudit, d.name AS TenSpec, d.is_state_enabled AS SpecBat,
       x.audit_action_name, OBJECT_SCHEMA_NAME(x.major_id) AS [Schema],
       OBJECT_NAME(x.major_id) AS Bang, USER_NAME(x.audited_principal_id) AS TenUser
FROM sys.database_audit_specifications AS d
JOIN sys.server_audits AS a ON a.audit_guid = d.audit_guid
JOIN sys.database_audit_specification_details AS x
  ON d.database_specification_id = x.database_specification_id
WHERE d.name IN (N'Spec_Update_SanPham',N'Spec_SelectUpdate_SanPham')
ORDER BY TenSpec, TenUser, x.audit_action_name;
