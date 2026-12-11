// Swift source with comments removed and string contents blanked. Newlines are kept, so a call word
// in a comment or a string is never read as code. Comments are read before strings, so a lone quote
// in a comment opens nothing. Block comments nest. A """ string ends at its own """.
export function swiftCode(src) {
  const blank = (s) => s.replace(/[^\n]/g, " ");
  let out = "";
  let i = 0;
  while (i < src.length) {
    if (src.startsWith("//", i)) {
      let end = src.indexOf("\n", i);
      if (end < 0) end = src.length;
      out += blank(src.slice(i, end));
      i = end;
    } else if (src.startsWith("/*", i)) {
      let depth = 0;
      let j = i;
      do {
        if (src.startsWith("/*", j)) {
          depth++;
          j += 2;
        } else if (src.startsWith("*/", j)) {
          depth--;
          j += 2;
        } else j++;
      } while (depth > 0 && j < src.length);
      out += blank(src.slice(i, j));
      i = j;
    } else if (src.startsWith('"""', i)) {
      let j = i + 3;
      while (j < src.length && !(src.startsWith('"""', j) && src[j - 1] !== "\\")) j++;
      j = Math.min(j + 3, src.length);
      out += blank(src.slice(i, j));
      i = j;
    } else if (src[i] === '"') {
      let j = i + 1;
      while (j < src.length && src[j] !== '"' && src[j] !== "\n") j += src[j] === "\\" ? 2 : 1;
      j = Math.min(j + 1, src.length);
      out += blank(src.slice(i, j));
      i = j;
    } else {
      out += src[i];
      i++;
    }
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
