"""Kiểm sổ VT3 ngoại tuyến. Python 3.10+, chỉ cần thư viện chuẩn."""
import argparse
import csv
import re
from datetime import datetime
from pathlib import Path

HEADER = ("run_id,phase,config,iteration,step,command_tag,started_at_utc,ended_at_utc,"
          "session_id,login_name,expected_client_result,actual_client_result,error_number,"
          "error_message,observed_price,affected_rows,evidence_path").split(",")
WHO = ["QuanLy", "QuanLy", "NhanVien", "NhanVien"]
EXPECTED = ["read_100000", "updated_1", "read_120000", "denied_229"]

def require(condition, message):
    if not condition:
        raise ValueError(message)

def tag(phase, rid, cfg, i, step):
    return f"/* SEM11|{phase}|{rid}|{cfg}|{i:03}|{step} */"

def utc_key(value):
    m = re.fullmatch(r"(\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d)(?:\.(\d{1,7}))?Z", value)
    require(m, "Mốc UTC cần có Z.")
    datetime.strptime(m[1], "%Y-%m-%dT%H:%M:%S")
    return m[1] + "." + (m[2] or "").ljust(7, "0")

def read_book(file):
    with Path(file).open(encoding="utf-8-sig", newline="") as f:
        reader = csv.reader(f, strict=True)
        require(next(reader,None)==HEADER, f"{file} cần 17 cột theo VT1.")
        result=[]
        for i,row in enumerate(reader,2):
            require(len(row)==17, f"{file} dòng {i} sai số cột.")
            result.append(dict(zip(HEADER,row)))
        return result

def check(rows, rid, phase, cfg, n, mode="live", root=None, *, allow_pilot_bounded_start=False):
    require(1 <= n <= 999 and (phase=="formal" or n==1), "Số vòng không hợp lệ.")
    require(cfg in ("A","B") and phase in ("pilot","formal"), "Sai cấu hình hoặc đợt.")
    require(re.fullmatch("[A-Za-z0-9_-]{1,40}",rid),"run_id không hợp lệ.")
    require(not allow_pilot_bounded_start or (phase == "pilot" and mode == "live"),
            "Chỉ dùng cận dưới cho sổ pilot thực tế đã lưu.")
    if mode=="sample":
        require((rid,phase,cfg,n)==("SAMPLE","pilot","A",1),"Sai mẫu minh họa.")
    elif mode=="check":
        require(rid.upper().startswith("TEST") and phase=="pilot" and cfg=="A","Thử quyền riêng.")
    else:
        require(not rid.upper().startswith(("TEST","SAMPLE","MOCK")), "Mã dành cho dữ liệu ngoài tập đo.")
    require(len(rows)==4*n, f"{cfg} cần {4*n} dòng, có {len(rows)}.")
    last=""
    for k,r in enumerate(rows):
        i,j=k//4+1,k%4
        st=f"T{j+1}"
        key=f"{cfg}/{i:03}/{st}"
        if j==0:
            ids={}
        require([r[a] for a in HEADER[:6]]==[rid,phase,cfg,f"{i:03}",st,tag(phase,rid,cfg,i,st)],
                key+" sai thứ tự, khóa hoặc mã thao tác.")
        user=WHO[j]
        spid=r["session_id"]
        require(r["login_name"]==user and re.fullmatch(r"[1-9]\d{0,4}",spid)
                and int(spid)<=32767 and ids.setdefault(user,spid)==spid
                and len(set(ids.values()))==len(ids),key+" sai login/SPID.")
        # T3 and T4 have already been required to share the same login and SPID.
        bounded = allow_pilot_bounded_start and cfg == "B" and j == 3 and not r["started_at_utc"]
        if bounded:
            start=last
        else:
            start=utc_key(r["started_at_utc"])
        end=utc_key(r["ended_at_utc"])
        require(last<=start<=end and (not bounded or start<end),key+" sai thứ tự UTC.")
        last=end
        require(r["expected_client_result"] == EXPECTED[j], key+" sai nhãn kết quả kỳ vọng.")
        require(r["actual_client_result"] == EXPECTED[j], key+" kết quả phía máy khách sai kỳ vọng.")
        if j==1:
            require(r["affected_rows"]=="1",key+" T2 không sửa đúng một dòng.")
        else:
            price="100000" if j==0 else "120000"
            require(re.fullmatch(price+r"(?:\.0{1,2})?",r["observed_price"]),key+" sai giá.")
        if j==3:
            path=r["evidence_path"].strip()
            require(r["error_number"]=="229" and r["error_message"].strip() and path,
                    key+" T4 thiếu lỗi 229 hoặc bằng chứng.")
            require(mode=="sample" or "SAMPLE" not in path.upper(),key+" bằng chứng minh họa.")
            if root:
                p=(root/path).resolve()
                require(p.is_relative_to(root.resolve()) and p.is_file() and p.stat().st_size,
                        key+" thiếu tệp bằng chứng cục bộ.")
        else:
            require(not r["error_number"] and not r["error_message"],key+" lỗi ngoài T4.")
    return rows

def pair(a,b):
    require(len(a)==len(b)>0,"Sổ không cùng số dòng.")
    for x,y in zip(a,b):
        require(x["config"]=="A" and y["config"]=="B" and all(
            x[k]==y[k] for k in ("run_id","phase","iteration","step","login_name","expected_client_result")),
            "Không ghép được cặp cùng điều kiện.")
    require(utc_key(a[-1]["ended_at_utc"])<=utc_key(b[0]["started_at_utc"]),"B bắt đầu trước khi A chạy hết.")
    return a+b

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--a",type=Path)
    p.add_argument("--b",type=Path)
    p.add_argument("--run-id",required=True)
    p.add_argument("--phase",choices=["pilot","formal"],required=True)
    p.add_argument("--rounds",type=int,required=True)
    p.add_argument("--mode",choices=["live","check","sample"],default="live")
    p.add_argument("--allow-pilot-bounded-start",action="store_true",
                   help="Chấp nhận thiếu UTC bắt đầu T4 pilot B đã lưu nếu có mốc kết thúc T3 cùng phiên.")
    p.add_argument("--evidence-root",type=Path,help="Kiểm tệp T4 trong thư mục này.")
    p.add_argument("--out",type=Path,help="Sổ chung mới cho VT1. Không ghi đè.")
    a=p.parse_args()
    books=[check(read_book(f),a.run_id,a.phase,c,a.rounds,a.mode,a.evidence_root,
                 allow_pilot_bounded_start=a.allow_pilot_bounded_start)
           for f,c in [(a.a,"A"),(a.b,"B")] if f]
    require(books,"Cần --a hoặc --b.")
    rows=pair(*books) if len(books)==2 else books[0]
    if a.out:
        require(len(books)==2 and a.mode=="live","Chỉ ghép sổ thật có cả A/B.")
        with a.out.open("x",encoding="utf-8",newline="") as f:
            w=csv.DictWriter(f,fieldnames=HEADER,lineterminator="\n")
            w.writeheader()
            w.writerows(rows)
    print("Đạt kiểm tra sổ",a.mode,len(rows),"dòng. Xác minh riêng nội dung lỗi, Audit, manifest và xác nhận VT4.")
    if any(not r["started_at_utc"] for r in rows):
        print("T4 pilot B thiếu mốc bắt đầu. Phân tích chỉ dùng mốc kết thúc T3 cùng phiên làm cận dưới.")

if __name__=="__main__":
    try:
        main()
    except (OSError, ValueError, csv.Error) as exc:
        raise SystemExit(f"DỪNG: {exc}")
