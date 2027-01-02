export function activateAsyncFonts(doc = typeof document !== 'undefined' ? document : null) {
  if (!doc || typeof doc.querySelectorAll !== 'function') return;
  const links = doc.querySelectorAll('link[rel="stylesheet"][media="print"][data-async-fonts]');
  for (const link of links) {
    const activate = () => {
      link.media = 'all';
    };
    if (link.sheet) {
      activate();
    } else {
      link.addEventListener('load', activate, { once: true });
      if (link.sheet) activate();
    }
  }
}
