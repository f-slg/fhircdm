"""Observe exact PCORnet v7.0 public schema documents; no runtime network."""
import hashlib,json,os,pathlib,re,tempfile,urllib.request,urllib.parse,zipfile,xml.etree.ElementTree as ET
URLS={
 "pdf":"https://pcornet.org/wp-content/uploads/2025/05/PCORnet_Common_Data_Model_v70_2025_05_01.pdf",
 "xlsx":"https://pcornet.org/wp-content/uploads/2025/04/2025_05_01_PCORnet_Common_Data_Model_v7dot0_parseable.xlsx"
}
CAP=20*1024**2
def check_url(url):
 u=urllib.parse.urlsplit(url)
 if u.scheme!="https" or u.hostname not in {"pcornet.org","www.pcornet.org"} or u.username or u.password or u.port not in (None,443):
  raise ValueError("unapproved source host")
class Redirect(urllib.request.HTTPRedirectHandler):
 max_redirections=3
 def redirect_request(self,req,fp,code,msg,hdrs,newurl):
  check_url(newurl)
  return super().redirect_request(req,fp,code,msg,hdrs,newurl)
def download(url,path):
 check_url(url)
 op=urllib.request.build_opener(urllib.request.ProxyHandler({}),Redirect())
 with op.open(urllib.request.Request(url,headers={"User-Agent":"public-schema-qa/1.0"}),timeout=90) as r:
  check_url(r.geturl())
  if r.status!=200 or r.headers.get_content_type() not in {
      "application/pdf","application/octet-stream","application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"}:
   raise ValueError("unexpected document response")
  n=0
  with path.open("xb") as f:
   while True:
    b=r.read(65536)
    if not b:break
    n+=len(b)
    if n>CAP:raise ValueError("document cap")
    f.write(b)
  if r.headers.get("Content-Length") and n!=int(r.headers["Content-Length"]):
   raise ValueError("document length mismatch")
  print("SCHEMA_SOURCE "+json.dumps({"url":url,"resolved_url":r.geturl(),"mime":r.headers.get_content_type(),
       "bytes":n,"sha256":hashlib.file_digest(path.open("rb"),"sha256").hexdigest()},sort_keys=True),flush=True)
NS={"s":"http://schemas.openxmlformats.org/spreadsheetml/2006/main","r":"http://schemas.openxmlformats.org/officeDocument/2006/relationships"}
def sheet_cells(z,path,strings):
 root=ET.fromstring(z.read(path))
 rows=[]
 for row in root.findall(".//s:sheetData/s:row",NS):
  d={}
  for c in row.findall("s:c",NS):
   key=re.sub(r"[0-9]+$","",c.get("r",""))
   v=c.find("s:v",NS)
   if c.get("t")=="s" and v is not None: value=strings[int(v.text)]
   elif c.get("t")=="inlineStr": value="".join(t.text or "" for t in c.findall(".//s:t",NS))
   elif v is not None:value=v.text or ""
   else:value=""
   d[key]=value
  rows.append(d)
 return rows
def inspect_sheet(path):
 with zipfile.ZipFile(path) as z:
  entries=z.infolist()
  if len(entries)>1000 or sum(m.file_size for m in entries)>100*1024**2:
   raise ValueError("archive expansion cap")
  if any(m.filename.startswith("/") or ".." in pathlib.PurePosixPath(m.filename).parts or "\\" in m.filename or m.file_size>20*1024**2 for m in entries):
   raise ValueError("archive unsafe path or member")
  strings=[]
  if "xl/sharedStrings.xml" in z.namelist():
   root=ET.fromstring(z.read("xl/sharedStrings.xml"))
   strings=["".join(t.text or "" for t in s.findall(".//s:t",NS)) for s in root.findall("s:si",NS)]
  rel=ET.fromstring(z.read("xl/_rels/workbook.xml.rels"))
  mapping={i.get("Id"):i.get("Target") for i in rel}
  book=ET.fromstring(z.read("xl/workbook.xml"))
  for s in book.findall(".//s:sheet",NS):
   name=s.get("name")
   target=mapping[s.get("{"+NS["r"]+"}id")]
   if target.startswith("/"): target=target[1:]
   else: target="xl/"+target
   if not re.fullmatch(r"xl/worksheets/sheet[0-9]+\.xml",target):
    raise ValueError("unexpected sheet path")
   rows=sheet_cells(z,target,strings)
   print("SHEET "+json.dumps({"name":name,"rows":len(rows),"first_headers":[{k:v for k,v in r.items() if re.fullmatch(r"[A-Za-z_ ]{1,50}",v)} for r in rows[:2]]},sort_keys=True),flush=True)
   # Limit to DEMOGRAPHIC rows. Log only names and apparent type/length metadata,
   # not examples, descriptions or externally owned vocabularies.
   if name.upper()=="DEMOGRAPHIC": candidates=rows
   else:candidates=[r for r in rows if any(v.strip().upper()=="DEMOGRAPHIC" for v in r.values())]
   if candidates:
    for r in candidates[:100]:
     selected={k:v for k,v in r.items() if len(v)<=100 and (
       re.fullmatch(r"[A-Z][A-Z0-9_]{1,50}",v) or re.fullmatch(r"[0-9xX]+",v) or
       re.match(r"(?i)(RDBMS|SAS|Text|Date|Char|Numeric)",v))}
     print("DEMOGRAPHIC_SCHEMA_ROW "+json.dumps({"sheet":name,"fields":selected},sort_keys=True),flush=True)
def main():
 with tempfile.TemporaryDirectory(prefix="pcornet-v7-schema-") as d:
  base=pathlib.Path(d)
  for kind,url in URLS.items():download(url,base/kind)
  with (base/"pdf").open("rb") as f:
   if f.read(5)!=b"%PDF-":raise ValueError("not PDF")
  inspect_sheet(base/"xlsx")
if __name__=="__main__":main()
