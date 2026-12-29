# Chuẩn bị Audit và chốt tệp formal

Thực hiện trên máy chạy SQL Server từ thư mục gốc của repo. Dùng PowerShell, `sqlcmd` và Windows Authentication với tài khoản `sysadmin` của lab. Hoàn thành phần dựng dữ liệu, tạo hai SQL Login và kiểm quyền trước khi bật Audit. Tài khoản dịch vụ Database Engine cần quyền ghi thư mục Audit, còn kết nối bảo trì cần đọc được các tệp đã đóng.

## Chuẩn bị thư mục

Dùng hai thư mục mới, rỗng cho formal. Pilot dùng `pilot\A` và `pilot\B` dưới mã lượt tương ứng. Khi chạy lại, dùng mã lượt và thư mục mới. Chọn đường dẫn có ký tự ASCII. Trong lần kiểm tra trên SQL Server 2022, đường dẫn Unicode trả về lỗi `33072`. Giữ các tệp gốc trên máy lab hoặc nơi lưu trữ nội bộ. Chỉ công bố manifest và phần bằng chứng đã rà thông tin nhận dạng.

```powershell
$ErrorActionPreference = 'Stop'
$server = 'MAYLAB\TENINSTANCE'
$id = 'R02'  # Thay bằng mã lượt nhóm đã chốt.
$auditA = "C:\SQLAudit\$id\formal\A"
$auditB = "C:\SQLAudit\$id\formal\B"
$handover = "C:\SQLAudit\$id\handover"
New-Item -ItemType Directory -Path $auditA, $auditB, $handover | Out-Null
```

`New-Item` dừng nếu thư mục đã tồn tại. Xác nhận cả hai Audit đã tắt trước khi bật A. Các lệnh sau dùng biến SQLCMD `AuditPath` từ môi trường PowerShell. Dấu nháy đơn được nhân đôi để truyền đúng đường dẫn vào chuỗi SQL.

## Bật A, chạy workload và chốt A

```powershell
$env:AuditPath = $auditA.Replace("'", "''")
sqlcmd -S $server -E -b -i audit/01_audit_A.sql
if ($LASTEXITCODE -ne 0) { throw 'Không bật được Audit A.' }
```

Kết quả phải hiển thị `STARTED`, Audit và specification đều bật, cùng đường dẫn tệp thuộc thư mục A. VT3 chạy A theo [hướng dẫn ghi sổ](../experiments/README.md), giữ cùng số vòng và workload đã chốt cho cả A và B.

```powershell
& ./audit/Export-AuditManifest.ps1 -Server $server -RunId $id -Config A `
    -AuditDirectory $auditA -OutputPath "$handover\manifest_A.csv"
```

## Bật B sau khi bàn giao A

Hoàn tất manifest A và bàn giao cho VT3 trước khi bật B ở thư mục riêng. Nếu xuất manifest A lỗi, xử lý và xuất lại trước khi chạy workload B để mốc xác minh đóng A vẫn đứng trước T1 của B.

```powershell
$env:AuditPath = $auditB.Replace("'", "''")
sqlcmd -S $server -E -b -i audit/02_audit_B.sql
if ($LASTEXITCODE -ne 0) { throw 'Không bật được Audit B.' }
```

VT3 chạy xong B, rồi VT4 chốt và lập manifest B.

```powershell
& ./audit/Export-AuditManifest.ps1 -Server $server -RunId $id -Config B `
    -AuditDirectory $auditB -OutputPath "$handover\manifest_B.csv"
```

Script kiểm đường dẫn theo cấu hình hiện tại, dừng specification rồi dừng Server Audit, kiểm tra tệp bằng `sys.fn_get_audit_file` và lấy `Length` của từng tệp đã đóng. Cột `finalized_at_utc` ghi mốc UTC trên SQL Server ngay sau khi script xác nhận trạng thái tắt. Nếu Audit đã tắt từ trước, mốc này là giờ xác minh lại trạng thái tắt. Manifest chỉ được xuất sau khi đọc được toàn bộ danh sách tệp. Có thể chạy lại lệnh xuất nếu gặp lỗi, với cùng thư mục và một đường dẫn manifest chưa tồn tại. Dùng thư mục mới khi bật lại Audit để chạy workload.

Mặc định script xuất manifest kiểm tra chứng chỉ SQL Server đối với kết nối được mã hóa đến instance thông thường. Dùng `-TrustServerCertificate` nếu nhóm đã xác nhận chứng chỉ tự ký trên máy lab cô lập.

Trong trường hợp cần dừng mà chưa xuất manifest, chạy `sqlcmd -S $server -E -b -i audit/03_disable_audit.sql`. Lệnh này tắt cả A và B. Hai script bật và script dừng dùng chung khóa phiên trong `SupermarketAuditDB`. Dùng các script này cho mọi thao tác đổi trạng thái của lab, giữ phiên workload riêng.

## Bàn giao kết quả

Khi cả hai cấu hình formal đã có dữ liệu, ghép manifest thành một CSV theo hợp đồng VT1/VT3.

```powershell
Import-Csv -LiteralPath "$handover\manifest_A.csv", "$handover\manifest_B.csv" |
    Export-Csv -LiteralPath "$handover\storage_comparison.csv" -NoTypeInformation -Encoding UTF8 -NoClobber
```

Giao CSV cùng đường dẫn tới tệp đã đóng cho VT1, giữ đúng `run_id`. VT1 dùng cột `file_name` để điền danh sách tệp của cấu hình tương ứng trong [truy vấn phân tích](../experiments/analyze_audit.sql). VT3 dùng cùng manifest khi ghép phụ lục. Cập nhật [storage_comparison.csv](../results/storage_comparison.csv) khi có số đo formal thật. Giữ kết quả pilot ở thư mục bằng chứng riêng.

Nếu cần đối chiếu bản sao, lấy SHA-256 của từng tệp đã chốt với `Get-FileHash -Algorithm SHA256 -LiteralPath $file`. Lưu kết quả hash cạnh manifest để giữ nguyên năm cột chung.
