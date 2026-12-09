#!/usr/bin/env python3
"""Bundle the self-contained Zashboard release into the custom Nikki package."""
import argparse
import hashlib
import shutil
import subprocess
import tempfile
from pathlib import Path, PurePosixPath
from zipfile import ZipFile

URL = 'https://github.com/Zephyruso/zashboard/releases/latest/download/dist.zip'


def install(archive, package):
    package = Path(package)
    with ZipFile(archive) as bundle:
        members = bundle.infolist()
        names = {entry.filename for entry in members}
        prefix = 'dist/' if 'dist/index.html' in names else ''
        if prefix + 'index.html' not in names:
            raise ValueError('Zashboard archive has no index.html')
        for entry in members:
            path = PurePosixPath(entry.filename)
            if path.is_absolute() or '..' in path.parts or '\\' in entry.filename:
                raise ValueError('Unsafe archive path: ' + entry.filename)
        target = package / 'files/zashboard'
        shutil.rmtree(target, ignore_errors=True)
        target.mkdir(parents=True)
        for entry in members:
            if entry.is_dir() or not entry.filename.startswith(prefix):
                continue
            dest = target / entry.filename[len(prefix):]
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_bytes(bundle.read(entry))

    config = package / 'files/nikki.conf'
    text = config.read_text(encoding='utf-8')
    old = "option 'ui_path' 'ui'"
    if old not in text:
        raise ValueError('Nikki UI config changed; review offline dashboard integration')
    if "option 'ui_name'" not in text:
        text = text.replace(old, old + "\n\toption 'ui_name' 'zashboard'")
    text = text.replace('dist-cdn-fonts.zip', 'dist.zip')
    config.write_text(text, encoding='utf-8', newline='\n')

    makefile = package / 'Makefile'
    text = makefile.read_text(encoding='utf-8')
    marker = '\t$(INSTALL_DIR) $(1)/etc/nikki/run\n'
    addition = ('\t$(INSTALL_DIR) $(1)/etc/nikki/run/ui/zashboard\n'
                '\tcp -a $(CURDIR)/files/zashboard/. $(1)/etc/nikki/run/ui/zashboard/\n')
    if marker not in text:
        raise ValueError('Nikki install layout changed; review offline dashboard integration')
    if addition not in text:
        text = text.replace(marker, marker + addition)
    makefile.write_text(text, encoding='utf-8', newline='\n')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--package', default='package/custom/nikki')
    parser.add_argument('--archive', type=Path, help='Use a local release ZIP for verification')
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix='zashboard-') as tmp:
        archive = args.archive or Path(tmp) / 'dist.zip'
        if not args.archive:
            subprocess.run(['curl', '--fail', '--location', '--retry', '3',
                            '--connect-timeout', '20', '--max-time', '180',
                            '--output', str(archive), URL], check=True)
        print('Zashboard source:', URL)
        print('Zashboard ZIP SHA256:', hashlib.sha256(archive.read_bytes()).hexdigest())
        install(archive, args.package)
        print('Bundled /etc/nikki/run/ui/zashboard/index.html (fonts included)')


if __name__ == '__main__':
    main()
