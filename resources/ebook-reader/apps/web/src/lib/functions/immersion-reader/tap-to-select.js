import { baseNodes } from './adaptive-furigana';
// try not to reference internal modules

var lastParagraph;
var highlightedNodeList = [];
var lastSelectedIndex;
export function tapToSelect(e) {
  var isTappedCharacter = false;
  if (getSelectionText()) {
    // dismiss popup dictionary by returning negative index
    if (window.flutter_inappwebview != null) {
      window.flutter_inappwebview.callHandler('lookup', {
        index: -1,
        text: '',
        subtitleId: '',
        timestamp: Date.now(),
        x: e.clientX,
        y: e.clientY
      });
    }
  } else {
    var result = document.caretRangeFromPoint(e.clientX, e.clientY);
    if (!result) return;
    var selectedElement = result.startContainer;
    var paragraph = result.startContainer;
    var offsetNode = result.startContainer;
    var offset = result.startOffset;
    var adjustIndex = false;
    var subtitleData = {
      subtitleId: '',
      text: '',
      textIndex: 0
    };
    if (!!offsetNode && offsetNode.nodeType == Node.TEXT_NODE && offset) {
      const range = new Range();
      range.setStart(offsetNode, offset - 1);
      range.setEnd(offsetNode, offset);
      const bbox = range.getBoundingClientRect();
      if (bbox.left <= e.x && bbox.right >= e.x && bbox.top <= e.y && bbox.bottom >= e.y) {
        // this gives errors
        // result.startOffset = result.startOffset - 1;
        adjustIndex = true;
      }
    }
    while (paragraph && paragraph.nodeName !== 'P') {
      paragraph = paragraph.parentNode;
    }
    if (paragraph == null) {
      paragraph = result.startContainer.parentElement.closest('div,li,section,h1,h2,h3,h4,h5,h6') || result.startContainer.parentNode;
    }
    lastParagraph = paragraph;
    const nodes = baseNodes(paragraph);
    let index = 0;
    for (const node of nodes) {
      if (node === selectedElement) {
        index += result.startOffset;
        subtitleData = findSubtitleData(node.parentElement.closest('span[class^="ttu-whispersync-line-highlight-"]') || node);
        break;
      }
      index += node.length;
    }
    const rawText = nodes.map((node) => node.data).join('');
    if (adjustIndex) {
      index = index - 1;
    }

    var rawIndex = index; // before trim

    var text = rawText.trimStart();
    if (rawText.length > text.length) {
      index -= rawText.length - text.length;
    }
    if (subtitleData.text.length > 0) {
      var textOffset = text.indexOf(subtitleData.text);
      subtitleData.textIndex = index - textOffset;
      // unknown index issue only in mobile browsers
      // get next sibling or child of next sibiling when index is greater than textContent
      if (subtitleData.textIndex >= subtitleData.text.length) {
        var nextSibling = subtitleData.target.nextElementSibling;
        if (nextSibling != null && nextSibling.nodeName !== 'SPAN') {
          nextSibling = nextSibling.firstChild;
        }
        if (nextSibling != null) {
          subtitleData = findSubtitleData(nextSibling);
        }
        textOffset = text.indexOf(subtitleData.text);
        subtitleData.textIndex = index - textOffset;
      }
    }
    var isWithinRange = index >= 0 && index < text.length;
    if (isWithinRange) {
      if (window.flutter_inappwebview != null) {
        window.flutter_inappwebview.callHandler('lookup', {
          index: index,
          text: text,
          subtitleData: subtitleData,
          timestamp: Date.now(),
          x: e.clientX,
          y: e.clientY
        });
      } else {
        console.log('lookingup', text[index]);
      }
      isTappedCharacter = true;
    }
    // console.log(text[index]);
    lastSelectedIndex = rawIndex;
  }
  if (!isTappedCharacter) {
    if (window.flutter_inappwebview != null) {
      window.flutter_inappwebview.callHandler('onTapCanvas');
    } else {
      console.log('onTapCanvas');
    }
  }
}

function _getHighlightColor() {
  let theme = localStorage.getItem('theme');
  if (theme == null) {
    theme = 'light-theme';
  }
  switch (theme) {
    case 'light-theme':
      return 'rgb(220, 220, 220)';
    case 'ecru-theme':
      return 'rgb(204, 153, 51)';
    case 'water-theme':
      return 'rgb(204, 220, 230)';
    case 'gray-theme':
      return 'rgb(120, 120, 120)';
    case 'dark-theme':
      return 'rgb(60, 60, 60)';
    case 'black-theme':
      return 'rgb(50, 50, 50)';
    default:
      return 'rgb(220, 220, 220)';
  }
}

function _highlightRange(range) {
  var highlightedNode = document.createElement('span');
  highlightedNode.setAttribute(
    'style',
    'background-color: ' + _getHighlightColor() + '; display: inline;'
  );
  range.surroundContents(highlightedNode);
  highlightedNodeList.push(highlightedNode);
}

export function removeHighlight() {
  for (const span of highlightedNodeList) {
    const parent = span.parentNode;
    if (!parent) continue;
    span.replaceWith(...span.childNodes);
    parent.normalize();
  }
  highlightedNodeList = [];
}

export function highlightParagraph(paragraph, start, length) {
  if (!paragraph || start == null || !length) return;
  let offset = 0;
  for (const node of baseNodes(paragraph)) {
    const end = offset + node.length;
    if (node.length && end > start && offset < start + length) {
      const range = document.createRange();
      range.setStart(node, Math.max(0, start - offset));
      range.setEnd(node, Math.min(node.length, start + length - offset));
      _highlightRange(range);
    }
    offset = end;
  }
}

export function highlightLast(initialOffset, textLength) {
  if (lastSelectedIndex == null || initialOffset == null || textLength == null) return;
  removeHighlight();
  highlightParagraph(lastParagraph, lastSelectedIndex + initialOffset, textLength);
}

function getSelectionText() {
  function getRangeSelectedNodes(range) {
    var node = range.startContainer;
    var endNode = range.endContainer;
    if (node == endNode) return [node];
    var rangeNodes = [];
    while (node && node != endNode) rangeNodes.push((node = nextNode(node)));
    node = range.startContainer;
    while (node && node != range.commonAncestorContainer) {
      rangeNodes.unshift(node);
      node = node.parentNode;
    }
    return rangeNodes;
    function nextNode(node) {
      if (node.hasChildNodes()) return node.firstChild;
      else {
        while (node && !node.nextSibling) node = node.parentNode;
        if (!node) return null;
        return node.nextSibling;
      }
    }
  }
  var txt = '';
  var nodes;
  var nodesInRange;
  var selection;
  if (window.getSelection) {
    selection = window.getSelection();
    nodesInRange = selection.rangeCount > 0 ? getRangeSelectedNodes(selection.getRangeAt(0)) : [];
    nodes = nodesInRange.filter(
      (node) =>
        node.nodeName === '#text' &&
        node.parentElement.nodeName !== 'RT' &&
        node.parentElement.nodeName !== 'RP' &&
        node.parentElement.parentElement.nodeName !== 'RT' &&
        node.parentElement.parentElement.nodeName !== 'RP'
    );

    if (selection?.anchorNode != null && selection.anchorNode === selection.focusNode) {
      txt = txt.concat(
        selection.anchorNode.textContent.substring(selection.baseOffset, selection.extentOffset)
      );
    } else {
      for (var i = 0; i < nodes.length; i++) {
        var node = nodes[i];
        if (i === 0) {
          txt = txt.concat(node.textContent.substring(selection.getRangeAt(0).startOffset));
        } else if (i === nodes.length - 1) {
          txt = txt.concat(node.textContent.substring(0, selection.getRangeAt(0).endOffset));
        } else {
          txt = txt.concat(node.textContent);
        }
      }
    }
  } else if (window.document.getSelection) {
    selection = window.document.getSelection();
    nodesInRange = getRangeSelectedNodes(selection.getRangeAt(0));
    nodes = nodesInRange.filter(
      (node) =>
        node.nodeName === '#text' &&
        node.parentElement.nodeName !== 'RT' &&
        node.parentElement.nodeName !== 'RP' &&
        node.parentElement.parentElement.nodeName !== 'RT' &&
        node.parentElement.parentElement.nodeName !== 'RP'
    );
    if (selection.anchorNode === selection.focusNode) {
      txt = txt.concat(
        selection.anchorNode.textContent.substring(selection.baseOffset, selection.extentOffset)
      );
    } else {
      for (var i = 0; i < nodes.length; i++) {
        var node = nodes[i];
        if (i === 0) {
          txt = txt.concat(node.textContent.substring(selection.getRangeAt(0).startOffset));
        } else if (i === nodes.length - 1) {
          txt = txt.concat(node.textContent.substring(0, selection.getRangeAt(0).endOffset));
        } else {
          txt = txt.concat(node.textContent);
        }
      }
    }
  } else if (window.document.selection) {
    txt = window.document.selection.createRange().text;
  }
  return txt;
}

function findSubtitleData(node) {
  var subtitleData = {
    subtitleId: '',
    text: '',
    textIndex: 0,
    target: null
  };
  if (node == null || node.parentElement == null) return subtitleData;
  var target;
  if (node.nodeName === 'SPAN' && node.className.startsWith('ttu-whispersync-line-highlight-')) {
    target = node;
  } else if (node.parentElement.nodeName === 'SPAN') {
    target = node.parentElement;
  } else {
    // get closest whispersync child
    target = node.parentElement.querySelector('span[class^="ttu-whispersync-line-highlight-"]');
  }
  if (target != null) {
    subtitleData.target = target;
    const match = [...target.classList].find((className) =>
      className.startsWith('ttu-whispersync-line-highlight-')
    );
    if (match) {
      const subtitleId = match.match(/ttu-whispersync-line-highlight-(\d+)/)?.[1];
      subtitleData.text = [
        ...document.body.querySelectorAll(
          'span[class="ttu-whispersync-line-highlight-' + subtitleId + '"]'
        )
      ]
        .filter((node) => !node?.parentElement.closest(['rp', 'rt']))
        .map((node) => node.textContent)
        .join('');
      subtitleData.text = subtitleData.text?.trimStart();
      subtitleData.subtitleId = subtitleId;
    }
  }
  return subtitleData;
}

export function addTouchEvents() {
  document.head.insertAdjacentHTML(
    'beforebegin',
    `
    <style>
    rt {
      -webkit-touch-callout:none; /* iOS Safari */
      -webkit-user-select:none;   /* Chrome/Safari/Opera */
      -khtml-user-select:none;    /* Konqueror */
      -moz-user-select:none;      /* Firefox */
      -ms-user-select:none;       /* Internet Explorer/Edge */
      user-select:none;           /* Non-prefixed version */f
    }
    rp {
      -webkit-touch-callout:none; /* iOS Safari */
      -webkit-user-select:none;   /* Chrome/Safari/Opera */
      -khtml-user-select:none;    /* Konqueror */
      -moz-user-select:none;      /* Firefox */
      -ms-user-select:none;       /* Internet Explorer/Edge */
      user-select:none;           /* Non-prefixed version */
    }
    </style>`
  );
}
