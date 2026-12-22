// Work only on detached, disposable section HTML. Positions in the bridge
// protocol are UTF-16 offsets in the base text (excluding ruby annotations).
export function baseNodes(root, includeBreaks = false) {
  const walker = document.createTreeWalker(root, NodeFilter.SHOW_ELEMENT | NodeFilter.SHOW_TEXT, {
    acceptNode(node) {
      if (node.nodeType === Node.TEXT_NODE) return NodeFilter.FILTER_ACCEPT;
      if (node.matches('rt,rp,script,style,textarea,noscript,svg')) return NodeFilter.FILTER_REJECT;
      if (includeBreaks && node.matches('br,pre,code,[hidden]')) return NodeFilter.FILTER_ACCEPT;
      return NodeFilter.FILTER_SKIP;
    }
  });
  const nodes = [];
  while (walker.nextNode()) nodes.push(walker.currentNode);
  return nodes;
}

function paragraphs(root) {
  const groups = [];
  let group;
  // Preserve inline spans and ruby, but split at line breaks and skipped content.
  for (let node of baseNodes(root, true)) {
    if (node.nodeType !== Node.TEXT_NODE) {
      group = null;
      continue;
    }
    const parent = node.parentElement;
    if (parent?.closest('pre,code,[hidden]')) continue;
    const block = parent?.closest('p,div,li,h1,h2,h3,h4,h5,h6,td,blockquote,section');
    while (node.length > 30000) {
      let cut = node.data.lastIndexOf('。', 29999) + 1;
      if (cut < 15000) cut = /[\uD800-\uDBFF]/.test(node.data[29999]) ? 29999 : 30000;
      const tail = node.splitText(cut);
      groups.push({ block, text: node.data, nodes: [{ node, offset: 0 }] });
      node = tail;
      group = null;
    }
    if (!group || block !== group.block || group.text.length + node.length > 30000) {
      group = { block, text: '', nodes: [] };
      groups.push(group);
    }
    group.nodes.push({ node, offset: group.text.length });
    group.text += node.data;
  }
  return groups.filter(({ text }) => /[㐀-鿿々]/.test(text));
}

function apply(group, spans) {
  let cursor = 0;
  const known = new Map();
  for (const { node, offset } of group.nodes) {
    const end = offset + node.length;
    const author = node.parentElement?.closest('ruby');

    while (cursor < spans.length && spans[cursor][1] <= offset) cursor++;
    const fragment = document.createDocumentFragment();
    let copied = offset;
    for (let i = cursor; i < spans.length && spans[i][0] < end; i++) {
      const [start, stop, reading] = spans[i];
      if (reading === null) continue;
      // Never replace a publisher reading or split markup across nodes.
      if (author || start < offset || stop > end || !reading) continue;
      fragment.append(group.text.slice(copied, start));
      const ruby = document.createElement('ruby');
      const rt = document.createElement('rt');
      // CSS content keeps generated kana out of textContent, Anki and search.
      rt.dataset.reading = reading;
      ruby.append(group.text.slice(start, stop), rt);
      fragment.append(ruby);
      copied = stop;
    }
    if (author) {
      let k = cursor;
      for (let j = 0; j < node.length; j++) {
        if (!/[㐀-鿿々]/.test(node.data[j])) continue;
        const index = offset + j;
        if (!known.has(author)) known.set(author, true);
        while (k < spans.length && spans[k][1] <= index) k++;
        if (k === spans.length || spans[k][0] > index || spans[k][2] !== null) {
          known.set(author, false);
          break;
        }
      }
    }
    if (copied > offset) {
      fragment.append(group.text.slice(copied, end));
      node.replaceWith(fragment);
    }
  }
  for (const [ruby, hide] of known) {
    if (hide) ruby.setAttribute('data-known-word', '');
  }
}

async function call(bridge, ...args) {
  let timer;
  try {
    return await Promise.race([
      bridge.callHandler('readerFurigana', ...args),
      new Promise((resolve) => { timer = setTimeout(() => resolve(null), 12000); })
    ]);
  } finally {
    clearTimeout(timer);
  }
}

export function sectionAnnotator() {
  const cache = new Map();
  return async function annotate(html, bridge, current) {
    if (!bridge || !html) return html;
    try {
      const level = await call(bridge);
      if (!Number.isInteger(level) || level < 0 || !current()) return html;
      const key = level + ':' + html;
      if (cache.has(key)) return cache.get(key);
      const template = document.createElement('template');
      template.innerHTML = html;
      const groups = paragraphs(template.content);
      for (let i = 0; i < groups.length;) {
        if (!current()) return html;
        const batch = [];
        let length = 0;
        while (i < groups.length && batch.length < 512 && length + groups[i].text.length <= 64000) {
          length += groups[i].text.length;
          batch.push(groups[i++]);
        }
        if (!batch.length) return html;
        const results = await call(bridge, batch.map((group) => group.text));
        if (!current() || results?.length !== batch.length) return html;
        batch.forEach((group, j) => apply(group, results[j]));
      }
      const result = template.innerHTML;
      if (cache.size >= 3) cache.delete(cache.keys().next().value);
      cache.set(key, result);
      return result;
    } catch {
      return html;
    }
  };
}
