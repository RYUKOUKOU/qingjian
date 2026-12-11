#!/usr/bin/env python3
"""检查 Windows 发行目标 normal 依赖；构建期下载不属于此检查。"""
import argparse
from pathlib import Path
import re
import subprocess
import sys

FORBIDDEN = {
    'reqwest', 'async-openai', 'hyper', 'hyper-util', 'hyper-tls', 'hyper-rustls',
    'http', 'http-body', 'http-body-util', 'h2', 'h3', 'ureq', 'ureq-proto',
    'curl', 'curl-sys', 'isahc', 'surf', 'awc', 'attohttpc', 'minreq',
    'tungstenite', 'tokio-tungstenite', 'async-tungstenite', 'websocket',
    'rustls', 'native-tls', 'openssl', 'openssl-sys', 'tokio-rustls',
    'tokio-native-tls', 'quinn', 'quinn-proto', 'webbrowser',
    'qingjian-voice', 'qingjian-clipboard-sync',
}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    reports = []
    failed = False
    for target, packages in [
        ('x86_64-pc-windows-msvc', ['qingjian-windows-server', 'qingjian-windows-tsf', 'qingjian-settings']),
        ('i686-pc-windows-msvc', ['qingjian-windows-tsf']),
    ]:
        command = ['cargo', 'tree', '--locked', '--target', target, '-e', 'normal',
                   '--prefix', 'none', '--format', '{p}']
        for package in packages:
            command.extend(['-p', package])
        result = subprocess.run(command, check=False, text=True, capture_output=True, encoding='utf-8')
        if result.returncode:
            print(result.stderr, file=sys.stderr)
            return result.returncode
        names = {line.split()[0] for line in result.stdout.splitlines() if line.strip()}
        found = sorted(name for name in names if name in FORBIDDEN or re.search(r'(^|[-_])(http|https|websocket)([-_]|$)', name))
        reports.extend([f'## {target}', result.stdout, f'Forbidden runtime dependencies: {found}'])
        if found:
            print(f'FAIL {target}: {", ".join(found)}', file=sys.stderr)
            failed = True
        else:
            print(f'PASS {target}: no HTTP/TLS/WebSocket runtime dependencies')
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text('\n'.join(reports), encoding='utf-8')
    return int(failed)


if __name__ == '__main__':
    sys.exit(main())
