"""Build a self-contained Roblox XML place from the authored sources and preview.
No network access, downloaded code, or imported third-party scripts are used.
"""
from pathlib import Path
import json
import xml.etree.ElementTree as E

ROOT=Path(__file__).resolve().parents[1]
doc=E.Element('roblox', {'xmlns:xmime':'http://www.w3.org/2005/05/xmlmime',
    'xmlns:xsi':'http://www.w3.org/2001/XMLSchema-instance',
    'xsi:noNamespaceSchemaLocation':'http://www.roblox.com/roblox.xsd','version':'4'})
E.SubElement(doc,'External').text='null'
E.SubElement(doc,'External').text='nil'
counter=0
def item(parent, cls, name):
    global counter
    counter+=1
    obj=E.SubElement(parent,'Item',{'class':cls,'referent':f'RBX{counter:08d}'})
    props=E.SubElement(obj,'Properties')
    E.SubElement(props,'string',{'name':'Name'}).text=name
    return obj,props
def prop(props, kind, name, value):
    node=E.SubElement(props,kind,{'name':name})
    if kind in ('Vector3','Color3','CoordinateFrame'):
        names={'Vector3':['X','Y','Z'],'Color3':['R','G','B'],
            'CoordinateFrame':['X','Y','Z','R00','R01','R02','R10','R11','R12','R20','R21','R22']}[kind]
        for tag,val in zip(names,value): E.SubElement(node,tag).text=str(val)
    elif kind=='Content': E.SubElement(node,'url').text=str(value)
    elif kind=='bool': node.text=str(bool(value)).lower()
    else: node.text=str(value)
    return node
def color(props,name,rgb): prop(props,'Color3',name,[x/255 for x in rgb])
def geometry(parent,data):
    obj,props=item(parent,data['class'],data['name'])
    for key,value in (data.get('props') or {}).items():
        if key in ('Size','Scale','Offset'): prop(props,'Vector3',key,value)
        elif key=='CFrame': prop(props,'CoordinateFrame',key,value)
        elif key=='Color':
            if data['class'] in ('Part','WedgePart','CornerWedgePart'):
                rgb=[round(v*255) for v in value]
                prop(props,'Color3uint8','Color3uint8',0xff000000+(rgb[0]<<16)+(rgb[1]<<8)+rgb[2])
            else: prop(props,'Color3',key,value)
        elif key in ('MeshId','TextureId'): prop(props,'Content',key,value)
        elif key in ('Material','Shape','MeshType','Face'): prop(props,'token',key,value)
        elif isinstance(value,bool): prop(props,'bool',key,value)
        else: prop(props,'float',key,value)
    for child in data.get('children',[]): geometry(obj,child)
    return obj
ws,wp=item(doc,'Workspace','Workspace')
prop(wp,'bool','StreamingEnabled',False)
terrain,tp=item(ws,'Terrain','Terrain')
camera,cp=item(ws,'Camera','Camera')
prop(cp,'float','FieldOfView',60)
prop(cp,'CoordinateFrame','CFrame',[20,10,-24, .768, -.174, .616, 0, .962, .273, -.640, -.210, .739])
prop(wp,'Ref','CurrentCamera',camera.attrib['referent'])
previewFile=ROOT/'build/preview.json'
if previewFile.exists():
    geometry(ws,json.loads(previewFile.read_text(encoding='utf-8')))
spawn,sp=item(ws,'SpawnLocation','SpawnLocation')
prop(sp,'Vector3','Size',[6,1,6]);prop(sp,'CoordinateFrame','CFrame',[0,-1,0,1,0,0,0,1,0,0,0,1])
prop(sp,'bool','Anchored',True);prop(sp,'float','Transparency',1);prop(sp,'bool','Enabled',True)
lighting,lp=item(doc,'Lighting','Lighting')
prop(lp,'float','Brightness',3);prop(lp,'string','TimeOfDay','16:00:00')
color(lp,'Ambient',[115,125,142]);color(lp,'OutdoorAmbient',[140,144,150])
prop(lp,'float','EnvironmentDiffuseScale',.7);prop(lp,'float','EnvironmentSpecularScale',1)
prop(lp,'bool','GlobalShadows',True)
at,ap=item(lighting,'Atmosphere','Atmosphere')
for name,value in {'Density':.23,'Offset':.15,'Glare':.3,'Haze':1.2}.items():prop(ap,'float',name,value)
color(ap,'Color',[203,219,235]);color(ap,'Decay',[185,156,122])
bl,bp=item(lighting,'BloomEffect','Bloom')
for name,value in {'Intensity':.14,'Size':20,'Threshold':1.5}.items():prop(bp,'float',name,value)
cc,ccp=item(lighting,'ColorCorrectionEffect','ColorGrade')
prop(ccp,'float','Contrast',.06);prop(ccp,'float','Saturation',-.05)
rs,rp=item(doc,'ReplicatedStorage','ReplicatedStorage')
package,pp=item(rs,'Folder','RoadsterEscape')
def source(parent,cls,name,filename):
    obj,props=item(parent,cls,name)
    prop(props,'ProtectedString','Source',(ROOT/'src'/filename).read_text(encoding='utf-8-sig'))
    if cls!='ModuleScript':prop(props,'bool','Disabled',False)
modules=['Config','Simulation','Visuals','World','Cinematic','UI','RoadsterGeometry']
modules=[name for name in modules if (ROOT/'src'/(name+'.lua')).exists()]
for name in modules:source(package,'ModuleScript',name,name+'.lua')
sss,ssp=item(doc,'ServerScriptService','ServerScriptService')
prop(ssp,'bool','LoadStringEnabled',False)
source(sss,'Script','RoadsterServer','Server.server.lua')
starter,stp=item(doc,'StarterPlayer','StarterPlayer')
prop(stp,'float','CameraMinZoomDistance',10);prop(stp,'float','CameraMaxZoomDistance',40)
sps,spp=item(starter,'StarterPlayerScripts','StarterPlayerScripts')
source(sps,'LocalScript','RoadsterClient','Client.client.lua')
sg,sgp=item(doc,'StarterGui','StarterGui')
prop(sgp,'token','ScreenOrientation',2)
http,hp=item(doc,'HttpService','HttpService');prop(hp,'bool','HttpEnabled',False)
out=ROOT/'Roadster Escape.rbxlx'
E.indent(doc,space='  ')
E.ElementTree(doc).write(out,encoding='utf-8',xml_declaration=True)
print(json.dumps({'file':str(out),'bytes':out.stat().st_size,'instances':counter,'scripts':len(modules)+2}))
