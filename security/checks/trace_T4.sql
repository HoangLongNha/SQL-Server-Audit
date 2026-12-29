-- Chạy với người được phép đọc Audit. Thay đường dẫn, SPID và mốc UTC.
-- Mốc minh họa không phải số đo. Chọn đúng thư mục sạch của một lượt.
DECLARE @mask nvarchar(4000) = N'C:\SQLAudit\R01\pilot\A\Audit_Update_TEN_TEP_THAT.sqlaudit';
IF @mask LIKE N'%TEN_TEP_THAT%' OR CHARINDEX(N'*', @mask)>0
    THROW 51020,N'Chọn đúng tệp trong manifest của VT4.',1;
DECLARE @spid int = 62;
DECLARE @tu datetime2(7) = '2026-01-01T00:00:07.000';
DECLARE @den datetime2(7) = '2026-01-01T00:00:08.000';
SELECT event_time, session_id, session_server_principal_name,
       server_principal_name, database_principal_name, database_name,
       schema_name, object_name, action_id, succeeded, statement,
       file_name, audit_file_offset, sequence_group_id, sequence_number
FROM sys.fn_get_audit_file(@mask, DEFAULT, DEFAULT) AS f
WHERE f.event_time >= @tu AND f.event_time <= @den
  AND f.session_id = @spid
  AND f.database_name = N'SupermarketAuditDB'
  AND f.schema_name = N'dbo' AND f.object_name = N'SanPham'
  AND f.database_principal_name = N'NhanVien'
  AND EXISTS (SELECT 1 FROM sys.dm_audit_actions AS a
              WHERE a.action_id = f.action_id AND a.name = N'UPDATE')
ORDER BY event_time, file_name, audit_file_offset, sequence_number;
