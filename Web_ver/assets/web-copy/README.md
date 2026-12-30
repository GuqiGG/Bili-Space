# Original Bilibili website resources

These are unmodified HTTP response bodies captured from public Bilibili pages and their CDN resources, not replacement page templates. `manifest.json` records the original URLs, MIME types, byte counts and SHA-256 hashes. The source pages are homepage, dynamic feed, history, a public personal space, the message centre (guest view, including its login redirect) and search results. Static files whose response body had been released by the browser are fetched again unchanged from the same public CDN URL. Rights and trademarks remain with Bilibili and the respective resource authors; the application license does not apply to these copies.

`scripts/cache_official_pages.py` captures an isolated guest browser session. `scripts/prepare_web_cache.py` creates separate `.webkit.css` variants that only resolve resource URLs for the native WebKit resource scheme; original bytes remain intact.

Bundled guest HTML is retained as source provenance. It is not substituted for an authenticated user's first visit. The native hosts cache that user's actual official HTML in the private account/browser profile for up to 24 hours. API responses, account cookies and video streams are not included here. Unknown or updated resources continue to load from the official network.

On macOS, cached scripts and styles use supported data URLs because WKWebView blocks HTTPS pages from loading active resources over the custom app scheme. CSS portable variants resolve relative URLs to their original CDN. Script delivery retains the original `import.meta.url` and `document.currentScript.src` source URL so lazy asset resolution continues to work. Original response files remain unchanged.

Page bundles with a content hash in their name (home, dynamic, space, search, messages, history, sign-in) are no longer kept: the site replaces them every few weeks and the old address is never requested again. Only stable addresses remain.
