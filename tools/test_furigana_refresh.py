"""Exercise the compiled reader in Chromium after pnpm build, with a simulated Flutter bridge."""
import shutil
from pathlib import Path
from urllib.parse import urlparse

from playwright.sync_api import sync_playwright

ROOT = Path('resources/ebook-reader/apps/web/build')


def serve(route):
    name = urlparse(route.request.url).path.lstrip('/')
    path = ROOT / ('b.html' if name == 'b' else name)
    if path.is_file() and path.resolve().is_relative_to(ROOT.resolve()):
        route.fulfill(path=path)
    else:
        route.abort()


BRIDGE = """
window.hiddenWord = false;
window.flutter_inappwebview = {async callHandler(name, arg) {
    if (name === 'getBookById') return {
        id: 1, title: 'Test', coverImage: 'data:image/png;base64,', blobMap: {},
        styleSheet: '', sections: [],
        elementHtml: '<div>' + Array.from({length: 200},
            (_,i) => '<p>私は学生です。' + i + '</p>').join('') + '</div>'
    };
    if (name === 'readerFurigana') return arg ?
        arg.map(() => [[0, 1, hiddenWord ? null : 'わたくし']]) : 3;
    if (name === 'getBooks') return [];
    if (name === 'onReaderReady') window.ready = true;
    if (name === 'onReaderResize') window.resized = true;
    return null;
}};
window.action = detail => document.dispatchEvent(new CustomEvent('ttu-action', {detail}));
window.firstVisible = () => Array.from(document.querySelectorAll('.book-content p')).find(p => {
    const r = p.getBoundingClientRect();
    return r.right > 0 && r.left < innerWidth && r.bottom > 0 && r.top < innerHeight;
})?.textContent;
"""


def check_refresh(browser, mode):
    page = browser.new_page(service_workers='block')
    page.route('**/*', serve)
    page.add_init_script(f"localStorage.setItem('writingMode', '{mode}');" + BRIDGE)
    page.goto('http://localhost/b?id=1')
    page.wait_for_function('window.firstVisible()')
    assert page.locator('rt[data-reading]').count() == 200
    first = page.evaluate('firstVisible()')
    page.evaluate("action({type:'cueToCharacter', characterCount:520})")
    page.wait_for_function('first => window.ready && firstVisible() && firstVisible() !== first', arg=first)
    anchor = page.evaluate('firstVisible()')
    for hide in [True, False]:
        page.evaluate("""hide => {
            window.hiddenWord = hide;
            window.resized = false;
            action({type:'refreshFurigana'});
        }""", hide)
        page.wait_for_function('window.resized')
        assert page.locator('rt[data-reading]').count() == (0 if hide else 200)
        assert page.evaluate('firstVisible()') == anchor
    page.close()


with sync_playwright() as pw:
    chromium = pw.chromium.launch(executable_path=shutil.which('chromium'))
    for direction in ['vertical-rl', 'horizontal-tb']:
        check_refresh(chromium, direction)
    chromium.close()
print('Furigana refresh checks passed')
