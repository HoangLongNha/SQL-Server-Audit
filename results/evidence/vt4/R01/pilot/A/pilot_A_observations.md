# VT4 — Pilot A evidence notes

- Run ID: `R01`
- Phase/configuration: `pilot / A`
- Iteration: `001`
- SQL Server: `ASUS-4\\SQLEXPRESS`, SQL Server 2025 Express `17.0.1000.7`
- Audit: `Audit_Update`; specification: `Spec_Update_SanPham`
- Audit file: `Audit_Update_45C55842-81FF-4A54-BDD2-E4F2DB88DFC8_0_134428177974160000.sqlaudit`
- Audit directory: `C:\\SQLAudit\\R01\\pilot\\A\\`
- Audit was stopped after the pilot. SQL output showed `Audit_Update = 0` and `Spec_Update_SanPham = 0`.
- The wrapped tags in `run_log.csv` identify each step. The original historical audit statements contain no tags.

## Client-side run observations

### T1 — QuanLy SELECT

- SPID: `86`
- Started marker: `2026-12-27T04:10:49.3924707Z`
- End marker: `2026-12-27T04:11:21.2724824Z`
- Observed price: `100000.00`
- Result: one row readable; no error.
- SELECT is outside the configured UPDATE action scope of Audit A.

### T2 — QuanLy UPDATE

- SPID: `86`
- Started marker: `2026-12-27T04:12:42.1714771Z`
- SSMS completion message: `2026-12-27T11:12:42.2225552+07:00`, equivalent to `2026-12-27T04:12:42.2225552Z`.
- Client result: `(1 row affected)` for the UPDATE; observed affected rows: `1`.
- Expected transition: `Gia` from `100000.00` to `120000.00`.
- Audit file contains two matching successful UPDATE rows for `QuanLy` / SPID `86`:
  - offset `8192`, event time `04:12:42.1714771Z`, transaction ID `206486`, database transaction ID `1149`;
  - offset `9216`, event time `04:13:56.4914005Z`, transaction ID `206977`, database transaction ID `1150`.
- The submitted-command count corresponding to these two Audit records is not established by the available client transcript. Preserve both records; do not label either as duplicate or discard one without further evidence.

### T3 — NhanVien SELECT

- The NhanVien SSMS connection was reopened during the pilot. The new SPID was `88`; the prior session had SPID `92`.
- SPID used for the T3 SELECT: `88`.
- Started marker: `2026-12-27T04:17:47.0296428Z`.
- A follow-up timestamp was obtained after the SELECT because the exact `EndedAtUtc` result was not captured: `2026-12-27T04:19:55.7328144Z`. Treat this as a post-query marker, not a precise statement end time.
- Observed price: `120000.00`; no error.

### T4 — NhanVien denied UPDATE

- SPID: `88`.
- Started marker: `2026-12-27T04:23:28.4021967Z`.
- Statement: `UPDATE dbo.SanPham SET Gia = 130000 WHERE MaSP = 1`.
- SSMS returned error `Msg 229`:
  `The UPDATE permission was denied on the object 'SanPham', database 'SupermarketAuditDB', schema 'dbo'.`
- SSMS completion time: `2026-12-27T11:23:45.5031715+07:00`, equivalent to `2026-12-27T04:23:45.5031715Z`.
- A follow-up marker after the error was `2026-12-27T04:24:01.5662627Z`; this is not the precise statement completion time.
- The number of times the user submitted T4 could not be recalled. The Audit file contains two matching denied UPDATE records; both are retained:
  - offset `11776`, event time `04:23:40.3133768Z`, transaction ID `269927`, database transaction ID `1151`;
  - offset `12800`, event time `04:23:45.4905916Z`, transaction ID `269988`, database transaction ID `1159`.
- Offset `12800` is the closest in time to the SSMS Msg 229 completion: approximately `12.58 ms` before it. It is the strongest candidate for the client error, but the available evidence does not prove a one-to-one mapping. Offset `11776` must also be retained and disclosed.

### Post-T4 maintenance verification

- Maintenance login: `ASUS-4\\ASUS`; SPID: `51`.
- Verification time: `2026-12-27T04:29:07.8429185Z`.
- `MaSP = 1`, `Gia = 120000.00`, `TonKho = 100`, `@@TRANCOUNT = 0`.
- This supports that the denied T4 did not change the product price.

## Additional Audit rows and exclusions

- An `UP`, `succeeded = 0` row at offset `10240` (time `04:17:35.5375408Z`, SPID `88`) contains a `SELECT` statement that calls `HAS_PERMS_BY_NAME(..., 'UPDATE')`. It is a permission-check query, not the T4 UPDATE statement. Do not cite it as T4.
- `AUSC` rows at offsets `6656`, `13824`, and `14848` are Audit configuration events by the maintenance Windows login, not product UPDATE operations.
- The Audit specification records UPDATE for both database principals. A SELECT-only statement without a permission check for UPDATE is outside Audit A's configured action scope.

## Interpretation of `succeeded`

For these non-login Audit records, `succeeded` indicates whether the permission check succeeded. It is not by itself proof that a statement completed or committed. Interpret the T2 success rows together with the client-side `(1 row affected)` result; interpret T4 denied rows together with the SSMS Msg 229 and the maintenance verification showing `Gia = 120000.00`.

## Handover cautions

- Keep the original `.sqlaudit` file unchanged. The SQL-side file and the SQL query output are the primary evidence.
- Preserve both matching T2 records and both matching T4 records because the client-side submission count is not conclusively known from the supplied evidence.
- The T3 end marker and T4 post-error marker are follow-up timestamps, not exact command end timestamps.
- The Audit file contains machine, login, database, statement, and local path metadata. Do not push the raw `.sqlaudit` to the public GitHub repository. Share the original file with VT1 through a restricted course/Notion location approved for the group.
