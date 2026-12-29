# VT3 · Điều phối và ghi sổ

Đây là phần bổ sung README cho [PR #1 của VT1](https://github.com/HoangLongNha/SQL-Server-Audit/pull/1). Chọn **một** cách chạy đã được duyệt cho cả A và B. Không chạy hai lần cùng mã. Trình điều phối không bật, tắt hoặc chỉnh Audit.

## Tệp và tham số

- [run_A.sql](run_A.sql) và [run_B.sql](run_B.sql) chứa cùng bốn câu nghiệp vụ, cùng thứ tự và đầu vào. Chú thích đầu batch khác mã A/B. Lệnh THROW đầu tệp tránh chạy cả bốn bước từ một kết nối.
- [run_log.csv](run_log.csv) giữ header 17 cột đúng [hợp đồng VT1](https://github.com/HoangLongNha/SQL-Server-Audit/blob/8819977252b4ba0555547cedc3329490fea20733/docs/CONTRACTS.md). [Bốn dòng SAMPLE](examples/run_log_SAMPLE.csv) minh họa CSV, ảnh trong mẫu không tồn tại. Không trộn mẫu vào số đo.
- Đặt `run_id` từ 1 đến 40 chữ Latin, số, gạch dưới hoặc gạch ngang. Dùng cùng mã cho A và B. Giữ TEST, MOCK và SAMPLE làm tiền tố ngoài tập đo. Khi chạy lại, giữ lượt lỗi và dùng mã cặp mới, thư mục Audit mới.
- `phase` là pilot hoặc formal. Mỗi pilot đúng một vòng. Formal cần N đã xác nhận từ 1 tới 999 theo giới hạn `analyze_audit.sql`. 100 chỉ là phương án của VT1. Số dòng từng sổ là 4N ngoài header. Chuỗi `iteration` luôn có ba chữ số.
- Lấy thư mục FILE **trên máy SQL Server** và xác nhận đóng/mở từ VT4. Chỉ có A hoặc B hoạt động. A ghi UPDATE. B thêm SELECT. Kiểm tra FILE, 1000 ms, 64 MB, MAX_ROLLOVER_FILES = UNLIMITED, RESERVE_DISK_SPACE = OFF, FAIL_OPERATION và đúng hai user theo [truy vấn kiểm tra](../security/checks/verify_audits.sql). Đối chiếu tùy chọn rollover với DDL của VT4. Không chạy nếu thư mục đã lẫn lần thu cũ.

<a id="thu-quyen"></a>
## Lượt 3.2 trước pilot

Hoàn thành [kiểm quyền](../security/README.md) tại ba phiên. VT4 xác nhận cả hai Audit của bài đang tắt. Thực hiện đúng một vòng theo hướng dẫn bên dưới. Dùng `TEST01`, quy ước mã pilot/A/001 để giữ schema và cất riêng ở `results/evidence/vt3/TEST01/thu_quyen/A/`. Ký hiệu A ở đây chỉ chọn mẫu lệnh. Không có tệp Audit cho lần này. Chỉ chuyển pilot sau khi lưu được 4 hàng, thông báo NV và giá sau T4.

## Cách 1 · SSMS

1. Giữ ba kết nối BT/QL/NV qua cả vòng, chọn `SupermarketAuditDB`, `IMPLICIT_TRANSACTIONS OFF`, `NOCOUNT OFF` và không còn giao dịch mở. Ghi lại `@@SPID` từng phiên. Dùng một bản sao sổ trắng cho mỗi lượt.
2. Trước **mỗi vòng** BT chạy `database/03_reset_data.sql` của [VT2](https://github.com/HoangLongNha/SQL-Server-Audit/blob/f2d2b9528b158b624deb54a1bc26cb2395f3b4f6/database/03_reset_data.sql) và kiểm đúng một dòng có `MaSP=1`, `Gia=100000.00`, `TonKho=100`. Giữ log BT bên ngoài sổ bốn bước.
3. Mở bản sao SQL tương ứng. Đổi phần `pilot|R01|A|001` cho cả bốn mã theo lượt. Ví dụ `/* SEM11|formal|R01|B|007|T4 */`. Chỉ bôi đen chú thích và đúng một câu lệnh rồi bấm F5 ở đúng kết nối. Chờ câu trước hoàn tất mới gửi câu sau.
4. Với mỗi bước, ghi UTC ngay trước và sau lệnh bằng đồng hồ đã đối chiếu với máy chủ. Có thể dùng `SELECT CONVERT(varchar(27),SYSUTCDATETIME(),126)+'Z';` ở BT. Dùng hai mốc bao quanh từng lệnh. Sao chép nguyên tag, login, SPID và kết quả quan sát. Ghi số lỗi và thông báo thật vào hai cột lỗi, để trống khi thành công. T1/T3 ghi giá, T2 ghi số dòng tác động. T4 lưu ảnh hoặc tệp lỗi và đường dẫn tương đối tới bằng chứng.
5. Sau T4, BT chạy [verify_after_T4.sql](../security/checks/verify_after_T4.sql) ngay trước lần reset sau. Ghi giá ở hàng T4. Nếu T4 được phép, lỗi khác, sai giá hay sai số dòng, dừng, lưu phần đã có và báo VT4. Không tự điền số mong đợi vào ô quan sát.

| Bước | Phiên | Dự kiến phía máy khách | Nhãn nếu quan sát đúng |
| --- | --- | --- | --- |
| T1 | QuanLy | 1 dòng, 100000.00 | `read_100000` |
| T2 | QuanLy | 1 dòng cập nhật, autocommit | `updated_1` |
| T3 | NhanVien | 1 dòng, 120000.00 | `read_120000` |
| T4 | NhanVien | Lỗi quyền UPDATE 229, BT thấy 120000.00 | `denied_229` |

Điền `expected_client_result` bằng nhãn của bước trong bảng. `actual_client_result` chỉ dùng cùng nhãn khi quan sát thực tế đúng kỳ vọng. Khi có sai khác, ghi kết quả đã quan sát và đính kèm bằng chứng. Bộ kiểm sổ sẽ báo lượt đó sai kỳ vọng.

Lưu UTF-8, phân cách bằng dấu phẩy. Dùng dấu chấm thập phân, không tách hàng nghìn. Giữ dấu nháy kép theo CSV nếu thông báo lỗi có dấu phẩy hoặc xuống dòng. Không để Excel đổi mã vòng hoặc giờ UTC.

## Cách 2 · Python nếu được duyệt

Từ gốc repo, dùng Windows Authentication cho BT và hai SQL Login thật, Python 3.10+, Microsoft ODBC Driver 18 và chứng chỉ tin cậy hợp tên máy. Thay `$server`, `$root`, `$id` và `$n` bằng giá trị đã xác nhận. Không nhập mật khẩu trên dòng lệnh. Cài gói vào môi trường riêng. Chạy từng khối tại đúng thời điểm.

```powershell
py -3 -m venv .venv
$py = '.\.venv\Scripts\python.exe'
& $py -m pip install pyodbc
& $py experiments/run_experiment.py --help
$server = 'MAYLAB\TENINSTANCE'
$id = 'R01'
$root = "C:\SQLAudit\$id"
& $py experiments/run_experiment.py --server $server --permission-test --run-id TEST01
```

[Script](run_experiment.py) dùng Windows Authentication cho BT, yêu cầu BT có quyền đọc trạng thái và metadata, nhập hai mật khẩu qua lời nhắc ẩn. Script kiểm SPID, role, quyền, giá trị cấu hình và thư mục. Lệnh reset trong script bám PR #2, cập nhật giá và tồn kho trong transaction riêng, kiểm đúng một dòng. Thời gian UTC lấy qua BT tại máy chủ. Xác nhận `CHAY` khi đúng điều kiện. Nếu quyền metadata tách riêng, dùng SSMS phối hợp VT4. Không cấp thêm quyền quản trị cho hai user thử.

**Pilot A** khi VT4 đã bật riêng A.

```powershell
& $py experiments/run_experiment.py --server $server --run-id $id --phase pilot --config A --rounds 1 --audit-dir "$root\pilot\A"
```

**Pilot B** khi A đã đóng, tệp đọc được, T4 ghép được và VT4 bật riêng B. Nhập `DA-DONG-A` khi có xác nhận thật.

```powershell
& $py experiments/run_experiment.py --server $server --run-id $id --phase pilot --config B --rounds 1 --audit-dir "$root\pilot\B"
```

**Formal A · 3.3.** Đóng B của pilot. Đối chiếu pilot hai bên với VT1 và VT4, kiểm T4, T1/T3 ở B và loại hoạt động BT. Kiểm seed, chốt N, dùng thư mục mới và nhờ VT4 bật A. Chỉ xác nhận `M1` sau khi nhóm đồng ý.

```powershell
$n = [int](Read-Host 'N đã chốt cho mỗi cấu hình')
& $py experiments/run_experiment.py --server $server --run-id $id --phase formal --config A --rounds $n --audit-dir "$root\formal\A"
```

**Formal B · 3.3b.** Sau A, đề nghị VT4 xử lý hàng đợi, dừng, xác minh đọc được tệp bằng `sys.fn_get_audit_file` và bàn giao manifest. Đính kèm xác nhận tại 3.3 trước khi yêu cầu VT4 bật B. Script kiểm lại sổ A và yêu cầu người chạy xác nhận đã có bàn giao. Thao tác này không tự chứng minh VT4 đã đóng tệp.

```powershell
& $py experiments/run_experiment.py --server $server --run-id $id --phase formal --config B --rounds $n --audit-dir "$root\formal\B"
```

## Đối chiếu và bàn giao

- Mỗi thư mục `results/evidence/vt3/<run_id>/<phase>/<config>/` có `sessions.csv`, `checks.txt`, `run_log.csv` và tệp kết quả T4 theo vòng. Thử quyền dùng `thu_quyen`. QL/NV của lần chạy có thể khác SPID ở SSMS. Lưu lại danh tính BT ở bản riêng. Chỉ đưa bản đã rà thông tin vào nơi nhóm có quyền xem.
- Sau B, yêu cầu VT4 đóng và lập manifest B. Chạy kiểm sổ bên dưới nếu dùng Python. Tham số `--evidence-root .` kiểm đường dẫn tệp cục bộ. Khi dùng liên kết bằng chứng thay tệp nội bộ, bỏ tham số này và kiểm quyền xem thủ công.

```powershell
$base = "results/evidence/vt3/$id/formal"
& $py experiments/check_log.py --a "$base/A/run_log.csv" --b "$base/B/run_log.csv" --phase formal --rounds $n --run-id $id --evidence-root . --out "$base/run_log.csv"
```

- Giao VT1 sổ cùng tệp lỗi và ghi chú ngoại lệ, VT4 giao manifest. Đặt bản sao CSV có quyền đọc phù hợp trên máy SQL Server. Trong `experiments/analyze_audit.sql` của VT1, truyền đúng run, phase, cấu hình, N, đường dẫn CSV và danh sách tệp đóng. Sổ đã ghép giữ 8N hàng với 1 header. Tệp mẫu và sổ thử quyền bị loại khỏi đường dẫn này.
- Tìm T4 trong kết quả chi tiết của VT1. Ghi tên tệp, offset, thứ tự phân đoạn và so với sổ. Dùng [trace_T4.sql](../security/checks/trace_T4.sql) để tra lại một tệp sau khi sửa tham số. Đối chiếu những trường hợp mơ hồ trước khi viết kết quả.
- Chạy `py -3 -m unittest discover -s experiments/tests -v` để kiểm tra logic bằng dữ liệu mô phỏng hoàn toàn ngoại tuyến. Không dùng dữ liệu của kiểm thử này làm kết quả SQL Server.

Với sổ pilot B lịch sử R01, T4 thiếu UTC bắt đầu. Khi đối chiếu lại sổ đó, truyền `--allow-pilot-bounded-start` cho `check_log.py`. T4 phải có mốc kết thúc sau T3 và cùng login, SPID. Ô bắt đầu giữ nguyên giá trị trống kể cả trong sổ ghép. Tùy chọn này dành cho sổ pilot đã lưu. Mọi lượt đo mới cần ghi đủ hai mốc của từng lệnh.

## Tạo phụ lục 3.4 từ bằng chứng thật

Nếu dùng Python, xuất **kết quả số 3** từ truy vấn VT1 ở từng cấu hình ra CSV UTF-8 có header, trích dẫn trường chứa dấu phẩy đúng chuẩn CSV. Đặt tại `$base/A/audit_detail.csv` và `$base/B/audit_detail.csv`. Giữ UTC tới 7 chữ số lẻ nếu có. Dùng manifest formal VT4 theo header gốc. Chạy tại gốc repo sau khi có đủ hai sổ, tệp lỗi và xác nhận đóng A/B.

```powershell
& $py experiments/assemble_evidence.py --folder $base --manifest results/storage_comparison.csv --run-id $id --rounds $n --iteration 1 --out "$base/VT3_phu_luc.md"
```

Công cụ chỉ trích T4 đã ghép duy nhất ở vòng chỉ định. Nếu có dữ liệu thiếu hoặc mâu thuẫn, giữ các tệp gốc, rà cùng VT1 và VT4 và nêu sai khác trong báo cáo. Không loại bỏ vòng có sai khác để làm đẹp kết quả. Đối chiếu xác nhận của VT4 về thời gian **bật** B vì giờ T1 của B chỉ cho biết lúc gửi lệnh đầu.
