# Chương 2. Cơ chế SQL Server Audit

**Seminar 11 · Nhóm 10 · VT4 đóng góp**
**Phạm vi minh họa:** `SupermarketAuditDB.dbo.SanPham`, hai cấu hình Audit A/B, lượt `R01` ở giai đoạn **pilot**.

> **Lưu ý phạm vi kết quả:** Các tên tệp, timestamp, offset và số byte trong chương này là bằng chứng pilot thu trên máy lab. Không dùng các số liệu pilot thay cho kết quả formal ở Chương 4. Môi trường VT4 đã thực hiện pilot là `ASUS-4\SQLEXPRESS`, SQL Server 2025 Express, build `17.0.1000.7`; đây là môi trường thực tế đã ghi nhận, khác với môi trường SQL Server 2022 Developer dự kiến trong đề cương ban đầu.

## 2.1. Thành phần và luồng ghi nhận

SQL Server Audit tổ chức việc ghi nhận theo cấu hình. Trong bài thực nghiệm, nhóm sử dụng ba thành phần theo luồng sau:

```mermaid
flowchart LR
    A[Hành động trên dbo.SanPham\nSELECT hoặc UPDATE] --> B[Database Audit Specification\nChọn action và principal]
    B --> C[Server Audit\nChọn target và tùy chọn ghi]
    C --> D[(FILE\nTệp nhị phân .sqlaudit)]
    D --> E[sys.fn_get_audit_file\nĐọc bản ghi đã ghi]
    E --> F[Đối chiếu\nUTC · login · SPID · action\nstatement · file · offset]
```

**Database Audit Specification** nằm trong một cơ sở dữ liệu. Nó xác định những hành động ở cấp database cần ghi, đối tượng được giám sát và principal áp dụng. Ở bài này, securable là bảng `dbo.SanPham`; hai principal là database user `QuanLy` và `NhanVien`.

**Server Audit** là đối tượng ở cấp SQL Server instance. Nó nhận các sự kiện từ audit specification được liên kết và xác định đích ghi. Nhóm chọn đích `FILE`, vì vậy dữ liệu được ghi thành các tệp `.sqlaudit` trên máy chủ Database Engine. Việc cấp quyền thư mục cho tài khoản dịch vụ SQL Server là điều kiện để Database Engine tạo và ghi tệp.

Database Audit Specification và Server Audit đều cần được bật để thu thập theo cấu hình. Trong quy trình triển khai, nhóm tạo Server Audit, tạo Database Audit Specification ở trạng thái OFF, kiểm tra cấu hình, sau đó bật Server Audit và bật Specification. Khi kết thúc một lượt, nhóm tắt Specification trước rồi tắt Server Audit, kiểm tra trạng thái dừng và đọc tệp đã chốt.

Luồng này phù hợp mô hình SQL Server Audit được Microsoft mô tả: Audit xác định đối tượng và đích ghi; Database Audit Specification chọn hành động ở cấp database; các bản ghi được chuyển tới target. Với file target, có thể đọc bằng Log File Viewer hoặc `sys.fn_get_audit_file` [1][2].

## 2.2. Cấu hình thực nghiệm A và B

Hai cấu hình sử dụng cùng bảng, hai principal và tham số ghi file; điểm khác nhau là tập hành động được kiểm toán.

| Thành phần | Cấu hình A | Cấu hình B |
|---|---|---|
| Server Audit | `Audit_Update` | `Audit_SelectUpdate` |
| Database Audit Specification | `Spec_Update_SanPham` | `Spec_SelectUpdate_SanPham` |
| Database | `SupermarketAuditDB` | `SupermarketAuditDB` |
| Đối tượng | `dbo.SanPham` | `dbo.SanPham` |
| Principal | `QuanLy`, `NhanVien` | `QuanLy`, `NhanVien` |
| Hành động | `UPDATE` | `SELECT`, `UPDATE` |
| Target | FILE | FILE |
| Thư mục pilot | `C:\SQLAudit\R01\pilot\A\` | `C:\SQLAudit\R01\pilot\B\` |

Tham số FILE được kiểm tra trên cả hai cấu hình:

| Tham số | Giá trị thực tế |
|---|---|
| `QUEUE_DELAY` | `1000` ms |
| `MAXSIZE` | `64 MB` |
| `MAX_ROLLOVER_FILES` | `UNLIMITED` (catalog trả về `2147483647`) |
| `RESERVE_DISK_SPACE` | `OFF` (`0`) |
| `ON_FAILURE` | `FAIL OPERATION` |

Ma trận quyền nghiệp vụ được giữ cố định trong A và B:

| Database user | Role | SELECT trên `dbo.SanPham` | UPDATE trên `dbo.SanPham` |
|---|---|---:|---:|
| `QuanLy` | `rl_QuanLy` | GRANT | GRANT |
| `NhanVien` | `rl_NhanVien` | GRANT | DENY |

T1–T4 được thực hiện tuần tự: T1 `QuanLy` đọc giá; T2 `QuanLy` cập nhật giá lên `120000.00`; T3 `NhanVien` đọc giá mới; T4 `NhanVien` thử cập nhật lên `130000.00`. Kết nối bảo trì độc lập đọc lại giá sau T4. Theo thiết kế, A theo dõi hai lệnh UPDATE (T2, T4), còn B theo dõi cả SELECT và UPDATE của cả bốn bước [3].

**Điểm khác biệt cần nhấn mạnh:** A phù hợp khi câu hỏi chỉ tập trung vào thao tác sửa dữ liệu. B bổ sung dấu vết đọc dữ liệu, nên có thể lần được cả T1 và T3. Bởi vậy, B dự kiến tạo nhiều bản ghi hơn A trong cùng workload. Kết quả tăng bao nhiêu bản ghi và bao nhiêu byte phải lấy từ lượt đo đã đóng; không suy ra dung lượng formal chỉ từ thiết kế.

## 2.3. Đọc tệp Audit và các trường dùng để truy vết

Với file target, nhóm dùng hàm `sys.fn_get_audit_file` để đọc dữ liệu. Hàm nhận mẫu đường dẫn hoặc tên tệp, tên file bắt đầu và offset bắt đầu; với một tệp cụ thể có thể dùng `DEFAULT` cho hai tham số sau [4]. Ví dụ đọc các trường cần thiết:

```sql
USE [master];
GO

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
    transaction_id,
    database_transaction_id,
    file_name,
    audit_file_offset,
    sequence_group_id,
    sequence_number
FROM sys.fn_get_audit_file(
    N'C:\SQLAudit\R01\pilot\A\Audit_Update_45C55842-81FF-4A54-BDD2-E4F2DB88DFC8_0_134428177974160000.sqlaudit',
    DEFAULT,
    DEFAULT
)
WHERE database_name = N'SupermarketAuditDB'
  AND schema_name = N'dbo'
  AND object_name = N'SanPham'
ORDER BY event_time, audit_file_offset, sequence_number;
GO
```

Các trường quan trọng trong quy trình đối chiếu:

- `event_time`: thời điểm UTC khi hành động được kiểm toán phát sinh.
- `action_id`: mã hành động; trong dữ liệu pilot này, `SL` là bản ghi SELECT và `UP` là bản ghi UPDATE.
- `succeeded`: kết quả kiểm tra quyền của hành động đối với những sự kiện không phải đăng nhập.
- `session_id`: SPID của phiên SQL Server thực hiện hành động.
- `session_server_principal_name`, `server_principal_name`, `database_principal_name`: danh tính phiên, login hiện tại và database user hiện tại.
- `database_name`, `schema_name`, `object_name`: xác định CSDL, schema và đối tượng bị tác động.
- `statement`: câu lệnh T-SQL được ghi nhận nếu có.
- `file_name`, `audit_file_offset`: định vị chính xác tệp và vị trí bản ghi trong tệp.
- `transaction_id`, `database_transaction_id`, `sequence_group_id`, `sequence_number`: thông tin bổ sung để phân biệt/gom nhóm các bản ghi theo transaction hoặc chuỗi bản ghi. `sequence_number` tăng khi một audit record lớn phải được tách thành nhiều dòng; không nên mặc định mọi dòng cùng câu lệnh là một lần thực thi duy nhất [2][4].

## 2.4. Ví dụ truy vết T4 trong pilot A

T4 là lần `NhanVien` thử thực hiện:

```sql
UPDATE dbo.SanPham
SET Gia = 130000
WHERE MaSP = 1;
```

Phía SSMS trả về lỗi quyền:

```text
Msg 229, Level 14, State 5
The UPDATE permission was denied on the object 'SanPham',
database 'SupermarketAuditDB', schema 'dbo'.
```

Kết nối bảo trì sau đó đọc lại dòng `MaSP = 1` và xác nhận `Gia = 120000.00`, `TonKho = 100`. Như vậy, bằng chứng phía client và kiểm tra dữ liệu sau thao tác đều cho thấy UPDATE của nhân viên không được thực hiện thành công.

Tệp pilot A đã chốt:

```text
C:\SQLAudit\R01\pilot\A\Audit_Update_45C55842-81FF-4A54-BDD2-E4F2DB88DFC8_0_134428177974160000.sqlaudit
```

Hai bản ghi UPDATE thất bại có cùng SPID, principal, đối tượng và statement:

| event_time (UTC) | action_id | succeeded | SPID | Principal | transaction_id | Offset |
|---|---|---:|---:|---|---:|---:|
| `2026-12-27 04:23:40.3133768` | UP | 0 | 88 | NhanVien | 269927 | 11776 |
| `2026-12-27 04:23:45.4905916` | UP | 0 | 88 | NhanVien | 269988 | 12800 |

Bản ghi ở offset `12800` gần thời điểm SSMS hoàn tất báo lỗi nhất: Audit ghi lúc `04:23:45.4905916 UTC`, còn Messages của SSMS ghi thời điểm hoàn tất `04:23:45.5031715 UTC`, chênh khoảng `12.58 ms`. Đây là ứng viên ghép mạnh nhất với lỗi Msg 229. Bản ghi offset `11776` cũng phải được giữ lại vì nó có cùng câu lệnh và danh tính nhưng thời điểm và transaction ID khác.

Trong lượt pilot này, người thực hiện không nhớ chắc đã gửi câu UPDATE T4 một lần hay nhiều lần. Vì vậy, báo cáo không kết luận số lần gửi lệnh chỉ dựa trên hai bản ghi Audit. Cả hai bản ghi được bảo toàn trong hồ sơ, đồng thời đánh dấu offset `12800` là bản ghi gần thời điểm client error nhất. Cách trình bày này tránh loại bỏ dữ liệu hoặc khẳng định vượt quá bằng chứng hiện có.

Một bản ghi khác của `NhanVien` tại offset `10240`, thời điểm `04:17:35.5375408 UTC`, cũng có `action_id = UP` và `succeeded = 0`; tuy nhiên, trường `statement` của bản ghi đó là câu SELECT kiểm tra `HAS_PERMS_BY_NAME` chứ không phải câu UPDATE Gia = 130000. Bản ghi này không được gán thành T4. Ví dụ này cho thấy cần đối chiếu đồng thời principal, SPID, thời gian, đối tượng và nội dung statement, không chỉ lọc `succeeded = 0`.

## 2.5. Đối chiếu T4 trong pilot B và ý nghĩa của `succeeded`

Tệp pilot B đã chốt:

```text
C:\SQLAudit\R01\pilot\B\Audit_SelectUpdate_EDF93431-6894-4139-AA06-5CEC080356F2_0_134428218952780000.sqlaudit
```

Tại T4, file B ghi hai action cho cùng thời điểm, SPID, principal, statement và offset `12288`:

| event_time (UTC) | action_id | succeeded | SPID | Principal | Offset |
|---|---|---:|---:|---|---:|
| `2026-12-27 05:19:47.1277321` | SL | 1 | 88 | NhanVien | 12288 |
| `2026-12-27 05:19:47.1277321` | UP | 0 | 88 | NhanVien | 12288 |

SSMS báo Msg 229 và thời điểm hoàn tất là `05:19:47.1317325 UTC`, cách timestamp Audit khoảng `4.0 ms`. Sau đó kết nối bảo trì xác minh giá còn `120000.00`, tồn kho `100`.

Hai dòng `SL` và `UP` không được hiểu là hai lần UPDATE. Cấu hình B ghi cả hai loại action; khi lệnh UPDATE được gửi, Audit có thể thể hiện các action permission-check riêng. Trong cặp T4 này, bản ghi `SL` có `succeeded = 1` không có nghĩa UPDATE thành công. Bản ghi liên quan trực tiếp đến quyền UPDATE là `UP`, có `succeeded = 0`, khớp với Msg 229. Giá đọc lại từ kết nối bảo trì cung cấp bằng chứng riêng về trạng thái dữ liệu sau thao tác.

**Ý nghĩa của `succeeded` là điểm bắt buộc khi đọc kết quả:** theo Microsoft Learn, với sự kiện không phải đăng nhập, trường này chỉ báo permission check thành công hay thất bại, không báo bản thân thao tác đã thực thi/commit thành công hay chưa [2][4]. Do đó:

1. `succeeded = 0` trên bản ghi `UP` của NhanVien cho biết kiểm tra quyền UPDATE thất bại.
2. Lỗi Msg 229 từ chính kết nối NhanVien xác nhận phía client nhận được lỗi quyền.
3. Kết nối bảo trì đọc `Gia = 120000.00` xác nhận giá không bị đổi thành `130000.00`.

Ba nhóm bằng chứng trên cần được đọc cùng nhau. Không dùng riêng `succeeded` để kết luận transaction đã commit hoặc dữ liệu đã thay đổi.

## 2.6. Thông tin hiện vật pilot để reviewer mở lại

| Cấu hình | File đã chốt | Dung lượng pilot | SHA-256 |
|---|---|---:|---|
| A | `Audit_Update_45C55842-81FF-4A54-BDD2-E4F2DB88DFC8_0_134428177974160000.sqlaudit` | 16.384 byte | `A9F728351BAE4EA456EC7BB25B10BA8E974A597182962F700414E1B1A64B53B2` |
| B | `Audit_SelectUpdate_EDF93431-6894-4139-AA06-5CEC080356F2_0_134428218952780000.sqlaudit` | 17.408 byte | `B4B800281ED438B79642BC0940B32CBEFD7FAB692586FD17A6AFE808F4DB9D95` |

Cả hai bản sao nằm ngoài repository, lần lượt ở `C:\SQLAudit\R01\evidence\pilot_A\` và `C:\SQLAudit\R01\evidence\pilot_B\`. Manifest đi kèm ghi đường dẫn, dung lượng, thời điểm chốt, SHA-256 và trạng thái Audit OFF. Reviewer cần truy cập tệp gốc qua vị trí chia sẻ nội bộ được nhóm cấp quyền; không đưa tệp `.sqlaudit` chứa dữ liệu máy lab lên repository công khai.

Các số byte trên chỉ thuộc pilot `R01`, mỗi cấu hình một vòng. Chúng không phải số đo formal và không được điền vào `results/storage_comparison.csv`, vì hợp đồng nhóm quy định tệp CSV đó dùng cho các tệp formal đã đóng [5].

## Tài liệu tham khảo

[1] Microsoft Learn, *SQL Server Audit (Database Engine)*: https://learn.microsoft.com/en-us/sql/relational-databases/security/auditing/sql-server-audit-database-engine?view=sql-server-ver17

[2] Microsoft Learn, *SQL Server Audit Records*: https://learn.microsoft.com/en-us/sql/relational-databases/security/auditing/sql-server-audit-records?view=sql-server-ver17

[3] Microsoft Learn, *SQL Server Audit action groups and actions*: https://learn.microsoft.com/en-us/sql/relational-databases/security/auditing/sql-server-audit-action-groups-and-actions?view=sql-server-ver17

[4] Microsoft Learn, *sys.fn_get_audit_file (Transact-SQL)*: https://learn.microsoft.com/en-us/sql/relational-databases/system-functions/sys-fn-get-audit-file-transact-sql?view=sql-server-ver17

[5] Nhóm 10, *Hợp đồng dữ liệu và bàn giao* (`docs/CONTRACTS.md`) và *Quy trình thử nghiệm* (`docs/EXPERIMENT_PROTOCOL.md`).
