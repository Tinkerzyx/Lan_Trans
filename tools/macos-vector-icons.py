"""Compile approved SVG paths to native SwiftUI vector operations, no rasterization."""
from pathlib import Path
import re,xml.etree.ElementTree as E
names=['Image','File','Folder','ImageAdd','FileAdd','FolderAdd','AddContact','Refresh','Settings']
out=['// BEGIN APPROVED VECTOR GEOMETRY','private struct ApprovedGeometry: Shape {',' let name: String; let index: Int',' func path(in rect: CGRect) -> Path {',' var p = Path()',' switch name + String(index) {']
styles={}
for name in names:
 root=E.parse('assets/'+name+'.svg').getroot();styles[name]=[]
 for i,el in enumerate(root.findall('.//{*}path')):
  stroke=el.get('fill')=='none' or (el.get('fill') is None and root.find('{*}g') is not None)
  styles[name].append(stroke);out.append(' case "'+name+str(i)+'":')
  t=re.findall('[MLHVQCZ]|-?\\d+(?:\\.\\d+)?',el.attrib['d']);k=0;x=y=0
  def point(a,b):return f'CGPoint(x: {a}, y: {b})'
  while k<len(t):
   c=t[k];k+=1;n={'M':2,'L':2,'H':1,'V':1,'Q':4,'C':6,'Z':0}[c];v=t[k:k+n];k+=n
   if c=='Z':out.append(' p.closeSubpath()');continue
   if c=='H':v=[v[0],str(y)];c='L'
   if c=='V':v=[str(x),v[0]];c='L'
   x,y=v[-2:]
   if c in ['M','L']:out.append(' p.'+('move' if c=='M' else 'addLine')+'(to: '+point(x,y)+')')
   elif c=='Q':out.append(' p.addQuadCurve(to: '+point(x,y)+', control: '+point(*v[:2])+')')
   elif c=='C':out.append(' p.addCurve(to: '+point(x,y)+', control1: '+point(*v[:2])+', control2: '+point(*v[2:4])+')')
out+=[' default: break',' }',' return p.applying(CGAffineTransform(scaleX: rect.width / 512, y: rect.height / 512))',' }','}','private struct ApprovedIcon: View {',' let name: String',' var body: some View {',' ZStack {',' switch name {']
for name,ss in styles.items():
 out.append(' case "'+name+'":')
 for i,stroke in enumerate(ss):out.append(f' ApprovedGeometry(name: name, index: {i}).'+('stroke(style: StrokeStyle(lineWidth: 1.125, lineCap: .round, lineJoin: .round))' if stroke else 'fill(style: FillStyle(eoFill: true))'))
out+=[' default: EmptyView()',' }',' }.frame(width: 18, height: 18).accessibilityHidden(true)',' }','}','// END APPROVED VECTOR GEOMETRY']
p=Path('macos/LanTransApp.swift');s=p.read_text();s=re.sub(r'\n// BEGIN APPROVED VECTOR GEOMETRY[\s\S]*?// END APPROVED VECTOR GEOMETRY','',s);p.write_text(s+'\n'+'\n'.join(out)+'\n')
print('Compiled',len(names),'SVG assets to resolution independent native paths')
