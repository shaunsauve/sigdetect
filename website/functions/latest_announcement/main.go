// latest_announcement — returns the most recent announcement strictly newer
// than the ?newer_than query date (ISO), or 204 when nothing is newer.
//
// Shape and contract match the sibling products' function exactly, so one
// announcement mechanism serves every app the operator publishes.
//
// Authoring stays file-based: drop a YYYY-MM-DD.html into announcements/ and
// redeploy. The runtime is stateless — no filesystem access at invoke time.
//
// AUTHORING CONTRACT: each announcement is an HTML *fragment*, not a full
// document. The Flutter client injects the body inside its own dark shell, so
// a nested <html>/<head> carrying a body{background:...} rule repaints the
// whole page and the announcement lands looking like a different app. Style
// hooks the shell already provides: h2, p, ul, li, b, a, .divider. Anything
// else needs a scoped class that never targets html or body.
//
// Note: at least one *.html must exist here or the //go:embed below fails to
// compile. Retiring the last announcement means replacing it, not emptying the
// directory.
package main

import (
	"embed"
	"net/http"
	"sort"
	"strings"
	"time"

	"github.com/shaunsauve/freeloadr/sdk"
)

//go:embed announcements/*.html
var announcementsFS embed.FS

type announcement struct {
	date       string // YYYY-MM-DD (from the filename)
	persistent bool
	html       string
}

// announcements is sorted newest-first so the handler can short-circuit.
var announcements []announcement

func init() {
	entries, _ := announcementsFS.ReadDir("announcements")
	for _, e := range entries {
		name := e.Name()
		if !strings.HasSuffix(name, ".html") {
			continue
		}
		b, err := announcementsFS.ReadFile("announcements/" + name)
		if err != nil {
			continue
		}
		html := string(b)
		announcements = append(announcements, announcement{
			date:       strings.TrimSuffix(name, ".html"),
			persistent: isPersistent(html),
			html:       html,
		})
	}
	sort.Slice(announcements, func(i, j int) bool {
		return announcements[i].date > announcements[j].date // newest first
	})
}

// isPersistent detects the <meta name="persistent" content="true"> opt-in.
func isPersistent(html string) bool {
	h := strings.ToLower(html)
	return strings.Contains(h, `name="persistent"`) && strings.Contains(h, `content="true"`)
}

func main() {
	sdk.Serve(handler)
}

func handler(req sdk.Request) (sdk.Response, error) {
	// Accept YYYY-MM-DD or any longer ISO timestamp (the client sends an
	// Instant-style timestamp); normalize to the date so date-vs-timestamp
	// string comparison works.
	since := req.Query.Get("newer_than")
	if len(since) > 10 {
		since = since[:10]
	}

	// ttl=3600: CF holds each (date, has-anything-newer) slot for an hour.
	cache := sdk.Cache{Mode: "ttl", TTL: 3600 * time.Second}

	for _, ann := range announcements {
		if since == "" || ann.date > since {
			h := http.Header{}
			h.Set("Content-Type", "text/html; charset=utf-8")
			h.Set("X-Announcement-Date", ann.date)
			h.Set("X-Announcement-Persistent", boolStr(ann.persistent))
			return sdk.Response{
				Status:  200,
				Headers: h,
				Body:    ann.html,
				Cache:   cache,
			}, nil
		}
	}

	// Nothing newer than the client's last-seen announcement.
	return sdk.Response{Status: 204, Cache: cache}, nil
}

func boolStr(b bool) string {
	if b {
		return "true"
	}
	return "false"
}
