const ALLOWED_ATTRIBUTES = ["artist", "album", "style", "sections"];
const MAX_ATTRIBUTE_LENGTH = 200;
const ATTR_RE = /([-\w]+)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s\]]+))/g;

function clean(value) {
  return String(value).replace(/[<>"']/g, "").slice(0, MAX_ATTRIBUTE_LENGTH);
}

function escapeAttribute(value) {
  return String(value)
    .replace(/&/g, "&amp;")
    .replace(/"/g, "&quot;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;");
}

function parseAttributes(raw) {
  const attrs = {};
  let match;

  while ((match = ATTR_RE.exec(raw))) {
    const key = match[1].toLowerCase();
    if (!ALLOWED_ATTRIBUTES.includes(key)) {
      continue;
    }
    const value = match[2] ?? match[3] ?? match[4] ?? "";
    attrs[key] = clean(value);
  }

  return attrs;
}

function renderToken(token) {
  const attrs = token.meta || {};
  const data = Object.keys(attrs)
    .map((key) => ` data-${key}="${escapeAttribute(attrs[key])}"`)
    .join("");

  return `<div class="kpop-chart-embed"${data}></div>`;
}

export function setup(helper) {
  helper.allowList([
    "div.kpop-chart-embed",
    "div[data-artist]",
    "div[data-album]",
    "div[data-style]",
    "div[data-sections]",
  ]);

  helper.registerPlugin((md) => {
    md.block.ruler.before(
      "paragraph",
      "kpop-chart",
      (state, startLine, endLine, silent) => {
        const start = state.bMarks[startLine] + state.tShift[startLine];
        const max = state.eMarks[startLine];
        const line = state.src.slice(start, max);
        const match = /^\[kpop-chart(?=\s|\])([^\]]*)\]\s*$/.exec(line);

        if (!match) {
          return false;
        }

        if (!silent) {
          const token = state.push("kpop_chart", "", 0);
          token.block = true;
          token.meta = parseAttributes(match[1]);
          token.map = [startLine, startLine + 1];
        }

        state.line = startLine + 1;
        return true;
      },
      { alt: ["paragraph"] }
    );

    md.renderer.rules.kpop_chart = (tokens, idx) => renderToken(tokens[idx]);
  });
}
