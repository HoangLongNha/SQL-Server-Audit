-- SQL Server 2022. Chạy riêng mỗi cấu hình; điền các đầu vào từ VT3 và VT4.
SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @RunId varchar(40) = 'R01', @Phase varchar(6) = 'pilot',
        @Config char(1) = 'A', @Rounds int = 1, @RunLogPath nvarchar(4000) = NULL;
DECLARE @AllowPilotBoundedStart bit = 0; -- Pilot B 1 vòng có sổ lịch sử thiếu mốc bắt đầu T4.
DECLARE @Files table (file_name nvarchar(260) PRIMARY KEY);
-- INSERT @Files VALUES (N'C:\SQLAudit\R01\pilot\A\Audit_Update_....sqlaudit');
-- Dùng danh sách tệp đã đóng của đúng phase/config; mỗi tệp một dòng.

IF @RunLogPath IS NULL OR @RunId IS NULL OR @RunId = ''
    OR @Phase IS NULL OR @Phase NOT IN ('pilot', 'formal')
    OR @Config IS NULL OR @Config NOT IN ('A', 'B')
    OR @Rounds IS NULL OR @Rounds NOT BETWEEN 1 AND 999
    OR @AllowPilotBoundedStart IS NULL
    OR (@AllowPilotBoundedStart = 1 AND (@Phase <> 'pilot' OR @Config <> 'B' OR @Rounds <> 1))
    OR NOT EXISTS (SELECT 1 FROM @Files)
    OR EXISTS (SELECT 1 FROM @Files WHERE file_name LIKE N'%*%' OR file_name NOT LIKE N'%.sqlaudit')
    THROW 50001, N'Điền run, phase, cấu hình, số vòng, đường dẫn sổ và danh sách tệp Audit.', 1;

DROP TABLE IF EXISTS #RunLog, #Steps, #RawAudit, #Events, #Windows, #Candidates, #Matches, #Review;

CREATE TABLE #RunLog (
    run_id nvarchar(40), phase nvarchar(6), config nvarchar(1), iteration nvarchar(10),
    step nvarchar(2), command_tag nvarchar(200), started_at_utc nvarchar(40), ended_at_utc nvarchar(40),
    session_id nvarchar(10), login_name sysname,
    expected_client_result nvarchar(max), actual_client_result nvarchar(max),
    error_number nvarchar(20), error_message nvarchar(max), observed_price nvarchar(30),
    affected_rows nvarchar(20), evidence_path nvarchar(max)
);
DECLARE @ImportSql nvarchar(max) =
    N'BULK INSERT #RunLog FROM N''' + REPLACE(@RunLogPath, N'''', N'''''') + N'''
      WITH (FORMAT = ''CSV'', CODEPAGE = ''65001'', FIRSTROW = 2, ROWTERMINATOR = ''0x0a'');';
EXEC sys.sp_executesql @ImportSql;

;WITH Workload AS (
    SELECT *
    FROM (VALUES
        ('T1', 1, N'QuanLy',   N'SELECT', 1),
        ('T2', 2, N'QuanLy',   N'UPDATE', 1),
        ('T3', 3, N'NhanVien', N'SELECT', 1),
        ('T4', 4, N'NhanVien', N'UPDATE', 0)
    ) AS w(step, step_order, login_name, action_name, expected_succeeded)
)
SELECT n.iteration * 10 + w.step_order AS step_id, n.iteration, r.step, r.command_tag,
       TRY_CONVERT(smallint, r.session_id) AS session_id,
       r.login_name, w.login_name AS expected_login, w.action_name, w.expected_succeeded,
       CASE WHEN @Config = 'B' OR w.action_name = N'UPDATE' THEN 1 ELSE 0 END AS expected_matches,
       CASE WHEN RIGHT(r.started_at_utc, 1) = N'Z'
            THEN CONVERT(datetime2(7), TRY_CONVERT(datetimeoffset(7), r.started_at_utc, 127))
       END AS started_at_utc,
       CASE WHEN RIGHT(r.ended_at_utc, 1) = N'Z'
            THEN CONVERT(datetime2(7), TRY_CONVERT(datetimeoffset(7), r.ended_at_utc, 127))
       END AS ended_at_utc,
       CASE WHEN COALESCE(DATALENGTH(r.started_at_utc), 0) = 0 THEN 1 ELSE 0 END AS start_is_missing,
       CAST(NULL AS datetime2(7)) AS match_start_utc,
       r.expected_client_result, r.actual_client_result, r.error_number, r.error_message,
       r.observed_price, r.affected_rows, REPLACE(r.evidence_path, NCHAR(13), N'') AS evidence_path
INTO #Steps
FROM #RunLog AS r
CROSS APPLY (VALUES (TRY_CONVERT(int, r.iteration))) AS n(iteration)
LEFT JOIN Workload AS w ON w.step = r.step
WHERE r.run_id = @RunId AND r.phase = @Phase AND r.config = @Config;

IF (SELECT COUNT(*) FROM #Steps) <> 4 * @Rounds
    OR EXISTS (
        SELECT 1 FROM #Steps
        WHERE step_id IS NULL OR iteration NOT BETWEEN 1 AND @Rounds
            OR session_id IS NULL OR session_id <= 0
            OR login_name IS NULL OR login_name <> expected_login
            OR ended_at_utc IS NULL OR started_at_utc > ended_at_utc
            OR (started_at_utc IS NULL
                AND (@AllowPilotBoundedStart = 0 OR step <> 'T4' OR start_is_missing = 0))
            OR command_tag IS NULL
            OR command_tag <> CONCAT('/* SEM11|', @Phase, '|', @RunId, '|', @Config, '|',
                RIGHT(CONCAT('000', iteration), 3), '|', step, ' */')
    )
    OR EXISTS (SELECT 1 FROM #Steps GROUP BY step_id HAVING COUNT(*) > 1)
    THROW 50002, N'Sổ chạy thiếu/trùng bước hoặc sai tag, SPID, tài khoản hay mốc UTC.', 1;

UPDATE #Steps SET match_start_utc = started_at_utc;

IF @AllowPilotBoundedStart = 1
BEGIN
    -- Dùng mốc sau T3 làm cận dưới. Giữ NULL trong cột giờ bắt đầu T4 gốc.
    UPDATE t4
    SET match_start_utc = t3.ended_at_utc
    FROM #Steps AS t4
    JOIN #Steps AS t3 ON t3.iteration = t4.iteration AND t3.step = 'T3'
        AND t3.login_name = t4.login_name AND t3.session_id = t4.session_id
    WHERE t4.step = 'T4' AND t4.start_is_missing = 1
        AND t3.ended_at_utc < t4.ended_at_utc;

    IF EXISTS (SELECT 1 FROM #Steps WHERE match_start_utc IS NULL)
        THROW 50003, N'Cần mốc kết thúc T3 trước khi kết thúc T4, từ cùng login và SPID.', 1;
END;

DECLARE @StartUtc datetime2(7), @EndUtc datetime2(7);
SELECT @StartUtc = MIN(match_start_utc), @EndUtc = MAX(ended_at_utc) FROM #Steps;

CREATE TABLE #RawAudit (
    row_id int IDENTITY PRIMARY KEY,
    event_time datetime2(7), session_id smallint, session_server_principal_name sysname,
    server_principal_name sysname, database_principal_name sysname,
    database_name sysname, schema_name sysname, object_name sysname,
    action_id varchar(4) COLLATE DATABASE_DEFAULT, succeeded bit, statement nvarchar(4000),
    file_name nvarchar(260), audit_file_offset bigint, sequence_group_id varbinary(85), sequence_number int
);
DECLARE @File nvarchar(260);
DECLARE audit_files CURSOR LOCAL FAST_FORWARD FOR SELECT file_name FROM @Files;
OPEN audit_files;
FETCH NEXT FROM audit_files INTO @File;
WHILE @@FETCH_STATUS = 0
BEGIN
    INSERT #RawAudit (
        event_time, session_id, session_server_principal_name, server_principal_name,
        database_principal_name, database_name, schema_name, object_name, action_id,
        succeeded, statement, file_name, audit_file_offset, sequence_group_id, sequence_number
    )
    SELECT event_time, session_id, session_server_principal_name, server_principal_name,
           database_principal_name, database_name, schema_name, object_name, action_id,
           succeeded, statement, file_name, audit_file_offset, sequence_group_id, sequence_number
    FROM sys.fn_get_audit_file(@File, DEFAULT, DEFAULT);
    FETCH NEXT FROM audit_files INTO @File;
END;
CLOSE audit_files;
DEALLOCATE audit_files;

-- Giữ từng dòng độc lập khi không có mã nhóm. Ghép statement theo thứ tự phân đoạn.
;WITH Parts AS (
    SELECT *,
           FIRST_VALUE(row_id) OVER (
               PARTITION BY sequence_group_id,
                   CASE WHEN NULLIF(DATALENGTH(sequence_group_id), 0) IS NULL THEN row_id END
               ORDER BY sequence_number, row_id
           ) AS event_id
    FROM #RawAudit
), EventText AS (
    SELECT event_id, COUNT(*) AS raw_rows,
           STRING_AGG(CONVERT(nvarchar(max), statement), N'')
               WITHIN GROUP (ORDER BY sequence_number, row_id) AS statement
    FROM Parts
    GROUP BY event_id
), Actions AS (
    SELECT action_id COLLATE DATABASE_DEFAULT AS action_id,
           MIN(name) COLLATE DATABASE_DEFAULT AS action_name
    FROM sys.dm_audit_actions
    WHERE name IN (N'SELECT', N'UPDATE')
    GROUP BY action_id
)
SELECT t.event_id, t.raw_rows, t.statement, a.event_time, a.session_id,
       a.session_server_principal_name, a.server_principal_name, a.database_principal_name,
       a.database_name, a.schema_name, a.object_name, a.action_id, ac.action_name,
       a.succeeded, a.file_name, a.audit_file_offset, a.sequence_group_id, a.sequence_number
INTO #Events
FROM EventText AS t
JOIN #RawAudit AS a ON a.row_id = t.event_id
JOIN Actions AS ac ON ac.action_id = a.action_id
WHERE a.event_time BETWEEN @StartUtc AND @EndUtc
    AND a.database_name = N'SupermarketAuditDB' AND a.schema_name = N'dbo' AND a.object_name = N'SanPham'
    AND a.session_server_principal_name IN (N'QuanLy', N'NhanVien');

SELECT e.event_id, s.step_id,
       CASE WHEN CHARINDEX(s.command_tag, e.statement) > 0 THEN 2
            WHEN COALESCE(CHARINDEX(N'SEM11|', e.statement), 0) = 0 THEN 1
            ELSE 0
       END AS tag_priority
INTO #Windows
FROM #Events AS e
JOIN #Steps AS s ON s.session_id = e.session_id
    AND s.login_name = e.session_server_principal_name
    AND e.event_time BETWEEN s.match_start_utc AND s.ended_at_utc;

SELECT w.step_id, w.event_id, w.tag_priority
INTO #Candidates
FROM #Windows AS w
JOIN #Events AS e ON e.event_id = w.event_id
JOIN #Steps AS s ON s.step_id = w.step_id
WHERE s.expected_matches = 1 AND w.tag_priority > 0
    AND e.action_name = s.action_name
    AND (s.start_is_missing = 0 OR w.tag_priority = 2 OR LTRIM(RTRIM(e.statement)) IN (
        N'UPDATE dbo.SanPham SET Gia = 130000 WHERE MaSP = 1',
        N'UPDATE dbo.SanPham SET Gia = 130000 WHERE MaSP = 1;'
    ))
    AND e.server_principal_name = s.login_name AND e.database_principal_name = s.login_name;

;WITH Ranked AS (
    SELECT *, DENSE_RANK() OVER (PARTITION BY step_id ORDER BY tag_priority DESC) AS preference
    FROM #Candidates
), Best AS (
    SELECT *, COUNT(*) OVER (PARTITION BY step_id) AS candidates_for_step,
           COUNT(*) OVER (PARTITION BY event_id) AS steps_for_event
    FROM Ranked
    WHERE preference = 1
)
SELECT step_id, event_id, CASE tag_priority WHEN 2 THEN 'tag' ELSE 'session_utc' END AS match_method
INTO #Matches
FROM Best
WHERE candidates_for_step = 1 AND steps_for_event = 1;

;WITH Owners AS (
    SELECT event_id, CASE WHEN COUNT(*) = 1 THEN MIN(step_id) END AS step_id
    FROM #Windows
    GROUP BY event_id
), CandidateEvents AS (
    SELECT DISTINCT event_id FROM #Candidates
)
SELECT e.event_id, COALESCE(m.step_id, o.step_id) AS step_id, m.match_method,
       CASE WHEN m.event_id IS NOT NULL AND e.succeeded = s.expected_succeeded THEN 'matched'
            WHEN m.event_id IS NOT NULL THEN 'permission_mismatch'
            WHEN c.event_id IS NOT NULL THEN 'ambiguous_or_extra'
            WHEN o.event_id IS NULL THEN 'outside_step_windows'
            WHEN o.step_id IS NULL THEN 'overlapping_windows'
            ELSE 'unexpected_action_or_identity'
       END AS audit_status
INTO #Review
FROM #Events AS e
LEFT JOIN #Matches AS m ON m.event_id = e.event_id
LEFT JOIN #Steps AS s ON s.step_id = m.step_id
LEFT JOIN Owners AS o ON o.event_id = e.event_id
LEFT JOIN CandidateEvents AS c ON c.event_id = e.event_id;

-- 1. CSV tổng hợp. Chỉ đưa A/B formal vào results/audit_summary.csv.
;WITH EventCounts AS (
    SELECT step_id,
           SUM(CASE WHEN match_method IS NOT NULL THEN 1 ELSE 0 END) AS matched,
           SUM(CASE WHEN match_method IS NULL THEN 1 ELSE 0 END) AS unmatched,
           SUM(CASE WHEN audit_status = 'permission_mismatch' THEN 1 ELSE 0 END) AS wrong_permission
    FROM #Review GROUP BY step_id
)
SELECT @RunId AS run_id, @Config AS config, s.step,
       SUM(s.expected_matches) AS expected_matches,
       SUM(COALESCE(p.matched, 0)) AS matched_events,
       SUM(COALESCE(p.unmatched, 0)) AS unmatched_events,
       CONCAT('missing=', SUM(s.expected_matches - COALESCE(p.matched, 0)),
              ' | permission_mismatch=', SUM(COALESCE(p.wrong_permission, 0)),
              CASE WHEN MAX(s.start_is_missing) = 1 THEN ' | start_bound=previous_T3_end' END) AS notes
FROM #Steps AS s LEFT JOIN EventCounts AS p ON p.step_id = s.step_id
GROUP BY s.step ORDER BY s.step;

-- 2. Tổng lượt. Chênh lệch với tổng bốn bước nằm ở unmatched_without_step.
SELECT @RunId AS run_id, @Phase AS phase, @Config AS config, @Rounds AS rounds,
       @StartUtc AS started_at_utc, @EndUtc AS ended_at_utc,
       (SELECT COUNT(*) FROM @Files) AS files_read,
       (SELECT COUNT_BIG(*) FROM #RawAudit) AS audit_rows_read,
       (SELECT COUNT_BIG(*) FROM #Events) AS in_scope_events,
       (SELECT COALESCE(SUM(CONVERT(bigint, raw_rows)), 0) FROM #Events) AS in_scope_raw_rows,
       (SELECT COUNT_BIG(*) FROM #Matches) AS matched_events,
       (SELECT COUNT_BIG(*) FROM #Review WHERE match_method IS NULL) AS unmatched_events,
       (SELECT COUNT_BIG(*) FROM #Review WHERE step_id IS NULL) AS unmatched_without_step;

-- 3. Truy vết từng sự kiện, kể cả khi thiếu bản ghi hoặc sự kiện chưa có bước.
;WITH DetailRows AS (
    SELECT event_id, step_id, match_method, audit_status FROM #Review
    UNION ALL
    SELECT NULL, s.step_id, NULL, CASE s.expected_matches WHEN 1 THEN 'missing'
                                                        ELSE 'outside_config' END
    FROM #Steps AS s
    WHERE NOT EXISTS (SELECT 1 FROM #Matches AS m WHERE m.step_id = s.step_id)
)
SELECT @RunId AS run_id, @Phase AS phase, @Config AS config, s.iteration, s.step,
       s.command_tag, s.started_at_utc, s.ended_at_utc, s.session_id AS logged_session_id,
       s.login_name, s.expected_client_result, s.actual_client_result, s.error_number,
       s.error_message, s.observed_price, s.affected_rows, s.evidence_path,
       s.expected_succeeded, r.match_method, r.audit_status,
       e.event_time, e.session_id, e.session_server_principal_name, e.server_principal_name,
       e.database_principal_name, e.database_name, e.schema_name, e.object_name, e.action_id,
       e.action_name, e.succeeded, e.statement, e.file_name, e.audit_file_offset,
       e.sequence_group_id, e.sequence_number, e.raw_rows,
       s.match_start_utc,
       CASE s.start_is_missing WHEN 0 THEN 'recorded_start'
                               WHEN 1 THEN 'previous_T3_end' END AS match_start_source
FROM DetailRows AS r
LEFT JOIN #Steps AS s ON s.step_id = r.step_id
LEFT JOIN #Events AS e ON e.event_id = r.event_id
ORDER BY s.iteration, s.step, e.event_time, e.file_name, e.audit_file_offset;

-- 4. Tọa độ từng phân đoạn khi bản ghi được chia thành nhiều dòng.
SELECT @RunId AS run_id, @Phase AS phase, @Config AS config, s.iteration, s.step,
       e.event_id, p.file_name, p.audit_file_offset, p.sequence_group_id, p.sequence_number
FROM #Events AS e
JOIN #RawAudit AS p ON p.sequence_group_id = e.sequence_group_id
JOIN #Review AS r ON r.event_id = e.event_id
LEFT JOIN #Steps AS s ON s.step_id = r.step_id
WHERE e.raw_rows > 1
ORDER BY e.event_id, p.sequence_number, p.file_name, p.audit_file_offset;
