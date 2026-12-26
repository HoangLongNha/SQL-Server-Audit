"""VT3 | SQL Server Audit • Chỉ dùng trên lab, sau khi công cụ được duyệt."""
import argparse
import csv
import getpass
import re
import sys
import warnings
from pathlib import PureWindowsPath
from check_log import HEADER, WHO, EXPECTED, check, read_book, pair, require, tag
from contextlib import ExitStack, closing
from decimal import Decimal
from pathlib import Path

ROOT = Path(__file__).resolve().parent
DB = "SupermarketAuditDB"
BASE = ["SELECT Gia FROM dbo.SanPham WHERE MaSP = 1;",
        "UPDATE dbo.SanPham SET Gia = 120000 WHERE MaSP = 1;",
        "SELECT Gia FROM dbo.SanPham WHERE MaSP = 1;",
        "UPDATE dbo.SanPham SET Gia = 130000 WHERE MaSP = 1;"]

def templates():
    # Không thực thi văn bản tùy ý lấy từ file. So từng câu với bộ đã rà.
    for cfg in "AB":
        body = (ROOT / f"run_{cfg}.sql").read_text(encoding="utf-8-sig")
        sql = re.findall(r"/\* SEM11\|pilot\|R01\|"+cfg+r"\|001\|T([1-4]) \*/\n([^\n]+)",body)
        require(sql == [(str(n),q) for n,q in enumerate(BASE,1)],
                f"run_{cfg}.sql khác mẫu đã duyệt. Kiểm tra lại.")
    return BASE

def quoted(value):
    return "{"+value.replace("}","}}")+"}"

def connect_all(args, stack, db):
    warnings.simplefilter("error",getpass.GetPassWarning)
    db.pooling = False
    require("ODBC Driver 18 for SQL Server" in db.drivers(), "Thiếu ODBC Driver 18.")
    dsn = "DRIVER={ODBC Driver 18 for SQL Server};SERVER="+quoted(args.server)
    dsn += ";DATABASE="+DB+";Encrypt=yes;TrustServerCertificate=no;"
    def open_one(extra):
        con = stack.enter_context(closing(db.connect(dsn+extra, autocommit=True, timeout=12)))
        con.timeout = 30
        return stack.enter_context(closing(con.cursor()))
    admin = open_one("Trusted_Connection=yes;")
    curs = {}
    for name in ("QuanLy","NhanVien"):
        pwd = getpass.getpass(f"Mật khẩu {name} (không lưu): ")
        curs[name] = open_one("UID="+name+";PWD="+quoted(pwd)+";")
        del pwd
    ids = {}
    server = None
    identities=[]
    for key,cur in [("BT",admin),*curs.items()]:
        cur.execute("SET IMPLICIT_TRANSACTIONS OFF; SET NOCOUNT OFF;")
        row = cur.execute("""SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')),
            DB_NAME(), ORIGINAL_LOGIN(), SUSER_SNAME(), USER_NAME(), @@SPID,
            @@TRANCOUNT, IS_SRVROLEMEMBER('sysadmin'), IS_MEMBER('db_owner'),
            IS_MEMBER('rl_QuanLy'), IS_MEMBER('rl_NhanVien'),
            HAS_PERMS_BY_NAME('dbo.SanPham','OBJECT','SELECT'),
            HAS_PERMS_BY_NAME('dbo.SanPham','OBJECT','UPDATE'),
            HAS_PERMS_BY_NAME('dbo.SanPham','OBJECT','UPDATE','Gia','COLUMN')""").fetchone()
        if server is None:
            server = row[0]
        require(server and row[0]==server and row[1]==DB and row[6]==0, "Sai instance/CSDL/giao dịch.")
        require(row[5] not in ids.values(), "Trùng phiên.")
        ids[key] = row[5]
        print(key,server,row[2],"SPID",row[5])
        identities.append(tuple(row))
        if key=="BT":
            require(row[2] not in WHO and row[4] not in WHO and tuple(row[11:14])==(1,1,1),
                    "Cần tài khoản bảo trì riêng đủ quyền.")
        else:
            extra=cur.execute("""SELECT name FROM sys.user_token WHERE type='ROLE'
                AND name NOT IN ('public',CONCAT(N'rl_',USER_NAME()))""").fetchall()
            require(not extra,"Tài khoản có thêm role. Kiểm tra security/03_test_permissions.sql.")
            if key=="NhanVien":
                cols=cur.execute("""SELECT name, HAS_PERMS_BY_NAME('dbo.SanPham','OBJECT','UPDATE',name,'COLUMN')
                     FROM sys.columns WHERE object_id=OBJECT_ID('dbo.SanPham')""").fetchall()
                require(any(x[0]=="Gia" for x in cols) and all(x[1]==0 for x in cols),
                        "Nhân viên có quyền sửa cột hoặc thiếu metadata.")
            required = (0,0,1,0,1,1,1) if key=="QuanLy" else (0,0,0,1,1,0,0)
            require(tuple(row[2:5])==(key,key,key) and tuple(row[7:14])==required,
                    "Sai danh tính/quyền "+key)
    return admin,curs,ids,identities

def server_time(bt):
    return bt.execute("SELECT CONVERT(varchar(27),SYSUTCDATETIME(),126)+'Z'").fetchone()[0]

def check_state(admin,args):
    # Chỉ đọc metadata. VT4 điều khiển Audit ở ngoài script.
    cfg=args.config
    target,spec=(("Audit_Update","Spec_Update_SanPham") if cfg=="A"
                 else ("Audit_SelectUpdate","Spec_SelectUpdate_SanPham"))
    rows=admin.execute("""SELECT a.name,s.status_desc,s.audit_file_path,a.is_state_enabled,
           a.queue_delay,a.max_file_size,a.reserve_disk_space,a.on_failure,a.max_rollover_files,a.predicate
        FROM sys.server_file_audits a
        LEFT JOIN sys.dm_server_audit_status s ON a.audit_id=s.audit_id
        WHERE a.name IN ('Audit_Update','Audit_SelectUpdate')""").fetchall()
    active=[r for r in rows if r[1]=="STARTED" or r[3]]
    if args.permission_test:
        require(not active, "Lượt thử quyền 3.2 cần cả hai Audit tắt.")
        return "CHECK_ONLY"
    require(len(active)==1 and active[0][0]==target and active[0][1]=="STARTED"
            and active[0][2] and active[0][3],"Chưa có duy nhất Audit được yêu cầu.")
    a=active[0]
    require(tuple(a[4:8])==(1000,64,0,2) and not a[9], "Sai tham số FILE hoặc có bộ lọc.")
    folder=PureWindowsPath(a[2]).parent
    require(folder==PureWindowsPath(args.audit_dir),"Đường dẫn khác thư mục VT4 bàn giao.")
    rules=admin.execute("""SELECT x.audit_action_name,USER_NAME(x.audited_principal_id),
            CASE WHEN x.major_id=OBJECT_ID(N'dbo.SanPham') AND x.class=1 AND x.minor_id=0
                 THEN 1 ELSE 0 END
        FROM sys.database_audit_specifications d
        JOIN sys.server_audits a ON a.audit_guid=d.audit_guid
        JOIN sys.database_audit_specification_details x
          ON d.database_specification_id=x.database_specification_id
        WHERE a.name=? AND d.name=? AND d.is_state_enabled=1""",target,spec).fetchall()
    want={(act,name,1) for name in set(WHO)
          for act in (["UPDATE"] if cfg=="A" else ["SELECT","UPDATE"])}
    require(len(rules)==len(want) and {tuple(r) for r in rules}==want,
            "Sai specification, phạm vi bảng, user hoặc thiếu quyền đọc.")
    return str(folder)+" | max_rollover_files="+str(a[8])

def product(cur):
    rows=cur.execute("SELECT Gia,TonKho FROM dbo.SanPham WHERE MaSP=1 AND TenSP=N'Sản phẩm thử nghiệm';").fetchall()
    require(len(rows)==1 and rows[0][1]==100,"Sai dòng mẫu hoặc tồn kho.")
    return rows[0][0]

def reset(bt):
    # Cùng giá trị, điều kiện và kiểm số dòng với VT2 PR #2, database/03_reset_data.sql.
    bt.execute("""SET XACT_ABORT ON;
    BEGIN TRANSACTION;
    UPDATE dbo.SanPham SET Gia=100000.00,TonKho=100 WHERE MaSP=1;
    IF @@ROWCOUNT<>1
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 51021, N'Reset không đúng một sản phẩm.',1;
    END;
    COMMIT TRANSACTION;""")
    require(product(bt)==Decimal(100000),"Reset sai.")

def destination(args):
    part="thu_quyen" if args.permission_test else args.phase
    return ROOT.parent/"results"/"evidence"/"vt3"/args.run_id/part/args.config

def validate_args(args):
    require(re.fullmatch(r"[A-Za-z0-9_-]{1,40}",args.run_id)
            and not re.fullmatch(r"(?:AUX|CON|NUL|PRN|COM[0-9]|LPT[0-9])",args.run_id,re.I),
            "run_id cần 1–40 ký tự an toàn cho đường dẫn.")
    if args.permission_test:
        require(args.run_id.upper().startswith("TEST") and not any([args.config,args.phase,args.rounds is not None,args.audit_dir]),
                "Thử quyền dùng mã TEST riêng và không truyền phase/config/rounds/audit-dir.")
        args.phase,args.config,args.rounds="pilot","A",1
    else:
        require(not args.run_id.upper().startswith(("SAMPLE","MOCK","TEST")),"Mã chỉ dùng minh họa hoặc thử quyền.")
        require(args.config and args.phase and args.rounds and args.audit_dir and
                PureWindowsPath(args.audit_dir).is_absolute(),"Thiếu phase/config/rounds/audit-dir tuyệt đối.")
        require(1<=args.rounds<=999 and (args.phase!="pilot" or args.rounds==1),
                "Pilot đúng 1 vòng. Formal từ 1 đến 999 theo analyze_audit.sql.")

def run(args, db):
    sql=templates()
    out=destination(args)
    require(not out.exists(),"Đã có sổ. Dùng mã lượt mới và báo VT4.")
    prior=None
    if args.config=="B":
        prior=check(read_book(out.parent/"A"/"run_log.csv"),args.run_id,args.phase,"A",args.rounds,root=ROOT.parent)
        require(input("Đã nhận xác nhận đóng A và tệp đọc được? Gõ DA-DONG-A: ")=="DA-DONG-A",
                "Chưa xác nhận A đã đóng.")
    if args.phase=="formal":
        require(input("Đã đối chiếu pilot A/B và chốt N? Gõ M1: ")=="M1","Chưa qua pilot.")
    with ExitStack() as stack:
        admin,curs,ids,identities=connect_all(args,stack,db)
        rights=admin.execute("""SELECT HAS_PERMS_BY_NAME(NULL,NULL,'VIEW SERVER SECURITY STATE'),
            CASE WHEN HAS_PERMS_BY_NAME(NULL,NULL,'ALTER ANY SERVER AUDIT')=1
            OR HAS_PERMS_BY_NAME(NULL,NULL,'VIEW ANY DEFINITION')=1 THEN 1 ELSE 0 END""").fetchone()
        require(tuple(rights)==(1,1),"BT thiếu quyền xem trạng thái/định nghĩa Audit. Dùng SSMS cùng VT4.")
        product(admin)
        folder=check_state(admin,args)
        print("Kiểm tra cùng VT4:",folder, args.run_id,args.phase,args.config,args.rounds)
        require(input("Đúng lab, đã duyệt, VT4 đã xác nhận? Gõ CHAY để bắt đầu: ")=="CHAY",
                "Hủy trước khi ghi dữ liệu.")
        if prior:
            from check_log import utc_key
            require(utc_key(prior[-1]["ended_at_utc"])<=utc_key(server_time(admin)),"Lệch UTC so với A.")
        out.mkdir(exist_ok=False,parents=True)
        log=stack.enter_context((out/"run_log.csv").open("x",encoding="utf-8",newline=""))
        events=stack.enter_context((out/"checks.txt").open("x",encoding="utf-8"))
        with (out/"sessions.csv").open("x",encoding="utf-8",newline="") as f:
            info=csv.writer(f)
            info.writerow("instance,database,original_login,current_login,db_user,spid,transactions,sysadmin,db_owner,rl_QuanLy,rl_NhanVien,select_obj,update_obj,update_gia".split(","))
            info.writerows(identities)
        writer=csv.writer(log,lineterminator="\n")
        writer.writerow(HEADER)
        log.flush()
        print(server_time(admin),args.run_id,args.phase,args.config,args.rounds,ids,folder,file=events,flush=True)
        for i in range(1,args.rounds+1):
            check_state(admin,args)
            reset(admin)
            print(server_time(admin),f"{i:03} reset 100000 stock 100",file=events,flush=True)
            for j,statement in enumerate(sql):
                step=f"T{j+1}"
                login=WHO[j]
                comment=tag(args.phase,args.run_id,args.config,i,step)
                cur=curs[login]
                actual,err,msg,price,count,proof="unexpected","","","","",""
                start=server_time(admin)
                try:
                    cur.execute(comment+"\n"+statement)
                    if j in (0,2):
                        rows=cur.fetchall()
                        price=str(rows[0][0]) if len(rows)==1 else ""
                        if len(rows)==1 and rows[0][0]==Decimal(100000 if j==0 else 120000):
                            actual=EXPECTED[j]
                    else:
                        count=cur.rowcount
                        if j==1 and count==1:
                            actual=EXPECTED[j]
                except db.Error as exc:
                    msg=" ".join(str(exc).splitlines())
                    codes=re.findall(r"\((-?\d+)\)",msg)
                    err=codes[0] if codes else ""
                    if j==3 and err=="229" and "SanPham" in msg and "UPDATE" in msg.upper():
                        actual=EXPECTED[j]
                end=server_time(admin)
                if j==3:
                    proof=(out/f"{args.run_id}_{args.phase}_{args.config}_{i:03}_T4_error.txt").relative_to(ROOT.parent).as_posix()
                    try:
                        price=str(product(admin))
                    except Exception:
                        actual="verify_failed"
                    if price=="" or Decimal(price)!=Decimal(120000):
                        actual="unexpected_final_price"
                row=[args.run_id,args.phase,args.config,f"{i:03}",step,comment,start,end,
                     ids[login],login,EXPECTED[j],actual,err,msg,price,count,proof]
                writer.writerow(row)
                log.flush()
                if j==3:
                    text="\n".join(k+" = "+str(v) for k,v in zip(HEADER,row))
                    text+="\nverified_at_utc = "+server_time(admin)+"\nmaintenance_spid = "+str(ids["BT"])+"\n"
                    (ROOT.parent/proof).write_text(text,encoding="utf-8")
                    print(server_time(admin),f"{i:03}",actual,"giá sau T4",price,"SPID BT",ids["BT"],file=events,flush=True)
                    print(comment,actual,err,"Giá kiểm tra",price)
                    if args.phase=="pilot":
                        print(msg)
                require(actual==EXPECTED[j],f"Dừng tại {comment}. Kiểm tra CSV và báo VT4.")
            check_state(admin,args)
        mode="check" if args.permission_test else "live"
        current=check(read_book(out/"run_log.csv"),args.run_id,args.phase,args.config,args.rounds,mode,ROOT.parent)
        if prior:
            pair(prior,current)
        print(server_time(admin),"Kết thúc bước cuối.",file=events,flush=True)
        print("Đã ghi",args.rounds*4,"dòng vào",log.name,". Giữ riêng bằng chứng thử quyền." if args.permission_test else ". Báo VT4 dừng Audit.")

def main():
    p=argparse.ArgumentParser(description="VT3 • chạy một cấu hình, không đổi trạng thái Audit.")
    p.add_argument("--server",required=True)
    p.add_argument("--run-id",required=True)
    p.add_argument("--permission-test",action="store_true",help="3.2, hai Audit đều tắt, mã TEST riêng.")
    p.add_argument("--phase",choices=["pilot","formal"])
    p.add_argument("--config",choices=["A","B"])
    p.add_argument("--rounds",type=int)
    p.add_argument("--audit-dir",help="Thư mục FILE trên máy SQL Server, không kèm tên tệp.")
    args=p.parse_args()
    validate_args(args)
    import pyodbc
    run(args,pyodbc)

if __name__=="__main__":
    try:
        main()
    except (Exception,KeyboardInterrupt) as exc:
        print("DỪNG.",str(exc) if isinstance(exc,(RuntimeError,ValueError)) else type(exc).__name__,
              "Giữ tệp đang có, kiểm tra kết nối, quyền và thư mục. Báo VT4.",file=sys.stderr)
        sys.exit(1)
