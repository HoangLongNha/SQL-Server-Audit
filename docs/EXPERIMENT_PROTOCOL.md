# Quy trình thử nghiệm

Trạng thái: khung chờ nhóm chốt cấu hình và workload. Thứ tự: pilot → formal A → formal B.

## Trước pilot

- Điền môi trường, cách kết nối và tham số trong README.
- Chốt các mục trong [CONTRACTS.md](CONTRACTS.md).
- Hoàn thiện script tạo database, seed, reset, user/role và kiểm quyền.
- Chốt cùng một danh sách thao tác cho A/B, gồm tài khoản, đầu vào và kết quả mong đợi ở từng step.
- Xác nhận nơi ghi/đọc audit và nơi lưu bằng chứng.

## Pilot

1. Tạo và seed database; tạo user/role, cấp quyền và kiểm quyền.
2. Chạy thử cấu hình A rồi B với workload tương ứng và cùng dữ liệu ban đầu.
3. Ghi sổ chạy, kiểm tài khoản thực thi và thử đọc tệp audit.
4. Kiểm cách đối chiếu run/step, quy tắc đếm và cách đo byte sau khi chốt tệp.
5. Sửa các lỗi phát hiện trước khi chạy formal; ghi rõ `phase=pilot` để tách kết quả.

## Formal A

1. Cấp `run_id`, reset dữ liệu bằng tài khoản bảo trì và kiểm trạng thái ban đầu.
2. Bật cấu hình A qua `audit/01_audit_A.sql`.
3. Chạy `experiments/run_A.sql` với các kết nối đúng tài khoản; ghi từng step vào sổ chạy.
4. Tắt audit qua `audit/03_disable_audit.sql` và xác nhận tệp đã chốt.
5. VT4 ghi đường dẫn, số byte và thời điểm chốt; lưu bằng chứng.

## Formal B

1. Reset về cùng trạng thái ban đầu, giữ cùng môi trường và bộ thao tác.
2. Bật cấu hình B qua `audit/02_audit_B.sql`; xác nhận cấu hình A đã tắt.
3. Chạy `experiments/run_B.sql` với cùng thứ tự, đầu vào và tài khoản như A.
4. Tắt audit, xác nhận tệp đã chốt và bàn giao thông tin như vòng A.

## Đối chiếu và review

1. Đọc tệp bằng `experiments/analyze_audit.sql` và áp dụng quy tắc ghép đã chốt.
2. Cập nhật hai CSV trong `results/`; ghi giải thích cho các sự kiện không khớp.
3. VT1 ghép kết quả theo `run_id`, dẫn bằng chứng trong báo cáo.
4. Dán URL PR và bằng chứng vào task, chuyển **Chờ review**.
5. Reviewer tái hiện phần có thể chạy lại và kiểm tiêu chí **Xong khi** trước khi chuyển **Xong**.
