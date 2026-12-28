# Giám sát và ghi nhận hoạt động bằng SQL Server Audit

Seminar 11 · Nhóm 10

Bản ghép để nhóm review. Chương 2 và 3 viết theo thiết kế đã có, chờ VT2–VT4 xác nhận cấu hình và bổ sung bằng chứng. Chương 4 có bảng kỳ vọng và cấu trúc kết quả. Các ô thực đo chờ sổ chạy và tệp formal.

## Mục lục

1. [Bài toán và câu hỏi nghiên cứu](#chương-1-bài-toán-và-câu-hỏi-nghiên-cứu)
2. [Cơ chế SQL Server Audit](#chương-2-cơ-chế-sql-server-audit)
3. [Môi trường và thiết kế thực nghiệm](#chương-3-môi-trường-và-thiết-kế-thực-nghiệm)
4. [Kết quả và kết luận](#chương-4-kết-quả-và-kết-luận)
5. [Tài liệu tham khảo](#tài-liệu-tham-khảo)
6. [Phụ lục bàn giao bằng chứng](#phụ-lục-bàn-giao-bằng-chứng)

## Chương 1. Bài toán và câu hỏi nghiên cứu

### 1.1. Tình huống sửa giá

Nhân viên siêu thị cần đọc giá để tra cứu. Việc cập nhật giá thuộc tài khoản quản lý. Nếu nhân viên gửi lệnh sửa giá, hệ quản trị dự kiến từ chối lệnh. Để kiểm tra sự việc sau đó, nhóm cần tìm được tài khoản đã gửi lệnh, thời điểm, đối tượng và kết quả kiểm tra quyền.

Xác thực xác định kết nối đang dùng login nào. Phân quyền xác định login đó, qua user và role trong CSDL, được đọc hay sửa bảng sản phẩm. SQL Server Audit lưu dấu những thao tác đã chọn trong cấu hình. Nhóm dùng lỗi trả về cho nhân viên và bản ghi Audit để nối sự kiện phía người dùng với dấu vết trên máy chủ. [SQL Server Audit (Database Engine)][audit-engine]

### 1.2. Câu hỏi và giả thuyết

1. Lần sửa giá bị từ chối của `NhanVien` (T4) có thể đối chiếu với đúng bản ghi Audit A bằng những trường nào? H1 dự kiến A ghi được T4, có thể kiểm lại bằng UTC, SPID, principal, hành động, đối tượng và tọa độ tệp, cùng lỗi từ kết nối nhân viên.
2. Với cùng số vòng, Audit B ghi thêm được những bước nào và chênh bao nhiêu sự kiện đã ghép, bao nhiêu byte so với A? H2 dự kiến B bổ sung lượt đọc T1 và T3, tăng số sự kiện thu được và có thể làm tệp lớn hơn.

### 1.3. Phạm vi và chỉ số

Phép thử dùng một dòng sản phẩm trong CSDL siêu thị giả lập, hai tài khoản nghiệp vụ và một tài khoản bảo trì. Cấu hình A thu `UPDATE`. B thu thêm `SELECT` trên cùng bảng và cùng hai user. Nhóm đo số dòng Audit đọc được, số sự kiện ghép và chưa ghép, số tệp và tổng byte sau khi Audit dừng. Bối cảnh ba bảng đủ để mô tả giao dịch mua hàng, trong khi phép thử giữ cố định dòng sản phẩm và quyền để đối chiếu dễ hơn.

Kết luận giới hạn ở khả năng truy vết thao tác và dung lượng của các tệp đo được. Thí nghiệm không đo độ trễ truy vấn, CPU hay I/O. Việc xét đúng sai về nghiệp vụ đòi hỏi bối cảnh bổ sung, kể cả khi người sửa giá có quyền.

## Chương 2. Cơ chế SQL Server Audit

### 2.1. Server Audit, Database Audit Specification và FILE

Server Audit nằm ở cấp instance và định nghĩa đích ghi. Database Audit Specification nằm trong `SupermarketAuditDB` và chọn hành động cần theo dõi. Trong lab, mỗi specification gửi bản ghi đến Server Audit tương ứng, rồi Server Audit ghi ra thư mục FILE trên máy chủ.

`Hành động trên dbo.SanPham → Database Audit Specification → Server Audit → tệp .sqlaudit`

[SQL Server Audit (Database Engine)][audit-engine] · [Tạo Server Audit và Database Audit Specification][create-audit]

### 2.2. Phạm vi A và B

| Cấu hình | Server Audit | Database Audit Specification | Phạm vi trên `dbo.SanPham` |
| --- | --- | --- | --- |
| A | `Audit_Update` | `Spec_Update_SanPham` | `UPDATE` cho `QuanLy` và `NhanVien` |
| B | `Audit_SelectUpdate` | `Spec_SelectUpdate_SanPham` | `SELECT` và `UPDATE` cho cùng hai user |

Cả hai dùng cùng thiết lập FILE trong hợp đồng thử nghiệm. Tách thư mục theo giai đoạn và cấu hình để có thể tính dung lượng từng lượt sau khi dừng. VT4 bổ sung trạng thái Audit và đường dẫn tệp thực tế. [CREATE SERVER AUDIT][server-audit] · [CREATE DATABASE AUDIT SPECIFICATION][db-audit]

### 2.3. Đọc bản ghi và truy vết T4

`sys.fn_get_audit_file` đọc các tệp đã bàn giao. VT1 dùng tag nếu còn trong `statement` và kiểm cùng tài khoản, hành động, phiên và UTC. Khi thiếu tag, dùng cửa sổ UTC của thao tác trên cùng phiên. Nhiều ứng viên ngang nhau được ghi là chưa xác định. Người review có thể mở lại theo `file_name` và `audit_file_offset`; với bản ghi phân đoạn, đối chiếu thêm `sequence_group_id` và `sequence_number`. [sys.fn_get_audit_file][fn-audit]

Kết quả dự kiến của T4 là bản ghi `UPDATE` trên `dbo.SanPham` của `NhanVien` có `succeeded=0`. Cột này thể hiện kết quả kiểm tra quyền. Lỗi từ kết nối nhân viên và lần đọc giá của kết nối bảo trì kiểm tra kết quả thực thi. Mẫu T4 thật sẽ được dẫn ở mục 4.1. [SQL Server Audit Records][records]

## Chương 3. Môi trường và thiết kế thực nghiệm

### 3.1. Môi trường và dữ liệu

Môi trường dự kiến là SQL Server 2022 Developer (16.x) với SSMS. VT2 điền instance, edition/build, phiên bản SSMS, cấu hình xác thực, tài nguyên máy và giới hạn môi trường theo lần chạy. Lược đồ và ràng buộc nằm trong [đề cương](DE_CUONG.md). Mỗi hóa đơn giả lập chứa một mặt hàng và giữ đơn giá lúc lập. Phép thử dùng giá hiện hành `SanPham.Gia` của `MaSP = 1`.

| Bảng | Số dòng mục tiêu | Số dòng thực tế |
| --- | ---: | --- |
| `dbo.SanPham` | 5.000 | Chờ VT2 |
| `dbo.KhachHang` | 20.000 | Chờ VT2 |
| `dbo.HoaDon` | 100.000 | Chờ VT2 |

VT2 bổ sung phương pháp sinh, nguồn dữ liệu, phép kiểm khóa ngoại, số dòng và trạng thái sau reset. Nếu dùng AI hỗ trợ, ghi công cụ, phần công việc, phương pháp/seed và cách kiểm chứng. Tham chiếu bối cảnh từ [schema kinh doanh][schema-kd], [schema khách hàng][schema-kh] và [schema đơn hàng][schema-dh].

### 3.2. Ma trận quyền và thao tác

| User | Role | `SELECT` | `UPDATE` |
| --- | --- | --- | --- |
| `QuanLy` | `rl_QuanLy` | GRANT | GRANT |
| `NhanVien` | `rl_NhanVien` | GRANT | DENY |

T1 quản lý đọc giá gốc 100000.00, T2 cập nhật lên 120000.00, T3 nhân viên đọc giá 120000.00, T4 nhân viên thử đặt giá 130000.00. Tài khoản bảo trì đọc lại giá sau T4. T1–T4 chạy tuần tự, giữ nguyên mã sản phẩm, đầu vào và quyền trong cả A và B. VT3 bổ sung kiểm tra bằng kết nối thật và bằng chứng lỗi T4. [DENY Object Permissions][deny]

### 3.3. Thu và bàn giao

Pilot chạy một vòng cho mỗi cấu hình, tách khỏi formal. Formal dùng cùng số vòng cho A và B. Đề xuất hiện tại là 100 vòng mỗi cấu hình. Khi chạy chính thức, ghi số đã dùng và phương thức điều phối. Sau A, VT4 dừng thu, xác nhận tệp đọc được và bàn giao trước khi bắt đầu B. VT3 giữ sổ theo UTC và SPID. VT4 đo byte từng tệp đã đóng. Quy trình và định dạng sổ nằm ở [Experiment Protocol](../docs/EXPERIMENT_PROTOCOL.md) và [Contracts](../docs/CONTRACTS.md).

## Chương 4. Kết quả và kết luận

### 4.1. Kỳ vọng và kết quả theo T1–T4

Bảng dưới dùng `N` là số vòng formal cho mỗi cấu hình. Cột thực đo lấy từ bảng tổng hợp sau khi kiểm truy vấn và dữ liệu bàn giao.

| Cấu hình | Bước | Kỳ vọng quyền và hành động | Sự kiện kỳ vọng | Sự kiện ghép thực đo | Sai khác / bằng chứng |
| --- | --- | --- | ---: | --- | --- |
| A | T1 | Ngoài phạm vi Audit A | 0 | Chờ đo | |
| A | T2 | UPDATE, quyền đạt | N | Chờ đo | |
| A | T3 | Ngoài phạm vi Audit A | 0 | Chờ đo | |
| A | T4 | UPDATE, quyền bị từ chối | N | Chờ đo | |
| B | T1 | SELECT, quyền đạt | N | Chờ đo | |
| B | T2 | UPDATE, quyền đạt | N | Chờ đo | |
| B | T3 | SELECT, quyền đạt | N | Chờ đo | |
| B | T4 | UPDATE, quyền bị từ chối | N | Chờ đo | |

Nguồn thực đo khi có dữ liệu gồm [audit_summary.csv](../results/audit_summary.csv), bảng chi tiết từ truy vấn và sổ VT3. Mẫu T4 cần đủ `run_id/phase/config/iteration/step`, UTC, SPID, principal, hành động, `succeeded`, lỗi phía nhân viên, giá xác minh, tên tệp và offset. Kiểm từng trường hợp ghép theo phiên và thời gian trước khi dùng làm ví dụ.

### 4.2. Chênh lệch số sự kiện và dung lượng

| Chỉ số (đơn vị) | A | B | B − A | Tỷ lệ trên A |
| --- | --- | --- | --- | --- |
| Sự kiện chính kỳ vọng (sự kiện) | 2N | 4N | 2N | 100% khi N > 0 |
| Dòng Audit đọc được (dòng) | Chờ đo | Chờ đo | | |
| Sự kiện ghép được (sự kiện) | Chờ đo | Chờ đo | | |
| Sự kiện thuộc phạm vi chưa ghép (sự kiện) | Chờ đo | Chờ đo | | |
| Tệp đã chốt (tệp) | Chờ đo | Chờ đo | | |
| Tổng dung lượng đã chốt (byte) | Chờ đo | Chờ đo | | |

Tỷ lệ thực đo chỉ tính khi A lớn hơn 0. Đối chiếu tổng sự kiện từ truy vấn với [bảng kết quả](../results/audit_summary.csv), giữ riêng số chưa gán được bước. Cộng byte từ [manifest dung lượng](../results/storage_comparison.csv). Cần kiểm tra số tệp và dấu thời gian chốt trước khi dùng số liệu. Tỷ lệ kỳ vọng 100% áp dụng cho số sự kiện chính theo mô hình, chưa cho biết tỷ lệ tăng dung lượng.

### 4.3. Trả lời câu hỏi và giới hạn

**Câu hỏi 1.** Khi có cặp T4 thật, nêu cách xác định bước từ sổ, cách mở lại tệp/offset và đối soát lỗi quyền. Nếu thiếu bản ghi hoặc có nhiều ứng viên, ghi trạng thái và điều kiện quan sát. Giá sau T4 lấy từ phiên bảo trì.

**Câu hỏi 2.** Sau khi có số đo, xác định B thực tế ghi thêm T1 và T3 được bao nhiêu lần, tính chênh lệch sự kiện và byte rồi giải thích trường hợp thừa, thiếu hoặc mơ hồ bằng bảng chi tiết. Một sự kiện có thể gồm nhiều dòng Audit. Dung lượng còn phụ thuộc nội dung bản ghi và cách SQL Server tạo tệp.

Trong tình huống chỉ cần điều tra lần sửa giá, A là cấu hình cần đánh giá trước. Nếu có yêu cầu xem ai đã đọc giá, B mở rộng đúng hành động cần theo dõi. Kiểm tra quyền đạt cũng chưa cho biết thao tác có đúng quy trình nghiệp vụ hay giá trị trước và sau khi sửa. Đóng góp thực tế của lab nằm ở việc nối log Audit với bằng chứng từ kết nối đã thực hiện câu lệnh.

## Tài liệu tham khảo

- Microsoft Learn. [SQL Server Audit (Database Engine)][audit-engine], [SQL Server Audit Records][records] và [sys.fn_get_audit_file][fn-audit].
- Microsoft Learn. [Tạo Server Audit và Database Audit Specification][create-audit], [CREATE SERVER AUDIT][server-audit] và [CREATE DATABASE AUDIT SPECIFICATION][db-audit].
- Microsoft Learn. [CREATE TABLE][create-table], [Configure SQL Server Authentication Mode][auth] và [DENY Object Permissions][deny].
- Tài liệu nhóm. [Shared Contracts](https://app.notion.com/p/4329cc1ed39081498d35c8877bd4b3f1), [Experiment Protocol](https://app.notion.com/p/4329cc1ed39081629f9ce25f597ac0d1) và [Report Outline](https://app.notion.com/p/4329cc1ed39081c0b272f62a507cd7ad).

## Phụ lục bàn giao bằng chứng

| Hiện vật | Nội dung rà soát | Nguồn |
| --- | --- | --- |
| Ma trận quyền | Role, quyền của hai login và bảng đích | Mục 3.2, `security/` |
| Trích sổ chạy | Dòng T4 và các bước cùng vòng, UTC, SPID, lỗi và giá xác minh | [run_log.csv](../experiments/run_log.csv), VT3 bàn giao |
| Bản ghi T4 | Tệp, offset, kết quả quyền, đối chiếu cùng dòng sổ | [analyze_audit.sql](../experiments/analyze_audit.sql), VT4 bàn giao tệp |
| Hai bộ tệp formal | Danh sách và byte từng tệp đã chốt | [storage_comparison.csv](../results/storage_comparison.csv), VT4 bàn giao |
| Script chạy lại | Tạo dữ liệu, quyền, Audit, workload và phân tích | [README.md](../README.md) |

Thêm liên kết bằng chứng thật ở từng dòng khi nhận bàn giao. Trước khi nộp, mở lại từng liên kết và kiểm chéo với số trong Chương 4. Nhóm xác nhận định dạng nộp và duyệt tài liệu cuối.

[audit-engine]: https://learn.microsoft.com/en-us/sql/relational-databases/security/auditing/sql-server-audit-database-engine?view=sql-server-ver16
[records]: https://learn.microsoft.com/en-us/sql/relational-databases/security/auditing/sql-server-audit-records?view=sql-server-ver16
[fn-audit]: https://learn.microsoft.com/en-us/sql/relational-databases/system-functions/sys-fn-get-audit-file-transact-sql?view=sql-server-ver16
[create-audit]: https://learn.microsoft.com/en-us/sql/relational-databases/security/auditing/create-a-server-audit-and-database-audit-specification?view=sql-server-ver16
[server-audit]: https://learn.microsoft.com/en-us/sql/t-sql/statements/create-server-audit-transact-sql?view=sql-server-ver16
[db-audit]: https://learn.microsoft.com/en-us/sql/t-sql/statements/create-database-audit-specification-transact-sql?view=sql-server-ver16
[create-table]: https://learn.microsoft.com/en-us/sql/t-sql/statements/create-table-transact-sql?view=sql-server-ver16
[auth]: https://learn.microsoft.com/en-us/sql/database-engine/configure-windows/change-server-authentication-mode?view=sql-server-ver16
[deny]: https://learn.microsoft.com/en-us/sql/t-sql/statements/deny-object-permissions-transact-sql?view=sql-server-ver16
[schema-kd]: https://github.com/HoangLongNha/hqt-csdl-supermarket-abc/blob/main/docs/design/schema_KD.md
[schema-kh]: https://github.com/HoangLongNha/hqt-csdl-supermarket-abc/blob/main/sql/schema/schema_KH.sql
[schema-dh]: https://github.com/HoangLongNha/hqt-csdl-supermarket-abc/blob/main/docs/design/schema_DH.md
