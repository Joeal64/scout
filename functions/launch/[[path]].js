// Retire old draft URLs even when the static asset is still in an edge cache.
export function onRequest() {
  return new Response("This page has been removed.", {
    status: 410,
    headers: { "Cache-Control": "no-store", "X-Robots-Tag": "noindex" }
  });
}
