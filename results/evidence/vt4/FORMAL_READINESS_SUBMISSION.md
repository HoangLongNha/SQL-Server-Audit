# Bàn giao VT4

- [Cấu hình A](../../../audit/01_audit_A.sql), [cấu hình B](../../../audit/02_audit_B.sql) và [script dừng Audit](../../../audit/03_disable_audit.sql).
- [Sổ và ghi chú pilot A/B](R01/pilot/) trên SQL Server 2025 Express, kèm [truy vấn đối chiếu T4](../../../audit/05_trace_T4_AB.sql).
- [Chương 2](../../../report/CHUONG_2_VT4.md) về cơ chế SQL Server Audit và kết quả pilot.
- [Hướng dẫn thu formal](../../../docs/FORMAL_READINESS.md) và [script đo tệp đã đóng](../../../audit/Export-AuditManifest.ps1).

[Manifest formal](../../storage_comparison.csv) đang có header. Khi có số đo formal, bàn giao manifest, sổ chạy và bằng chứng đọc tệp cho VT1. Tệp gốc `.sqlaudit` lưu ở nơi nhóm cấp quyền truy cập.
