package companion

import (
	"context"
	"io"
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

// When one of several guild websites does not answer, the last known state in
// game must stay as it is instead of losing that guild's orders.
func TestUnreachableGuildKeepsLastState(t *testing.T) {
	root := t.TempDir()
	addon := filepath.Join(root, "Interface", "AddOns", "Banklord")
	sv := filepath.Join(root, "WTF", "Account", "TEST", "SavedVariables")
	for _, d := range []string{addon, sv} {
		if err := os.MkdirAll(d, 0o755); err != nil {
			t.Fatal(err)
		}
	}
	target := filepath.Join(addon, "ServerState.lua")
	for name, text := range map[string]string{filepath.Join(addon, "Banklord.toc"): "## Title: Banklord\n", target: "last known state"} {
		if err := os.WriteFile(name, []byte(text), 0o644); err != nil {
			t.Fatal(err)
		}
	}
	a, b := testProfile(), testProfile()
	b.GuildID = a.GuildID + 1
	groups := []sourceGroup{{source: filepath.Join(sv, "Banklord.lua"), conns: []conn{{a, testToken()}, {b, testToken()}}}}
	old := httpClient
	defer func() { httpClient = old }()
	down := true
	calls := 0
	httpClient = &http.Client{Transport: roundTripFunc(func(r *http.Request) (*http.Response, error) {
		calls++
		code, body := http.StatusOK, `{"ok":true,"ingame_state":{}}`
		if down && calls == 2 {
			code, body = http.StatusBadGateway, `{"ok":false}`
		}
		return &http.Response{StatusCode: code, Header: http.Header{"Content-Type": {"application/json"}}, Body: io.NopCloser(strings.NewReader(body)), Request: r}, nil
	})}
	(&controller{}).refreshState(context.Background(), groups)
	if got, _ := os.ReadFile(target); calls != 2 || string(got) != "last known state" {
		t.Fatalf("state overwritten although a guild was unreachable (calls %d)", calls)
	}
	down = false
	(&controller{}).refreshState(context.Background(), groups)
	if got, _ := os.ReadFile(target); string(got) == "last known state" {
		t.Fatal("state not written once all guilds answered")
	}
}
