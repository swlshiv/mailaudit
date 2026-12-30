// Swift source with comments removed and string literals blanked. Length and newlines are kept, so a call
// word in a comment or a string is never read as code and an index holds in the source. Comments are read
// before strings, so a lone quote in a comment opens nothing. Block comments nest. A """ string ends at its
// own """, and a #"..."# raw string ends at "#. A \( ... ) interpolation is code, so the quotes and comments
// in it do not end the string around it.
export function swiftCode(src) {
  const blank = (s) => s.replace(/[^\n]/g, " ");
  const n = src.length;
  let i = 0;
  const at = (s) => src.startsWith(s, i);
  const hashesAt = () => {
    let j = i;
    while (src[j] === "#") j++;
    return src[j] === '"' ? j - i : -1;
  };
  function comment() {
    if (at("//")) {
      while (i < n && src[i] !== "\n") i++;
      return;
    }
    let depth = 0;
    do {
      if (at("/*")) {
        depth++;
        i += 2;
      } else if (at("*/")) {
        depth--;
        i += 2;
      } else i++;
    } while (depth > 0 && i < n);
  }
  function literal(hashes) {
    i += hashes;
    // After hashes, three quotes open a multi-line string only at a line end: #"""# is one quote.
    const multi = at('"""') && (hashes === 0 || /^[ \t\r]*\n/.test(src.slice(i + 3)));
    const close = (multi ? '"""' : '"') + "#".repeat(hashes);
    const interpolation = `\\${"#".repeat(hashes)}(`;
    i += multi ? 3 : 1;
    while (i < n && (multi || src[i] !== "\n")) {
      if (at(interpolation)) {
        i += interpolation.length;
        skipInterpolation();
      } else if (hashes === 0 && src[i] === "\\") {
        i += 2;
      } else if (at(close)) {
        i += close.length;
        return;
      } else i++;
    }
  }
  function skipInterpolation() {
    let depth = 0;
    while (i < n) {
      const hashes = hashesAt();
      if (at("//") || at("/*")) comment();
      else if (hashes >= 0) literal(hashes);
      else if (src[i++] === "(") depth++;
      else if (src[i - 1] === ")" && depth-- === 0) return;
    }
  }
  let out = "";
  while (i < n) {
    const start = i;
    const hashes = hashesAt();
    if (at("//") || at("/*")) comment();
    else if (hashes >= 0) literal(hashes);
    else {
      out += src[i++];
      continue;
    }
    out += blank(src.slice(start, i));
  }
  return out;
}

// The index of the brace that closes the one at `open`, in code with comments and strings blanked.
export function matchBrace(code, open) {
  let depth = 0;
  for (let j = open; j < code.length; j++) {
    if (code[j] === "{") depth++;
    else if (code[j] === "}" && --depth === 0) return j;
  }
  return code.length - 1;
}
