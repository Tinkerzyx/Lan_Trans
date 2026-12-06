"""Exercise actual native attachment mode metadata over isolated loopback offers."""
from pathlib import Path
import socket
import tempfile
import time

import integration as win


def types(message):
    return {Path(item.get('name')).name: item.get('type') for item in message.findall('./attachments/attachment')}


def main():
    win.start()
    try:
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as peer, tempfile.TemporaryDirectory(prefix='LanTrans-type-test-') as temporary:
            peer.bind(('127.0.0.1', win.PEER_PORT))
            flags = 0x01000000 | 0x00800000 | 0x00200000
            win.send(peer, 1 | flags, 'Attachment type fixture', b'TEST\0')
            contact = win.wait_for(lambda: next((h for h in win.call('STATE').find('hosts') if h.get('name') == 'Attachment type fixture'), None))
            root = Path(temporary)
            names = ['README', 'PHOTO.PNG', 'folder.png', 'notes & checks.txt']
            paths = [root / name for name in names]
            for i, path in enumerate(paths):
                if i == 2:
                    path.mkdir()
                else:
                    path.write_bytes(b'ordinary synthetic attachment')
            expected = dict(zip(names, ['file', 'file', 'folder', 'file']))
            sent = win.call('SEND', contact.get('id'), 'type-out', '0', *paths)
            assert sent.get('ok') == '1'
            fields, _ = win.receive(peer, 0x20, packet_no=sent.get('packet'))
            win.send(peer, 0x21, fields[1])
            outgoing = win.wait_for(lambda: win.state_message('type-out', 'out'))
            assert types(outgoing) == expected, types(outgoing)
            assert len(outgoing.findtext('files').splitlines()) == len(outgoing.findall('./attachments/attachment'))
            offer = ''.join(f'{i}:{name}:1:{int(time.time()):x}:{2 if i == 2 else 1}:\a' for i, name in enumerate(names))
            win.send(peer, 0x20 | 0x100 | 0x00800000 | 0x00200000, 'type-in', offer.encode('utf-8'))
            incoming = win.wait_for(lambda: win.state_message('type-in', 'in'))
            assert types(incoming) == expected, types(incoming)
            assert incoming.findtext('files').splitlines() == names
            print('PASS native outgoing/incoming per-item file/folder modes, image-named directory, extensionless file and XML escaping')
    finally:
        win.stop()


if __name__ == '__main__':
    main()
