# VT4 — Pilot B observations (R01)

- Phase/config/iteration: `pilot` / `B` / `001`
- Database/object: `SupermarketAuditDB.dbo.SanPham`
- Server Audit: `Audit_SelectUpdate`
- Database Audit Specification: `Spec_SelectUpdate_SanPham`
- Audit file: `C:\SQLAudit\R01\pilot\B\Audit_SelectUpdate_EDF93431-6894-4139-AA06-5CEC080356F2_0_134428218952780000.sqlaudit`
- The pilot handover records 17,408 bytes and a SHA-256 digest for the closed file in [Chapter 2](../../../../../../report/CHUONG_2_VT4.md#26-thông-tin-hiện-vật-pilot-để-reviewer-mở-lại). The 6,656-byte observation predates the pilot workload.

## Client-side run observations

| Step | Login | SPID | StartedAtUtc | EndedAtUtc / client completion | Client result | Observed value |
|---|---|---:|---|---|---|---|
| T1 | QuanLy | 86 | 2026-12-27T05:16:48.1273669Z | 2026-12-27T05:17:58.0351922Z | SELECT succeeded | Gia = 100000.00 |
| T2 | QuanLy | 86 | 2026-12-27T05:18:18.3634050Z | 2026-12-27T05:18:18.3654107Z | UPDATE succeeded; 1 row affected | Gia set to 120000.00 |
| T3 | NhanVien | 88 | 2026-12-27T05:18:54.7001885Z | 2026-12-27T05:19:37.3771662Z (separate post-query marker) | SELECT succeeded | Gia = 120000.00 |
| T4 | NhanVien | 88 | **Not supplied** | Client completion: 2026-12-27T05:19:47.1317325Z | Msg 229, UPDATE permission denied | See BT verification below |

T4 client completion UTC was converted from SSMS local display `2026-12-27T12:19:47.1317325+07:00`. The client-side `StartedAtUtc` for T4 was not included in the supplied output. It remains blank in `run_log.csv`; do not substitute the Audit event timestamp for the missing client start marker.

Historical analysis may use the T3 post-query marker `2026-12-27T05:19:37.3771662Z` as the lower bound because T3 and T4 were submitted in order on the same NhanVien session (SPID 88). The upper bound is the recorded T4 client completion. This interval does not establish when T4 started. The wrapped tags in the CSV identify each step. The original historical audit statements below contain no tags.

The NhanVien SSMS session for T3/T4 was SPID 88. The SPID used in pilot A was also 88, but it is a separate run; do not merge runs by SPID alone.

## Audit records supplied from the closed pilot B file

| Audit event UTC | action_id | succeeded | Principal | SPID | Statement | File offset |
|---|---|---:|---|---:|---|---:|
| 2026-12-27T05:16:48.1273669Z | SL | 1 | QuanLy | 86 | `SELECT Gia FROM dbo.SanPham WHERE MaSP = 1` | 8192 |
| 2026-12-27T05:18:18.3634050Z | SL | 1 | QuanLy | 86 | `UPDATE dbo.SanPham SET Gia = 120000 WHERE MaSP = 1` | 9216 |
| 2026-12-27T05:18:18.3634050Z | UP | 1 | QuanLy | 86 | `UPDATE dbo.SanPham SET Gia = 120000 WHERE MaSP = 1` | 9216 |
| 2026-12-27T05:18:54.7001885Z | SL | 1 | NhanVien | 88 | `SELECT Gia FROM dbo.SanPham WHERE MaSP = 1` | 11264 |
| 2026-12-27T05:19:47.1277321Z | SL | 1 | NhanVien | 88 | `UPDATE dbo.SanPham SET Gia = 130000 WHERE MaSP = 1` | 12288 |
| 2026-12-27T05:19:47.1277321Z | UP | 0 | NhanVien | 88 | `UPDATE dbo.SanPham SET Gia = 130000 WHERE MaSP = 1` | 12288 |

The `SL` and `UP` records for T2/T4 have the same event time and file offset in the supplied output, but distinct sequence-group identifiers. Keep both rows. Do not reinterpret the `SL` row as a separate standalone client SELECT: its `statement` field contains the UPDATE statement. The corresponding `UP` row is the UPDATE action record.

## T4 cross-check

- Client error: Msg 229, `The UPDATE permission was denied on the object 'SanPham', database 'SupermarketAuditDB', schema 'dbo'.`
- Client completion: `2026-12-27T05:19:47.1317325Z`.
- Audit UP failure record: `2026-12-27T05:19:47.1277321Z`, SPID 88, principal NhanVien, offset 12288, `succeeded = 0`.
- Difference between the UP audit event and client completion: approximately 4.0 ms.
- The preceding `SL` record at the same time/offset has `succeeded = 1`; preserve it as a separate audit action.
- BT after T4: `2026-12-27T05:20:32.6349641Z`, login `ASUS-4\\ASUS`, SPID 51, MaSP 1, Gia 120000.00, TonKho 100.

## Audit stop confirmation

The supplied status output after closing B showed:
- `Audit_SelectUpdate = 0` (OFF), status fields NULL after stop.
- `Audit_Update = 0` (OFF).
- `Spec_SelectUpdate_SanPham = 0` (OFF).
- `Spec_Update_SanPham = 0` (OFF).

The audit file also contained AUSC records at startup and stop. The file was readable using `sys.fn_get_audit_file`.

## Interpretation of `succeeded`

For events other than login events, Microsoft documents `succeeded` as the result of the permission check, not the result of the complete operation. Therefore, use the client Msg 229 and the BT post-T4 product read as complementary evidence. Do not claim `succeeded = 0` alone proves rollback or final data state.

## Known limitations / deviations

1. T4 client-side StartedAtUtc was not retained in the supplied output. It is intentionally left blank in the CSV.
2. The T3 end timestamp is a separate marker obtained after the SELECT, not a precise client completion timestamp for the SELECT statement.
3. The Audit result contains both SL and UP rows for each UPDATE statement (T2 and T4) in the supplied output. Preserve all rows and their sequence metadata; do not deduplicate based on timestamp or offset.
4. No pilot operation was repeated to fill missing fields.
