package companion

import (
	"context"
	"io"
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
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

// Addon managers may replace the Banklord folder: the data addon keeps the state.
func TestDataAddonSurvivesAddonReplacement(t *testing.T) {
	root := t.TempDir()
	addon := filepath.Join(root, "Interface", "AddOns", "Banklord")
	sv := filepath.Join(root, "WTF", "Account", "TEST", "SavedVariables", "Banklord.lua")
	put := func(name, text string) {
		_ = os.MkdirAll(filepath.Dir(name), 0o755)
		if err := os.WriteFile(name, []byte(text), 0o644); err != nil {
			t.Fatal(err)
		}
	}
	read := func(name string) string { b, _ := os.ReadFile(name); return string(b) }
	legacy, data := filepath.Join(addon, "ServerState.lua"), filepath.Join(root, "Interface", "AddOns", "Banklord_Data")
	put(filepath.Join(addon, "Banklord.toc"), "## Interface: 11508, 20505\n## Title: Banklord\n")
	put(legacy, "Banklord_ServerState = {\n  generatedAt = 1,\n}\n")
	// First contact: old content is taken over, both places are written.
	if _, err := EnsureDataAddon(addon); err != nil || !strings.Contains(read(filepath.Join(data, "ServerState.lua")), "Banklord_DataState = {") {
		t.Fatalf("not migrated: %v", err)
	}
	if !strings.HasPrefix(read(filepath.Join(data, "Banklord_Data.toc")), "## Interface: 11508, 20505\n") {
		t.Fatal("toc must follow the addon's game versions")
	}
	if ok, err := writeServerState(sv, ingameState{GeneratedAt: 5}); !ok || err != nil || !strings.Contains(read(legacy), "generatedAt = 5") {
		t.Fatalf("old place still needed: %v", err)
	}
	// Seen in game: only the data addon is written, the Banklord folder stays untouched.
	put(sv, "BanklordDB = {\n\t[\"dataAddon\"] = true,\n}\n")
	put(legacy, "placeholder")
	ok, err := writeServerState(sv, ingameState{GeneratedAt: 9, Connections: []stateConnection{{Server: "https://x.example", GuildID: 1}}})
	if !ok || err != nil || read(legacy) != "placeholder" || !strings.Contains(read(filepath.Join(data, "ServerState.lua")), "generatedAt = 9") {
		t.Fatalf("data addon not used: %v", err)
	}
}

// Main character on one WoW account, bank character on another: both files are
// uploaded, and the state both accounts read keeps the answers for each of them.
func TestSecondWowAccountIsUploaded(t *testing.T) {
	root := t.TempDir()
	addon := filepath.Join(root, "Interface", "AddOns", "Banklord")
	put := func(name, text string) {
		_ = os.MkdirAll(filepath.Dir(name), 0o755)
		if err := os.WriteFile(name, []byte(text), 0o644); err != nil {
			t.Fatal(err)
		}
		past := time.Now().Add(-time.Minute)
		if err := os.Chtimes(name, past, past); err != nil {
			t.Fatal(err)
		}
	}
	put(filepath.Join(addon, "Banklord.toc"), "## Title: Banklord\n")
	bank := filepath.Join(root, "WTF", "Account", "BANK", "SavedVariables", "Banklord.lua")
	main := filepath.Join(root, "WTF", "Account", "MAIN", "SavedVariables", "Banklord.lua")
	put(bank, "BanklordDB = { bank }\n")
	put(main, "BanklordDB = { main }\n")
	p := testProfile()
	p.Source = bank
	old := httpClient
	defer func() { httpClient = old }()
	posts := []string{}
	httpClient = &http.Client{Transport: roundTripFunc(func(r *http.Request) (*http.Response, error) {
		body := `{"ok":true,"ingame_state":{}}`
		if r.Method == http.MethodPost {
			raw, _ := io.ReadAll(r.Body)
			who := "bank"
			if strings.Contains(string(raw), "main") {
				who = "main"
			}
			posts = append(posts, who)
			key := map[string]string{"bank": "ig-1700000000-aaaaaa", "main": "ig-1700000000-bbbbbb"}[who]
			body = `{"ingame_state":{"generated_at":1700000001,"outbox":{"` + key + `":{"order_id":5}}}}`
		}
		return &http.Response{StatusCode: 200, Header: http.Header{"Content-Type": {"application/json"}}, Body: io.NopCloser(strings.NewReader(body)), Request: r}, nil
	})}
	c := &controller{profile: p, token: testToken()}
	if !c.filesChanged(p) || c.filesChanged(p) {
		t.Fatal("a saved file must be noticed exactly once")
	}
	c.syncOnce(context.Background(), p, testToken())
	if strings.Join(posts, ",") != "bank,main" {
		t.Fatalf("uploaded: %v", posts)
	}
	state := func() string {
		b, _ := os.ReadFile(filepath.Join(root, "Interface", "AddOns", "Banklord_Data", "ServerState.lua"))
		return string(b)
	}
	if s := state(); !strings.Contains(s, "aaaaaa") || !strings.Contains(s, "bbbbbb") {
		t.Fatalf("answers of both accounts expected: %s", s)
	}
	// Only the main account saves again: the bank account's answer stays readable.
	put(main, "BanklordDB = { main, 2 }\n")
	posts = nil
	c.syncOnce(context.Background(), p, testToken())
	if s := state(); strings.Join(posts, ",") != "main" || !strings.Contains(s, "aaaaaa") {
		t.Fatalf("answer lost after the other account's upload (%v): %s", posts, s)
	}
}
