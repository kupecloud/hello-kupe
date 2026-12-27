package app

import (
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"testing"
)

func TestGeneratedSite(t *testing.T) {
	root := t.TempDir()
	s := &Server{cfg: Config{WebRoot: root}}
	for _, name := range []string{"index.html", "about/index.html", "_next/static/test.js", "empty/file"} {
		file := filepath.Join(root, name)
		if err := os.MkdirAll(filepath.Dir(file), 0700); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(file, []byte(name), 0600); err != nil {
			t.Fatal(err)
		}
	}
	if err := os.Symlink(t.TempDir(), filepath.Join(root, "external")); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(root, "external", "index.html"), []byte("outside"), 0600); err != nil {
		t.Fatal(err)
	}
	for url, want := range map[string]string{"/": "index.html", "/about/": "about/index.html", "/_next/static/test.js": "_next/static/test.js", "/empty/": "", "/external/": "", "/missing": "", "/missing/index.html": ""} {
		w := httptest.NewRecorder()
		s.handleHome(w, httptest.NewRequest(http.MethodGet, url, nil))
		if want == "" {
			if w.Code != http.StatusNotFound {
				t.Errorf("%s: got %d, want 404", url, w.Code)
			}
		} else if w.Code != http.StatusOK || w.Body.String() != want {
			t.Errorf("%s: %d %q", url, w.Code, w.Body.String())
		}
	}
	for url, want := range map[string]string{"/index.html": "./", "/about/index.html?a=b": "./?a=b"} {
		w := httptest.NewRecorder()
		s.handleHome(w, httptest.NewRequest(http.MethodGet, url, nil))
		if got := w.Header().Get("Location"); w.Code != http.StatusMovedPermanently || got != want {
			t.Errorf("%s: got %d to %q, want 301 to %q", url, w.Code, got, want)
		}
		if w.Header().Get("Cache-Control") != "no-cache" {
			t.Errorf("%s: a browser may cache the redirect", url)
		}
	}
}
