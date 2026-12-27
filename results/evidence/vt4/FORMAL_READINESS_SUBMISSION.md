# VT4 — Ghi chú bàn giao theo hạn nộp

## Các hiện vật đã nộp trong PR #4

- Cấu hình SQL Server Audit A (UPDATE) và B (SELECT + UPDATE).
- Script tắt Audit, truy vấn đối chiếu T4 của A và A/B.
- Run log và ghi chú phân tích pilot A/B.
- Bản thảo Chương 2 về cơ chế SQL Server Audit.
- Gói `VT4_Formal_Readiness_v2.zip` gồm script chuẩn bị Formal A/B, script dừng/đọc Audit, công cụ đo byte/SHA256 và hướng dẫn thao tác.

## Phạm vi bàn giao

Gói Formal Readiness là phần mã nguồn và quy trình đo dung lượng đã chuẩn bị để sử dụng với hai bộ file Formal. Nó không chứa số liệu đo tự tạo. File `results/storage_comparison.csv` hiện chỉ có header trên nhánh gốc; không có kết quả Formal A/B được khai báo trong PR này.

File `.sqlaudit` nhị phân gốc tiếp tục được lưu ngoài repository công khai. Khi có kết quả Formal thực tế, bổ sung manifest A/B, CSV đo và bằng chứng đọc file theo quy trình trong README của gói.

## Phạm vi môi trường

Pilot A/B đã được chạy trên SQL Server 2025 Express theo log và ghi chú trong `results/evidence/vt4/R01/pilot/`. Các file Formal Readiness cần được chạy trên instance lab trước khi được xem là bằng chứng thực thi Formal.
