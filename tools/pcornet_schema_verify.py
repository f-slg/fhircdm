"""Pin and replay reviewed public schema. Emit only minimal DEMOGRAPHIC metadata."""
from pcornet_schema_discovery import URLS,download,sheet_cells,NS
import hashlib,json,pathlib,sys,tempfile,zipfile,xml.etree.ElementTree as ET,datetime,re
PINS={"pdf":("792c3c675d5ae02a5ca26948f01c4e2143d104daaa796e1fc4d86a38484ac8f8",3715763),"xlsx":("5cd5994efce9576d9cc049bc0d83c6423f79b9e6bdbf6b65771e360020f3477b",740443)}
def digest(p):
 with p.open("rb") as f:return hashlib.file_digest(f,"sha256").hexdigest()
def main():
 with tempfile.TemporaryDirectory(prefix="pcornet-pinned-") as d:
  base=pathlib.Path(d)
  for kind,url in URLS.items():
   p=base/kind;download(url,p)
   h,n=PINS[kind]
   if p.stat().st_size!=n or digest(p)!=h:raise ValueError("exact source pin mismatch")
  with zipfile.ZipFile(base/"xlsx") as z:
   if sum(m.file_size for m in z.infolist())>100*1024**2:raise ValueError("expansion cap")
   strings=["".join(t.text or "" for t in s.findall(".//s:t",NS)) for s in ET.fromstring(z.read("xl/sharedStrings.xml")).findall("s:si",NS)]
   rel={i.get("Id"):i.get("Target") for i in ET.fromstring(z.read("xl/_rels/workbook.xml.rels"))}
   sheets={}
   for s in ET.fromstring(z.read("xl/workbook.xml")).findall(".//s:sheet",NS):
    name=s.get("name")
    if name not in {"FIELDS","CONSTRAINTS","RELATIONAL","VALUESETS","INFO"}:continue
    p=rel[s.get("{"+NS["r"]+"}id")]
    path=p[1:] if p.startswith("/") else "xl/"+p
    if not re.fullmatch(r"xl/worksheets/sheet[0-9]+\.xml",path):raise ValueError("unsafe sheet path")
    sheets[name]=sheet_cells(z,path,strings)
   def date(value):
    try:
     if re.fullmatch(r"[0-9]+(?:\\.0+)?",value):return str(datetime.date(1899,12,30)+datetime.timedelta(days=int(float(value))))
     for fmt in ("%Y-%m-%d","%m/%d/%Y","%d %B %Y","%d %b %Y","%Y-%m-%d %H:%M:%S"):
      try:return str(datetime.datetime.strptime(value.strip(),fmt).date())
      except ValueError:pass
    except (ValueError,OverflowError):pass
    return value
   metadata=[{"file_date":date(r.get("A","")),"version":r.get("B","")} for r in sheets["INFO"][1:] if r.get("A") and r.get("B")]
   print("WORKBOOK_METADATA "+json.dumps(metadata[:6]),flush=True)
   if not any(m["file_date"] in {"2025-05-01","05/01/2025","5/1/2025"} and m["version"] in {"7.0","7"} for m in metadata):
    raise ValueError("source INFO date/version mismatch")
   fields=sorted([r for r in sheets["FIELDS"] if r.get("A")=="DEMOGRAPHIC"],key=lambda r:int(r["J"]))
   if len(fields)!=24:raise ValueError("wrong demographic field count")
   out=[{"field":r["B"],"rdbms_type":r["C"].removeprefix("RDBMS "),"primary_key":r["B"]=="PATID"} for r in fields]
   constraints=[r["C"] for r in sheets["CONSTRAINTS"] if r.get("A")=="DEMOGRAPHIC" and r.get("B")=="PATID"]
   if set(x.strip().lower() for x in constraints)!={"unique","required, not null"}:
    print("PATID_CONSTRAINT_LABELS "+json.dumps(constraints),flush=True)
    # No silent relaxation: inspect exact published constraint labels.
    if len(constraints)!=2 or "unique" not in " ".join(constraints).lower() or "null" not in " ".join(constraints).lower():
     raise ValueError("primary constraint missing")
   if not any(r.get("A")=="DEMOGRAPHIC" and r.get("B")=="PK" and r.get("C")=="PATID" for r in sheets["RELATIONAL"]):
    raise ValueError("primary key missing")
   wanted={"SEX","SEXUAL_ORIENTATION","GENDER_IDENTITY","HISPANIC","RACE","RACE_ETH_MISSING"}
   found={r["B"] for r in sheets["VALUESETS"] if r.get("A")=="DEMOGRAPHIC" and r.get("B") in wanted and r.get("C")=="NI"}
   if found!=wanted:raise ValueError("NI value-set membership proof failed")
   print("EXACT_SCHEMA 24 fields; PATID constraints="+json.dumps(constraints)+"; NI defined in six selected categorical fields",flush=True)
   pathlib.Path(sys.argv[1]).write_text(json.dumps({"columns":out,"ni_fields":sorted(found),"pdf_sha256":"sha256:"+PINS["pdf"][0],"sheet_sha256":"sha256:"+PINS["xlsx"][0]},sort_keys=True))
if __name__=="__main__":main()
