"""Prepare the offline dictionary. Upload the directory contents as one ZIP."""
import hashlib
from pathlib import Path
import shutil
import sys
import tarfile
import tempfile
import urllib.request

url = 'https://files.pythonhosted.org/packages/55/2b/8cf7514cb57d028abcef625afa847d60ff1ffbf0049c36b78faa7c35046f/unidic-lite-1.0.8.tar.gz'
target = Path(sys.argv[1])
target.mkdir()
with tempfile.TemporaryDirectory() as temp:
    source = Path(temp) / 'unidic.tar.gz'
    urllib.request.urlretrieve(url, source)
    if hashlib.sha256(source.read_bytes()).hexdigest() != 'db9d4572d9fdd4d00a97949d4b0741ec480ee05a7e7e2e32f547500dae27b245':
        raise ValueError('Unexpected UniDic Lite package')
    with tarfile.open(source) as tar:
        for name in ('sys.dic', 'unk.dic', 'matrix.bin', 'char.bin', 'dicrc', 'BSD'):
            with tar.extractfile('unidic-lite-1.0.8/unidic_lite/dicdir/' + name) as src:
                with (target / name).open('wb') as out:
                    shutil.copyfileobj(src, out)
