"""Ghép số liệu thật từ sổ VT3, kết quả chi tiết số 3 của VT1 và manifest VT4."""
import argparse
import csv
from pathlib import Path, PureWindowsPath
from check_log import check, pair, read_book, require, utc_key

def table(path):
    with path.open(encoding="utf-8-sig",newline="") as f:
        reader=csv.DictReader(f,strict=True)
        for row in reader:
            require(None not in row and None not in row.values(), "Sai cấu trúc CSV tại "+path.name)
            yield row

def trace(row, line, names):
    require(row["audit_status"]=="matched" and row["match_method"] in ("tag","session_utc"),
            "Chưa ghép chắc chắn T4.")
    for name in ("run_id","phase","config","step","login_name","command_tag","error_number"):
        require(line[name]==row[name],"Sai khóa hoặc lỗi T4 ở "+name)
    require(row["session_id"]==row["logged_session_id"]==line["session_id"],"SPID khác sổ.")
    require(all(row[k]=="NhanVien" for k in ("session_server_principal_name","server_principal_name",
                "database_principal_name")),"Principal khác NhanVien.")
    require((row["database_name"],row["schema_name"],row["object_name"],row["action_name"])==
            ("SupermarketAuditDB","dbo","SanPham","UPDATE") and row["succeeded"].strip()=="0",
            "Sai bảng, hành động hoặc kết quả quyền T4.")
    if row["match_method"]=="tag":
        require(line["command_tag"] in row["statement"],"Không có tag trong statement.")
    # event_time là UTC trên SQL Server, SSMS thường xuất dấu cách và không có Z.
    stamp=row["event_time"].strip().replace(" ","T").removesuffix("Z")+"Z"
    require(utc_key(line["started_at_utc"])<=utc_key(stamp)<=utc_key(line["ended_at_utc"]),
            "T4 ngoài khoảng thời gian của sổ.")
    require(PureWindowsPath(row["file_name"]) in names and row["audit_file_offset"].isdigit()
            and row["sequence_number"].isdigit(),"Thiếu tọa độ tệp T4 hoặc tệp không thuộc manifest.")
    return stamp

def build(a):
    require(1<=a.iteration<=a.rounds,"Sai vòng T4.")
    logs={c:check(read_book(a.folder/c/"run_log.csv"),a.run_id,"formal",c,a.rounds,
                  root=a.evidence_root) for c in "AB"}
    pair(logs["A"],logs["B"])
    totals={"A":0,"B":0}
    files={"A":set(),"B":set()}
    finalized={"A":[],"B":[]}
    for r in table(a.manifest):
        if r["run_id"]!=a.run_id:
            continue
        cfg=r["config"]
        name=PureWindowsPath(r["file_name"])
        require(cfg in files and name.suffix.lower()==".sqlaudit" and name.is_absolute()
                and name not in files["A"]|files["B"],"Tên tệp sai hoặc trùng manifest.")
        require(r["bytes"].isdigit() and int(r["bytes"])>0,"Kiểm tra số byte.")
        finish=utc_key(r["finalized_at_utc"])
        require(finish>=utc_key(logs[cfg][-1]["ended_at_utc"]),"Manifest chốt trước khi VT3 chạy xong.")
        finalized[cfg].append(finish)
        totals[cfg]+=int(r["bytes"])
        files[cfg].add(name)
    require(all(files.values()),"Thiếu manifest A hoặc B.")
    require(max(finalized["A"])<=utc_key(logs["B"][0]["started_at_utc"]),
            "Chưa có trình tự chốt tệp A trước thao tác đầu B.")
    require(not ({p.parent for p in files["A"]}&{p.parent for p in files["B"]}),
            "A và B phải có thư mục riêng.")
    lines=[f"# VT3 · Cặp formal {a.run_id}","",
           f"Mỗi cấu hình có {a.rounds} vòng, {a.rounds*4} hàng sổ và {a.rounds} lỗi T4 mã 229.",
           "","| Cấu hình | Tệp đóng | Byte | UTC bắt đầu T1 | UTC kết thúc T4 | UTC chốt tệp cuối |",
           "| --- | ---: | ---: | --- | --- | --- |"]
    for c in "AB":
        log=logs[c]
        lines.append(f"| {c} | {len(files[c])} | {totals[c]} | {log[0]['started_at_utc']} | "
                     f"{log[-1]['ended_at_utc']} | {max(finalized[c])}Z |")
    diff=totals["B"]-totals["A"]
    lines+=["",f"Chênh lệch B − A bằng {diff} byte ({diff*100/totals['A']:.2f}% so với A).",
            "","Nguồn dung lượng là manifest VT4. Thời gian chốt tệp và xác nhận dừng Audit cần đối chiếu riêng."]
    for c in "AB":
        line=logs[c][a.iteration*4-1]
        matches=[row for row in table(a.folder/c/"audit_detail.csv")
                 if row["run_id"]==a.run_id and row["phase"]=="formal" and row["config"]==c
                 and row["step"]=="T4" and row["iteration"].isdigit() and int(row["iteration"])==a.iteration
                 and row["audit_status"]=="matched"]
        require(len(matches)==1,"Cần đúng một dòng T4 matched trong kết quả VT1 của "+c)
        r=matches[0]
        stamp=trace(r,line,files[c])
        lines+=["",f"## {c} · {line['command_tag']}","",
                f"NhanVien, SPID {line['session_id']}, từ {line['started_at_utc']} đến {line['ended_at_utc']}.",
                f"Giá bảo trì đọc lại là {line['observed_price']}. Chứng cứ phía máy khách và tọa độ Audit được ghi dưới đây.",
                "", "    "+line["evidence_path"].replace("\n"," "),
                "    "+" ".join(line["error_message"].splitlines()),
                f"    {stamp} • dbo.SanPham • UPDATE • succeeded=0 • {r['match_method']}",
                "    "+r["file_name"],f"    offset={r['audit_file_offset']} | group={r['sequence_group_id']} | sequence={r['sequence_number']}"]
    lines+=["","Đối chiếu tệp gốc, ảnh lỗi, xác nhận đóng A/B của VT4 và các sự kiện chưa ghép trước khi công bố. Rà lại thông tin riêng trong bản chia sẻ."]
    return "\n".join(lines)+"\n"

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--folder",type=Path,required=True)
    p.add_argument("--manifest",type=Path,required=True)
    p.add_argument("--run-id",required=True)
    p.add_argument("--rounds",type=int,required=True)
    p.add_argument("--iteration",type=int,default=1)
    p.add_argument("--evidence-root",type=Path,default=Path("."))
    p.add_argument("--out",type=Path,required=True)
    a=p.parse_args()
    text=build(a)
    with a.out.open("x",encoding="utf-8") as f:
        f.write(text)
    print("Đã ghép sổ, manifest và tọa độ T4 tại",a.out)

if __name__=="__main__":
    try:
        main()
    except (OSError,ValueError,KeyError,csv.Error) as exc:
        raise SystemExit(f"DỪNG: {exc}")
