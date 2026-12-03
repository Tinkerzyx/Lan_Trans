import ctypes
import os
from pathlib import Path
import xml.etree.ElementTree as ET


class NativeEngine:
    def __init__(self):
        library = Path(os.environ.get('LANTRANS_ENGINE_PATH', Path(__file__).resolve().parents[1] / 'build' / 'native' / 'LanTrans.Engine.dll'))
        self.api = ctypes.CDLL(str(library))
        self.api.LT_Free.argtypes = [ctypes.c_void_p]
        self.api.LT_Free.restype = None
        signatures = {
            'LT_Start': [ctypes.c_int], 'LT_Stop': [], 'LT_GetSnapshot': [], 'LT_Refresh': [],
            'LT_SetVisible': [ctypes.c_uint32],
            'LT_InspectAttachment': [ctypes.c_wchar_p],
            'LT_Discover': [ctypes.c_wchar_p, ctypes.c_int],
            'LT_SetProfile': [ctypes.c_wchar_p],
            'LT_SetPrintPolicy': [ctypes.c_wchar_p],
            'LT_SendControl': [ctypes.c_wchar_p, ctypes.c_wchar_p, ctypes.c_wchar_p],
            'LT_ReleaseControls': [ctypes.c_wchar_p],
            'LT_ReceiveFiles': [ctypes.c_wchar_p, ctypes.c_wchar_p],
            'LT_CancelTransfer': [ctypes.c_wchar_p],
            'LT_SendImage': [ctypes.c_wchar_p, ctypes.c_wchar_p],
            'LT_SendMessage': [ctypes.c_wchar_p, ctypes.c_wchar_p, ctypes.POINTER(ctypes.c_wchar_p), ctypes.c_int],
        }
        for name, signature in signatures.items():
            function = getattr(self.api, name)
            function.argtypes = signature
            function.restype = ctypes.c_void_p

    def invoke(self, name, *arguments):
        pointer = getattr(self.api, name)(*arguments)
        if not pointer:
            raise MemoryError('Native API allocation failed')
        try:
            return ET.fromstring(ctypes.string_at(pointer).decode('utf-8'))
        finally:
            self.api.LT_Free(pointer)

    def start(self, port):
        return self.invoke('LT_Start', port)

    def stop(self):
        return self.invoke('LT_Stop')

    def call(self, operation, *arguments):
        operations = {
            'STATE': 'LT_GetSnapshot', 'STOP': 'LT_Stop', 'REFRESH': 'LT_Refresh', 'DISCOVER': 'LT_Discover',
            'PROFILE': 'LT_SetProfile',
            'VISIBLE': 'LT_SetVisible',
            'INSPECT': 'LT_InspectAttachment',
            'POLICY': 'LT_SetPrintPolicy', 'CONTROL': 'LT_SendControl', 'RELEASE_CONTROLS': 'LT_ReleaseControls',
            'RECEIVE': 'LT_ReceiveFiles', 'CANCEL': 'LT_CancelTransfer',
            'IMAGE': 'LT_SendImage',
        }
        if operation == 'SEND':
            peer, body, sealed, *paths = arguments
            paths = [str(path) for path in paths]
            array = (ctypes.c_wchar_p * len(paths))(*paths)
            if int(sealed):
                raise ValueError('Sealed messages are not part of the LanTrans API')
            return self.invoke('LT_SendMessage', peer, body, array, len(paths))
        values = [str(value) for value in arguments]
        if operation == 'DISCOVER':
            values[1] = int(values[1])
        if operation == 'VISIBLE':
            values[0] = int(values[0])
        return self.invoke(operations[operation], *values)
