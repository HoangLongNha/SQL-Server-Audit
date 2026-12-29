"""Test ngoại tuyến, kết nối và sự kiện đều mô phỏng. Không sinh bằng chứng thực nghiệm."""
import io
import csv
import sys
import tempfile
import unittest
from contextlib import redirect_stdout
from datetime import datetime, timedelta
from decimal import Decimal
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch

HERE=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(HERE))
import run_experiment as runner
import assemble_evidence
from check_log import HEADER, check, pair, read_book, utc_key

class FakeDriver:
    class Error(Exception):
        pass
    def __init__(self):
        self.price=Decimal(100000)
        self.stock=100
        self.active=""
        self.clock=datetime(2026,1,1)
        self.allow_t4=False
        self.wrong_code=False
        self.column_grant=False
        self.multiple=False
        self.steps=[]
        self.reset_count=0
    def drivers(self):
        return ["ODBC Driver 18 for SQL Server"]
    def connect(self,dsn,autocommit,timeout):
        assert autocommit and 'TrustServerCertificate=no' in dsn
        key='QuanLy' if 'UID=QuanLy' in dsn else 'NhanVien' if 'UID=NhanVien' in dsn else 'BT'
        return Session(self,key)

class Session:
    def __init__(self,db,key):
        self.db,self.key=db,key
    def cursor(self):
        return self
    def close(self):
        pass
    def fetchone(self):
        return self.rows[0]
    def fetchall(self):
        return self.rows
    def execute(self,q,*params):
        d,u=self.db,self.key
        self.rows=[]
        self.rowcount=-1
        if 'SERVERPROPERTY' in q:
            self.rows=[('LAB',runner.DB,u,u,u,{'BT':52,'QuanLy':61,'NhanVien':67}[u],0,0,0,
                       int(u=='QuanLy'),int(u=='NhanVien'),1,int(u!='NhanVien'),int(u!='NhanVien'))]
        elif q.startswith('SET IMPLICIT') or 'sys.user_token' in q:
            pass
        elif 'sys.columns' in q:
            self.rows=[('Gia',0),('TonKho',int(d.column_grant))]
        elif 'VIEW SERVER SECURITY STATE' in q:
            self.rows=[(1,1)]
        elif 'sys.server_file_audits' in q:
            for c,name in [('A','Audit_Update'),('B','Audit_SelectUpdate')]:
                if c==d.active or d.multiple:
                    self.rows.append((name,'STARTED',d.folder+'\\unit.sqlaudit',1,1000,64,0,2,2147483647,None))
        elif 'sys.database_audit_specifications' in q:
            self.rows=[(act,who,1) for act in (['UPDATE'] if d.active=='A' else ['UPDATE','SELECT'])
                       for who in set(runner.WHO)]
        elif 'SYSUTCDATETIME' in q:
            d.clock+=timedelta(milliseconds=1)
            self.rows=[(d.clock.isoformat()+'Z',)]
        elif 'BEGIN TRANSACTION' in q:
            assert u=='BT' and 'TonKho=100' in q and 'MaSP=1' in q
            d.price,d.stock=Decimal(100000),100
            d.reset_count+=1
        elif 'SELECT Gia,TonKho' in q:
            assert u=='BT'
            self.rows=[(d.price,d.stock)]
        elif q.startswith('/* SEM11|'):
            comment,sql=q.split('\n')
            j=int(comment.split('|')[-1][1])-1
            assert sql==runner.BASE[j] and u==runner.WHO[j]
            d.steps.append(j)
            if j in (0,2):
                self.rows=[(d.price,)]
            elif j==1:
                self.rowcount=1
                d.price=Decimal(120000)
            elif d.allow_t4:
                self.rowcount=1
                d.price=Decimal(130000)
            else:
                raise FakeDriver.Error('42000','[test] UPDATE denied on SanPham, mock ('+('208' if d.wrong_code else '229')+')')
        else:
            raise AssertionError(q)
        return self

class Lab(unittest.TestCase):
    def setUp(self):
        tmp=tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root=Path(tmp.name)
        exp=self.root/'experiments'
        exp.mkdir()
        for c in 'AB':
            (exp/f'run_{c}.sql').write_bytes((HERE/f'run_{c}.sql').read_bytes())
        self.db=FakeDriver()
        self.old=runner.ROOT
        runner.ROOT=exp
        self.addCleanup(setattr,runner,'ROOT',self.old)

    def run_one(self,phase='pilot',cfg='A',n=1,permission=False,rid='UNIT01',confirm=True):
        self.db.folder=f'C:\\SQLAudit\\{rid}\\{phase}\\{cfg}'
        self.db.active='' if permission else cfg
        args=SimpleNamespace(run_id=rid,server="TEST",permission_test=permission,
            config=None if permission else cfg,phase=None if permission else phase,
            rounds=None if permission else n,audit_dir=None if permission else self.db.folder)
        runner.validate_args(args)
        answers=(['DA-DONG-A' if confirm else ''] if cfg=='B' else [])+(['M1'] if phase=='formal' else [])+['CHAY']
        with redirect_stdout(io.StringIO()),patch('builtins.input',side_effect=answers),patch('getpass.getpass',return_value='UNIT'):
            runner.run(args,self.db)
        return read_book(runner.destination(args)/'run_log.csv')

    def test_contract(self):
        header=(HERE/'run_log.csv').read_text(encoding='utf-8-sig').splitlines()[0]
        self.assertEqual(header.split(','),HEADER)
        self.assertEqual(len(HEADER),17)
        rows=read_book(HERE/'examples/run_log_SAMPLE.csv')
        check(rows,'SAMPLE','pilot','A',1,'sample')
        with self.assertRaises(ValueError):
            check(rows,'SAMPLE','pilot','A',1)
        self.assertLess(utc_key('2026-01-01T00:00:00.1234560Z'),utc_key('2026-01-01T00:00:00.1234567Z'))

    def test_permission_test(self):
        rows=self.run_one(permission=True,rid='TEST01')
        self.assertEqual(len(rows),4)
        self.assertIn('/thu_quyen/',rows[-1]['evidence_path'])
        with self.assertRaises(ValueError):
            check(rows,'TEST01','pilot','A',1)

    def test_pilot_and_formal(self):
        for phase,n in [('pilot',1),('formal',100)]:
            a=self.run_one(phase,'A',n)
            b=self.run_one(phase,'B',n)
            both=pair(a,b)
            self.assertEqual(len(both),8*n)
            self.assertEqual(sum(r['error_number']=='229' for r in both),2*n)
            self.assertEqual(self.db.price,120000)
        self.assertEqual(self.db.reset_count,202)
        self.assertEqual(self.db.steps,[0,1,2,3]*202)

    def test_overwrite_and_gate(self):
        with self.assertRaises(FileNotFoundError):
            self.run_one(cfg='B')
        self.run_one()
        with self.assertRaises(ValueError):
            self.run_one(cfg='B',confirm=False)
        with self.assertRaises(ValueError):
            self.run_one()

    def test_abort_on_bad_t4(self):
        for i in range(2):
            self.db.allow_t4=i==0
            self.db.wrong_code=i==1
            with self.assertRaisesRegex(ValueError,'T4'):
                self.run_one('formal','A',2,rid=f'BAD{i}')
            saved=read_book(self.root/f'results/evidence/vt3/BAD{i}/formal/A/run_log.csv')
            self.assertEqual(len(saved),4)
            self.assertNotEqual(saved[3]['actual_client_result'],'denied_229')

    def test_reject_extra_column_or_two_audits(self):
        self.db.column_grant=True
        with self.assertRaises(ValueError):
            self.run_one()
        self.db.column_grant=False
        self.db.multiple=True
        with self.assertRaises(ValueError):
            self.run_one()
        self.assertEqual(self.db.reset_count,0)

    def test_damaged_csv(self):
        good=self.run_one()
        for k,v in [('command_tag',''),('session_id','0'),('login_name','BT'),('error_number',''),
                    ('observed_price','130000'),('ended_at_utc','2026-01-01T00:00:00Z'),('evidence_path','')]:
            rows=good[:-1]+[dict(good[-1],**{k:v})]
            with self.assertRaises(ValueError):
                check(rows,'UNIT01','pilot','A',1)
        for rows in [good[:-1],good[:3]+good[:1]]:
            with self.assertRaises(ValueError):
                check(rows,'UNIT01','pilot','A',1)

    def test_requires_canonical_client_results(self):
        good=self.run_one()
        for column in ('expected_client_result','actual_client_result'):
            for value in ('FAIL','invented','updated_1',' read_100000 '):
                with self.subTest(column=column,value=value), self.assertRaises(ValueError):
                    check([dict(good[0],**{column:value}),*good[1:]],'UNIT01','pilot','A',1)

    def test_archived_pilot_b_bounded_start(self):
        archive=HERE.parent/'results/evidence/vt4/R01/pilot'
        a=read_book(archive/'A/run_log.csv')
        b=read_book(archive/'B/run_log.csv')
        check(a,'R01','pilot','A',1,root=HERE.parent)
        with self.assertRaises(ValueError):
            check(b,'R01','pilot','B',1)
        check(b,'R01','pilot','B',1,root=HERE.parent,allow_pilot_bounded_start=True)
        self.assertEqual(pair(a,b)[-1]['started_at_utc'],'')
        for damaged in (b[:-2]+[dict(b[-2],ended_at_utc=''),b[-1]],
                        b[:-1]+[dict(b[-1],session_id='89')],
                        b[:-1]+[dict(b[-1],ended_at_utc=b[-2]['started_at_utc'])]):
            with self.assertRaises(ValueError):
                check(damaged,'R01','pilot','B',1,allow_pilot_bounded_start=True)
        with self.assertRaises(ValueError):
            check(b,'R01','formal','B',1,allow_pilot_bounded_start=True)
        with self.assertRaises(ValueError):
            check(a[:-1]+[dict(a[-1],started_at_utc='')],'R01','pilot','A',1,
                  allow_pilot_bounded_start=True)

    def test_bounds_and_tampered_sql(self):
        with self.assertRaises(ValueError):
            self.run_one('formal','A',1000)
        with self.assertRaises(ValueError):
            self.run_one('pilot','A',2)
        (runner.ROOT/'run_B.sql').write_text('SELECT 1;',encoding='utf-8')
        with self.assertRaises(ValueError):
            self.run_one()

    def test_handoff_and_trace(self):
        where=self.root/'results/evidence/vt3/UNIT01/formal'
        manifest=self.root/'storage_comparison.csv'
        entries=["run_id,config,file_name,bytes,finalized_at_utc"]
        for cfg in "AB":
            row=self.run_one('formal',cfg,2)[3]
            name=self.db.folder+"\\unit.sqlaudit"
            entries.append(f"UNIT01,{cfg},{name},{1024 if cfg=='A' else 2048},{self.db.clock.isoformat()}Z")
            row.update(audit_status='matched',match_method='tag',logged_session_id=row['session_id'],
                session_server_principal_name='NhanVien',server_principal_name='NhanVien',
                database_principal_name='NhanVien',database_name='SupermarketAuditDB',
                schema_name='dbo',object_name='SanPham',action_name='UPDATE',succeeded='0',
                statement=row['command_tag']+' '+runner.BASE[-1],event_time=row['started_at_utc'],
                file_name=name,audit_file_offset='123',sequence_number='1',sequence_group_id='TEST')
            with (where/cfg/'audit_detail.csv').open('w',encoding='utf-8',newline='') as f:
                w=csv.DictWriter(f,fieldnames=list(row))
                w.writeheader()
                w.writerow(row)
        manifest.write_text('\n'.join(entries),encoding='utf-8')
        a=SimpleNamespace(folder=where,run_id='UNIT01',rounds=2,iteration=1,evidence_root=self.root,manifest=manifest)
        text=assemble_evidence.build(a)
        self.assertIn('1024 byte (100.00%',text)
        self.assertEqual(2,text.count('offset=123'))
        a.iteration=2
        with self.assertRaises(ValueError):
            assemble_evidence.build(a)
        a.iteration=1
        manifest.write_text('\n'.join(entries+[entries[1]]),encoding='utf-8')
        with self.assertRaises(ValueError):
            assemble_evidence.build(a)

if __name__=='__main__':
    unittest.main()
