from pathlib import Path
import xml.etree.ElementTree as E
root=E.parse(Path(__file__).resolve().parents[1]/'Roadster Escape.rbxlx').getroot()
scripts=[x for x in root.iter('ProtectedString') if x.get('name')=='Source']
http=[x.text for x in root.iter('bool') if x.get('name')=='HttpEnabled']
assert len(scripts)>=8
assert http==['false']
assert all(x.text and len(x.text)>100 for x in scripts)
print({'xml_valid':True,'instances':len(list(root.iter('Item'))),'scripts':len(scripts),'http_enabled':False})
