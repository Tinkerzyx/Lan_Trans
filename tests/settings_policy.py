import socket
import winreg

from native_api import NativeEngine


def main():
    for attempt in range(100):
        with socket.socket() as tcp, socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as udp:
            tcp.bind(('0.0.0.0', 0))
            port = tcp.getsockname()[1]
            try:
                udp.bind(('0.0.0.0', port))
            except OSError:
                continue
            key_name = 'Software\\HSTools\\LanTrans' + str(port)
            try:
                with winreg.OpenKey(winreg.HKEY_CURRENT_USER, key_name):
                    continue
            except FileNotFoundError:
                break
    else:
        raise AssertionError('No unused test port/configuration available')
    engine = NativeEngine()

    def remove_test_key(path):
        assert path == key_name or path.startswith(key_name + '\\')
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, path, 0, winreg.KEY_READ | winreg.KEY_WRITE) as key:
            children = []
            index = 0
            while True:
                try:
                    children.append(winreg.EnumKey(key, index))
                    index += 1
                except OSError:
                    break
        for child in children:
            remove_test_key(path + '\\' + child)
        winreg.DeleteKey(winreg.HKEY_CURRENT_USER, path)

    try:
        with winreg.CreateKey(winreg.HKEY_CURRENT_USER, key_name) as key:
            winreg.SetValueEx(key, 'NickNameStr', 0, winreg.REG_SZ, 'must-not-read-native-profile')
            for name in ('RemoteRebootMode', 'RemoteExitMode', 'RemoteIPMsgExitMode', 'DirMode', 'autoSaveFlags2', 'ClipMode', 'NoTcp', 'NoFileTrans', 'LogCheck'):
                winreg.SetValueEx(key, name, 0, winreg.REG_DWORD, 1)
        for child, values in {'Update': {'flag2': 1}, 'HotKey': {'HotKeyCheck': 1}, 'Hook': {'hook_mode': 2}}.items():
            with winreg.CreateKey(winreg.HKEY_CURRENT_USER, key_name + '\\' + child) as key:
                for name, value in values.items():
                    winreg.SetValueEx(key, name, 0, winreg.REG_DWORD, value)
        assert engine.start(port).get('ok') == '1'
        state = engine.call('STATE')
        assert state.get('nick') != 'must-not-read-native-profile'
        assert set(state.find('policy').attrib.values()) == {'0'}, state.find('policy').attrib
        with socket.socket() as connection:
            connection.connect(('127.0.0.1', port))
        for removed in ('LT_ShowAdvancedSettings', 'LT_SetAway', 'LT_OpenMessage'):
            assert not hasattr(engine.api, removed), removed
        print('PASS obsolete registry options cannot enable updates, remote commands, Master, hooks, hotkeys, clipboard or auto-receive; TCP remains available', flush=True)
    finally:
        engine.stop()
        remove_test_key(key_name)


if __name__ == '__main__':
    main()
