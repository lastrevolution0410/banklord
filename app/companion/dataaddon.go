package companion

import (
	"bytes"
	"os"
	"path/filepath"
	"regexp"
	"strings"
)

// Everything the Companion hands to the game lives in its own small addon next
// to Banklord. So any addon manager may replace the Banklord folder at any time
// without touching orders, manager role or the public key.
const dataAddonName = "Banklord_Data"

// Set by the addon once it has seen the data addon in game. WoW only finds new
// addon folders when it starts, so until then the old place is written as well.
var dataAddonSeen = regexp.MustCompile(`\["dataAddon"\]\s*=\s*true`)

var tocInterface = regexp.MustCompile(`(?m)^## Interface:[^\r\n]*`)

func writeFileAtomic(target string, content []byte) error {
	tmp, err := os.CreateTemp(filepath.Dir(target), ".bl-*.tmp")
	if err != nil {
		return err
	}
	defer os.Remove(tmp.Name())
	if _, err := tmp.Write(content); err != nil {
		tmp.Close()
		return err
	}
	if err := tmp.Close(); err != nil {
		return err
	}
	_ = os.Chmod(tmp.Name(), 0o644)
	return os.Rename(tmp.Name(), target)
}

func asData(content string) string {
	content = strings.Replace(content, "Banklord_ServerState =", "Banklord_DataState =", 1)
	return strings.Replace(content, "Banklord_Claim =", "Banklord_DataClaim =", 1)
}

// EnsureDataAddon creates or repairs the data addon beside the given Banklord
// folder. Files the Companion wrote into the old place are taken over once.
func EnsureDataAddon(addon string) (string, error) {
	dir := filepath.Join(filepath.Dir(addon), dataAddonName)
	if fi, err := os.Lstat(dir); err == nil && (!fi.IsDir() || fi.Mode()&os.ModeSymlink != 0) {
		return "", os.ErrInvalid
	}
	if err := os.MkdirAll(dir, 0o755); err != nil {
		return "", err
	}
	line := "## Interface: 11508"
	if toc, err := os.ReadFile(filepath.Join(addon, "Banklord.toc")); err == nil {
		if have := tocInterface.Find(toc); have != nil {
			line = string(have)
		}
	}
	for _, name := range []string{"ServerState.lua", "Claim.lua"} {
		target := filepath.Join(dir, name)
		have, err := os.ReadFile(target)
		if err == nil && strings.Contains(string(have), " = {") {
			continue // already filled
		}
		content := "-- Wird vom Banklord-Companion gefüllt.\n"
		old := filepath.Join(addon, name)
		if fi, err := os.Lstat(old); err == nil && fi.Mode().IsRegular() && fi.Size() < 2<<20 {
			if b, err := os.ReadFile(old); err == nil && strings.Contains(string(b), " = {") {
				content = asData(string(b))
			}
		}
		if err == nil && string(have) == content {
			continue
		}
		if err := writeFileAtomic(target, []byte(content)); err != nil {
			return "", err
		}
	}
	toc := []byte(line + "\n## Title: Banklord - Companion data\n## Title-deDE: Banklord - Daten vom Companion\n" +
		"## Notes: Order status and connection, written by the Banklord Companion.\n" +
		"## Notes-deDE: Bestellstatus und Verbindung, geschrieben vom Banklord Companion.\n" +
		"## IconTexture: Interface\\AddOns\\Banklord\\GoldBars\n## Version: 1.0.0\nServerState.lua\nClaim.lua\n")
	target := filepath.Join(dir, dataAddonName+".toc")
	if old, err := os.ReadFile(target); err == nil && bytes.Equal(old, toc) {
		return dir, nil
	}
	return dir, writeFileAtomic(target, toc)
}

// putGameFile writes one file for the game; false when nothing changed.
func putGameFile(addon, name, content string, legacy bool) (bool, error) {
	dir, err := EnsureDataAddon(addon)
	if err != nil {
		return false, err
	}
	changed := false
	put := func(target, text string) error {
		if old, err := os.ReadFile(target); err == nil && stripGenerated(old) == stripGenerated([]byte(text)) {
			return nil
		}
		changed = true
		return writeFileAtomic(target, []byte(text))
	}
	if err := put(filepath.Join(dir, name), asData(content)); err != nil {
		return false, err
	}
	if legacy {
		if err := put(filepath.Join(addon, name), content); err != nil {
			return false, err
		}
	}
	return changed, nil
}

// needsLegacy: has the game not yet confirmed that it loads the data addon?
func needsLegacy(source string) bool {
	b, err := os.ReadFile(source)
	return err != nil || !dataAddonSeen.Match(b)
}
