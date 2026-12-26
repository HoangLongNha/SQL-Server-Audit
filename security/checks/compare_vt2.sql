-- BT, sau reset và trước thu. Chỉ đọc. Mốc so sánh từ PR #2 f2d2b95.
USE [SupermarketAuditDB];
SELECT SERVERPROPERTY('Edition') AS edition, SERVERPROPERTY('ProductVersion') AS build,
       SERVERPROPERTY('IsIntegratedSecurityOnly') AS windows_only, DB_NAME() AS db_name,
       ORIGINAL_LOGIN() AS maintenance_login, @@SPID AS maintenance_spid, SYSUTCDATETIME() AS utc_now;
SELECT MaSP,TenSP,Gia,TonKho FROM dbo.SanPham WHERE MaSP=1;
WITH sizes AS (
    SELECT N'SanPham' AS ten,COUNT_BIG(*) AS rows_found,
      CHECKSUM_AGG(BINARY_CHECKSUM(MaSP, TenSP, Gia, TonKho)) AS checksum_found
    FROM dbo.SanPham
    UNION ALL SELECT N'KhachHang',COUNT_BIG(*),CHECKSUM_AGG(BINARY_CHECKSUM(MaKH, TenKH))
    FROM dbo.KhachHang
    UNION ALL SELECT N'HoaDon',COUNT_BIG(*),
      CHECKSUM_AGG(BINARY_CHECKSUM(MaHD, MaKH, MaSP, ThoiDiemUtc, SoLuong, DonGia))
    FROM dbo.HoaDon
)
SELECT s.*,v.rows_vt2,v.checksum_vt2,
    CASE WHEN rows_found=rows_vt2 AND checksum_found=checksum_vt2 THEN N'Khớp' ELSE N'Cần đối chiếu' END AS result
FROM sizes AS s JOIN (VALUES (N'SanPham',5000,-1021493169),
   (N'KhachHang',20000,451072),(N'HoaDon',100000,-776968279)) AS v(ten,rows_vt2,checksum_vt2)
   ON v.ten=s.ten;
-- CHECKSUM_AGG chỉ là chỉ báo. Kiểm tra khóa và ràng buộc riêng với VT2.
