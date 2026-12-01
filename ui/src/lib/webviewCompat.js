// Monterey's original WebKit predates these two built-ins. The Markdown
// parser uses Object.hasOwn in the window and its separate worker realm.
if (typeof Object.hasOwn !== "function") {
  Object.defineProperty(Object, "hasOwn", {
    configurable: true,
    writable: true,
    value: function hasOwn(object, key) {
      return Object.prototype.hasOwnProperty.call(object, key);
    },
  });
}

if (typeof Array.prototype.at !== "function") {
  Object.defineProperty(Array.prototype, "at", {
    configurable: true,
    writable: true,
    value: function at(index) {
      if (this == null) throw new TypeError("Array.at requires a receiver");
      const length = Math.min(
        Math.max(Math.trunc(+this.length) || 0, 0),
        Number.MAX_SAFE_INTEGER,
      );
      const offset = Math.trunc(+index) || 0;
      const position = offset < 0 ? length + offset : offset;
      if (position >= 0 && position < length) return this[position];
    },
  });
  Array.prototype[Symbol.unscopables].at = true;
}
