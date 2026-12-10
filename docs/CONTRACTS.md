# Hợp đồng dữ liệu và bàn giao

Trạng thái: khung ban đầu. Nhóm cần chốt tên đối tượng, tài khoản, workload và khác biệt giữa cấu hình A/B trước pilot.

## Các mục cần thống nhất

| Mục | Nội dung cần chốt | Phụ trách |
| --- | --- | --- |
| Database và dữ liệu mẫu | Tên database/schema/bảng, khóa, số dòng, trạng thái sau reset | VT2 |
| User và role | Tài khoản cho từng thao tác, quyền cho phép/từ chối, tài khoản bảo trì | VT3 |
| Audit A/B | Tên audit/specification, phạm vi thu thập, đường dẫn, điều kiện kết thúc | VT4 |
| Workload | Danh sách step, thao tác, tài khoản và kết quả mong đợi | VT1 và VT3 |
| Đối chiếu sự kiện | Cách gắn sự kiện với run/step, quy tắc đếm và xử lý sự kiện thừa | VT1 và VT4 |

## Khóa đối chiếu

- `run_id`: mã vòng, ví dụ `R01`; cùng vòng so sánh A/B dùng cùng mã.
- `config`: `A` hoặc `B`.
- `step`: mã thao tác thống nhất giữa workload, sổ chạy và kết quả.
- Thời điểm có hậu tố `_utc` dùng ISO 8601 UTC, ví dụ `2026-12-10T12:00:00Z`.

Quy ước run/step là đề xuất cho khung repo; nhóm xác nhận trước pilot. Nếu chạy lại, dùng mã vòng mới để tránh trộn dữ liệu.

## CSV kết quả

`results/audit_summary.csv` giữ đúng tiêu đề theo Notion:

```csv
run_id,config,step,expected_matches,matched_events,unmatched_events,notes
```

`expected_matches` là số sự kiện mong đợi theo quy tắc đã chốt; `matched_events` là số khớp; `unmatched_events` là số không khớp cần giải thích trong `notes`. Nhóm cần xác định phạm vi lọc và cách đếm trước khi điền số.

`results/storage_comparison.csv` giữ đúng tiêu đề theo Notion:

```csv
run_id,config,file_name,bytes,finalized_at_utc
```

Mỗi tệp audit có một dòng. `file_name` ghi đường dẫn đọc thực tế khi tệp nằm ngoài repo; `bytes` là số byte sau khi chốt tệp, `finalized_at_utc` là thời điểm chốt.

## Sổ chạy

Tiêu đề đề xuất cho `experiments/run_log.csv`:

```csv
run_id,config,phase,step,account,started_at_utc,finished_at_utc,expected_result,actual_result,evidence_path,notes
```

`phase` là `pilot` hoặc `formal`; `account` là tài khoản thực thi; `evidence_path` là đường dẫn bằng chứng. Không ghi mật khẩu. Trường chứa dấu phẩy, dấu nháy kép hoặc xuống dòng phải được trích dẫn đúng quy tắc CSV.

## Bằng chứng và báo cáo

Tên bằng chứng gồm vòng, cấu hình, bước và thao tác, ví dụ `R01_A_007_T4_error.png`. Báo cáo dẫn đường dẫn bằng chứng và khóa `run_id/config/step` tương ứng.

VT3 bàn giao sổ chạy; VT4 bàn giao tệp, đường dẫn đọc và số byte; VT1 ghép kết quả. Người review đối chiếu các khóa này trước khi chấp nhận.
