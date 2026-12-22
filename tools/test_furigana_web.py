"""Run from repository root with Python Playwright and Chromium."""
from pathlib import Path
import re
import shutil
from playwright.sync_api import sync_playwright

lib = Path('resources/ebook-reader/apps/web/src/lib')
scripts = lib / 'functions/immersion-reader'
styles = (lib / 'components/book-reader/styles.scss').read_text()
rules = re.sub(r':global\(([^)]+)\)', r'\1', styles[styles.rindex('.book-content {'):])


def route(request):
    name = request.request.url.split('/')[-1]
    if name in ('adaptive-furigana', 'tap-to-select'):
        request.fulfill(path=scripts / (name + '.js'), content_type='text/javascript')
    else:
        request.fulfill(body='<style>' + rules + '</style><main class="book-content"></main>',
                        content_type='text/html')


with sync_playwright() as pw:
    browser = pw.chromium.launch(executable_path=shutil.which('chromium'))
    page = browser.new_page()
    page.route('http://localhost/**', route)
    page.goto('http://localhost/')
    page.evaluate("""async () => {
      const {sectionAnnotator, baseNodes} = await import('/adaptive-furigana');
      const tap = await import('/tap-to-select');
      function check(ok, msg) { if (!ok) throw Error(msg); }
      const html = '<p><ruby>経済<rt>けいざい</rt></ruby><span>政策</span>を検討した。</p>';
      const sentence = '経済政策を検討した。';
      const annotate = sectionAnnotator();
      let calls = 0, level = 3;
      const bridge = {callHandler(name, texts) {
        if (!texts) return level;
        calls++;
        check(name === 'readerFurigana' && texts.join('') === sentence, 'bridge input');
        return [[[0,2,null],[2,4,'せいさく'],[5,7,null]]];
      }};
      const current = () => true;
      const main = document.querySelector('main');
      main.innerHTML = await annotate(html, bridge, current);
      const p = main.firstChild;
      const rt = p.querySelector('rt[data-reading]');
      check(p.querySelectorAll('ruby').length === 2 && rt?.dataset.reading === 'せいさく', 'generated');
      check(getComputedStyle(p.querySelector('rt')).visibility === 'hidden', 'known');
      check(getComputedStyle(rt,'::before').content === '"せいさく"', 'reading');
      for (const mode of ['horizontal-tb','vertical-rl']) {
        main.style.writingMode = mode;
        check(rt.offsetHeight && rt.offsetWidth, mode);
      }
      check(baseNodes(p).map(n => n.data).join('') === sentence, 'base text');
      let lookup;
      window.flutter_inappwebview = {callHandler(name, data) { lookup = data; }};
      document.caretRangeFromPoint = () => {
        const range = new Range();
        range.setStart(rt.parentNode.firstChild, 0);
        return range;
      };
      tap.tapToSelect({clientX: 0, clientY: 0});
      check(lookup.index === 2 && lookup.text === sentence, 'tap and Anki sentence');
      const before = p.innerHTML;
      tap.highlightLast(-1, 4);
      check([...p.querySelectorAll('span[style]')].map(n=>n.textContent).join('') === '済政策を', 'range');
      tap.removeHighlight();
      check(p.innerHTML === before, 'restore');
      await annotate(html, bridge, current);
      check(calls === 1, 'cache');
      level = -1;
      check(await annotate(html, bridge, current) === html, 'disabled');
      level = 0;
      check(await annotate(html, bridge, () => false) === html, 'stale');
      check(await annotate(html, {callHandler(){throw Error()}}, current) === html, 'error');
      const author = '<p><ruby>政策<rt>特別</rt></ruby></p>';
      const other = {callHandler: (_, rows) => rows ? [[[0,2,'せいさく']]] : 0};
      check(await annotate(author, other, current) === author, 'author priority');
      const separated = '<p>日<br>本<code>除外</code>語<span hidden>隠</span>文</p>';
      const batches = [];
      await annotate(separated, {callHandler(_, rows) {
        if (!rows) return 0;
        batches.push(...rows);
        return rows.map(() => []);
      }}, current);
      check(batches.join('|') === '日|本|語|文', 'line breaks and excluded content');
      const huge = '<p>' + '政策。'.repeat(24000) + '</p>';
      const sizes = [];
      await annotate(huge, {callHandler(_, rows) {
        if (!rows) return 0;
        sizes.push(rows.join('').length);
        return rows.map(() => []);
      }}, current);
      check(sizes.join() === '60000,12000', 'batching');
    }""")
    browser.close()
print('Reader furigana checks passed')
