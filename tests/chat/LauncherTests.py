"""Launcher input/build failures only: never opens real development storage."""
import os
from pathlib import Path
import subprocess
import sys
import signal
import time
root=Path(sys.argv[1]);launcher=root/'tools/Start-Mac-Chat-Test.command'
assert launcher.stat().st_mode&0o111
assert b'\r' not in launcher.read_bytes()
for data,expected in [('',130),('\n',130),('256.1.1.1\n',2),('$(touch /tmp/lantrans-invalid)\n',2),('224.1.1.1\n',2),('192.168.0.31\n',1)]:
    environment=os.environ.copy();environment['CXX']='false'
    result=subprocess.run(['bash',str(launcher)],input=data,text=True,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,env=environment,timeout=10)
    assert result.returncode==expected
# Cancel only the launcher's own isolated compiler process group.
slow=root/'build/chat/slow-compiler';pidfile=root/'build/chat/slow-compiler.pid'
slow.write_text('#!/bin/bash\necho $$ > "'+str(pidfile)+'"\nsleep 30\n')
slow.chmod(0o700)
environment=os.environ.copy();environment['CXX']=str(slow)
p=subprocess.Popen(['bash',str(launcher)],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,env=environment)
p.stdin.write(b'192.168.0.31\n');p.stdin.flush()
end=time.monotonic()+5
while not pidfile.exists() and time.monotonic()<end:time.sleep(.02)
assert pidfile.exists();pid=int(pidfile.read_text())
p.send_signal(signal.SIGINT);assert p.wait(timeout=5)==130
try:os.kill(pid,0)
except ProcessLookupError:pass
else:raise AssertionError('cancel left compiler running')
pidfile.unlink();slow.unlink()
# Test-only port, root and identity arguments are absent from production CLI.
result=subprocess.run([str(root/'build/chat/chat-dev'),'127.0.0.1','1000','/dev/null','/dev/null','test','1','2'],stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
assert result.returncode==2
print('PASS launcher UTF8/LF, executable bit, empty/invalid/multicast/injection input, build failure and production rejection of test overrides')
