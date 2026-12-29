# VT3 · Bàn giao theo sáu thẻ Notion

**Đầu mối review là VT4.** Đây là danh mục hiện vật để nộp, không tự xác nhận đã chạy, được duyệt hay đã đóng Audit. Các liên kết thẻ dưới đây trỏ thẳng đến bảng phân công của Nhóm 10.

## 3.1 · [Viết bảng quyền của hai tài khoản](https://app.notion.com/p/41c9cc1ed39081fa9ae9f0fc1cb1372d?v=41c9cc1ed3908182b888000c1d3dfa66&p=41c9cc1ed39081369e71e35a430a292c&pm=s)

- Hiện vật đưa vào **Bằng chứng** là [ma trận đã soạn](VT3_ma_tran_quyen.md). Không cần ảnh thực thi cho thẻ này.
- Nội dung bàn giao gợi ý

> VT3 gửi bốn ô quyền SELECT/UPDATE trên dbo.SanPham. Bảng ghi rõ hai SQL Login, role tương ứng, kết quả phía người dùng và cách kiểm tra T1–T4. Nhờ VT4 đối chiếu với Shared Contracts trước khi nghiệm thu thiết kế.

## 3.1b · [Soạn bốn câu lệnh T1–T4 và sổ chạy](https://app.notion.com/p/41c9cc1ed39081fa9ae9f0fc1cb1372d?v=41c9cc1ed3908182b888000c1d3dfa66&p=41c9cc1ed39081dda467d47bb69d70ff&pm=s)

- Đầu vào nghiệm thu gồm 3.1 và 1.1. [README](../experiments/README.md), [A](../experiments/run_A.sql), [B](../experiments/run_B.sql), [điều phối](../experiments/run_experiment.py), [CSV trắng](../experiments/run_log.csv), [CSV mẫu 4 hàng](../experiments/examples/run_log_SAMPLE.csv) và [kiểm thử](../experiments/tests/test_vt3.py).
- Nội dung bàn giao gợi ý

> Hai cấu hình dùng chung T1–T4. Sổ có 17 cột theo truy vấn VT1. Mẫu SAMPLE chỉ minh họa cách ghi. Nhờ VT4 rà thứ tự phiên, reset giá và tồn kho, số vòng, cách bắt lỗi 229, tách lượt thử và điều kiện dừng. Kiểm tra kết nối thật thuộc 3.2.

## 3.2 · [Cấp quyền và thử bằng hai tài khoản](https://app.notion.com/p/41c9cc1ed39081fa9ae9f0fc1cb1372d?v=41c9cc1ed3908182b888000c1d3dfa66&p=41c9cc1ed3908190ad15e117144df379&pm=s)

- [Bộ script security](../security/README.md). Đầu vào gồm 2.1, 2.3 và 3.1b. Nghiệm thu cần kết quả thật trên lab đã cho phép, cả hai Audit tắt.
- Ghi ở `results/evidence/vt3/TEST01/thu_quyen/A/`. Cần bản xuất quyền, ba SPID, bốn hàng sổ thật, thời gian UTC, giá T1, số dòng T2, giá T3, thông báo T4 và đọc lại của BT.
- Cập nhật đúng với hiện trạng

> Đã chuẩn bị script tạo user, cấp quyền và kiểm thử. Bằng chứng đang chờ chạy một vòng với hai kết nối SQL Login và kết nối bảo trì. Chưa xác nhận kết quả quyền.

## 3.3 · [Chạy bốn thao tác với cấu hình A](https://app.notion.com/p/41c9cc1ed39081fa9ae9f0fc1cb1372d?v=41c9cc1ed3908182b888000c1d3dfa66&p=41c9cc1ed39081619771ea415847d2f8&pm=s)

- Chờ 4.3, 2.2, 2.3, 1.2, 4.2b và pilot đạt. [Lệnh A](../experiments/run_A.sql).
- Vị trí sổ và tệp T4 là `results/evidence/vt3/<run_id>/formal/A/`. Đính kèm 4N hàng, tệp T4, thời gian và xác nhận VT4 đã dừng thu, đọc được tệp, bàn giao manifest. Đưa xác nhận này vào thẻ 3.3 trước khi chạy B.
- Cập nhật đúng với hiện trạng

> Đã chuẩn bị quy trình A và cách ghi sổ. Chờ pilot, số vòng đã chốt, tệp formal A và biên bản đóng A của VT4. Chưa có số đo.

## 3.3b · [Lặp lại bốn thao tác với cấu hình B](https://app.notion.com/p/41c9cc1ed39081fa9ae9f0fc1cb1372d?v=41c9cc1ed3908182b888000c1d3dfa66&p=41c9cc1ed3908170a4b7cdad879f4d69&pm=s)

- Chờ 3.3 và 4.2b. [Lệnh B](../experiments/run_B.sql), [bộ kiểm sổ](../experiments/check_log.py). Vị trí sổ và tệp T4 là `results/evidence/vt3/<run_id>/formal/B/`.
- Đối chiếu đúng mã cặp, số vòng và bốn bước từng vòng. Lưu thời điểm A đóng trước B mở, bằng chứng T4, manifest và xác nhận đóng B. Giao VT1 sổ ghép cùng đường dẫn bằng chứng của hai cấu hình.
- Cập nhật đúng với hiện trạng

> Đã chuẩn bị lệnh B và cách ghép sổ A/B. Chưa có xác nhận đóng A hoặc dữ liệu formal B. Chưa gửi kết quả cho VT1.

## 3.4 · [Viết mục 3.2–3.3](https://app.notion.com/p/41c9cc1ed39081fa9ae9f0fc1cb1372d?v=41c9cc1ed3908176915cf814ac3ee208&pm=s)

- [Bản thảo tích hợp](../report/muc_3_2_3_3_VT3.md) và [ma trận quyền](VT3_ma_tran_quyen.md). Khi 3.3b hoàn thành, thay phần chờ bằng dữ liệu thật và dẫn trực tiếp một cặp T4 trong bản báo cáo VT1.
- Cập nhật đúng với hiện trạng

> Đã soạn mục 3.2–3.3 về thiết kế, điều phối, ghép sự kiện và đo byte. Còn thiếu số vòng thực tế, biên bản A/B và cặp chứng cứ T4 từ SQL Server.

## Biên bản để VT3 và VT4 xác nhận sau từng lượt

| Trường cần lưu | A | B |
| --- | --- | --- |
| run_id, phase, N thực, công cụ, bản mã | Chưa thu | Chưa thu |
| UTC mở, UTC kết thúc thao tác, UTC đóng | Chưa thu | Chưa thu |
| Instance, build, seed và SPID BT/QL/NV | Chưa thu | Chưa thu |
| Thư mục, tên Audit, tên spec, trạng thái | Chưa thu | Chưa thu |
| Sổ CSV và số hàng thực ngoài tiêu đề | Chưa thu | Chưa thu |
| Vòng T4, mã, SPID NV, UTC, lỗi, tệp minh chứng | Chưa thu | Chưa thu |
| Giá BT đọc lại và giờ kiểm tra | Chưa thu | Chưa thu |
| Dòng VT1 đã ghép, tên tệp, offset, sequence, succeeded | Chưa thu | Chưa thu |
| Manifest, số tệp, tổng byte và phương pháp đo | Chưa thu | Chưa thu |
| Đường dẫn xác nhận VT4 đã đóng và đọc được | Chưa nhận | Chưa nhận |
| Sai khác, nguyên nhân, lượt bị loại | Chưa đánh giá | Chưa đánh giá |

Dán URL thật của Pull Request vào **PR** và URL cho người review mở được vào **Bằng chứng**. Tệp trên ổ máy cá nhân không phải liên kết dùng chung. Chỉ chuyển **Chờ review** khi đủ hiện vật của thẻ. Để VT4 quyết định **Xong**. Không đăng tệp Audit, mật khẩu, đường dẫn truy cập riêng hoặc ảnh chứa dữ liệu nhạy cảm lên trang công khai.
