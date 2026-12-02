"""Normal bundle only: metadata, official icon provenance and portable links."""
import hashlib,plistlib,re,struct,subprocess,sys,zipfile
from pathlib import Path
root=Path(sys.argv[1]);app=root/'build/macos-app/LanTrans.app';exe=app/'Contents/MacOS/LanTrans'
version=(root/'VERSION.txt').read_text().strip()
info=plistlib.loads((app/'Contents/Info.plist').read_bytes())
assert info['CFBundleShortVersionString']==version==info['CFBundleVersion']
assert info['LSMinimumSystemVersion']=='12.0' and info['NSLocalNetworkUsageDescription']
assert struct.unpack('<HHH',(root/'assets/LanTrans.ico').read_bytes()[:6])[2]==7
assert (app/'Contents/Resources/LanTrans.icns').stat().st_size>0
assert 'Redistribution and use in source and binary forms' in (app/'Contents/Resources/IPMessenger-Notice.txt').read_text()
links=subprocess.check_output(['otool','-L',str(exe)],text=True)
dependencies='\n'.join(links.splitlines()[1:])
assert not any(s in dependencies for s in ('/Users/','/Library/Developer/','libclang_rt','libasan','ubsan','build/'))
assert all(line.strip().startswith(('/System/','/usr/lib/')) for line in links.splitlines()[1:])
rpaths=subprocess.check_output(['otool','-l',str(exe)],text=True)
for path in re.findall(r'cmd LC_RPATH\n.*?path (.*?) \(offset',rpaths,re.S):assert path=='/usr/lib/swift'
symbols=subprocess.check_output(['nm','-g',str(exe)],text=True)
assert '_LT_ICStart' in symbols and '_LT_ICSendTextTracked' in symbols and '_LT_ICConfirmPeer' in symbols
assert '_LT_ICDirectoryHeaderRead' in symbols
assert '_LT_ICGetPeerFileCapabilities' in symbols
assert '_LT_ICFilesPrepare' in symbols and '_LT_ICFileCommandInContext' in symbols
assert '_LT_ICFilesEnable' in symbols and '_LT_ICFileCommand' in symbols
assert '_LT_MS' not in symbols and 'LT_ICTest' not in symbols and 'testReplaceEndpoint' not in symbols
assert 'testCheckedContext' not in symbols and 'testFilePrepareError' not in symbols
assert all(helper not in symbols for helper in ('testPauseDrain','testPauseCompletions','testPendingCompletions','testQueuedFileContext'))
assert 'testAutomaticTrust' not in symbols
assert info['CFBundleIdentifier']=='com.tinkerzyx.lantrans.dev'
assert (app/'Contents/Resources/IPMessenger-macOS-Source').is_dir()
assert (app/'Contents/Resources/IPMessenger-macOS-Source/LanTrans-patches/upstream-directory.patch').read_bytes()==(root/'platform/macos/ipmsg-core/upstream-directory.patch').read_bytes()
assert 'LT_MSTestCreate' not in symbols
assert b'--test-store' not in exe.read_bytes() and b'SessionTestConfig' not in exe.read_bytes()
subprocess.run(['codesign','--verify','--deep','--strict',str(app)],check=True)
archive=root/'build/macos-app/LanTrans-macOS.zip'
with zipfile.ZipFile(archive) as z:
 names=z.namelist();entry=next(i for i in z.infolist() if i.filename.endswith('Contents/MacOS/LanTrans'));assert (entry.external_attr>>16)&0o111
 assert not any(n.endswith(('.o','.a')) for n in names)
 assert not any(any(b in n for b in ('private.der','.pin','report.txt','test-keys','SessionTestConfig')) for n in names)
copy=root/'build/App Copy 中文/LanTrans.app';copy.parent.mkdir(exist_ok=True)
subprocess.run(['ditto',str(app),str(copy)],check=True)
assert hashlib.sha256((copy/'Contents/MacOS/LanTrans').read_bytes()).digest()==hashlib.sha256(exe.read_bytes()).digest()
print('PASS normal signed app/zip, VERSION metadata, seven-frame official icon source, notices, system-only dependencies and Chinese/space path copy')
