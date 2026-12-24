// The GitHub Actions expression subset the wiring suites evaluate: names, quoted strings, == != ! && ||,
// parentheses, contains(list, 'x'), cancelled() and always(). && and || give an operand back, as GitHub does.
// A name the context does not hold throws, so an expression a check cannot read never passes by guess.
const TOKEN = /\s*(&&|\|\||==|!=|!|\(|\)|,|'[^']*'|[A-Za-z_][\w.*-]*)/y;

export function ifTokens(src) {
  const toks = [];
  let pos = 0;
  while (src.slice(pos).trim() !== "") {
    TOKEN.lastIndex = pos;
    const m = TOKEN.exec(src);
    if (!m) throw new Error(`the if: cannot be read at "${src.slice(pos).trim()}"`);
    toks.push(m[1]);
    pos = TOKEN.lastIndex;
  }
  return toks;
}

export const stripWrap = (s) => String(s ?? "").trim().replace(/^\$\{\{([\s\S]*)\}\}$/, "$1").trim();

export function evalExpr(src, ctx) {
  const t = ifTokens(stripWrap(src));
  let i = 0;
  const eat = (x) => {
    if (t[i] !== x) throw new Error(`the expression expects ${x} and finds ${t[i] ?? "the end"}`);
    i++;
  };
  const read = (name) => {
    if (!Object.hasOwn(ctx, name)) throw new Error(`the expression reads a term the check does not know: ${name ?? "the end"}`);
    return ctx[name];
  };
  const atom = () => {
    const tok = t[i++];
    if (tok === "(") {
      const v = or();
      eat(")");
      return v;
    }
    if (tok?.startsWith("'")) return tok.slice(1, -1);
    if (tok === "cancelled" || tok === "always") {
      eat("(");
      eat(")");
      return tok === "always" ? true : read("cancelled");
    }
    if (tok === "contains") {
      eat("(");
      const list = atom();
      eat(",");
      const item = atom();
      eat(")");
      return (list ?? []).includes(item);
    }
    return read(tok);
  };
  const unary = () => {
    if (t[i] === "!") {
      i++;
      return !unary();
    }
    return atom();
  };
  const compare = () => {
    const v = unary();
    if (t[i] !== "==" && t[i] !== "!=") return v;
    const op = t[i++];
    const same = (v ?? "") === (unary() ?? "");
    return op === "==" ? same : !same;
  };
  const and = () => {
    let v = compare();
    while (t[i] === "&&") {
      i++;
      const r = compare();
      v = v && r;
    }
    return v;
  };
  const or = () => {
    let v = and();
    while (t[i] === "||") {
      i++;
      const r = and();
      v = v || r;
    }
    return v;
  };
  const value = or();
  if (i !== t.length) throw new Error(`the expression has an extra term ${t[i]}`);
  return value;
}

// A workflow value with each ${{ }} in it evaluated; null and undefined print as nothing.
export const interpolate = (text, ctx) =>
  String(text).replace(/\$\{\{([\s\S]*?)\}\}/g, (_, e) => String(evalExpr(e, ctx) ?? ""));
